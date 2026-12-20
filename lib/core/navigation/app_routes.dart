/// Centralized route constants and typed argument contracts.
///
/// Lives in `core/` with zero feature imports so features can navigate to
/// one another via `Navigator.pushNamed` without creating cross-feature
/// imports or circular dependencies.
class AppRoutes {
  AppRoutes._();

  static const String home = '/';
  static const String orderStatus = '/order-status';
  static const String likes = '/likes';
  static const String itemDetails = '/item-details';
  static const String checkout = '/checkout';
  static const String chatRoom = '/chat-room';
  static const String openListingChat = '/open-listing-chat';
  static const String profile = '/profile';
  static const String editProfile = '/edit-profile';
  static const String settings = '/settings';
  static const String reviews = '/reviews';
  static const String notifications = '/notifications';
  static const String listingForm = '/listing-form';
  static const String camera = '/camera';
  static const String paywall = '/paywall';
}

class ItemDetailsRouteArgs {
  const ItemDetailsRouteArgs({required this.listing, required this.heroTag});

  final Map<String, dynamic> listing;
  final String heroTag;
}

class CheckoutRouteArgs {
  const CheckoutRouteArgs({required this.listing, this.offerPriceCents});

  final Map<String, dynamic> listing;
  final int? offerPriceCents;
}

class OpenListingChatRouteArgs {
  const OpenListingChatRouteArgs({
    required this.listingId,
    required this.sellerId,
  });

  final String listingId;
  final String sellerId;
}

class ProfileRouteArgs {
  const ProfileRouteArgs({this.userId});

  final String? userId;
}

class ReviewsRouteArgs {
  const ReviewsRouteArgs({required this.userId, required this.username});

  final String userId;
  final String username;
}

class ListingFormRouteArgs {
  const ListingFormRouteArgs({
    required this.barcode,
    required this.discogsData,
    this.initialPrice,
    this.initialCondition,
    this.initialGradingMethod,
    this.initialDoesSkip,
    this.initialNotes,
    this.initialGenres,
    this.initialMediaType,
    this.initialTitle,
    this.initialArtist,
    this.initialCustomImages,
  });

  final String barcode;
  final Map<dynamic, dynamic> discogsData;
  final String? initialPrice;
  final String? initialCondition;
  final String? initialGradingMethod;
  final bool? initialDoesSkip;
  final String? initialNotes;
  final List<String>? initialGenres;
  final String? initialMediaType;
  final String? initialTitle;
  final String? initialArtist;
  final List<String>? initialCustomImages;
}

class CameraRouteArgs {
  const CameraRouteArgs({this.maxPhotos = 5});

  final int maxPhotos;
}
