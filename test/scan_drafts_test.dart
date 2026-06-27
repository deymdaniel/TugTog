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
}
