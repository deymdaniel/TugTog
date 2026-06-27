# Scanned Queue Drafts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement a local-first drafts management and auto-save system for the scan queue page, using Hive for storage and stable local file paths for images.

**Architecture:**
- **Service Layer:** Build `ScanDraftsService` in `lib/services/scan_drafts_service.dart` to handle all Hive box queries, draft operations, and image persistent copy operations.
- **Auto-Save Layer:** Integrate `ScanDraftsService` in `lib/screens/scan_listing_screen.dart` to auto-persist changes to a dedicated `"active_session"` draft.
- **Presentation Layer:** Build a draft management folder button and bottom sheet in `lib/screens/scan_listing_screen.dart` to let sellers save drafts with default timestamps, load drafts (with merge/overwrite prompts), and manage saved batches.

**Tech Stack:** Flutter, Dart, Hive, Path Provider, Lucide Icons

## Global Constraints
- Target platform: mac/iOS/Android
- Standard inputs, buttons, and bottom sheets conform to `DESIGN.md` (radius 16, glassmorphism, proper touch targets).

---

### Task 1: Build ScanDraftsService and Persistence Logic

**Files:**
- Create: `lib/services/scan_drafts_service.dart`
- Create: `test/scan_drafts_test.dart`

**Interfaces:**
- Consumes: Hive local database, Path Provider (`getApplicationDocumentsDirectory`)
- Produces: API methods:
  - `Future<void> initialize()`
  - `Future<void> saveActiveSession(List<Map<String, dynamic>> queued, List<Map<String, dynamic>> manual)`
  - `Map<String, List<Map<String, dynamic>>> loadActiveSession()`
  - `Future<void> clearActiveSession()`
  - `Future<void> saveDraft(String name, List<Map<String, dynamic>> queued, List<Map<String, dynamic>> manual)`
  - `List<Map<String, dynamic>> getDrafts()`
  - `Future<void> deleteDraft(String id)`
  - `Future<String> persistDraftImage(String tempPath)`

