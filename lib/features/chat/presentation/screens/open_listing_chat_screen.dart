// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';

/// Entry screen that resolves (or creates) a chat room for a listing/seller
/// pair before rendering [ChatRoomScreen]. Keeps cross-feature navigation
/// decoupled from chat domain types.
class OpenListingChatScreen extends StatefulWidget {
  const OpenListingChatScreen({
    super.key,
    required this.listingId,
    required this.sellerId,
  });

  final String listingId;
  final String sellerId;

  @override
  State<OpenListingChatScreen> createState() => _OpenListingChatScreenState();
}

class _OpenListingChatScreenState extends State<OpenListingChatScreen> {
  ChatRoom? _room;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  Future<void> _loadRoom() async {
    try {
      final room = await ChatRepository.instance.getOrCreateChatRoom(
        widget.listingId,
        widget.sellerId,
      );
      if (!mounted) return;
      setState(() => _room = room);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
      AppSnackBar.show(
        context,
        message: 'Failed to start chat: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room != null) {
      return ChatRoomScreen(room: room);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Could not open conversation.',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        setState(() => _error = null);
                        _loadRoom();
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
