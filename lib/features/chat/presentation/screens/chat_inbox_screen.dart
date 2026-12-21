// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/date_time_extensions.dart';
import 'package:tugtog/shared/widgets/empty_state_view.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/shared/widgets/interactive_card.dart';
import 'package:tugtog/shared/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';
import 'dart:async';
import 'package:tugtog/features/chat/presentation/screens/chat_room_screen.dart';

class ChatInboxScreen extends StatefulWidget {
  final Future<List<ChatRoom>> Function()? getRoomsOverride;
  final String? currentUserIdOverride;
  const ChatInboxScreen({
    super.key,
    this.getRoomsOverride,
    this.currentUserIdOverride,
  });

  @override
  State<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends State<ChatInboxScreen> {
  List<ChatRoom> _rooms = [];
  bool _isLoading = true;
  String? _error;
  int _currentTab = 0; // 0 for Buying, 1 for Selling
  final ScrollController _scrollController = ScrollController();
  RealtimeChannel? _chatChannel;
  StreamSubscription<AuthState>? _authStateSubscription;
  StreamSubscription<int>? _navigationSubscription;

  @override
  void initState() {
    super.initState();
    _authStateSubscription = SupabaseService
        .instance
        .client
        .auth
        .onAuthStateChange
        .listen((data) {
          if (mounted) {
            setState(() {});
            if (data.session != null) {
              _loadRooms();
              _subscribeToChatUpdates();
            } else {
              _chatChannel?.unsubscribe();
              _chatChannel = null;
              setState(() {
                _rooms = [];
              });
            }
          }
        });
    _loadRooms();
    _subscribeToChatUpdates();
    _setupNavigationSubscription();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _authStateSubscription?.cancel();
    _navigationSubscription?.cancel();
    _chatChannel?.unsubscribe();
    super.dispose();
  }

  void _setupNavigationSubscription() {
    _navigationSubscription = SupabaseService.instance.navigationTabTaps.listen(
      (index) {
        if (index == 2 &&
            mounted &&
            _scrollController.hasClients &&
            _scrollController.offset > 0) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      },
    );
  }

  void _subscribeToChatUpdates() {
    final userId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    // Unsubscribe from any existing channel before setting up a new one
    _chatChannel?.unsubscribe();

    _chatChannel = SupabaseService.instance.client
        .channel('public:chat_rooms_inbox')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_rooms',
          callback: (payload) {
            _loadRooms();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) {
            _loadRooms();
          },
        )
        .subscribe();
  }

