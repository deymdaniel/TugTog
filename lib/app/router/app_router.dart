import 'dart:io' show Platform;

// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tugtog/app/presentation/main_navigation_screen.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:tugtog/features/chat/presentation/screens/open_listing_chat_screen.dart';
import 'package:tugtog/features/checkout/presentation/screens/checkout_screen.dart';
import 'package:tugtog/features/listings/presentation/screens/in_app_camera_screen.dart';
import 'package:tugtog/features/listings/presentation/screens/item_details_screen.dart';
import 'package:tugtog/features/listings/presentation/screens/listing_form_screen.dart';
import 'package:tugtog/features/marketplace/presentation/screens/favorites_screen.dart';
import 'package:tugtog/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:tugtog/features/orders/presentation/screens/order_status_screen.dart';
import 'package:tugtog/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:tugtog/features/profile/presentation/screens/profile_screen.dart';
import 'package:tugtog/features/profile/presentation/screens/reviews_screen.dart';
import 'package:tugtog/features/profile/presentation/screens/settings_screen.dart';
import 'package:tugtog/features/subscriptions/presentation/screens/premium_paywall_screen.dart';

/// Centralized application router resolving all [AppRoutes] entries.
///
/// Uses platform-adaptive transitions (Cupertino on iOS, Material elsewhere)
/// while breaking every cross-feature direct import cycle.
class AppRouter {
  AppRouter._();

  static Route<T> _adaptiveRoute<T>(Widget page, RouteSettings settings) {
    final useCupertino = !kIsWeb && Platform.isIOS;
    if (useCupertino) {
      return CupertinoPageRoute<T>(settings: settings, builder: (_) => page);
    }
    return MaterialPageRoute<T>(settings: settings, builder: (_) => page);
  }

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.home:
        return _adaptiveRoute<void>(const MainNavigationScreen(), settings);

      case AppRoutes.orderStatus:
        final orderId = settings.arguments is String
            ? settings.arguments as String
            : '';
        return _adaptiveRoute<void>(
          OrderStatusScreen(orderId: orderId),
          settings,
        );

      case AppRoutes.likes:
        return _adaptiveRoute<void>(const FavoritesScreen(), settings);

      case AppRoutes.itemDetails:
        final args = settings.arguments;
        if (args is ItemDetailsRouteArgs) {
          return _adaptiveRoute<void>(
            ItemDetailsScreen(listing: args.listing, heroTag: args.heroTag),
            settings,
          );
        }
        return null;

      case AppRoutes.checkout:
        final args = settings.arguments;
        if (args is CheckoutRouteArgs) {
          return _adaptiveRoute<void>(
            CheckoutScreen(
              listing: args.listing,
              offerPriceCents: args.offerPriceCents,
            ),
            settings,
          );
        }
        return null;

      case AppRoutes.chatRoom:
        final args = settings.arguments;
        if (args is ChatRoom) {
          return _adaptiveRoute<void>(ChatRoomScreen(room: args), settings);
        }
        return null;

      case AppRoutes.openListingChat:
        final args = settings.arguments;
        if (args is OpenListingChatRouteArgs) {
          return _adaptiveRoute<void>(
            OpenListingChatScreen(
              listingId: args.listingId,
              sellerId: args.sellerId,
            ),
            settings,
          );
        }
        return null;

      case AppRoutes.profile:
        final args = settings.arguments;
        final userId = args is ProfileRouteArgs
            ? args.userId
            : (args is String ? args : null);
        return _adaptiveRoute<void>(ProfileScreen(userId: userId), settings);

      case AppRoutes.editProfile:
        return _adaptiveRoute<bool>(const EditProfileScreen(), settings);

      case AppRoutes.settings:
        return _adaptiveRoute<bool>(const SettingsScreen(), settings);

      case AppRoutes.reviews:
        final args = settings.arguments;
        if (args is ReviewsRouteArgs) {
          return _adaptiveRoute<void>(
            ReviewsScreen(userId: args.userId, username: args.username),
            settings,
          );
        }
        return null;

      case AppRoutes.notifications:
        return _adaptiveRoute<void>(const NotificationsScreen(), settings);

      case AppRoutes.listingForm:
        final args = settings.arguments;
        if (args is ListingFormRouteArgs) {
          return MaterialPageRoute<Map<String, dynamic>>(
            settings: settings,
            builder: (_) => ListingFormScreen(
              barcode: args.barcode,
              discogsData: args.discogsData,
              initialPrice: args.initialPrice,
              initialCondition: args.initialCondition,
              initialGradingMethod: args.initialGradingMethod,
              initialDoesSkip: args.initialDoesSkip,
              initialNotes: args.initialNotes,
              initialGenres: args.initialGenres,
              initialMediaType: args.initialMediaType,
              initialTitle: args.initialTitle,
              initialArtist: args.initialArtist,
              initialCustomImages: args.initialCustomImages,
            ),
          );
        }
        return null;

      case AppRoutes.camera:
        final args = settings.arguments;
        final maxPhotos = args is CameraRouteArgs ? args.maxPhotos : 5;
        return MaterialPageRoute<dynamic>(
          settings: settings,
          builder: (_) => InAppCameraScreen(maxPhotos: maxPhotos),
        );

      case AppRoutes.paywall:
        return MaterialPageRoute<bool>(
          settings: settings,
          builder: (_) => const PremiumPaywallScreen(),
        );

      default:
        return null;
    }
  }
}
