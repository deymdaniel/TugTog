# Chat & Messaging Infrastructure (Phase 1) Design Specification

**Created Date:** 2026-06-04
**Status:** Approved

This specification defines the architecture, database schema, RLS policies, Dart models, API queries, and UI components for Phase 1 (Core Chat & Messaging Infrastructure) of the TugTog negotiation and messaging feature.

---

## 1. Goal Description
The objective of Phase 1 is to establish a secure, real-time message exchange between buyers and sellers on the TugTog marketplace. The chat is structured around a **specific listing** (Listing-based chat), enabling direct buyer-seller discussion regarding a CD or Vinyl item. This serves as the foundation for the subsequent negotiation and checkout integration phases.

---

## 2. Database Schema & Row-Level Security (RLS)

### 2.1. Relational Table Schema
Two new tables are added to the `public` schema in PostgreSQL, enforcing relational constraints and preventing self-messaging.

```sql
-- 1. Chat Rooms Table (Associates a buyer, seller, and a specific listing)
CREATE TABLE public.chat_rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  listing_id UUID REFERENCES public.listings(id) ON DELETE CASCADE NOT NULL,
  buyer_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  
  -- Prevent multiple chat rooms between the same buyer and listing
  UNIQUE (listing_id, buyer_id),
  
  -- Prevent self-interaction (sellers cannot message themselves)
  CONSTRAINT chk_no_self_messaging CHECK (buyer_id <> seller_id)
);

-- 2. Messages Table (Tracks messages sent inside chat rooms)
CREATE TABLE public.messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID REFERENCES public.chat_rooms(id) ON DELETE CASCADE NOT NULL,
  sender_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  content TEXT NOT NULL CHECK (char_length(trim(content)) > 0),
  is_read BOOLEAN DEFAULT false NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3. Automatic updated_at trigger for chat_rooms
CREATE OR REPLACE FUNCTION public.trigger_update_chat_room_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.chat_rooms
  SET updated_at = now()
  WHERE id = NEW.room_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_update_chat_room_timestamp
  AFTER INSERT ON public.messages
  FOR EACH ROW EXECUTE FUNCTION public.trigger_update_chat_room_timestamp();
```

### 2.2. Row-Level Security (RLS) Policies
In accordance with standard security practices, direct database access is locked down. Only authorized participants can access rooms or read/write messages.

```sql
-- Enable RLS on both tables
ALTER TABLE public.chat_rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- -------------------------------------------------------------
-- public.chat_rooms Policies
-- -------------------------------------------------------------
CREATE POLICY "Users can select own chat rooms"
  ON public.chat_rooms FOR SELECT
  TO authenticated
  USING (auth.uid() = buyer_id OR auth.uid() = seller_id);

CREATE POLICY "Buyers can create chat rooms"
  ON public.chat_rooms FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = buyer_id 
    AND auth.uid() <> seller_id
    AND seller_id = (SELECT seller_id FROM public.listings WHERE id = listing_id)
  );

-- -------------------------------------------------------------
-- public.messages Policies
-- -------------------------------------------------------------
CREATE POLICY "Room participants can view messages"
  ON public.messages FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.chat_rooms
      WHERE chat_rooms.id = room_id
      AND (chat_rooms.buyer_id = auth.uid() OR chat_rooms.seller_id = auth.uid())
    )
  );

CREATE POLICY "Room participants can send messages"
  ON public.messages FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = sender_id
    AND EXISTS (
      SELECT 1 FROM public.chat_rooms
      WHERE chat_rooms.id = room_id
      AND (chat_rooms.buyer_id = auth.uid() OR chat_rooms.seller_id = auth.uid())
    )
  );

CREATE POLICY "Recipient can update is_read status"
  ON public.messages FOR UPDATE
  TO authenticated
  USING (
    auth.uid() <> sender_id
    AND EXISTS (
      SELECT 1 FROM public.chat_rooms
      WHERE chat_rooms.id = room_id
      AND (chat_rooms.buyer_id = auth.uid() OR chat_rooms.seller_id = auth.uid())
    )
  )
  WITH CHECK (
    (OLD.content = NEW.content) AND 
    (OLD.sender_id = NEW.sender_id) AND 
    (OLD.room_id = NEW.room_id)
  );
```

---

## 3. Flutter Client Layer

### 3.1. Models
We define clean representations for rooms and messages in Dart.

```dart
// lib/models/chat_room.dart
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
  final int unreadCount;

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
    this.unreadCount = 0,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json, String currentUserId) {
    final buyer = json['buyer'] as Map<String, dynamic>?;
    final seller = json['seller'] as Map<String, dynamic>?;
    final other = (json['buyer_id'] == currentUserId) ? seller : buyer;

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
      unreadCount: json['unread_count'] as int? ?? 0,
    );
  }
}

// lib/models/chat_message.dart
class ChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String content;
  final bool isRead;
  final DateTime createdAt;

  ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.content,
    required this.isRead,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      senderId: json['sender_id'] as String,
      content: json['content'] as String,
      isRead: json['is_read'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
```

