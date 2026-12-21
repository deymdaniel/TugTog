import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/core/logging/app_logger.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:tugtog/shared/widgets/interactive_card.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  List<Map<String, dynamic>> _notifications = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !_isLoadingMore &&
          _hasMore) {
        _loadMoreNotifications();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchNotifications() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final response = await SupabaseService.instance.client
          .from('in_app_notifications')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(20);

      if (mounted) {
        setState(() {
          _notifications = List<Map<String, dynamic>>.from(response);
          _hasMore = response.length == 20;
          _isLoading = false;
        });
      }

      // Mark all as read
      final unreadIds = _notifications
          .where((n) => !(n['is_read'] as bool? ?? false))
          .map((n) => n['id'])
          .toList();
      if (unreadIds.isNotEmpty) {
        await SupabaseService.instance.client
            .from('in_app_notifications')
            .update({'is_read': true})
            .inFilter('id', unreadIds);
      }
    } catch (e, st) {
      AppLogger.error('Error fetching notifications', error: e, stackTrace: st);
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadMoreNotifications() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null || _notifications.isEmpty) return;

    setState(() => _isLoadingMore = true);

    try {
      final lastNotification = _notifications.last;
      final response = await SupabaseService.instance.client
          .from('in_app_notifications')
          .select()
          .eq('user_id', user.id)
          .lt('created_at', lastNotification['created_at'] as Object)
          .order('created_at', ascending: false)
          .limit(20);

      if (mounted) {
        setState(() {
          _notifications.addAll(List<Map<String, dynamic>>.from(response));
          _hasMore = response.length == 20;
          _isLoadingMore = false;
        });
      }
    } catch (e, st) {
      AppLogger.error(
        'Error loading more notifications',
        error: e,
        stackTrace: st,
      );
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear All Notifications?'),
        content: const Text(
          'This will permanently remove all notifications from your inbox.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text(
              'Clear All',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _clearAllNotifications();
    }
  }

  Future<void> _clearAllNotifications() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() {
      _notifications.clear();
      _hasMore = false;
    });

    try {
      await SupabaseService.instance.client
          .from('in_app_notifications')
          .delete()
          .eq('user_id', user.id);
    } catch (e, st) {
      AppLogger.error('Error clearing notifications', error: e, stackTrace: st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        appBar: AppBar(
          backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
        actions: [
          if (_notifications.isNotEmpty)
            TextButton(
              onPressed: _confirmClearAll,
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              child: Text(
                'Clear All',
                style: TextStyle(
                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
          ? _buildEmptyState(isDark)
          : RefreshIndicator(
              onRefresh: () {
                HapticsHelper.medium();
                return _fetchNotifications();
              },
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8).copyWith(
                  bottom: BottomPadding.of(context),
                ),
                itemCount: _notifications.length + (_isLoadingMore ? 1 : 0),
                separatorBuilder: (context, index) => const SizedBox(height: 0),
                itemBuilder: (context, index) {
                  if (index == _notifications.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final n = _notifications[index];
                  return _buildNotificationCard(
                    n,
                    isDark,
                    isFirst: index == 0,
                  );
                },
              ),
            ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    final highContrast = MediaQuery.highContrastOf(context);
    final iconBadge = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: highContrast
            ? (isDark ? AppColors.darkSurface : AppColors.surface)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.05)),
        shape: BoxShape.circle,
        border: Border.all(
          color: highContrast
              ? (isDark ? Colors.white54 : Colors.black54)
              : (isDark ? Colors.white24 : Colors.black12),
          width: highContrast ? 1.0 : 0.5,
        ),
      ),
      child: Icon(
        LucideIcons.bellOff,
        size: 48,
        color: isDark ? Colors.white38 : Colors.black38,
      ),
    );

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(50),
            child: highContrast
                ? iconBadge
                : BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                    child: iconBadge,
                  ),
          ),
          const SizedBox(height: 24),
          Text('All Caught Up!', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'When you receive updates about orders,\noffers, or waitlists, they will appear here.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildMessageWithBold(String message, TextStyle baseStyle) {
    if (!message.contains('**')) {
      return Text(message, style: baseStyle);
    }

    final parts = message.split('**');
    final children = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (i % 2 == 1) {
        // Bold part
        children.add(
          TextSpan(
            text: parts[i],
            style: baseStyle.copyWith(fontWeight: FontWeight.w800),
          ),
        );
      } else {
        // Normal part
        children.add(TextSpan(text: parts[i]));
      }
    }

    return RichText(
      text: TextSpan(style: baseStyle, children: children),
    );
  }

  Widget _buildNotificationCard(
    Map<String, dynamic> n,
    bool isDark, {
    required bool isFirst,
  }) {
    final isRead = n['is_read'] as bool? ?? false;
    final actionUrl = n['action_url'] as String? ?? '';

    IconData icon = LucideIcons.bellRing;
    Color iconColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    if (actionUrl.startsWith('/listing/')) {
      icon = LucideIcons.shoppingBag;
      iconColor = const Color(0xFFF59E0B); // Amber
    }

    return _NotificationSlidableItem(
      key: Key(n['id'].toString()),
      isFirst: isFirst,
      onDelete: () async {
        setState(() {
          _notifications.removeWhere((item) => item['id'] == n['id']);
        });
        try {
          await SupabaseService.instance.client
              .from('in_app_notifications')
              .delete()
              .eq('id', n['id'] as Object);
        } catch (e, st) {
          AppLogger.error(
            'Error dismissing notification',
            error: e,
            stackTrace: st,
          );
        }
      },
      child: InteractiveCard(
        scaleDownTo: 0.98,
        onTap: () async {
          if (actionUrl.startsWith('/listing/')) {
            final refId = actionUrl.split('/').last;
            try {
              final listingData = await SupabaseService.instance.client
                  .from('listings')
                  .select('*, profiles:seller_id(username, avatar_url)')
                  .eq('id', refId)
                  .single();

              if (mounted) {
                Navigator.pushNamed<void>(
                  context,
                  AppRoutes.itemDetails,
                  arguments: ItemDetailsRouteArgs(
                    listing: listingData,
                    heroTag: 'notif_$refId',
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                HapticsHelper.error();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Item no longer available')),
                );
              }
            }
          }
        },
        child: Container(
          color: Colors.transparent, // Cardless layout
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon Badge
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: !isRead
                      ? iconColor.withValues(alpha: 0.15)
                      : (isDark
                            ? Colors.white10
                            : Colors.black.withValues(alpha: 0.05)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: !isRead
                      ? iconColor
                      : (isDark ? Colors.white54 : Colors.black54),
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              // Text Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            (n['title'] as String?).orPlaceholder(
                              'Notification',
                            ),
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(
                                  fontWeight: !isRead
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _buildMessageWithBold(
                      (n['message'] as String?).orPlaceholder(),
                      TextStyle(
                        color: isDark ? Colors.white70 : Colors.black87,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      timeago.format(
                        DateTime.parse(n['created_at'] as String).toLocal(),
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white54 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isRead) ...[
                const SizedBox(width: 12),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: iconColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationSlidableItem extends StatefulWidget {
  final bool isFirst;
  final VoidCallback onDelete;
  final Widget child;

  const _NotificationSlidableItem({
    super.key,
    required this.isFirst,
    required this.onDelete,
    required this.child,
  });

  @override
  State<_NotificationSlidableItem> createState() =>
      _NotificationSlidableItemState();
}

class _NotificationSlidableItemState extends State<_NotificationSlidableItem>
    with SingleTickerProviderStateMixin {
  late final SlidableController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SlidableController(this);
    if (widget.isFirst) {
      _maybeRunPreview();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _maybeRunPreview() async {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    final box = Hive.isBoxOpen('ui_hints')
        ? Hive.box<bool>('ui_hints')
        : await Hive.openBox<bool>('ui_hints');
    if (box.get('notifications_swipe_hint', defaultValue: false) == true) {
      return;
    }
    await box.put('notifications_swipe_hint', true);
    await _runPreview();
  }

  Future<void> _runPreview() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    await _controller.openEndActionPane(
      duration: const Duration(milliseconds: 400),
    );
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    await _controller.close(duration: const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    return Slidable(
      controller: _controller,
      endActionPane: ActionPane(
        extentRatio: 0.2,
        motion: const DrawerMotion(),
        children: [
          SlidableAction(
            onPressed: (_) => widget.onDelete(),
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            icon: LucideIcons.trash,
          ),
        ],
      ),
      child: widget.child,
    );
  }
}
