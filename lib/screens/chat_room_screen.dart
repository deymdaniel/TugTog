import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/models/chat_room.dart';
import 'package:tugtog/models/chat_message.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/screens/checkout_screen.dart';
import 'package:tugtog/widgets/chat_offer_bubble.dart';
import 'package:tugtog/theme/app_theme.dart';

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

  @override
  void initState() {
    super.initState();
    _messageStream = widget.messagesStreamOverride ?? 
        SupabaseService.instance.streamMessages(widget.room.id);
    if (widget.messagesStreamOverride == null) {
      SupabaseService.instance.markMessagesAsRead(widget.room.id);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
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
        await SupabaseService.instance.sendMessage(widget.room.id, text);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentUserId = widget.currentUserIdOverride ?? 
        SupabaseService.instance.client.auth.currentUser?.id ?? 
        '';
    final otherName = widget.room.otherMember?['username'] ?? 'User';

    return Scaffold(
      appBar: AppBar(
        title: Text(otherName),
      ),
      body: Column(
        children: [
          // Glassmorphic Listing Header Banner
          if (widget.room.listing != null) ...[
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.65),
                    border: Border(
                      bottom: BorderSide(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.room.listing!['title'] ?? '',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₱${((widget.room.listing!['price_cents'] ?? 0) / 100).toStringAsFixed(2)}',
                              style: TextStyle(
                                color: theme.primaryColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      BouncingButton(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => CheckoutScreen(listing: widget.room.listing!),
                            ),
                          );
                        },
                        child: const Text('Buy Now', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],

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
                
                final count = messages.where((m) => m.offerAmountCents != null).length;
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
                      style: TextStyle(color: isDark ? Colors.white30 : Colors.black26),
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

                    if (message.offerAmountCents != null) {
                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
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
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isMe 
                              ? theme.primaryColor 
                              : (isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7)),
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
                            color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black87),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Message Input bar
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                if (currentUserId == widget.room.buyerId && _offerCount < 3) ...[
                  BouncingButton(
                    key: const Key('make_offer_button'),
                    onPressed: () {
                      final listing = widget.room.listing;
                      if (listing != null) {
                        _showOfferDialog(context, listing['price_cents'] ?? 0);
                      }
                    },
                    padding: const EdgeInsets.all(12),
                    backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                    borderRadius: 16,
                    child: Icon(
                      LucideIcons.tag,
                      size: 18,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: TextFormField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Type message...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BouncingButton(
                  onPressed: _sendMessage,
                  padding: const EdgeInsets.all(12),
                  child: const Icon(LucideIcons.send, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showOfferDialog(BuildContext context, int listingPriceCents) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final minOfferCents = (listingPriceCents * 0.7).ceil();
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF18181B) : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white24 : Colors.black12,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Make an Offer',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Listing Price:',
                            style: TextStyle(
                              color: isDark ? Colors.white60 : Colors.black54,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '₱${(listingPriceCents / 100).toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Minimum Offer (70%):',
                            style: TextStyle(
                              color: isDark ? Colors.white60 : Colors.black54,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '₱${(minOfferCents / 100).toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkPrimary : AppColors.primary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: controller,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                        ],
                        decoration: InputDecoration(
                          labelText: 'YOUR OFFER AMOUNT (₱)',
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white70 : Colors.black87,
                            fontSize: 13,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: isDark ? Colors.white30 : Colors.black26),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: isDark ? AppColors.darkPrimary : AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter an offer amount';
                          }
                          final amount = double.tryParse(value);
                          if (amount == null || amount <= 0) {
                            return 'Please enter a valid amount';
                          }
                          final cents = (amount * 100).round();
                          if (cents < minOfferCents) {
                            return 'Offer must be at least ₱${(minOfferCents / 100).toStringAsFixed(2)}';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      BouncingButton(
                        backgroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                        onPressed: () async {
                          if (formKey.currentState?.validate() ?? false) {
                            final amount = double.parse(controller.text);
                            final cents = (amount * 100).round();
                            
                            // Close bottom sheet
                            Navigator.pop(context);
                            
                            try {
                              if (widget.onSendOfferOverride != null) {
                                await widget.onSendOfferOverride!(cents);
                              } else {
                                await SupabaseService.instance.sendOffer(widget.room.id, cents);
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Failed to send offer: $e')),
                                );
                              }
                            }
                          }
                        },
                        child: const Text('Submit Offer'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
