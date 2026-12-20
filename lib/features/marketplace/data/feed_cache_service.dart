import 'package:hive/hive.dart';

class FeedCacheService {
  static final FeedCacheService instance = FeedCacheService._internal();

  factory FeedCacheService() => instance;

  FeedCacheService._internal();

  Box<dynamic>? _box;

  /// Initializes the Hive box for homepage feeds.
  Future<void> init() async {
    if (_box == null || !_box!.isOpen) {
      _box = await Hive.openBox('feed_cache');
    }
  }

  /// Caches the first 20 listings in local storage.
  Future<void> cacheListings(List<dynamic> listings) async {
    await init();
    final itemsToCache = listings.take(20).toList();
    await _box?.put('listings', itemsToCache);
  }

  /// Caches the first 10 staff picks in local storage.
  Future<void> cacheStaffPicks(List<dynamic> staffPicks) async {
    await init();
    final itemsToCache = staffPicks.take(10).toList();
    await _box?.put('staff_picks', itemsToCache);
  }

  /// Retrieves cached listings safely cast as `Map<String, dynamic>`.
  List<Map<String, dynamic>> getCachedListings() {
    final raw = _box?.get('listings');
    return _castToListOfMaps(raw);
  }

  /// Retrieves cached staff picks safely cast as `Map<String, dynamic>`.
  List<Map<String, dynamic>> getCachedStaffPicks() {
    final raw = _box?.get('staff_picks');
    return _castToListOfMaps(raw);
  }

  /// Helper method to recursively cast any Map/List objects stored in Hive to `Map<String, dynamic>`
  List<Map<String, dynamic>> _castToListOfMaps(dynamic raw) {
    if (raw == null || raw is! List) return [];

    return raw
        .map((item) {
          if (item is Map) {
            return _castMap(item);
          }
          return <String, dynamic>{};
        })
        .where((item) => item.isNotEmpty)
        .toList();
  }

  Map<String, dynamic> _castMap(Map<dynamic, dynamic> map) {
    return map.map((key, value) {
      final String stringKey = key.toString();
      if (value is Map) {
        return MapEntry(stringKey, _castMap(value));
      } else if (value is List) {
        return MapEntry(stringKey, _castList(value));
      }
      return MapEntry(stringKey, value);
    });
  }

  List<dynamic> _castList(List<dynamic> list) {
    return list.map((value) {
      if (value is Map) {
        return _castMap(value);
      } else if (value is List) {
        return _castList(value);
      }
      return value;
    }).toList();
  }
}