- [ ] **Step 1: Write unit tests in test/scan_drafts_test.dart verifying Hive saving/loading and merge logic**
  Create [scan_drafts_test.dart](file:///Users/danielbiacan/Desktop/TugTog/test/scan_drafts_test.dart):
  ```dart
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
  ```

- [ ] **Step 2: Run test to verify it fails due to missing service**
  Run: `flutter test test/scan_drafts_test.dart`
  Expected: FAIL with compilation error (missing file).

- [ ] **Step 3: Implement ScanDraftsService**
  Create [scan_drafts_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/scan_drafts_service.dart):
  ```dart
  import 'dart:io';
  import 'package:flutter/foundation.dart';
  import 'package:hive/hive.dart';
  import 'package:path_provider/path_provider.dart';
  import 'package:path/path.dart' as p;

  class ScanDraftsService {
    ScanDraftsService._privateConstructor();
    static final ScanDraftsService instance = ScanDraftsService._privateConstructor();

    late Box _box;

    Future<void> initialize() async {
      _box = await Hive.openBox('scan_drafts');
    }

    Future<String> persistDraftImage(String tempPath) async {
      if (tempPath.startsWith('http') || !tempPath.contains('/tmp/') && !tempPath.contains('cache')) {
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
      } catch (e) {
        debugPrint('Error persisting draft image: $e');
        return tempPath;
      }
    }

    List<Map<String, dynamic>> _deepClone(List<Map<String, dynamic>> list) {
      return list.map((item) => Map<String, dynamic>.from(item)).toList();
    }

    Future<void> saveActiveSession(List<Map<String, dynamic>> queued, List<Map<String, dynamic>> manual) async {
      await _box.put('active_session', {
        'queued_items': _deepClone(queued),
        'manual_items': _deepClone(manual),
        'updated_at': DateTime.now().toIso8601String(),
      });
    }

    Map<String, List<Map<String, dynamic>>> loadActiveSession() {
      final data = _box.get('active_session');
      if (data == null) {
        return {'queuedItems': [], 'manualItems': []};
      }
      final qList = (data['queued_items'] as List?)?.cast<Map>() ?? [];
      final mList = (data['manual_items'] as List?)?.cast<Map>() ?? [];

      return {
        'queuedItems': qList.map((e) => Map<String, dynamic>.from(e)).toList(),
        'manualItems': mList.map((e) => Map<String, dynamic>.from(e)).toList(),
      };
    }

    Future<void> clearActiveSession() async {
      await _box.delete('active_session');
    }

    Future<void> saveDraft(String name, List<Map<String, dynamic>> queued, List<Map<String, dynamic>> manual) async {
      final id = 'draft_${DateTime.now().millisecondsSinceEpoch}';
      
      // Persist any temporary image files stably
      final List<Map<String, dynamic>> persistedQueued = [];
      for (final item in queued) {
        final cloned = Map<String, dynamic>.from(item);
        if (cloned['custom_image'] != null) {
          cloned['custom_image'] = await persistDraftImage(cloned['custom_image']);
        }
        if (cloned['custom_images'] != null) {
          final List<String> images = List<String>.from(cloned['custom_images']);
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
        if (cloned['custom_images'] != null) {
          final List<String> images = List<String>.from(cloned['custom_images']);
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
      return (list as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }

    Future<void> deleteDraft(String id) async {
      final drafts = getDrafts();
      drafts.removeWhere((d) => d['id'] == id);
      await _box.put('saved_drafts', drafts);
    }
  }
  ```

- [ ] **Step 4: Run test to verify it passes**
  Run: `flutter test test/scan_drafts_test.dart`
  Expected: PASS.

- [ ] **Step 5: Initialize service inside main.dart**
  Modify [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart#L24-L29):
  ```dart
    // Initialize Core Services concurrently
    await Future.wait([
      SupabaseService.instance.initialize(),
      MetadataEngineService.instance.initialize(),
      RevenueCatService.instance.initialize(),
      ScanDraftsService.instance.initialize(),
    ]);
  ```

- [ ] **Step 6: Commit changes**
  ```bash
  git add lib/services/scan_drafts_service.dart test/scan_drafts_test.dart lib/main.dart
  git commit -m "feat: implement ScanDraftsService and initialize on app launch"
  ```

---

### Task 2: Integrate Active Session Auto-Save in Scanner Screen

**Files:**
- Modify: `lib/screens/scan_listing_screen.dart`

**Interfaces:**
- Consumes: `ScanDraftsService.instance`
- Produces: Persistent scan queues auto-restored at screen opening and auto-saved on mutations.

- [ ] **Step 1: Load active session inside initState()**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart#L66-L77):
  ```dart
    @override
    void initState() {
      super.initState();
      _checkProStatus();
      _resultsSubscription = MetadataEngineService.instance.results.listen(
        _handleSearchResult,
      );
      _sheetController.addListener(_onSheetScroll);
      _laserController = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 2),
      )..repeat(reverse: true);

      // Load persistent active session
      final active = ScanDraftsService.instance.loadActiveSession();
      _queuedItems.addAll(active['queuedItems'] ?? []);
      _manualItems.addAll(active['manualItems'] ?? []);
    }
  ```

- [ ] **Step 2: Add auto-save helper function**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart):
  Add this method in `_ScanListingScreenState`:
  ```dart
  void _autoSave() {
    ScanDraftsService.instance.saveActiveSession(_queuedItems, _manualItems);
  }
  ```

- [ ] **Step 3: Hook auto-save to queue modifiers**
  Inspect all queue-modifying methods in `scan_listing_screen.dart` and call `_autoSave()` at the end of their `setState()` calls:
  - Inside `_handleSearchResult` when successful or failed (after updating titles/artists/etc).
  - Inside `_splitItem` (after inserting cloned item).
  - Inside `_editPrice` and `_editCondition` (after updates).
  - Inside `_editPhoto` (after updating image path).
  - Inside `_batchEditPrice` and `_batchEditCondition` (after batch applying).
  - Inside `_batchDelete` (after bulk removing).
  - Inside `_submitBarcode` (after inserting loading card placeholder or grouping duplicates).
  - Inside `onDelete` callbacks for Scanned Queue and Manually Added Queue builders.
  - Inside `ListingFormScreen.then` navigator completions where items are updated or manual items are inserted.

- [ ] **Step 4: Clear active session upon successful listing publish**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart#L1832-L1838):
  ```dart
        setState(() {
          _queuedItems.clear();
          _manualItems.clear();
          _isLoading = false;
          _showValidationErrors = false;
        });
        await ScanDraftsService.instance.clearActiveSession();
  ```

- [ ] **Step 5: Verify compilation succeeds**
  Run: `flutter analyze`
  Expected: No compilation warnings or errors.

- [ ] **Step 6: Commit changes**
  ```bash
  git add lib/screens/scan_listing_screen.dart
  git commit -m "feat: auto-save and restore active scanner session across page entries"
  ```

---

### Task 3: Build Draft Manager Folder and Bottom Sheet

**Files:**
- Modify: `lib/screens/scan_listing_screen.dart`

**Interfaces:**
- Consumes: `ScanDraftsService.instance.getDrafts()`, `saveDraft`, `deleteDraft`
- Produces: Folder icon button in header, Drafts manager panel, Merge/Overwrite prompts, and Stale draft warning notifications.

- [ ] **Step 1: Add folder button to the header**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart#L1020-L1022):
  Insert the Folder icon button right before the settings button:
  ```dart
                  ClipRRect(
                    borderRadius: BorderRadius.circular(100),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _showDraftsSheet();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                              width: 0.5,
                            ),
                          ),
                          child: const Icon(
                            LucideIcons.folderClosed,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
  ```

- [ ] **Step 2: Implement _showDraftsSheet() displaying save action and drafts list**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart):
  Add this method in `_ScanListingScreenState` using conforming theme controls:
  ```dart
  void _showDraftsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final theme = Theme.of(context);
            final isDark = theme.brightness == Brightness.dark;
            final drafts = ScanDraftsService.instance.getDrafts();

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 20,
                right: 20,
                top: 24,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF18181B) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                      child: Text(
                        'Draft Batches',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (totalItems > 0)
                      BouncingButton(
                        onPressed: () => _saveCurrentQueueAsDraft(setSheetState),
                        child: const Text('SAVE CURRENT QUEUE AS DRAFT'),
                      ),
                    const SizedBox(height: 20),
                    const Text(
                      'SAVED DRAFTS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (drafts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Text(
                            'No saved drafts',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      Container(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.4,
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: drafts.length,
                          itemBuilder: (context, index) {
                            final draft = drafts[index];
                            final title = draft['name'] ?? 'Untitled Batch';
                            final qItems = (draft['queued_items'] as List?)?.length ?? 0;
                            final mItems = (draft['manual_items'] as List?)?.length ?? 0;
                            final total = qItems + mItems;
                            final updatedStr = draft['updated_at'] as String?;
                            final updatedAt = updatedStr != null ? DateTime.tryParse(updatedStr) : null;

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                title,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: Text(
                                '$total items • Saved ${updatedAt != null ? _formatTimestamp(updatedAt) : "unknown"}',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(LucideIcons.trash2, color: Colors.redAccent, size: 20),
                                    onPressed: () async {
                                      HapticFeedback.lightImpact();
                                      await ScanDraftsService.instance.deleteDraft(draft['id']);
                                      setSheetState(() {});
                                    },
                                  ),
                                  const Icon(LucideIcons.chevronRight, color: AppColors.textSecondary),
                                ],
                              ),
                              onTap: () {
                                Navigator.pop(context);
                                _loadDraft(draft);
                              },
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatTimestamp(DateTime dt) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    return '${months[dt.month - 1]} ${dt.day}, $hour:$min $period';
  }
  ```

