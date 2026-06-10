class ChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String content;
  final bool isRead;
  final bool isSystem;
  final DateTime createdAt;
  final int? offerAmountCents;
  final String? offerStatus;
  final DateTime? offerExpiresAt;

  ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.content,
    required this.isRead,
    this.isSystem = false,
    required this.createdAt,
    this.offerAmountCents,
    this.offerStatus,
    this.offerExpiresAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      senderId: json['sender_id'] as String,
      content: json['content'] as String,
      isRead: json['is_read'] as bool,
      isSystem: json['is_system'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      offerAmountCents: json['offer_amount_cents'] as int?,
      offerStatus: json['offer_status'] as String?,
      offerExpiresAt: json['offer_expires_at'] != null
          ? DateTime.parse(json['offer_expires_at'] as String)
          : null,
    );
  }
}
