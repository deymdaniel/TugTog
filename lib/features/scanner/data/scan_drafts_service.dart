import 'dart:io';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'package:tugtog/core/logging/app_logger.dart';

class ScanDraftsService {
  ScanDraftsService._privateConstructor();
  static final ScanDraftsService instance =
      ScanDraftsService._privateConstructor();

  late Box<dynamic> _box;

  Future<void> initialize() async {
    if (Hive.isBoxOpen('scan_drafts')) {
      _box = Hive.box('scan_drafts');
    } else {
      _box = await Hive.openBox('scan_drafts');
    }
  }

  Future<String> persistDraftImage(String tempPath) async {
    if (tempPath.startsWith('http')) {
      return tempPath;
    }

    // Use platform-agnostic string checking. temporary directories usually contain "tmp" or "cache".
    if (!tempPath.contains('tmp') && !tempPath.contains('cache')) {
      return tempPath;
    }
    try {
      final file = File(tempPath);
      if (!await file.exists()) return tempPath;

      final appDocDir = await getApplicationDocumentsDirectory();
      final draftsDir = Directory(p.join(appDocDir.path, 'draft_images'));
      if (!await draftsDir.exists()) {
        await draftsDir.create(recursive: true);
      }

      final fileName = p.basename(tempPath);
      final targetPath = p.join(draftsDir.path, fileName);
      final savedFile = await file.copy(targetPath);
      return savedFile.path;
    } catch (e, st) {
      AppLogger.error('Error persisting draft image', error: e, stackTrace: st);
      return tempPath;
    }
  }

  List<Map<String, dynamic>> _deepClone(List<Map<String, dynamic>> list) {
    return list.map((item) => Map<String, dynamic>.from(item)).toList();
  }

  bool get isInitialized => Hive.isBoxOpen('scan_drafts');

  Future<void> saveActiveSession(
    List<Map<String, dynamic>> queued,
    List<Map<String, dynamic>> manual, {
    String? activeDraftId,
    String? activeDraftName,
  }) async {
    if (!isInitialized) return;
    await _box.put('active_session', {
      'queued_items': _deepClone(queued),
      'manual_items': _deepClone(manual),
      'active_draft_id': activeDraftId,
      'active_draft_name': activeDraftName,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Map<String, dynamic> loadActiveSession() {
    final data = _box.get('active_session');
    if (data == null) {
      return {
        'queuedItems': <Map<String, dynamic>>[],
        'manualItems': <Map<String, dynamic>>[],
        'activeDraftId': null,
        'activeDraftName': null,
      };
    }
    final qList =
        (data['queued_items'] as List<dynamic>?)
            ?.cast<Map<dynamic, dynamic>>() ??
        [];
    final mList =
        (data['manual_items'] as List<dynamic>?)
            ?.cast<Map<dynamic, dynamic>>() ??
        [];

    return {
      'queuedItems': qList.map((e) => Map<String, dynamic>.from(e)).toList(),
      'manualItems': mList.map((e) => Map<String, dynamic>.from(e)).toList(),
      'activeDraftId': data['active_draft_id'],
      'activeDraftName': data['active_draft_name'],
    };
  }

  Future<void> clearActiveSession() async {
    await _box.delete('active_session');
  }

  Future<void> saveDraft(
    String name,
    List<Map<String, dynamic>> queued,
    List<Map<String, dynamic>> manual,
  ) async {
    final id = 'draft_${DateTime.now().millisecondsSinceEpoch}';

    // Persist any temporary image files stably
    final List<Map<String, dynamic>> persistedQueued = [];
    for (final item in queued) {
      final cloned = Map<String, dynamic>.from(item);
      if (cloned['custom_image'] is String) {
        cloned['custom_image'] = await persistDraftImage(
          cloned['custom_image'] as String,
        );
      }
      if (cloned['custom_images'] is List) {
        final List<String> images = List<String>.from(
          cloned['custom_images'] as List<dynamic>,
        );
        final List<String> persistedImages = [];
        for (final img in images) {
          persistedImages.add(await persistDraftImage(img));
        }
        cloned['custom_images'] = persistedImages;
      }
      persistedQueued.add(cloned);
    }

    final List<Map<String, dynamic>> persistedManual = [];
    for (final item in manual) {
      final cloned = Map<String, dynamic>.from(item);
      if (cloned['custom_images'] is List) {
        final List<String> images = List<String>.from(
          cloned['custom_images'] as List<dynamic>,
        );
        final List<String> persistedImages = [];
        for (final img in images) {
          persistedImages.add(await persistDraftImage(img));
        }
        cloned['custom_images'] = persistedImages;
      }
      persistedManual.add(cloned);
    }

    final drafts = getDrafts();
    drafts.insert(0, {
      'id': id,
      'name': name,
      'queued_items': persistedQueued,
      'manual_items': persistedManual,
      'updated_at': DateTime.now().toIso8601String(),
    });

    await _box.put('saved_drafts', drafts);
  }

  List<Map<String, dynamic>> getDrafts() {
    final list = _box.get('saved_drafts');
    if (list == null) return [];
    return (list as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> deleteDraft(String id) async {
    final drafts = getDrafts();
    drafts.removeWhere((d) => d['id'] == id);
    await _box.put('saved_drafts', drafts);
  }

  Future<void> updateDraft(
    String id,
    List<Map<String, dynamic>> queued,
    List<Map<String, dynamic>> manual,
  ) async {
    final drafts = getDrafts();
    final index = drafts.indexWhere((d) => d['id'] == id);
    if (index != -1) {
      final List<Map<String, dynamic>> persistedQueued = [];
      for (final item in queued) {
        final cloned = Map<String, dynamic>.from(item);
        if (cloned['custom_image'] is String) {
          cloned['custom_image'] = await persistDraftImage(
            cloned['custom_image'] as String,
          );
        }
        if (cloned['custom_images'] is List) {
          final List<String> images = List<String>.from(
            cloned['custom_images'] as List<dynamic>,
          );
          final List<String> persistedImages = [];
          for (final img in images) {
            persistedImages.add(await persistDraftImage(img));
          }
          cloned['custom_images'] = persistedImages;
        }
        persistedQueued.add(cloned);
      }

      final List<Map<String, dynamic>> persistedManual = [];
      for (final item in manual) {
        final cloned = Map<String, dynamic>.from(item);
        if (cloned['custom_images'] is List) {
          final List<String> images = List<String>.from(
            cloned['custom_images'] as List<dynamic>,
          );
          final List<String> persistedImages = [];
          for (final img in images) {
            persistedImages.add(await persistDraftImage(img));
          }
          cloned['custom_images'] = persistedImages;
        }
        persistedManual.add(cloned);
      }

      drafts[index]['queued_items'] = persistedQueued;
      drafts[index]['manual_items'] = persistedManual;
      drafts[index]['updated_at'] = DateTime.now().toIso8601String();

      await _box.put('saved_drafts', drafts);
    }
  }
}