- [ ] **Step 3: Implement save dialog _saveCurrentQueueAsDraft**
  Add this method in `_ScanListingScreenState`:
  ```dart
  void _saveCurrentQueueAsDraft(StateSetter setSheetState) {
    final defaultName = 'Batch - ${_formatTimestamp(DateTime.now())}';
    final controller = TextEditingController(text: defaultName);

    showDialog(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF27272A) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Save Draft Batch', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Enter batch name',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCEL', style: TextStyle(color: AppColors.textSecondary)),
            ),
            TextButton(
              onPressed: () {
                final name = controller.text.trim().isEmpty ? defaultName : controller.text.trim();
                Navigator.pop(context, name);
              },
              child: const Text('SAVE', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    ).then((name) async {
      if (name != null && name is String) {
        setState(() {
          _isLoading = true;
        });
        await ScanDraftsService.instance.saveDraft(name, _queuedItems, _manualItems);
        setState(() {
          _queuedItems.clear();
          _manualItems.clear();
          _isLoading = false;
        });
        await ScanDraftsService.instance.clearActiveSession();
        setSheetState(() {});
        if (mounted) {
          AppSnackBar.show(context, message: 'Draft "$name" saved successfully!');
        }
      }
    });
  }
  ```

- [ ] **Step 4: Implement load draft operation _loadDraft with Merge/Overwrite check**
  Add this method in `_ScanListingScreenState`:
  ```dart
  void _loadDraft(Map<String, dynamic> draft) {
    final draftQueued = (draft['queued_items'] as List?)?.cast<Map>() ?? [];
    final draftManual = (draft['manual_items'] as List?)?.cast<Map>() ?? [];

    final parsedQueued = draftQueued.map((e) => Map<String, dynamic>.from(e)).toList();
    final parsedManual = draftManual.map((e) => Map<String, dynamic>.from(e)).toList();

    if (totalItems > 0) {
      showDialog(
        context: context,
        builder: (context) {
          final theme = Theme.of(context);
          final isDark = theme.brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: isDark ? const Color(0xFF27272A) : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Load Draft', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            content: const Text(
              'Your scanning queue is not empty. Would you like to merge this draft into your current queue, or overwrite it? (Overwriting discards current items).',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CANCEL', style: TextStyle(color: AppColors.textSecondary)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'merge'),
                child: const Text('MERGE', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'overwrite'),
                child: const Text('OVERWRITE', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ).then((action) {
        if (action == 'merge') {
          setState(() {
            _queuedItems.addAll(parsedQueued);
            _manualItems.addAll(parsedManual);
            _autoSave();
          });
          _checkStaleDraft(draft);
        } else if (action == 'overwrite') {
          setState(() {
            _queuedItems.clear();
            _manualItems.clear();
            _queuedItems.addAll(parsedQueued);
            _manualItems.addAll(parsedManual);
            _autoSave();
          });
          _checkStaleDraft(draft);
        }
      });
    } else {
      setState(() {
        _queuedItems.addAll(parsedQueued);
        _manualItems.addAll(parsedManual);
        _autoSave();
      });
      _checkStaleDraft(draft);
    }
  }

  void _checkStaleDraft(Map<String, dynamic> draft) {
    final updatedStr = draft['updated_at'] as String?;
    if (updatedStr != null) {
      final updatedAt = DateTime.tryParse(updatedStr);
      if (updatedAt != null) {
        final age = DateTime.now().difference(updatedAt);
        if (age.inDays >= 14) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            AppSnackBar.show(
              context,
              message: 'Note: loaded draft is over 14 days old. Double-check prices and condition grading.',
            );
          });
        }
      }
    }
  }
  ```

- [ ] **Step 5: Verify all tests pass and compiler runs cleanly**
  Run: `flutter analyze`
  Run: `flutter test`
  Expected: All tests pass, compile cleanly.

- [ ] **Step 6: Update knowledge graph**
  Run: `graphify update .`

- [ ] **Step 7: Commit changes**
  ```bash
  git add lib/screens/scan_listing_screen.dart
  git commit -m "feat: build drafts manager UI and loader mechanics in scanner screen"
  ```
