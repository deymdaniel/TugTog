import 'dart:async';
import 'dart:ui' show ImageFilter;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/features/chat/domain/chat_message.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/features/chat/presentation/widgets/offer_dialog_sheet.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/features/chat/presentation/widgets/chat_offer_bubble.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/date_time_extensions.dart';

class ChatRoomScreen extends StatefulWidget {
  final ChatRoom room;
  final Stream<List<ChatMessage>>? messagesStreamOverride;
  final Future<void> Function(String content)? onSendMessageOverride;
  final Future<void> Function(int amountCents)? onSendOfferOverride;
  final String? currentUserIdOverride;

  const ChatRoomScreen({
    super.key,
    required this.room,
    this.messagesStreamOverride,
    this.onSendMessageOverride,
    this.onSendOfferOverride,
    this.currentUserIdOverride,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  late Stream<List<ChatMessage>> _messageStream;
  int _offerCount = 0;
  Map<String, dynamic>? _listingData;
  StreamSubscription<List<Map<String, dynamic>>>? _listingSubscription;

  @override
  void initState() {
    super.initState();
    _listingData = widget.room.listing != null
        ? Map<String, dynamic>.from(widget.room.listing!)
        : null;
    if (_listingData != null && widget.messagesStreamOverride == null) {
      _setupListingStream();
    }
    _messageStream =
        widget.messagesStreamOverride ??
        ChatRepository.instance.streamMessages(widget.room.id);
    if (widget.messagesStreamOverride == null) {
      ChatRepository.instance.markMessagesAsRead(widget.room.id);
    }
  }

  @override
  void dispose() {
    _listingSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _setupListingStream() {
    _listingSubscription = SupabaseService.instance.client
        .from('listings')
        .stream(primaryKey: ['id'])
        .eq('id', _listingData!['id'] as Object)
        .listen((data) {
          if (data.isNotEmpty && mounted) {
            setState(() {
              _listingData!.addAll(data.first);
            });
          }
        });
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();
    HapticFeedback.lightImpact();

    try {
      if (widget.onSendMessageOverride != null) {
        await widget.onSendMessageOverride!(text);
      } else {
        await ChatRepository.instance.sendMessage(widget.room.id, text);
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'Failed to send message: $e';
        bool isViolation = e.toString().contains('anti_leakage_violation');

        if (isViolation) {
          errorMessage =
              'Message blocked: Sharing external contact info or payment methods is not allowed.';
        }

        HapticsHelper.error();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  isViolation
                      ? LucideIcons.shieldAlert
                      : LucideIcons.alertCircle,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    errorMessage,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: isViolation
                ? Colors.red.shade600
                : const Color(0xFF18181B), // dark modern zinc
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            elevation: 8,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final currentUserId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id ??
        '';
    final otherName = (widget.room.otherMember?['username'] as String?)
        .orPlaceholder('User');

    final imageList = _listingData?['image_urls'] as List?;
    String? rawCoverUrl;
    if (imageList != null &&
        imageList.isNotEmpty &&
        imageList.first.toString().trim().isNotEmpty) {
      rawCoverUrl = imageList.first.toString();
    } else {
      rawCoverUrl = _listingData?['cover_art_url'] as String?;
    }
    final coverUrl = (rawCoverUrl != null && rawCoverUrl.trim().isNotEmpty)
        ? SupabaseService.instance.getImageUrl(rawCoverUrl)
        : null;

    return PrimaryScrollController(
      controller: _scrollController,
      child: Scaffold(
        appBar: AppBar(title: Text(otherName)),
        body: Column(
        children: [
          // Glassmorphic Listing Header Banner
          if (_listingData != null) ...[
            Builder(
              builder: (context) {
                final bannerContent = Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: highContrast
                        ? (isDark ? AppColors.darkSurface : Colors.white)
                        : (isDark ? Colors.black : Colors.white).withValues(
                            alpha: 0.65,
                          ),
                    border: Border(
                      bottom: BorderSide(
                        color: highContrast
                            ? (isDark ? Colors.white38 : Colors.black38)
                            : (isDark ? Colors.white : Colors.black).withValues(
                                alpha: 0.08,
                              ),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (coverUrl != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8.0),
                          child: ImageFade(
                            image: ResizeImage(
                              CachedNetworkImageProvider(
                                coverUrl,
                                headers: SupabaseService.instance.authHeaders,
                              ),
                              width: 100,
                              height: 100,
                            ),
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            placeholder: Container(
                              width: 40,
                              height: 40,
                              color: isDark
                                  ? Colors.white10
                                  : Colors.grey.shade100,
                            ),
                            errorBuilder: (context, exception) => Container(
                              width: 40,
                              height: 40,
                              color: isDark
                                  ? Colors.white10
                                  : Colors.grey.shade100,
                              child: Center(
                                child: Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: isDark
                                      ? Colors.white30
                                      : Colors.grey.shade400,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white10
                                : Colors.black.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                          child: Icon(
                            LucideIcons.music,
                            size: 16,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (_listingData!['title'] as String?)
                                  .orPlaceholder(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              (((_listingData!['price_cents'] as num?) ?? 0) /
                                      100)
                                  .humanizedCurrency('PHP'),
                              style: TextStyle(
                                color: theme.primaryColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (currentUserId != _listingData!['seller_id'])
                        BouncingButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            Navigator.pushNamed<void>(
                              context,
                              AppRoutes.checkout,
                              arguments: CheckoutRouteArgs(
                                listing: _listingData!,
                              ),
                            );
                          },
                          child: const Text(
                            'Buy Now',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                );

                return ClipRect(
                  child: highContrast
                      ? bannerContent
                      : BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                          child: bannerContent,
                        ),
                );
              },
            ),
          ],

          // Safety Disclaimer Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: isDark
                ? Colors.amber.withValues(alpha: 0.1)
                : Colors.amber.withValues(alpha: 0.15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.shieldAlert,
                  size: 20,
                  color: isDark ? Colors.amber[300] : Colors.amber[800],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "For your safety and to be eligible for TugTog's Dispute Protection, all payments must go through the app. Transactions made outside the platform are strictly not honored.",
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.amber[200] : Colors.amber[900],
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Realtime Message Stream
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _messageStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final messages = snapshot.data ?? [];

                final count = messages
                    .where((m) => m.offerAmountCents != null)
                    .length;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && _offerCount != count) {
                    setState(() {
                      _offerCount = count;
                    });
                  }
                });

                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      'Start conversation with $otherName',
                      style: TextStyle(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  reverse: true,
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMe = message.senderId == currentUserId;

                    if (message.isSystem) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              message.content,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    if (message.offerAmountCents != null) {
                      return Align(
                        alignment: isMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: ChatOfferBubble(
                          message: message,
                          room: widget.room,
                          isMe: isMe,
                          currentUserId: currentUserId,
                          onOfferUpdated: () {
                            setState(() {});
                          },
                        ),
                      );
                    }

                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: isMe
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? theme.primaryColor
                                  : (isDark
                                        ? const Color(0xFF27272A)
                                        : const Color(0xFFE4E4E7)),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: Radius.circular(isMe ? 16 : 4),
                                bottomRight: Radius.circular(isMe ? 4 : 16),
                              ),
                            ),
                            child: Text(
                              message.content,
                              style: TextStyle(
                                color: isMe
                                    ? Colors.white
                                    : (isDark ? Colors.white : Colors.black87),
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            child: Text(
                              message.createdAt.formattedTime,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Message Input bar
          Builder(
            builder: (context) {
              final inputBar = Container(
                decoration: BoxDecoration(
                  color: highContrast
                      ? (isDark ? AppColors.darkSurface : Colors.white)
                      : (isDark
                                ? AppColors.darkBackground
                                : AppColors.background)
                            .withValues(alpha: 0.85),
                  border: Border(
                    top: BorderSide(
                      color: highContrast
                          ? (isDark ? Colors.white38 : Colors.black38)
                          : (isDark ? Colors.white : Colors.black).withValues(
                              alpha: 0.08,
                            ),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(
                      children: [
                        if (currentUserId == widget.room.buyerId &&
                            _offerCount < 3) ...[
                          Semantics(
                            button: true,
                            label: 'Make an offer',
                            child: BouncingButton(
                              key: const Key('make_offer_button'),
                              onPressed: () {
                                final listing = _listingData;
                                if (listing != null) {
                                  _showOfferDialog(
                                    context,
                                    (listing['price_cents'] as int?) ?? 0,
                                  );
                                }
                              },
                              padding: const EdgeInsets.all(12),
                              backgroundColor: isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: 24,
                              child: Icon(
                                LucideIcons.tag,
                                size: 18,
                                color: isDark
                                    ? AppColors.darkPrimary
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: TextFormField(
                            controller: _messageController,
                            decoration: InputDecoration(
                              hintText: 'Type message...',
                              hintStyle: TextStyle(
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                                fontSize: 14,
                              ),
                              filled: true,
                              fillColor: isDark
                                  ? const Color(0xFF27272A)
                                  : const Color(0xFFF4F4F5),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: isDark
                                      ? Colors.white12
                                      : Colors.black12,
                                  width: 1,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: isDark
                                      ? Colors.white12
                                      : Colors.black12,
                                  width: 1,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: isDark
                                      ? AppColors.darkPrimary
                                      : AppColors.primary,
                                  width: 1.5,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Semantics(
                          button: true,
                          label: 'Send message',
                          child: BouncingButton(
                            onPressed: _sendMessage,
                            padding: const EdgeInsets.all(12),
                            borderRadius: 24,
                            child: const Icon(LucideIcons.send, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );

              return ClipRect(
                child: highContrast
                    ? inputBar
                    : BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                        child: inputBar,
                      ),
              );
            },
          ),
        ],
      ),
      ),
    );
  }

  void _showOfferDialog(BuildContext context, int listingPriceCents) {
    FocusManager.instance.primaryFocus?.unfocus();
    showSpringBottomSheet<void>(
      context: context,
      useSheetContainer: false,
      builder: (sheetContext) => OfferDialogSheet(
        listingPriceCents: listingPriceCents,
        roomId: widget.room.id,
        onSendOfferOverride: widget.onSendOfferOverride,
      ),
    );
  }
}
