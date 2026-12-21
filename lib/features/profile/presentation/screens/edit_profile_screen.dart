import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/phone_number_formatter.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';
import 'dart:async';

class EditProfileScreen extends StatefulWidget {
  final Future<Map<String, dynamic>> Function()? fetchProfileOverride;
  final Future<void> Function(
    String fullName,
    String bio,
    String phone,
    Map<String, dynamic> shippingAddress,
  )?
  saveProfileOverride;

  const EditProfileScreen({
    super.key,
    this.fetchProfileOverride,
    this.saveProfileOverride,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _bioController = TextEditingController();
  final _phoneController = TextEditingController();
  final _phoneInputFormatter = createPhoneNumberInputFormatter();

  // Address Controllers
  final _searchAddressController = TextEditingController();
  final _streetController = TextEditingController();
  final _cityController = TextEditingController();
  final _provinceController = TextEditingController();
  final _postalCodeController = TextEditingController();

  String _selectedRegion = 'NCR';
  double _latitude = 0.0;
  double _longitude = 0.0;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSearchingAddress = false;

  List<Map<String, dynamic>> _suggestions = [];
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _fetchProfileData();
    _provinceController.addListener(() {
      final newRegion = _getRegionFromProvince(_provinceController.text.trim());
      if (newRegion != _selectedRegion) {
        setState(() {
          _selectedRegion = newRegion;
        });
      }
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    _searchAddressController.dispose();
    _streetController.dispose();
    _cityController.dispose();
    _provinceController.dispose();
    _postalCodeController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchProfileData() async {
    setState(() => _isLoading = true);
    try {
      final Map<String, dynamic> data;
      if (widget.fetchProfileOverride != null) {
        data = await widget.fetchProfileOverride!();
      } else {
        final client = SupabaseService.instance.client;
        final userId = client.auth.currentUser?.id;
        if (userId == null) return;

        final response = await client
            .from('profiles')
            .select('full_name, bio, phone, shipping_address')
            .eq('id', userId)
            .single();
        data = response;
      }

      _fullNameController.text = data['full_name'] as String? ?? '';
      _bioController.text = data['bio'] as String? ?? '';
      _phoneController.text = (data['phone'] as String? ?? '').maskPhoneNumber;

      final addr = data['shipping_address'] as Map<String, dynamic>?;
      if (addr != null) {
        _streetController.text = addr['street'] as String? ?? '';
        _cityController.text = addr['city'] as String? ?? '';
        _provinceController.text = addr['province'] as String? ?? '';
        _postalCodeController.text = addr['postal_code'] as String? ?? '';
        _selectedRegion = addr['region'] as String? ?? 'NCR';
        _latitude = (addr['latitude'] as num?)?.toDouble() ?? 0.0;
        _longitude = (addr['longitude'] as num?)?.toDouble() ?? 0.0;

        // Populate search box with a readable summary
        final parts = [
          _streetController.text,
          _cityController.text,
          _provinceController.text,
        ].where((p) => p.isNotEmpty);
        if (parts.isNotEmpty) {
          _searchAddressController.text = parts.join(', ');
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          message: 'Failed to load profile details: ${e.toString()}',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _onAddressChanged(String query) async {
    _debounceTimer?.cancel();
    if (query.trim().isEmpty) {
      setState(() => _suggestions = []);
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 600), () async {
      if (!mounted) return;
      setState(() => _isSearchingAddress = true);

      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=5&addressdetails=1',
      );

      try {
        final response = await http.get(
          url,
          headers: {'User-Agent': 'TugTog-App/1.0 (contact@tugtog.com)'},
        );

        if (response.statusCode == 200 && mounted) {
          final data = json.decode(response.body) as List<dynamic>;
          setState(() {
            _suggestions = data
                .map(
                  (item) => {
                    'display_name': item['display_name'] ?? '',
                    'lat': item['lat'] ?? '0',
                    'lon': item['lon'] ?? '0',
                    'address': item['address'] ?? <String, dynamic>{},
                  },
                )
                .toList();
          });
        }
      } catch (_) {
        // Safe fallback
      } finally {
        if (mounted) {
          setState(() => _isSearchingAddress = false);
        }
      }
    });
  }

  void _selectSuggestion(Map<String, dynamic> suggestion) {
    final addr = suggestion['address'] as Map<String, dynamic>? ?? {};

    final road = addr['road'] as String? ?? '';
    final suburb = (addr['suburb'] ?? addr['neighbourhood']) as String? ?? '';
    final houseNum = addr['house_number'] as String? ?? '';
    final street = [
      houseNum,
      road,
      suburb,
    ].where((s) => s.isNotEmpty).join(', ');

    final city =
        (addr['city'] ??
                addr['town'] ??
                addr['municipality'] ??
                addr['village'])
            as String? ??
        '';
    final province =
        (addr['state'] ?? addr['county'] ?? addr['region']) as String? ?? '';
    final postcode = addr['postcode'] as String? ?? '';

    // Map Philippine provinces to Region Zones
    String region = 'NCR';
    final provLower = province.toString().toLowerCase();
    final cityLower = city.toString().toLowerCase();

    if (provLower.contains('manila') ||
        cityLower.contains('manila') ||
        provLower.contains('ncr') ||
        cityLower.contains('quezon city') ||
        cityLower.contains('makati') ||
        cityLower.contains('pasig') ||
        cityLower.contains('taguig') ||
        cityLower.contains('mandaluyong')) {
      region = 'NCR';
    } else {
      final visayasProvinces = [
        'cebu',
        'iloilo',
        'leyte',
        'bohol',
        'negros',
        'samar',
        'capiz',
        'antique',
        'guimaras',
        'siquijor',
        'biliran',
      ];
      final mindanaoProvinces = [
        'davao',
        'zamboanga',
        'misamis',
        'bukidnon',
        'cotabato',
        'surigao',
        'agusan',
        'sulu',
        'basilan',
        'tawi-tawi',
        'lanao',
        'camiguin',
        'sarangani',
      ];

      bool isVis = false;
      for (final p in visayasProvinces) {
        if (provLower.contains(p)) {
          isVis = true;
          break;
        }
      }

      bool isMind = false;
      for (final p in mindanaoProvinces) {
        if (provLower.contains(p)) {
          isMind = true;
          break;
        }
      }

      if (isVis) {
        region = 'Visayas';
      } else if (isMind) {
        region = 'Mindanao';
      } else {
        region = 'Luzon';
      }
    }

    setState(() {
      _streetController.text = street.isNotEmpty
          ? street
          : (suggestion['display_name'] as String).split(',').first;
      _cityController.text = city;
      _provinceController.text = province;
      _postalCodeController.text = postcode;
      _selectedRegion = region;
      _latitude = double.tryParse(suggestion['lat'].toString()) ?? 0.0;
      _longitude = double.tryParse(suggestion['lon'].toString()) ?? 0.0;
      _suggestions = [];
      _searchAddressController.text =
          (suggestion['display_name'] as String?) ?? '';
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final phone = _phoneController.text.unmaskPhoneNumber;

      // Enforce Philippine mobile phone validation for Lalamove validation
      final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
      if (phone.isNotEmpty && !phoneRegex.hasMatch(phone)) {
        throw Exception(
          'Please enter a valid Philippine mobile number (e.g. 09171234567 or +639171234567)',
        );
      }

      final shippingAddress = {
        'street': _streetController.text.trim(),
        'city': _cityController.text.trim(),
        'province': _provinceController.text.trim(),
        'postal_code': _postalCodeController.text.trim(),
        'region': _selectedRegion,
        'latitude': _latitude,
        'longitude': _longitude,
      };

      if (widget.saveProfileOverride != null) {
        await widget.saveProfileOverride!(
          _fullNameController.text.trim(),
          _bioController.text.trim(),
          phone,
          shippingAddress,
        );
      } else {
        final client = SupabaseService.instance.client;
        final userId = client.auth.currentUser?.id;
        if (userId == null) throw Exception('User not authenticated');

        await client
            .from('profiles')
            .update({
              'full_name': _fullNameController.text.trim(),
              'bio': _bioController.text.trim(),
              'phone': phone,
              'shipping_address': shippingAddress,
            })
            .eq('id', userId);
      }

      if (mounted) {
        AppSnackBar.show(
          context,
          message: 'Profile details saved successfully!',
        );
        Navigator.pop(
          context,
          true,
        ); // Return true to trigger reload in profile
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          message: e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _getRegionFromProvince(String province) {
    final provLower = province.toLowerCase();
    if (provLower.contains('manila') ||
        provLower.contains('ncr') ||
        provLower.contains('metro manila')) {
      return 'NCR';
    }
    if (provLower.contains('cebu') ||
        provLower.contains('iloilo') ||
        provLower.contains('leyte') ||
        provLower.contains('bohol') ||
        provLower.contains('negros') ||
        provLower.contains('samar') ||
        provLower.contains('panay') ||
        provLower.contains('siquijor') ||
        provLower.contains('biliran') ||
        provLower.contains('guimaras')) {
      return 'Visayas';
    }
    if (provLower.contains('davao') ||
        provLower.contains('misamis') ||
        provLower.contains('zamboanga') ||
        provLower.contains('cotabato') ||
        provLower.contains('surigao') ||
        provLower.contains('bukidnon') ||
        provLower.contains('agusan') ||
        provLower.contains('lanao') ||
        provLower.contains('sulu') ||
        provLower.contains('basilan') ||
        provLower.contains('tawi-tawi') ||
        provLower.contains('camiguin') ||
        provLower.contains('sarangani') ||
        provLower.contains('sultan kudarat')) {
      return 'Mindanao';
    }
    return 'Luzon';
  }

  InputDecoration _buildInputDecoration({
    required String labelText,
    required bool isDark,
    required ThemeData theme,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    bool alignLabelWithHint = false,
  }) {
    final idleBorderColor = isDark ? Colors.white24 : Colors.black12;
    final focusedBorderColor = isDark
        ? AppColors.darkPrimary
        : AppColors.primary;
    final fillColor = isDark ? AppColors.darkSurface : AppColors.surface;

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      alignLabelWithHint: alignLabelWithHint,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      labelStyle: TextStyle(
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white70 : Colors.black87,
        fontSize: 13,
      ),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16.0,
        vertical: 14.0,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.0),
        borderSide: BorderSide(color: idleBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.0),
        borderSide: BorderSide(color: idleBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.0),
        borderSide: BorderSide(color: focusedBorderColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.0),
        borderSide: BorderSide(color: theme.colorScheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.0),
        borderSide: BorderSide(color: theme.colorScheme.error, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('EDIT PROFILE')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40).copyWith(
                  bottom: BottomPadding.of(context, minimum: 40),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _fullNameController,
                          textInputAction: TextInputAction.next,
                          decoration: _buildInputDecoration(
                            labelText: 'FULL NAME',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Icon(LucideIcons.user, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Full name is required'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _bioController,
                          maxLines: 3,
                          decoration: _buildInputDecoration(
                            labelText: 'BIO',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Padding(
                              padding: EdgeInsets.only(bottom: 40),
                              child: Icon(LucideIcons.text, size: 18),
                            ),
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [_phoneInputFormatter],
                          decoration: _buildInputDecoration(
                            labelText: 'MOBILE PHONE NUMBER',
                            hintText: 'e.g. 0917 123 4567',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Icon(LucideIcons.phone, size: 18),
                          ),
                          validator: (val) {
                            final rawPhone = (val ?? '').unmaskPhoneNumber;
                            if (rawPhone.isEmpty) {
                              return 'Phone number is required for Lalamove';
                            }
                            final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
                            if (!phoneRegex.hasMatch(rawPhone)) {
                              return 'Enter valid PH number (09xxxxxxxx or +639xxxxxxxx)';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 32),
                        Row(
                          children: [
                            const Icon(LucideIcons.mapPin, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'SHIPPING & PICKUP ADDRESS',
                              style: theme.textTheme.titleMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Autocomplete Search Field
                        TextFormField(
                          controller: _searchAddressController,
                          textInputAction: TextInputAction.next,
                          onChanged: _onAddressChanged,
                          decoration: _buildInputDecoration(
                            labelText: 'SEARCH ADDRESS',
                            hintText:
                                'Type your subdivision, building, or street...',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Icon(
                              LucideIcons.search,
                              size: 18,
                            ),
                            suffixIcon: _isSearchingAddress
                                ? const Padding(
                                    padding: EdgeInsets.all(12.0),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ),

                        // Address suggestions dropdown list
                        if (_suggestions.isNotEmpty)
                          Card(
                            margin: const EdgeInsets.only(top: 4),
                            elevation: 4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: isDark ? Colors.white10 : Colors.black12,
                                width: 0.5,
                              ),
                            ),
                            color: isDark
                                ? AppColors.darkSurface
                                : AppColors.surface,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 250),
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: _suggestions.length,
                                separatorBuilder: (c, i) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, idx) {
                                  final suggestion = _suggestions[idx];
                                  return ListTile(
                                    leading: const Icon(
                                      LucideIcons.mapPin,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    title: Text(
                                      suggestion['display_name'] as String? ??
                                          '',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    onTap: () => _selectSuggestion(suggestion),
                                  );
                                },
                              ),
                            ),
                          ),

                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _streetController,
                          textInputAction: TextInputAction.next,
                          decoration: _buildInputDecoration(
                            labelText: 'STREET ADDRESS / HOUSE NO.',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Icon(LucideIcons.home, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Street address is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cityController,
                                textInputAction: TextInputAction.next,
                                decoration: _buildInputDecoration(
                                  labelText: 'CITY',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'City is required'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _provinceController,
                                textInputAction: TextInputAction.next,
                                decoration: _buildInputDecoration(
                                  labelText: 'PROVINCE',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'Province is required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _postalCodeController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _saveProfile(),
                                decoration: _buildInputDecoration(
                                  labelText: 'ZIP CODE',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'ZIP Code is required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Coordinates display (read-only verification helper)
                        if (_latitude != 0.0 && _longitude != 0.0)
                          Padding(
                            padding: const EdgeInsets.only(left: 4, top: 4),
                            child: Text(
                              'Location Pin Coordinates: ${_latitude.toStringAsFixed(5)}, ${_longitude.toStringAsFixed(5)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        const SizedBox(height: 40),

                        _isSaving
                            ? const Center(child: CircularProgressIndicator())
                            : BouncingButton(
                                onPressed: _saveProfile,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(LucideIcons.save, size: 20),
                                    SizedBox(width: 8),
                                    Text('SAVE PROFILE'),
                                  ],
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
