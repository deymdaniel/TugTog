import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'order_status_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final Map<String, dynamic> listing;
  final int? offerPriceCents;

  const CheckoutScreen({super.key, required this.listing, this.offerPriceCents});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _streetController = TextEditingController();
  final _cityController = TextEditingController();
  final _provinceController = TextEditingController();
  final _postalCodeController = TextEditingController();

  String _selectedRegion = 'NCR'; // 'NCR', 'Luzon', 'Visayas', 'Mindanao'
  bool _isCalculatingShipping = false;
  int _shippingFeeCents = 0;
  int _platformFeeCents = 0;
  bool _isSubmitting = false;
  String? _shippingError;

  @override
  void initState() {
    super.initState();
    _calculatePlatformFee();
    _calculateShipping();
  }

  @override
  void dispose() {
    _streetController.dispose();
    _cityController.dispose();
    _provinceController.dispose();
    _postalCodeController.dispose();
    super.dispose();
  }

  void _calculatePlatformFee() {
    final priceCents = widget.offerPriceCents ?? (widget.listing['price_cents'] as int? ?? 0);
    setState(() {
      _platformFeeCents = (priceCents * 0.05).round();
    });
  }

  Future<void> _calculateShipping() async {
    setState(() {
      _isCalculatingShipping = true;
      _shippingError = null;
    });

    try {
      final mediaType = widget.listing['media_type'] as String? ?? 'CD';
      // CDs = 100g, Vinyls = 300g
      final weight = mediaType == 'Vinyl' ? 300 : 100;

      final client = SupabaseService.instance.client;
      final response = await client
          .from('shipping_rates')
          .select('rate_cents')
          .eq('region', _selectedRegion)
          .lte('min_weight_g', weight)
          .gt('max_weight_g', weight)
          .maybeSingle();

      if (response == null) {
        throw Exception('No shipping rate bracket found for $_selectedRegion at weight ${weight}g');
      }

      if (mounted) {
        setState(() {
          _shippingFeeCents = response['rate_cents'] as int;
          _isCalculatingShipping = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _shippingError = 'Failed to load shipping rates: ${e.toString()}';
          _isCalculatingShipping = false;
        });
      }
    }
  }

  Future<void> _proceedToPayment() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isCalculatingShipping || _shippingError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait for shipping calculation to complete successfully.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final client = SupabaseService.instance.client;
      
      // Call Edge Function
      final response = await client.functions.invoke(
        'checkout-session',
        body: {
          'listing_id': widget.listing['id'],
          'shipping_address': {
            'street': _streetController.text.trim(),
            'city': _cityController.text.trim(),
            'province': _provinceController.text.trim(),
            'postal_code': _postalCodeController.text.trim(),
            'region': _selectedRegion,
          },
        },
      );

      final status = response.status ?? 500;
      final data = response.data;

      if (status >= 400 || data == null || data['error'] != null) {
        throw Exception(data?['error'] ?? 'Server error generating checkout session');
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
        HapticFeedback.mediumImpact();
        // Direct to real-time status tracker screen
        Navigator.pushReplacement(
          context,
          kIsWeb || !Platform.isIOS
              ? MaterialPageRoute(
                  builder: (context) => OrderStatusScreen(orderId: orderId),
                )
              : CupertinoPageRoute(
                  builder: (context) => OrderStatusScreen(orderId: orderId),
                ),
        );
      }
    } catch (e) {
      if (mounted) {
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
    final isIOS = !kIsWeb && Platform.isIOS;
    final priceCents = widget.offerPriceCents ?? (widget.listing['price_cents'] as int? ?? 0);
    final totalCents = priceCents + _shippingFeeCents + _platformFeeCents;
    final imageList = widget.listing['image_urls'] as List?;
    final rawCoverUrl = widget.listing['cover_art_url'] as String? ?? 
        (imageList != null && imageList.isNotEmpty ? imageList.first.toString() : null);
    final coverUrl = rawCoverUrl != null ? SupabaseService.instance.getImageUrl(rawCoverUrl) : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('CHECKOUT'),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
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
                          color: isDark ? Colors.black26 : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: coverUrl != null
                            ? Image.network(
                                coverUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) => SvgPicture.asset(
                                  widget.listing['media_type'] == 'Vinyl' ? 'assets/svg/vinyl.svg' : 'assets/svg/cd.svg',
                                  width: 32,
                                  height: 32,
                                  colorFilter: ColorFilter.mode(
                                    isDark ? Colors.white30 : Colors.black26,
                                    BlendMode.srcIn,
                                  ),
                                ),
                              )
                            : SvgPicture.asset(
                                widget.listing['media_type'] == 'Vinyl' ? 'assets/svg/vinyl.svg' : 'assets/svg/cd.svg',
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
                              widget.listing['title'] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            Text(
                              widget.listing['artist'] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Media Type: ${widget.listing['media_type']}',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Address inputs heading
              Row(
                children: [
                  const Icon(LucideIcons.mapPin, size: 20),
                  const SizedBox(width: 8),
                  Text('SHIPPING ADDRESS', style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 12),

              // Region Dropdown (Strictly matched to SQL Seed)
              isIOS
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (isDark ? AppColors.darkBorder : AppColors.border).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Delivery Region', style: TextStyle(fontWeight: FontWeight.w600)),
                          DropdownButton<String>(
                            value: _selectedRegion,
                            underline: const SizedBox(),
                            items: ['NCR', 'Luzon', 'Visayas', 'Mindanao']
                                .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedRegion = val);
                                _calculateShipping();
                              }
                            },
                          ),
                        ],
                      ),
                    )
                  : DropdownButtonFormField<String>(
                      value: _selectedRegion,
                      decoration: const InputDecoration(labelText: 'Region Zone'),
                      items: ['NCR', 'Luzon', 'Visayas', 'Mindanao']
                          .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedRegion = val);
                          _calculateShipping();
                        }
                      },
                    ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _streetController,
                decoration: const InputDecoration(
                  labelText: 'Street Name, Building, House No.',
                  hintText: 'e.g. 123 Chino Roces Avenue',
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Address is required' : null,
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      decoration: const InputDecoration(labelText: 'City/Municipality'),
                      validator: (val) => val == null || val.trim().isEmpty ? 'City is required' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _provinceController,
                      decoration: const InputDecoration(labelText: 'Province'),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Province is required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _postalCodeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Postal Code / ZIP'),
                validator: (val) => val == null || val.trim().isEmpty ? 'ZIP Code is required' : null,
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
                          Text('FEE SUMMARY', style: theme.textTheme.titleSmall),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Album Subtotal'),
                          Text('₱${(priceCents / 100).toStringAsFixed(2)}'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Shipping Fee (J&T Express)'),
                          _isCalculatingShipping
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : _shippingError != null
                                  ? const Text('Error', style: TextStyle(color: Colors.red))
                                  : Text('₱${(_shippingFeeCents / 100).toStringAsFixed(2)}'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('TugTog Platform Commission (5%)'),
                          Text('₱${(_platformFeeCents / 100).toStringAsFixed(2)}'),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Grand Total',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          _isCalculatingShipping
                              ? const Text('...')
                              : Text(
                                  '₱${(totalCents / 100).toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: isDark ? AppColors.darkPrimary : AppColors.primary,
                                  ),
                                ),
                        ],
                      ),
                      if (_shippingError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _shippingError!,
                          style: const TextStyle(color: Colors.red, fontSize: 11),
                        ),
                      ]
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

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
    );
  }
}
