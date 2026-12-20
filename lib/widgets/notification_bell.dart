import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/screens/notifications_screen.dart';
import 'package:tugtog/widgets/app_snackbar.dart';

class NotificationBell extends StatefulWidget {
  final Color? color;
  const NotificationBell({super.key, this.color});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _unreadCount = 0;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _fetchUnreadCount();
    _setupRealtimeSubscription();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _fetchUnreadCount() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      final response = await SupabaseService.instance.client
          .from('in_app_notifications')
          .select('id')
          .eq('user_id', user.id)
          .eq('is_read', false);
      
      if (mounted) {
        setState(() {
          _unreadCount = (response as List).length;
        });
      }
    } catch (_) {}
  }

  void _setupRealtimeSubscription() {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    _channel = SupabaseService.instance.client.channel('public:in_app_notifications');
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'in_app_notifications',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'user_id',
        value: user.id,
      ),
      callback: (payload) {
        if (mounted) {
          setState(() {
            _unreadCount++;
          });
          final newRecord = payload.newRecord;
          if (newRecord.isNotEmpty) {
            AppSnackBar.showTopNotification(
              context, 
              title: newRecord['title'] ?? 'Notification',
              message: newRecord['message'] ?? '', 
            );
          }
        }
      },
    ).subscribe();
  }

  @override
  Widget build(BuildContext context) {
    final semanticLabel = _unreadCount > 0
        ? 'Notifications, $_unreadCount unread'
        : 'Notifications';

    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Stack(
        alignment: Alignment.center,
        children: [
          IconButton(
            tooltip: 'Notifications',
            icon: Icon(LucideIcons.bell, size: 24, color: widget.color),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
              // Refresh count when coming back, in case they read them
              if (mounted) _fetchUnreadCount();
            },
          ),
          if (_unreadCount > 0)
            Positioned(
              top: 4,
              right: 6,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      width: 2,
                    ),
                  ),
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  child: Center(
                    child: Text(
                      _unreadCount > 9 ? '9+' : _unreadCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        height: 1,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