  Future<void> _loadRooms() async {
    final userId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = null;
        });
      }
      return;
    }

    try {
      final getRooms =
          widget.getRoomsOverride ?? ChatRepository.instance.getChatRooms;
      final rooms = await getRooms();
      if (mounted) {
        setState(() {
          _error = null;
          _rooms = rooms;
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

  Widget _buildSlidingTabs(BuildContext context, bool isDark) {
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.black.withValues(alpha: 0.05),
          width: 1.0,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                top: 0,
                bottom: 0,
                left: _currentTab == 0 ? 0 : constraints.maxWidth / 2,
                width: constraints.maxWidth / 2,
                child: Container(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(100),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _currentTab = 0),
                      child: Center(
                        child: Text(
                          'Buying',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: _currentTab == 0
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: _currentTab == 0
                                ? Colors.white
                                : (isDark
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _currentTab = 1),
                      child: Center(
                        child: Text(
                          'Selling',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: _currentTab == 1
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: _currentTab == 1
                                ? Colors.white
                                : (isDark
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatTimeAgo(DateTime? time, String languageCode) {
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 7) {
      return time.formattedDate(languageCode);
    } else if (diff.inDays > 0) {
      return '${diff.inDays}d';
    } else if (diff.inHours > 0) {
      return '${diff.inHours}h';
    } else if (diff.inMinutes > 0) {
      return '${diff.inMinutes}m';
    } else {
      return 'now';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentUserId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id;

    if (currentUserId == null) {
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        appBar: AppBar(
          backgroundColor: isDark
              ? AppColors.darkBackground
              : AppColors.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'Inbox',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
          ),
        ),
        body: Center(
          child: EmptyStateView(
            icon: LucideIcons.messageSquare,
            title: 'Sign In Required',
            message:
                'Create an account to securely chat with buyers and sellers, and track your active orders.',
            buttonText: 'Log In',
            onButtonPressed: () {
              AuthBottomSheet.show(
                context,
                onSuccess: () {
                  _loadRooms();
                },
              );
            },
          ),
        ),
      );
    }

    final filteredRooms = _rooms.where((room) {
      if (_currentTab == 0) return room.buyerId == currentUserId;
      return room.sellerId == currentUserId;
    }).toList();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: CustomScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverAppBar(
            backgroundColor: isDark
                ? AppColors.darkBackground
                : AppColors.background,
            elevation: 0,
            scrolledUnderElevation: 0,
            pinned: true,
            title: const Text(
              'Inbox',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
            ),
          ),
          CupertinoSliverRefreshControl(onRefresh: _loadRooms),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SliverTabHeaderDelegate(
              child: Container(
                color: isDark ? AppColors.darkBackground : AppColors.background,
                child: _buildSlidingTabs(context, isDark),
              ),
            ),
          ),
          if (_isLoading && _rooms.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            SliverFillRemaining(
              child: EmptyStateView(
                icon: LucideIcons.alertCircle,
                title: 'Unable to Load Inbox',
                message:
                    _error ??
                    'Something went wrong while loading your conversations.',
                buttonText: 'Try Again',
                onButtonPressed: () {
                  setState(() {
                    _isLoading = true;
                    _error = null;
                  });
                  _loadRooms();
                },
              ),
            )
          else if (filteredRooms.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: EmptyStateView(
                  icon: LucideIcons.messageSquare,
                  title: _currentTab == 0
                      ? 'No buying conversations'
                      : 'No selling conversations',
                  message: 'When you message someone, it will appear here.',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final room = filteredRooms[index];
                  final otherName =
                      (room.otherMember?['username']?.toString()).orPlaceholder(
                        'User',
                      );
                  final avatarUrl = room.otherMember?['avatar_url'] as String?;
                  final isUnread = room.unreadCount > 0;

                  final listing = room.listing;
                  final String listingTitle = (listing?['title'] as String?)
                      .orPlaceholder('Listing');

                  final imageList = listing?['image_urls'] as List<dynamic>?;
                  String? rawCoverUrl;
                  if (imageList != null && imageList.isNotEmpty) {
                    rawCoverUrl = imageList.first.toString();
                  } else {
                    rawCoverUrl = listing?['cover_art_url'] as String?;
                  }
                  final coverUrl =
                      (rawCoverUrl != null && rawCoverUrl.trim().isNotEmpty)
                      ? SupabaseService.instance.getImageUrl(rawCoverUrl)
                      : null;

                  return InteractiveCard(
                    onTap: () {
                      setState(() {
                        room.unreadCount = 0;
                      });
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => ChatRoomScreen(room: room),
                        ),
                      ).then((_) => _loadRooms());
                    },
                    scaleDownTo: 0.98,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      color: Colors.transparent, // Cardless layout
                      child: Row(
                        children: [
                          Stack(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                margin: const EdgeInsets.only(
                                  right: 6,
                                  bottom: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.black12,
                                  borderRadius: BorderRadius.circular(10.0),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.black12,
                                    width: 0.5,
                                  ),
                                ),
                                child: coverUrl != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          9.5,
                                        ),
                                        child: ImageFade(
                                          image: ResizeImage(
                                            CachedNetworkImageProvider(
                                              coverUrl,
                                            ),
                                            width: 112,
                                            height: 112,
                                          ),
                                          width: 56,
                                          height: 56,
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
                                    : const Icon(
                                        LucideIcons.disc,
                                        size: 28,
                                        color: Colors.grey,
                                      ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkBackground
                                        : AppColors.background,
                                    shape: BoxShape.circle,
                                  ),
                                  child: ClipOval(
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      color: isDark
                                          ? Colors.white24
                                          : Colors.black26,
                                      child: avatarUrl != null
                                          ? ImageFade(
                                              image: ResizeImage(
                                                CachedNetworkImageProvider(
                                                  avatarUrl,
                                                ),
                                                width: 56,
                                                height: 56,
                                              ),
                                              width: 28,
                                              height: 28,
                                              fit: BoxFit.cover,
                                              placeholder: Container(
                                                color: isDark
                                                    ? Colors.white10
                                                    : Colors.grey.shade100,
                                              ),
                                              errorBuilder:
                                                  (context, exception) =>
                                                      Container(
                                                        color: isDark
                                                            ? Colors.white10
                                                            : Colors
                                                                  .grey
                                                                  .shade100,
                                                        child: Center(
                                                          child: Icon(
                                                            Icons.error_outline,
                                                            size: 14,
                                                            color: isDark
                                                                ? Colors.white30
                                                                : Colors
                                                                      .grey
                                                                      .shade400,
                                                          ),
                                                        ),
                                                      ),
                                            )
                                          : const Icon(
                                              LucideIcons.user,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '@$otherName',
                                        style: TextStyle(
                                          fontWeight: isUnread
                                              ? FontWeight.bold
                                              : FontWeight.w700,
                                          fontSize: 16,
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black87,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '•',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white54
                                            : Colors.black54,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        listingTitle,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14,
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.black54,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        room.lastMessageContent.orPlaceholder(
                                          'No messages yet',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: isUnread
                                              ? (isDark
                                                    ? Colors.white
                                                    : Colors.black87)
                                              : (isDark
                                                    ? Colors.white54
                                                    : Colors.black54),
                                          fontWeight: FontWeight.normal,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    if (room.lastMessageAt != null) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatTimeAgo(
                                          room.lastMessageAt,
                                          Localizations.localeOf(
                                            context,
                                          ).languageCode,
                                        ),
                                        style: TextStyle(
                                          color: isUnread
                                              ? (isDark
                                                    ? Colors.white70
                                                    : Colors.black87)
                                              : (isDark
                                                    ? AppColors
                                                          .darkTextSecondary
                                                    : AppColors.textSecondary),
                                          fontWeight: FontWeight.normal,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (isUnread) ...[
                            const SizedBox(width: 12),
                            Semantics(
                              label:
                                  '${room.unreadCount.humanizedCount()} unread messages',
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 20,
                                  minHeight: 20,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.darkPrimary
                                      : AppColors.primary,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  room.unreadCount > 99
                                      ? '99+'
                                      : room.unreadCount.humanizedCount(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }, childCount: filteredRooms.length),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: 100 + BottomPadding.of(context)),
          ),
        ],
      ),
    );
  }
}

class _SliverTabHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  _SliverTabHeaderDelegate({required this.child});

  @override
  double get minExtent => 60.0;
  @override
  double get maxExtent => 60.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(_SliverTabHeaderDelegate oldDelegate) {
    return true;
  }
}
