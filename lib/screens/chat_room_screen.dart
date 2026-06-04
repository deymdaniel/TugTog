import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/models/chat_room.dart';
import 'package:tugtog/models/chat_message.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/screens/checkout_screen.dart';

class ChatRoomScreen extends StatefulWidget {
  final ChatRoom room;
  final Stream<List<ChatMessage>>? messagesStreamOverride;
  final Future<void> Function(String content)? onSendMessageOverride;
  final String? currentUserIdOverride;

  const ChatRoomScreen({
    super.key,
    required this.room,
    this.messagesStreamOverride,
    this.onSendMessageOverride,
    this.currentUserIdOverride,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  late Stream<List<ChatMessage>> _messageStream;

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
}
