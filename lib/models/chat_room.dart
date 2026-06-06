class ChatRoom {
  final String id;
  final String listingId;
  final String buyerId;
  final String sellerId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Map<String, dynamic>? listing; 
  final Map<String, dynamic>? otherMember; 
  final String? lastMessageContent;
  final DateTime? lastMessageAt;
  int unreadCount;

  ChatRoom({
    required this.id,
    required this.listingId,
    required this.buyerId,
    required this.sellerId,
    required this.createdAt,
    required this.updatedAt,
    this.listing,
    this.otherMember,
    this.lastMessageContent,
    this.lastMessageAt,
    this.unreadCount = 0,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json, String currentUserId) {
    final buyer = json['buyer'] as Map<String, dynamic>?;
    final seller = json['seller'] as Map<String, dynamic>?;
    final other = (json['buyer_id'] == currentUserId) ? seller : buyer;

    int unread = 0;
    if (json['buyer_id'] == currentUserId) {
      unread = json['unread_buyer_count'] as int? ?? 0;
    } else if (json['seller_id'] == currentUserId) {
      unread = json['unread_seller_count'] as int? ?? 0;
    }

    DateTime? lastMsgAt;
    if (json['last_message_at'] != null) {
      lastMsgAt = DateTime.parse(json['last_message_at'] as String);
    }

    return ChatRoom(
      id: json['id'] as String,
      listingId: json['listing_id'] as String,
      buyerId: json['buyer_id'] as String,
      sellerId: json['seller_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      listing: json['listings'] as Map<String, dynamic>?,
      otherMember: other,
      lastMessageContent: json['last_message'] as String?,
      lastMessageAt: lastMsgAt,
      unreadCount: unread,
    );
  }
}
