import 'dart:async';
import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/phone_number_formatter.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';

class CheckoutScreen extends StatefulWidget {
  final Map<String, dynamic> listing;
  final int? offerPriceCents;

  const CheckoutScreen({
    super.key,
    required this.listing,
    this.offerPriceCents,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late Map<String, dynamic> _listingData;
  StreamSubscription<List<Map<String, dynamic>>>? _listingSubscription;

  final _formKey = GlobalKey<FormState>();
  final _streetController = TextEditingController();
  final _cityController = TextEditingController();
  final _provinceController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _phoneInputFormatter = createPhoneNumberInputFormatter();

  String _selectedRegion = 'NCR'; // 'NCR', 'Luzon', 'Visayas', 'Mindanao'
  final String _shippingMethod = 'lalamove_api';
  bool _isCalculatingShipping = false;
  int _shippingFeeCents = 0;
  int _platformFeeCents = 0;
  bool _isSubmitting = false;
  bool _hasAborted = false;
  String? _shippingError;

  double _latitude = 0.0;
  double _longitude = 0.0;
  Timer? _shippingDebounce;

  @override
  void initState() {
    super.initState();
    _listingData = Map<String, dynamic>.from(widget.listing);
    _loadUserProfile();
    _setupListingStream();

    _streetController.addListener(_onAddressFieldChanged);
    _cityController.addListener(_onAddressFieldChanged);
    _provinceController.addListener(_onAddressFieldChanged);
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
  }) {
    final idleBorderColor = isDark ? Colors.white24 : Colors.black12;
    final focusedBorderColor = isDark
        ? AppColors.darkPrimary
        : AppColors.primary;
    final fillColor = isDark ? AppColors.darkSurface : AppColors.surface;

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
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

  void _onAddressFieldChanged() {
    if (_latitude != 0.0 || _longitude != 0.0) {
      _latitude = 0.0;
      _longitude = 0.0;
    }

    final newRegion = _getRegionFromProvince(_provinceController.text.trim());
    if (newRegion != _selectedRegion) {
      setState(() {
        _selectedRegion = newRegion;
      });
    }

    _shippingDebounce?.cancel();
    _shippingDebounce = Timer(const Duration(milliseconds: 1000), () {
      if (mounted &&
          _streetController.text.trim().isNotEmpty &&
          _cityController.text.trim().isNotEmpty) {
        _calculateShipping();
      }
    });
  }

  Future<void> _loadUserProfile() async {
    try {
      final client = SupabaseService.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;

      final data = await client
          .from('profiles')
          .select('phone, shipping_address')
          .eq('id', userId)
          .single();

      final phone = data['phone'] as String? ?? '';
      final addr = data['shipping_address'] as Map<String, dynamic>?;

      if (mounted) {
        // Temporarily remove listeners to avoid double trigger
        _streetController.removeListener(_onAddressFieldChanged);
        _cityController.removeListener(_onAddressFieldChanged);
        _provinceController.removeListener(_onAddressFieldChanged);

        setState(() {
          if (phone.isNotEmpty) {
            _phoneController.text = phone.maskPhoneNumber;
          }
          if (addr != null) {
            _streetController.text = addr['street'] as String? ?? '';
            _cityController.text = addr['city'] as String? ?? '';
            _provinceController.text = addr['province'] as String? ?? '';
            _postalCodeController.text = addr['postal_code'] as String? ?? '';
            _selectedRegion = addr['region'] as String? ?? 'NCR';
            _latitude = (addr['latitude'] as num?)?.toDouble() ?? 0.0;
            _longitude = (addr['longitude'] as num?)?.toDouble() ?? 0.0;
          }
        });

        _streetController.addListener(_onAddressFieldChanged);
        _cityController.addListener(_onAddressFieldChanged);
        _provinceController.addListener(_onAddressFieldChanged);

        // Calculate shipping with profile details
        _calculateShipping();
      }
    } catch (_) {
      // Fail silently, let them input manually
    }
  }

  void _showGlassDialog({
    required String title,
    required String message,
    required IconData icon,
    required Color iconColor,
    VoidCallback? onOkay,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    FocusManager.instance.primaryFocus?.unfocus();
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      barrierDismissible: false,
      builder: (context) {
        final highContrast = MediaQuery.highContrastOf(context);
        final dialogContainer = Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: highContrast
                ? (isDark ? AppColors.darkSurface : Colors.white)
                : (isDark
                      ? Colors.black.withValues(alpha: 0.65)
                      : Colors.white.withValues(alpha: 0.75)),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: highContrast
                  ? (isDark ? Colors.white38 : Colors.black38)
                  : (isDark ? Colors.white24 : Colors.black12),
              width: highContrast ? 1.0 : 0.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 32, color: iconColor),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                style: TextStyle(
                  fontSize: 15,
                  color: isDark ? Colors.white70 : Colors.black54,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: BouncingButton(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  borderRadius: 16,
                  backgroundColor: isDark
                      ? AppColors.darkPrimary
                      : AppColors.primary,
                  onPressed: onOkay ?? () => Navigator.pop(context),
                  child: const Text(
                    'Okay',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: highContrast
                ? dialogContainer
                : BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                    child: dialogContainer,
                  ),
          ),
        );
      },
    );
  }

  void _setupListingStream() {
    _listingSubscription = SupabaseService.instance.client
        .from('listings')
        .stream(primaryKey: ['id'])
        .eq('id', _listingData['id'] as Object)
        .listen((data) {
          if (data.isNotEmpty && mounted) {
            final newListing = data.first;
            final oldPrice = _listingData['price_cents'] as int?;
            final newPrice = newListing['price_cents'] as int?;

            setState(() {
              _listingData.addAll(newListing);
            });

            // Block if another buyer just locked it
            final lockedStr = newListing['locked_until'] as String?;
            final isSold = newListing['is_sold'] == true;
            // Ignore the lock if WE are the ones submitting the checkout form or if we already aborted
            final isLockedByOther =
                lockedStr != null &&
                DateTime.parse(lockedStr).isAfter(DateTime.now().toUtc()) &&
                !_isSubmitting &&
                !_hasAborted;

            if (isSold || isLockedByOther) {
              _showGlassDialog(
                title: 'Item Unavailable',
                message: 'Another buyer just secured this item!',
                icon: LucideIcons.lock,
                iconColor: Colors.orange,
                onOkay: () {
                  Navigator.pop(context); // Close dialog
                  Navigator.pop(context); // Leave checkout screen
                },
              );
              return; // Stop processing other alerts
            }

            // If there is NO active offer, then the real listing price dictates checkout
            if (widget.offerPriceCents == null &&
                oldPrice != null &&
                newPrice != null &&
                oldPrice != newPrice) {
              _calculatePlatformFee();
              _showGlassDialog(
                title: 'Price Updated',
                message:
                    'The seller just updated the price to ${(newPrice / 100).humanizedCurrency('PHP')}. Please review your new total before paying.',
                icon: LucideIcons.refreshCcw,
                iconColor: Colors.blue,
              );
            }
          }
        });
  }

  @override
  void dispose() {
    _listingSubscription?.cancel();
    _streetController.removeListener(_onAddressFieldChanged);
    _cityController.removeListener(_onAddressFieldChanged);
    _provinceController.removeListener(_onAddressFieldChanged);
    _streetController.dispose();
    _cityController.dispose();
    _provinceController.dispose();
    _postalCodeController.dispose();
    _phoneController.dispose();
    _shippingDebounce?.cancel();
    super.dispose();
  }

  void _calculatePlatformFee() {
    final priceCents =
        widget.offerPriceCents ?? (_listingData['price_cents'] as int? ?? 0);
    setState(() {
      final shippingForEscrow = _shippingFeeCents;
      _platformFeeCents = ((priceCents + shippingForEscrow) * 0.07).round();
    });
  }

  Future<void> _calculateShipping() async {
    setState(() {
      _isCalculatingShipping = true;
      _shippingError = null;
    });

    try {
      final client = SupabaseService.instance.client;
      final response = await client.functions.invoke(
        'lalamove-quote',
        body: {
          'buyer_address': {
            'street': _streetController.text.trim(),
            'city': _cityController.text.trim(),
            'province': _provinceController.text.trim(),
            'postal_code': _postalCodeController.text.trim(),
            'region': _selectedRegion,
            'latitude': _latitude,
            'longitude': _longitude,
          },
          'seller_id': _listingData['seller_id'],
        },
      );

      final status = response.status;
      final data = response.data;

      if (status >= 400 || data == null || data['error'] != null) {
        throw Exception(
          data?['error'] ?? 'Server error generating Lalamove quote',
        );
      }

      if (mounted) {
        setState(() {
          _shippingFeeCents = data['shipping_fee_cents'] as int;
          _isCalculatingShipping = false;
        });
        _calculatePlatformFee();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _shippingError =
              'Failed to calculate Lalamove quote: ${e.toString()}';
          _isCalculatingShipping = false;
        });
      }
    }
  }

  Future<void> _proceedToPayment() async {
    if (_isSubmitting) return; // Guard against double-taps
    if (!_formKey.currentState!.validate()) return;
    if (_isCalculatingShipping || _shippingError != null) {
      HapticsHelper.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please wait for shipping calculation to complete successfully.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final client = SupabaseService.instance.client;
      final expectedItemPriceCents =
          widget.offerPriceCents ?? (_listingData['price_cents'] as int? ?? 0);

      // Call Edge Function
      final response = await client.functions.invoke(
        'checkout-session',
        body: {
          'listing_id': _listingData['id'],
          'expected_item_price_cents': expectedItemPriceCents,
          'shipping_address': {
            'street': _streetController.text.trim(),
            'city': _cityController.text.trim(),
            'province': _provinceController.text.trim(),
            'postal_code': _postalCodeController.text.trim(),
            'region': _selectedRegion,
            'phone': _phoneController.text.unmaskPhoneNumber,
            'latitude': _latitude,
            'longitude': _longitude,
          },
          'shipping_method': _shippingMethod,
        },
      );

      final status = response.status;
      final data = response.data;
      final errorMsg =
          data?['error'] ?? 'Server error generating checkout session';

      if (status >= 400 || data == null || data['error'] != null) {
        throw Exception(errorMsg);
      }

      final checkoutUrl = data['checkout_url'] as String;
      final orderId = data['order_id'] as String;

      // Open in system browser
      final uri = Uri.parse(checkoutUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw Exception('Could not launch system web browser for payment.');
      }

      if (mounted) {
        HapticsHelper.heavy();
        // Direct to real-time status tracker screen and clear the shopping stack
        Navigator.pushNamedAndRemoveUntil<void>(
          context,
          AppRoutes.orderStatus,
          (route) => route.isFirst,
          arguments: orderId,
        );
      }
    } on FunctionException catch (e) {
      if (mounted) {
        if (e.status == 409) {
          _hasAborted = true; // Prevent realtime popup from triggering later
          _showGlassDialog(
            title: 'Item Unavailable',
            message:
                'Another buyer is currently checking out. You have been added to the waitlist and will be notified instantly if their payment fails!',
            icon: LucideIcons.lock,
            iconColor: Colors.orange,
            onOkay: () {
              Navigator.pop(context); // close dialog
              Navigator.pop(context); // close checkout screen
            },
          );
        } else {
          // Parse generic function exceptions cleanly
          final errorMessage = (e.details is Map)
              ? (e.details as Map)['error']?.toString()
              : null;
          HapticsHelper.error();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Checkout failed: ${errorMessage ?? e.reasonPhrase ?? 'Unknown server error'}',
              ),
            ),
          );
        }
        setState(() {
          _isSubmitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Checkout failed: ${e.toString()}')),
        );
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final priceCents =
        widget.offerPriceCents ?? (_listingData['price_cents'] as int? ?? 0);
    final shippingForEscrow = _shippingFeeCents;
    final totalCents = priceCents + shippingForEscrow + _platformFeeCents;
    final imageList = _listingData['image_urls'] as List?;
    final rawCoverUrl =
        _listingData['cover_art_url'] as String? ??
        (imageList != null && imageList.isNotEmpty
            ? imageList.first.toString()
            : null);
    final coverUrl = rawCoverUrl != null
        ? SupabaseService.instance.getImageUrl(rawCoverUrl)
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('CHECKOUT')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32).copyWith(
            bottom: BottomPadding.of(context, minimum: 32),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Product Detail Row
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.black26
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: coverUrl != null
                                ? ImageFade(
                                    image: ResizeImage(
                                      CachedNetworkImageProvider(
                                        coverUrl,
                                        headers: SupabaseService
                                            .instance
                                            .authHeaders,
                                      ),
                                      width: 150,
                                      height: 150,
                                    ),
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                    placeholder: Container(
                                      color: isDark
                                          ? Colors.white10
                                          : Colors.grey.shade100,
                                    ),
                                    errorBuilder: (context, exception) =>
                                        Container(
                                          color: isDark
                                              ? Colors.white10
                                              : Colors.grey.shade100,
                                          alignment: Alignment.center,
                                          child: SvgPicture.asset(
                                            _listingData['media_type'] ==
                                                    'Vinyl'
                                                ? 'assets/svg/vinyl.svg'
                                                : 'assets/svg/cd.svg',
                                            width: 32,
                                            height: 32,
                                            colorFilter: ColorFilter.mode(
                                              isDark
                                                  ? Colors.white30
                                                  : Colors.black26,
                                              BlendMode.srcIn,
                                            ),
                                          ),
                                        ),
                                  )
                                : SvgPicture.asset(
                                    _listingData['media_type'] == 'Vinyl'
                                        ? 'assets/svg/vinyl.svg'
                                        : 'assets/svg/cd.svg',
                                    width: 32,
                                    height: 32,
                                    colorFilter: ColorFilter.mode(
                                      isDark ? Colors.white30 : Colors.black26,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (_listingData['title'] as String?)
                                      .orPlaceholder(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  (_listingData['artist'] as String?)
                                      .orPlaceholder(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Media Type: ${(_listingData['media_type']?.toString()).orPlaceholder()}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Shipping Method Selector
                  Row(
                    children: [
                      const Icon(LucideIcons.package, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'SHIPPING METHOD',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.black.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color:
                            (isDark ? AppColors.darkBorder : AppColors.border)
                                .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.zap,
                          color: Colors.orange,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Lalamove Delivery',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                'Same-day delivery (Shipping fee included in checkout)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Address inputs heading
                  Row(
                    children: [
                      const Icon(LucideIcons.mapPin, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'SHIPPING ADDRESS',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _streetController,
                    textInputAction: TextInputAction.next,
                    decoration: _buildInputDecoration(
                      labelText: 'STREET NAME, BUILDING, HOUSE NO.',
                      hintText: 'e.g. 123 Chino Roces Avenue',
                      isDark: isDark,
                      theme: theme,
                      prefixIcon: const Icon(LucideIcons.home, size: 18),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'Address is required'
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
                            labelText: 'CITY / MUNICIPALITY',
                            isDark: isDark,
                            theme: theme,
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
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
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Province is required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _postalCodeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: _buildInputDecoration(
                      labelText: 'POSTAL CODE / ZIP',
                      isDark: isDark,
                      theme: theme,
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'ZIP Code is required'
                        : null,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _proceedToPayment(),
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
                        return 'Phone number is required for delivery';
                      }
                      final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
                      if (!phoneRegex.hasMatch(rawPhone)) {
                        return 'Enter valid PH number (09xxxxxxxx or +639xxxxxxxx)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Summary
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(LucideIcons.truck, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'FEE SUMMARY',
                                style: theme.textTheme.titleSmall,
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Album Subtotal'),
                              Text(
                                (priceCents / 100).humanizedCurrency('PHP'),
                                style: const TextStyle(
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Shipping Fee (Lalamove)'),
                              _isCalculatingShipping
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : _shippingError != null
                                  ? const Text(
                                      'Error',
                                      style: TextStyle(color: Colors.red),
                                    )
                                  : Text(
                                      '~ ${(_shippingFeeCents / 100).humanizedCurrency('PHP')}',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.orange.shade300
                                            : Colors.orange.shade800,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                            ],
                          ),
                          if (!_isCalculatingShipping && _shippingError == null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '(Estimated fee. You will pay the exact live fee directly to the rider upon delivery.)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? Colors.orange.shade200
                                      : Colors.orange.shade900,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('TugTog Protection Fee (7%)'),
                              Text(
                                (_platformFeeCents / 100).humanizedCurrency('PHP'),
                                style: const TextStyle(
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Grand Total',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              _isCalculatingShipping
                                  ? const Text('...')
                                  : Text(
                                      (totalCents / 100).humanizedCurrency('PHP'),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.primary,
                                      ),
                                    ),
                            ],
                          ),
                          if (_shippingError != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _shippingError!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // High Velocity Pre-Checkout Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkPrimary.withValues(alpha: 0.1)
                          : AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkPrimary.withValues(alpha: 0.3)
                            : AppColors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.zap,
                          color: isDark
                              ? AppColors.darkPrimary
                              : AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.4,
                              ),
                              children: [
                                TextSpan(
                                  text: '⚡ High Velocity Checkout: ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? AppColors.darkPrimary
                                        : AppColors.primary,
                                  ),
                                ),
                                const TextSpan(
                                  text:
                                      'Once you proceed, you will have exactly 10 minutes to secure your payment before the item is released to the waitlist.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Action button
                  _isSubmitting
                      ? const Center(child: CircularProgressIndicator())
                      : BouncingButton(
                          onPressed: _proceedToPayment,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.creditCard, size: 20),
                              SizedBox(width: 8),
                              Text('PROCEED TO PAYMENT'),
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
