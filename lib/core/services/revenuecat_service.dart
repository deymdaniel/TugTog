import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/logging/app_logger.dart';

class RevenueCatService {
  static final RevenueCatService instance = RevenueCatService._internal();

  RevenueCatService._internal();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    // Load API keys from environment variables
    const iosKey = String.fromEnvironment('REVENUECAT_API_KEY_IOS');
    const androidKey = String.fromEnvironment('REVENUECAT_API_KEY_ANDROID');

    String apiKey = '';
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      apiKey = iosKey;
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      apiKey = androidKey;
    }

    if (apiKey.isEmpty) {
      AppLogger.warning(
        'REVENUECAT_API_KEY is missing. RevenueCat will run in mockup/simulation mode.',
      );
      return;
    }

    try {
      await Purchases.setLogLevel(LogLevel.debug);

      final userId = SupabaseService.instance.client.auth.currentUser?.id;

      PurchasesConfiguration configuration = PurchasesConfiguration(apiKey);
      if (userId != null) {
        configuration.appUserID = userId;
      }

      await Purchases.configure(configuration);
      _initialized = true;
      AppLogger.info('RevenueCat initialized successfully.');
    } catch (e, st) {
      AppLogger.error(
        'RevenueCat initialization failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  bool get isInitialized => _initialized;

  /// Check active subscription status in RevenueCat and sync it with Supabase profile role
  Future<bool> checkAndSyncProStatus() async {
    final client = SupabaseService.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return false;

    if (!_initialized) {
      try {
        final profile = await client
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .single();
        return profile['role'] == 'seller_pro' || profile['role'] == 'admin';
      } catch (_) {
        return false;
      }
    }

    try {
      final appUserID = await Purchases.appUserID;
      if (appUserID != user.id) {
        await Purchases.logIn(user.id);
      }

      // Check client-side entitlements from RevenueCat
      final customerInfo = await Purchases.getCustomerInfo();
      final isSubscribed =
          customerInfo.entitlements.active.containsKey('TugTog Pro') ||
          customerInfo.entitlements.active.containsKey('pro') ||
          customerInfo.entitlements.active.containsKey('seller_pro') ||
          customerInfo.entitlements.active.containsKey('pro_seller');

      // Call the sync-subscription Edge Function to update Supabase server-side safely
      final response = await client.functions.invoke('sync-subscription');

      final data = response.data;
      if (data != null && data['success'] == true) {
        final syncedRole = data['role'] as String?;
        return syncedRole == 'seller_pro' || syncedRole == 'admin';
      }

      // Fallback local check if function fails
      final profile = await client
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .single();
      return isSubscribed ||
          profile['role'] == 'admin' ||
          profile['role'] == 'seller_pro';
    } catch (e, st) {
      AppLogger.error(
        'Error checking and syncing RevenueCat status',
        error: e,
        stackTrace: st,
      );
      try {
        final profile = await client
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .single();
        return profile['role'] == 'seller_pro' || profile['role'] == 'admin';
      } catch (_) {
        return false;
      }
    }
  }

  /// Purchase a package in RevenueCat
  Future<bool> purchaseProPackage(bool isYearly) async {
    if (!_initialized) {
      throw Exception(
        'RevenueCat is not initialized. Please configure keys or upgrade manually in Supabase Studio.',
      );
    }

    try {
      final offerings = await Purchases.getOfferings();
      if (offerings.current == null) {
        throw Exception('No offerings available.');
      }

      final packageType = isYearly ? PackageType.annual : PackageType.monthly;
      final package = offerings.current!.availablePackages.firstWhere(
        (pkg) => pkg.packageType == packageType,
        orElse: () => throw Exception(
          'Package type ${isYearly ? "Annual" : "Monthly"} not found.',
        ),
      );

      final purchaseResult = await Purchases.purchase(
        PurchaseParams.package(package),
      );
      final customerInfo = purchaseResult.customerInfo;
      final isSubscribed =
          customerInfo.entitlements.active.containsKey('TugTog Pro') ||
          customerInfo.entitlements.active.containsKey('pro') ||
          customerInfo.entitlements.active.containsKey('seller_pro') ||
          customerInfo.entitlements.active.containsKey('pro_seller');

      if (isSubscribed) {
        await checkAndSyncProStatus();
        return true;
      }
      return false;
    } catch (e, st) {
      AppLogger.error('Purchase failed', error: e, stackTrace: st);
      rethrow;
    }
  }
}
