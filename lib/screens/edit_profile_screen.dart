import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/widgets/app_snackbar.dart';
import 'dart:async';

class EditProfileScreen extends StatefulWidget {
  final Future<Map<String, dynamic>> Function()? fetchProfileOverride;
  final Future<void> Function(String fullName, String bio, String phone, Map<String, dynamic> shippingAddress)? saveProfileOverride;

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
        data = response as Map<String, dynamic>;
      }

      _fullNameController.text = data['full_name'] as String? ?? '';
      _bioController.text = data['bio'] as String? ?? '';
      _phoneController.text = data['phone'] as String? ?? '';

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
        final parts = [_streetController.text, _cityController.text, _provinceController.text].where((p) => p.isNotEmpty);
        if (parts.isNotEmpty) {
          _searchAddressController.text = parts.join(', ');
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(context, message: 'Failed to load profile details: ${e.toString()}', isError: true);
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
          'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=5&addressdetails=1');

      try {
        final response = await http.get(url, headers: {
          'User-Agent': 'TugTog-App/1.0 (contact@tugtog.com)',
        });

        if (response.statusCode == 200 && mounted) {
          final List data = json.decode(response.body);
          setState(() {
            _suggestions = data.map((item) => {
              'display_name': item['display_name'] ?? '',
              'lat': item['lat'] ?? '0',
              'lon': item['lon'] ?? '0',
              'address': item['address'] ?? {},
            }).toList();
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

    final road = addr['road'] ?? '';
    final suburb = addr['suburb'] ?? addr['neighbourhood'] ?? '';
    final houseNum = addr['house_number'] ?? '';
    final street = [houseNum, road, suburb].where((s) => s.isNotEmpty).join(', ');

    final city = addr['city'] ?? addr['town'] ?? addr['municipality'] ?? addr['village'] ?? '';
    final province = addr['state'] ?? addr['county'] ?? addr['region'] ?? '';
    final postcode = addr['postcode'] ?? '';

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
        'cebu', 'iloilo', 'leyte', 'bohol', 'negros', 'samar', 'capiz', 'antique', 'guimaras', 'siquijor', 'biliran'
      ];
      final mindanaoProvinces = [
        'davao', 'zamboanga', 'misamis', 'bukidnon', 'cotabato', 'surigao', 'agusan', 'sulu', 'basilan', 'tawi-tawi', 'lanao', 'camiguin', 'sarangani'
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
      _streetController.text = street.isNotEmpty ? street : (suggestion['display_name'] as String).split(',').first;
      _cityController.text = city;
      _provinceController.text = province;
      _postalCodeController.text = postcode;
      _selectedRegion = region;
      _latitude = double.tryParse(suggestion['lat'].toString()) ?? 0.0;
      _longitude = double.tryParse(suggestion['lon'].toString()) ?? 0.0;
      _suggestions = [];
      _searchAddressController.text = suggestion['display_name'];
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final phone = _phoneController.text.trim();

      // Enforce Philippine mobile phone validation for Lalamove validation
      final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
      if (phone.isNotEmpty && !phoneRegex.hasMatch(phone)) {
        throw Exception('Please enter a valid Philippine mobile number (e.g. 09171234567 or +639171234567)');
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

        await client.from('profiles').update({
          'full_name': _fullNameController.text.trim(),
          'bio': _bioController.text.trim(),
          'phone': phone,
          'shipping_address': shippingAddress,
        }).eq('id', userId);
      }

      if (mounted) {
        AppSnackBar.show(context, message: 'Profile details saved successfully!');
        Navigator.pop(context, true); // Return true to trigger reload in profile
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(context, message: e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EDIT PROFILE'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _fullNameController,
                      decoration: const InputDecoration(
                        labelText: 'FULL NAME',
                        prefixIcon: Icon(LucideIcons.user, size: 18),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Full name is required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _bioController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'BIO',
                        alignLabelWithHint: true,
                        prefixIcon: Padding(
                          padding: EdgeInsets.only(bottom: 40),
                          child: Icon(LucideIcons.text, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'MOBILE PHONE NUMBER',
                        hintText: 'e.g. 09171234567',
                        prefixIcon: Icon(LucideIcons.phone, size: 18),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Phone number is required for Lalamove';
                        final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
                        if (!phoneRegex.hasMatch(val.trim())) {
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
                        Text('SHIPPING & PICKUP ADDRESS', style: theme.textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Autocomplete Search Field
                    TextFormField(
                      controller: _searchAddressController,
                      onChanged: _onAddressChanged,
                      decoration: InputDecoration(
                        labelText: 'SEARCH ADDRESS',
                        hintText: 'Type your subdivision, building, or street...',
                        prefixIcon: const Icon(LucideIcons.search, size: 18),
                        suffixIcon: _isSearchingAddress
                            ? const Padding(
                                padding: EdgeInsets.all(12.0),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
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
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 250),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: _suggestions.length,
                            separatorBuilder: (c, i) => const Divider(height: 1),
                            itemBuilder: (context, idx) {
                              final suggestion = _suggestions[idx];
                              return ListTile(
                                leading: const Icon(LucideIcons.mapPin, size: 16, color: AppColors.primary),
                                title: Text(
                                  suggestion['display_name'],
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
                      decoration: const InputDecoration(
                        labelText: 'STREET ADDRESS / HOUSE NO.',
                        prefixIcon: Icon(LucideIcons.home, size: 18),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Street address is required' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _cityController,
                            decoration: const InputDecoration(labelText: 'CITY'),
                            validator: (val) => val == null || val.trim().isEmpty ? 'City is required' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _provinceController,
                            decoration: const InputDecoration(labelText: 'PROVINCE'),
                            validator: (val) => val == null || val.trim().isEmpty ? 'Province is required' : null,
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
                            decoration: const InputDecoration(labelText: 'ZIP CODE'),
                            validator: (val) => val == null || val.trim().isEmpty ? 'ZIP Code is required' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _selectedRegion,
                            decoration: const InputDecoration(labelText: 'REGION ZONE'),
                            items: ['NCR', 'Luzon', 'Visayas', 'Mindanao']
                                .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedRegion = val);
                              }
                            },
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
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    const SizedBox(height: 40),

                    _isSaving
                        ? const Center(child: CircularProgressIndicator())
                        : BouncingButton(
                            onPressed: _saveProfile,
                            padding: const EdgeInsets.symmetric(vertical: 16),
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
    );
  }
}
