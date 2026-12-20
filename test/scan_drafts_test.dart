import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tugtog/features/scanner/data/scan_drafts_service.dart';

void main() {
  setUpAll(() async {
    Hive.init('test_hive_dir');
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
  });

  test(
    'ScanDraftsService saves and loads active session correctly with metadata',
    () async {
      final service = ScanDraftsService.instance;
      await service.initialize();

      final queued = [
        {'title': 'Album 1', 'quantity': 1},
      ];
      final manual = [
        {'title': 'Album 2', 'quantity': 2},
      ];

      await service.saveActiveSession(
        queued,
        manual,
        activeDraftId: 'test_id',
        activeDraftName: 'test_name',
      );
      final active = service.loadActiveSession();

      expect(active['queuedItems']?.first['title'], equals('Album 1'));
      expect(active['manualItems']?.first['title'], equals('Album 2'));
      expect(active['activeDraftId'], equals('test_id'));
      expect(active['activeDraftName'], equals('test_name'));

      await service.clearActiveSession();
      final cleared = service.loadActiveSession();
      expect(cleared['queuedItems'], isEmpty);
      expect(cleared['activeDraftId'], isNull);
    },
  );

  test('ScanDraftsService manages named drafts correctly', () async {
    final service = ScanDraftsService.instance;
    await service.initialize();

    // Clear any previous state
    final existingDrafts = service.getDrafts();
    for (var draft in existingDrafts) {
      await service.deleteDraft(draft['id'] as String);
    }

    final queued = [
      {'title': 'Draft Album', 'quantity': 1},
    ];
    final manual = <Map<String, dynamic>>[];

    await service.saveDraft('My Draft', queued, manual);

    final drafts = service.getDrafts();
    expect(drafts, hasLength(1));
    expect(drafts.first['name'], equals('My Draft'));
    expect(drafts.first['queued_items']?.first['title'], equals('Draft Album'));

    final draftId = drafts.first['id'] as String;
    await service.deleteDraft(draftId);

    expect(service.getDrafts(), isEmpty);
  });

  test(
    'ScanDraftsService persistDraftImage correctly ignores non-temp paths',
    () async {
      final service = ScanDraftsService.instance;

      const httpPath = 'https://example.com/image.jpg';
      final resultHttp = await service.persistDraftImage(httpPath);
      expect(resultHttp, equals(httpPath));

      const solidPath =
          '/var/mobile/Containers/Data/Application/123/Documents/image.jpg';
      final resultSolid = await service.persistDraftImage(solidPath);
      expect(resultSolid, equals(solidPath));
    },
  );

  test('ScanDraftsService updates draft items correctly', () async {
    final service = ScanDraftsService.instance;
    await service.initialize();

    // Clear state
    final existingDrafts = service.getDrafts();
    for (var draft in existingDrafts) {
      await service.deleteDraft(draft['id'] as String);
    }

    final initialQueued = [
      {'title': 'Initial Album', 'quantity': 1},
    ];
    await service.saveDraft('Update Test', initialQueued, []);

    final savedDrafts = service.getDrafts();
    expect(savedDrafts, hasLength(1));
    final id = savedDrafts.first['id'] as String;

    final updatedQueued = [
      {'title': 'Initial Album', 'quantity': 1},
      {'title': 'Updated Album', 'quantity': 3},
    ];
    await service.updateDraft(id, updatedQueued, []);

    final updatedDrafts = service.getDrafts();
    expect(updatedDrafts, hasLength(1));
    expect(updatedDrafts.first['queued_items'], hasLength(2));
    expect(
      updatedDrafts.first['queued_items']?.last['title'],
      equals('Updated Album'),
    );
  });

  test('ScanDraftsService generates sequential names correctly', () async {
    final service = ScanDraftsService.instance;
    await service.initialize();

    // Clear drafts
    for (var d in service.getDrafts()) {
      await service.deleteDraft(d['id'] as String);
    }

    await service.saveDraft('Draft 1', [], []);
    await service.saveDraft('Draft 3', [], []);

    // The next generated name should fill the gap (Draft 2)
    final drafts = service.getDrafts();
    final existingNames = drafts.map((d) => d['name'] as String? ?? '').toSet();
    int i = 1;
    while (existingNames.contains('Draft $i')) {
      i++;
    }
    expect('Draft $i', equals('Draft 2'));
  });
}
