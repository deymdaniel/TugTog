// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/date_time_extensions.dart';

class OrderSummaryPanel extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool isDark;

  const OrderSummaryPanel({
    super.key,
    required this.order,
    required this.isDark,
  });

  Future<List<Map<String, dynamic>>> _fetchListings() async {
    final res = await SupabaseService.instance.client
        .from('listings')
        .select('*')
        .eq('order_id', order['id'] as Object);
    return List<Map<String, dynamic>>.from(res);
  }

  @override
  Widget build(BuildContext context) {
    final subtotalCents =
        (order['total_price_cents'] as int) -
        (order['shipping_fee_cents'] as int) -
        (order['platform_fee_cents'] as int);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),
        Text(
          'ITEMS',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 11,
            letterSpacing: 1.0,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _fetchListings(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }

            final listings = snapshot.data!;
            if (listings.isEmpty) {
              return Text(
                'No items found.',
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              );
            }

            return Column(
              children: listings.map((listing) {
                final images = listing['images'] as List<dynamic>? ?? [];
                final coverUrl = images.isNotEmpty ? images[0] : null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : Colors.black12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: coverUrl != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: ImageFade(
                                  image: ResizeImage(
                                    CachedNetworkImageProvider(
                                      coverUrl as String,
                                      headers:
                                          SupabaseService.instance.authHeaders,
                                    ),
                                    width: 96,
                                    height: 96,
                                  ),
                                  width: 48,
                                  height: 48,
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
                                        child: Center(
                                          child: Icon(
                                            Icons.error_outline,
                                            size: 20,
                                            color: isDark
                                                ? Colors.white30
                                                : Colors.grey.shade400,
                                          ),
                                        ),
                                      ),
                                ),
                              )
                            : Icon(
                                Icons.album,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (listing['title'] as String?).orPlaceholder(
                                'Unknown Item',
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              (listing['artist'] as String?).orPlaceholder(
                                'Unknown Artist',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        ((listing['price_cents'] as int) / 100)
                            .humanizedCurrency('PHP'),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 24),
        Text(
          'ORDER DETAILS',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 11,
            letterSpacing: 1.0,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        _buildDetailRow('Order ID', order['id'] as String, isMonospace: true),
        const SizedBox(height: 12),
        _buildDetailRow(
          'Date Created',
          DateTime.tryParse(
            order['created_at'] as String? ?? '',
          ).formattedDateTime(Localizations.localeOf(context).languageCode),
        ),
        const SizedBox(height: 24),
        Text(
          'PAYMENT BREAKDOWN',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 11,
            letterSpacing: 1.0,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        _buildFeeRow('Item Subtotal', subtotalCents),
        const SizedBox(height: 8),
        _buildFeeRow('Shipping Fee', order['shipping_fee_cents'] as int),
        const SizedBox(height: 8),
        _buildFeeRow('Platform Fee', order['platform_fee_cents'] as int),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Total Paid',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            Text(
              ((order['total_price_cents'] as int) / 100)
                  .humanizedCurrency('PHP'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    bool isMonospace = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontFamily: isMonospace ? 'monospace' : null,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeeRow(String label, int cents) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        Text(
          (cents / 100).humanizedCurrency('PHP'),
          style: TextStyle(
            fontSize: 13,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
      ],
    );
  }
}
