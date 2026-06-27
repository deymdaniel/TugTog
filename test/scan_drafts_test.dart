import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tugtog/services/scan_drafts_service.dart';

void main() {
  setUpAll(() async {
    Hive.init('test_hive_dir');
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
  });

  test('ScanDraftsService saves and loads active session correctly', () async {
    final service = ScanDraftsService.instance;
    await service.initialize();

    final queued = [
      {'title': 'Album 1', 'quantity': 1}
    ];
    final manual = [
      {'title': 'Album 2', 'quantity': 2}
    ];

    await service.saveActiveSession(queued, manual);
    final active = service.loadActiveSession();

    expect(active['queuedItems']?.first['title'], equals('Album 1'));
    expect(active['manualItems']?.first['title'], equals('Album 2'));

    await service.clearActiveSession();
    final cleared = service.loadActiveSession();
    expect(cleared['queuedItems'], isEmpty);
  });

  test('ScanDraftsService manages named drafts correctly', () async {
    final service = ScanDraftsService.instance;
    await service.initialize();

    // Clear any previous state
    final existingDrafts = service.getDrafts();
    for (var draft in existingDrafts) {
      await service.deleteDraft(draft['id']);
    }

    final queued = [{'title': 'Draft Album', 'quantity': 1}];
    final manual = <Map<String, dynamic>>[];

    await service.saveDraft('My Draft', queued, manual);

    final drafts = service.getDrafts();
    expect(drafts, hasLength(1));
    expect(drafts.first['name'], equals('My Draft'));
    expect(drafts.first['queued_items']?.first['title'], equals('Draft Album'));

    final draftId = drafts.first['id'];
    await service.deleteDraft(draftId);

    expect(service.getDrafts(), isEmpty);
  });

  test('ScanDraftsService persistDraftImage correctly ignores non-temp paths', () async {
    final service = ScanDraftsService.instance;
    
    final httpPath = 'https://example.com/image.jpg';
    final resultHttp = await service.persistDraftImage(httpPath);
    expect(resultHttp, equals(httpPath));

    final solidPath = '/var/mobile/Containers/Data/Application/123/Documents/image.jpg';
    final resultSolid = await service.persistDraftImage(solidPath);
    expect(resultSolid, equals(solidPath));
  });
}