### 3.2. SupabaseService Additions
We implement query and real-time streaming methods.

```dart
// lib/services/supabase_service.dart

Future<List<ChatRoom>> getChatRooms() async {
  final currentUserId = client.auth.currentUser?.id;
  if (currentUserId == null) throw Exception("User not authenticated");

  final response = await client
      .from('chat_rooms')
      .select('''
        *,
        listings:listing_id(*),
        buyer:buyer_id(id, username, avatar_url),
        seller:seller_id(id, username, avatar_url)
      ''')
      .or('buyer_id.eq.$currentUserId,seller_id.eq.$currentUserId')
      .order('updated_at', descending: true);

  return (response as List)
      .map((r) => ChatRoom.fromJson(r, currentUserId))
      .toList();
}

Future<ChatRoom> getOrCreateChatRoom(String listingId, String sellerId) async {
  final currentUserId = client.auth.currentUser?.id;
  if (currentUserId == null) throw Exception("User not authenticated");

  final existing = await client
      .from('chat_rooms')
      .select('''
        *,
        listings:listing_id(*),
        buyer:buyer_id(id, username, avatar_url),
        seller:seller_id(id, username, avatar_url)
      ''')
      .eq('listing_id', listingId)
      .eq('buyer_id', currentUserId)
      .maybeSingle();

  if (existing != null) {
    return ChatRoom.fromJson(existing, currentUserId);
  }

  final newRoom = await client
      .from('chat_rooms')
      .insert({
        'listing_id': listingId,
        'buyer_id': currentUserId,
        'seller_id': sellerId,
      })
      .select('''
        *,
        listings:listing_id(*),
        buyer:buyer_id(id, username, avatar_url),
        seller:seller_id(id, username, avatar_url)
      ''')
      .single();

  return ChatRoom.fromJson(newRoom, currentUserId);
}

Stream<List<ChatMessage>> streamMessages(String roomId) {
  return client
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('room_id', roomId)
      .order('created_at', descending: true)
      .map((list) => list.map((m) => ChatMessage.fromJson(m)).toList());
}

Future<void> sendMessage(String roomId, String content) async {
  final currentUserId = client.auth.currentUser?.id;
  if (currentUserId == null) throw Exception("User not authenticated");

  await client.from('messages').insert({
    'room_id': roomId,
    'sender_id': currentUserId,
    'content': content.trim(),
  });
}

Future<void> markMessagesAsRead(String roomId) async {
  final currentUserId = client.auth.currentUser?.id;
  if (currentUserId == null) return;

  await client
      .from('messages')
      .update({'is_read': true})
      .eq('room_id', roomId)
      .neq('sender_id', currentUserId)
      .eq('is_read', false);
}
```

---

## 4. UI/UX Design System Specifications
Adhering to [DESIGN.md](file:///Users/danielbiacan/Desktop/TugTog/DESIGN.md):

* **Typography:** Headers use `Headline Large` (`32sp` w800). Chat metadata uses `Body Medium` (`14sp` Normal).
* **Inbox Styling:** A clean, cardless scroll feed placed directly on the scaffold background. Rows are separated by subtle light/dark boundaries, bypassing heavy card layouts.
* **Listing Header:** Floating at the top of the chat room. Employs a glassmorphic background blur (`ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0)`), background opacity `0.65` black, and an outline border of `0.5` semi-transparent white.
* **Interactive Elements:** Messaging rows and checkout buttons wrap inside scale-down transitions (scale down to `0.96` over `100ms` curve `Curves.easeOutCubic`) and trigger `HapticFeedback.lightImpact()` on tap.
* **Input Fields:** Rounded outline input fields with a `16.0` border radius. Content padding is structured as `symmetric(horizontal: 16, vertical: 14)`.

---

## 5. Verification Plan

### 5.1. Database Integration Testing
* Deploy schema script to local Docker-based Supabase instance.
* Run queries to verify constraints (attempt inserting a chat room where `buyer_id = seller_id` to confirm validation failure).
* Perform RLS checks using `vibe-security` tests on Supabase to ensure users cannot read or write to rooms they do not participate in.

### 5.2. UI Verification
* Open the simulator to run screen visual tests on the Chat Inbox and Chat Room UI.
* Confirm concentric corner sizing aligns between listings cards (`16.0`) and item thumbnails (`8.0`).
* Verify message loading and real-time synchronization between two test accounts.
