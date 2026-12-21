// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/shared/widgets/empty_state_view.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';
import 'package:timeago/timeago.dart' as timeago;

class ReviewsScreen extends StatefulWidget {
  final String userId;
  final String username;

  const ReviewsScreen({
    super.key,
    required this.userId,
    required this.username,
  });

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  bool _isLoading = true;
  List<dynamic> _reviews = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchReviews();
  }

  Future<void> _fetchReviews() async {
    try {
      final data = await SupabaseService.instance.client
          .from('reviews')
          .select('*, reviewer:profiles!reviewer_id(username, avatar_url)')
          .eq('reviewee_id', widget.userId)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _reviews = data as List<dynamic>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.username.toUpperCase()} REVIEWS')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? EmptyStateView(
              icon: LucideIcons.alertCircle,
              title: 'Unable to Load Reviews',
              message:
                  'We could not load collector reviews right now. Please try again.',
              buttonText: 'Retry',
              onButtonPressed: () {
                setState(() {
                  _isLoading = true;
                  _error = null;
                });
                _fetchReviews();
              },
            )
          : _reviews.isEmpty
          ? const EmptyStateView(
              icon: LucideIcons.star,
              title: 'No Reviews Yet',
              message:
                  'Completed collector transactions and ratings will appear here.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16.0).copyWith(
                bottom: BottomPadding.of(context),
              ),
              itemCount: _reviews.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final review = _reviews[index];
                final reviewer = review['reviewer'] as Map<String, dynamic>?;
                final reviewerName = (reviewer?['username'] as String?)
                    .orPlaceholder('User');
                final rating = (review['rating'] as num?)?.toDouble() ?? 0.0;
                final gradingAccuracy =
                    (review['grading_accuracy'] as num?)?.toDouble() ?? 0.0;
                final comment = review['comment'] as String?;
                final createdAt = DateTime.tryParse(
                  review['created_at']?.toString() ?? '',
                );

                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: isDark ? Colors.white10 : Colors.black12,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.primary,
                              child: Text(
                                reviewerName.isNotEmpty
                                    ? reviewerName.substring(0, 1).toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reviewerName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (createdAt != null)
                                    Text(
                                      timeago.format(createdAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            _buildStarRating(rating),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (comment.isUsable) ...[
                          Text(comment!, style: const TextStyle(fontSize: 13)),
                          const SizedBox(height: 12),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white10
                                : Colors.black.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.checkCircle,
                                size: 12,
                                color: isDark
                                    ? Colors.grey.shade300
                                    : Colors.grey.shade700,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Grading Accuracy: $gradingAccuracy/5',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? Colors.grey.shade300
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildStarRating(double rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        if (index < rating.floor()) {
          return const Icon(Icons.star, color: Colors.amber, size: 16);
        } else if (index < rating && (rating - index) >= 0.5) {
          return const Icon(Icons.star_half, color: Colors.amber, size: 16);
        } else {
          return const Icon(Icons.star_border, color: Colors.amber, size: 16);
        }
      }),
    );
  }
}
