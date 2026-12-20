import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tugtog/core/config/env_config.dart';
import 'package:tugtog/core/logging/app_logger.dart';
import 'package:tugtog/core/services/metadata_engine_service.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/features/marketplace/data/feed_cache_service.dart';
import 'package:tugtog/features/scanner/data/scan_drafts_service.dart';
import 'package:tugtog/features/scanner/presentation/controllers/scan_queue_engine.dart';

final envConfigProvider = Provider<EnvConfig>((ref) => EnvConfig.current);

final supabaseServiceProvider = Provider<SupabaseService>(
  (ref) => SupabaseService.instance,
);

final metadataEngineProvider = Provider<MetadataEngineService>(
  (ref) => MetadataEngineService.instance,
);

final revenueCatServiceProvider = Provider<RevenueCatService>(
  (ref) => RevenueCatService.instance,
);

final scanDraftsServiceProvider = Provider<ScanDraftsService>(
  (ref) => ScanDraftsService.instance,
);

final feedCacheServiceProvider = Provider<FeedCacheService>(
  (ref) => FeedCacheService.instance,
);

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository.instance,
);

final scanQueueEngineProvider = Provider.autoDispose<ScanQueueEngine>((ref) {
  final engine = ScanQueueEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Logs uncaught Riverpod provider failures through [AppLogger].
final class AppProviderObserver extends ProviderObserver {
  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    AppLogger.error(
      'Provider ${context.provider.name ?? context.provider.runtimeType} failed',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
