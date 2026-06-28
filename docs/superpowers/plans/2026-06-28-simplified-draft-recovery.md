# Simplified Scan Drafts & Exit Recovery Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Simplify the scanning drafts UI by keeping the scan screen empty on entry, auto-generating draft names (Draft 1, Draft 2, etc.), showing dynamic visual collage thumbnails of the 4 latest items, and adding exit warning prompts for unsaved modifications.

**Architecture:** 
1. Modify `ScanListingScreen.initState` to detect if the app crashed/terminated with an active session, auto-migrate those items to a saved draft on startup, and keep the UI clean/empty on open.
2. Replace the name dialog in `ScanListingScreen` with a quick-save button that computes the next sequential `Draft N` and saves it immediately.
3. Build a dynamic Spotify-style grid collage helper widget for the draft list items in the bottom sheet.
4. Implement a `PopScope` interceptor to detect unsaved changes (`_isDirty` state or `totalItems > 0`) on screen exit and present a confirmation dialog.

**Tech Stack:** Flutter, Dart, Hive, Lucide Icons

## Global Constraints
* **Compliance:** Never persistently cache Discogs metadata (artwork stream via public/proxy URLs with headers is allowed).
* **Security:** Keep API credentials and platform keys server-side or in secure local environment variables.
* **RLS Policies:** Adhere to strict access permissions defined in Supabase/Postgres.

---

### Task 1: Auto-Save Crash Recovery & Startup Migration

**Files:**
- Modify: `lib/screens/scan_listing_screen.dart`
- Test: `test/scan_drafts_test.dart`

**Interfaces:**
- Consumes: `ScanDraftsService.instance` (load/clear active session, save/update drafts)

- [ ] **Step 1: Implement Draft Auto-Naming Helper**
Add the naming check function inside the `_ScanListingScreenState` class to locate the first free sequential draft slot:
```dart
  String _generateNextDraftName() {
    final drafts = ScanDraftsService.instance.getDrafts();
    final existingNames = drafts.map((d) => d['name'] as String? ?? '').toSet();
    int i = 1;
    while (existingNames.contains('Draft $i')) {
      i++;
    }
    return 'Draft $i';
  }
```

- [ ] **Step 2: Update `initState` with Crash Recovery Migration**
Modify `initState` in `scan_listing_screen.dart` to check for active sessions on launch, migrate them to saved drafts, and keep the scanner page empty:
```dart
  @override
  void initState() {
    super.initState();
    _scannerController.start();
    _resultsSubscription = MetadataEngineService.instance.results.listen(
      _handleSearchResult,
    );
    _sheetController.addListener(_onSheetScroll);
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    // Crash recovery check: if session exists, migrate it to drafts immediately
    final active = ScanDraftsService.instance.loadActiveSession();
    final activeQueued = (active['queuedItems'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final activeManual = (active['manualItems'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final activeDraftId = active['activeDraftId'] as String?;
    
    if (activeQueued.isNotEmpty || activeManual.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (activeDraftId != null) {
          // Unsaved changes to a previously loaded draft
          await ScanDraftsService.instance.updateDraft(activeDraftId, activeQueued, activeManual);
        } else {
          // Completely new unsaved session -> generate sequential name and save
          final nextName = _generateNextDraftName();
          await ScanDraftsService.instance.saveDraft(nextName, activeQueued, activeManual);
        }
        await ScanDraftsService.instance.clearActiveSession();
      });
    }

    // Force scanner screen to start fresh and empty
    _queuedItems.clear();
    _manualItems.clear();
    _activeDraftId = null;
    _activeDraftName = null;
    _isDirty = false;
  }
```

- [ ] **Step 3: Add test to `scan_drafts_test.dart` to verify auto-naming sequence**
Add a test asserting that drafts are created with sequential naming:
```dart
  test('ScanDraftsService generates sequential names correctly', () async {
    final service = ScanDraftsService.instance;
    await service.initialize();
    
    // Clear drafts
    for (var d in service.getDrafts()) {
      await service.deleteDraft(d['id']);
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
```

- [ ] **Step 4: Run the test to verify passes**
Run: `flutter test test/scan_drafts_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**
```bash
git add lib/screens/scan_listing_screen.dart test/scan_drafts_test.dart
git commit -m "feat(scan): add startup crash recovery and sequential draft naming helper"
```

---

### Task 2: Spotify-Style Collage Previews

**Files:**
- Modify: `lib/screens/scan_listing_screen.dart`

**Interfaces:**
- Consumes: `SupabaseService.instance.authHeaders` (for proxy image loading)

- [ ] **Step 1: Write Collage Builder Helper Widget**
Add the `_buildDraftPreviewCollage` function inside the `_ScanListingScreenState` class to dynamically assemble the split layout:
```dart
  Widget _buildDraftPreviewCollage(List<Map<String, dynamic>> items, bool isDark) {
    final List<Widget> cellImages = [];
    for (final item in items.take(4)) {
      final customImages = item['custom_images'] as List?;
      final customImage = item['custom_image'] as String?;
      final result = item['data'] as Map?;
      final coverUrl = result?['cover_image'] as String?;

      Widget img;
      if (customImages != null && customImages.isNotEmpty) {
        final path = customImages.first as String;
        img = path.startsWith('http')
            ? Image.network(path, headers: SupabaseService.instance.authHeaders, fit: BoxFit.cover)
            : Image.file(File(path), fit: BoxFit.cover);
      } else if (customImage != null) {
        img = customImage.startsWith('http')
            ? Image.network(customImage, headers: SupabaseService.instance.authHeaders, fit: BoxFit.cover)
            : Image.file(File(customImage), fit: BoxFit.cover);
      } else if (coverUrl != null && coverUrl.isNotEmpty) {
        img = Image.network(coverUrl, headers: SupabaseService.instance.authHeaders, fit: BoxFit.cover);
      } else {
        img = Container(
          color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
          child: Center(
            child: Icon(
              item['media_type'] == 'Vinyl' ? LucideIcons.disc : LucideIcons.music,
              size: items.length > 1 ? 10 : 20,
              color: isDark ? Colors.white30 : Colors.black26,
            ),
          ),
        );
      }

      cellImages.add(
        Expanded(
          child: SizedBox.expand(child: img),
        ),
      );
    }

    if (cellImages.isEmpty) {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          LucideIcons.folder,
          color: isDark ? Colors.white30 : Colors.black26,
          size: 20,
        ),
      );
    }

    Widget grid;
    if (cellImages.length == 1) {
      grid = cellImages.first;
    } else if (cellImages.length == 2) {
      grid = Row(
        children: [
          cellImages[0],
          const SizedBox(width: 1),
          cellImages[1],
        ],
      );
    } else if (cellImages.length == 3) {
      grid = Row(
        children: [
          cellImages[0],
          const SizedBox(width: 1),
          Expanded(
            child: Column(
              children: [
                cellImages[1],
                const SizedBox(height: 1),
                cellImages[2],
              ],
            ),
          ),
        ],
      );
    } else {
      grid = Column(
        children: [
          Expanded(
            child: Row(
              children: [
                cellImages[0],
                const SizedBox(width: 1),
                cellImages[1],
              ],
            ),
          ),
          const SizedBox(height: 1),
          Expanded(
            child: Row(
              children: [
                cellImages[2],
                const SizedBox(width: 1),
                cellImages[3],
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: grid,
      ),
    );
  }
```

- [ ] **Step 2: Replace Folder Icon in Saved Drafts List**
Modify the list builder (around line 2154) to render the new `_buildDraftPreviewCollage`:
```dart
                                              // Replace Folder Icon Container
                                              _buildDraftPreviewCollage(allItems, isDark),
                                              const SizedBox(width: 12),
```

- [ ] **Step 3: Commit**
```bash
git add lib/screens/scan_listing_screen.dart
git commit -m "feat(scan): implement Spotify-style cover collage previews in drafts sheet"
```

---

### Task 3: Auto-Generated Sequential Naming Execution

**Files:**
- Modify: `lib/screens/scan_listing_screen.dart`

**Interfaces:**
- Consumes: `ScanDraftsService.instance.saveDraft`

- [ ] **Step 1: Simplify Draft Quick-Save Button**
In `scan_listing_screen.dart`, locate the `BouncingButton` that saves the current queue to draft and replace the named dialog logic with an immediate quick-save using the computed name:
```dart
                          BouncingButton(
                            onPressed: () async {
                              HapticFeedback.lightImpact();
                              Navigator.pop(context); // Close bottom sheet
                              setState(() => _isLoading = true);
                              final nextName = _generateNextDraftName();
                              await ScanDraftsService.instance.saveDraft(
                                nextName,
                                _queuedItems,
                                _manualItems,
                              );
                              if (!mounted) return;
                              setState(() {
                                _queuedItems.clear();
                                _manualItems.clear();
                                _activeDraftId = null;
                                _activeDraftName = null;
                                _isDirty = false;
                                _isLoading = false;
                              });
                              await ScanDraftsService.instance.clearActiveSession();
                              if (context.mounted) {
                                AppSnackBar.show(context, message: 'Saved as "$nextName"!');
                              }
                            },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(LucideIcons.folderPlus, size: 18, color: Colors.white),
                                const SizedBox(width: 8),
                                Text(
                                  _activeDraftId != null 
                                      ? 'SAVE AS NEW BATCH' 
                                      : 'SAVE CURRENT QUEUE AS DRAFT ($totalItems)',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
```

- [ ] **Step 2: Clean up unused manual naming functions**
Remove `_saveCurrentQueueAsDraft` method entirely since drafts are now auto-saved directly.

- [ ] **Step 3: Commit**
```bash
git add lib/screens/scan_listing_screen.dart
git commit -m "feat(scan): remove manual naming dialog, enable immediate sequential auto-naming"
```

---

### Task 4: Dirty-State Pop Interception & Dialog

**Files:**
- Modify: `lib/screens/scan_listing_screen.dart`

**Interfaces:**
- Consumes: `ScanDraftsService.instance.updateDraft`, `ScanDraftsService.instance.saveDraft`

- [ ] **Step 1: Declare `_isDirty` State Variable**
At the top of `_ScanListingScreenState`, declare:
```dart
  bool _isDirty = false;
```

- [ ] **Step 2: Update Autosave to mark Dirty**
Modify `_autoSave` to support a `markDirty` parameter:
```dart
  void _autoSave({bool markDirty = true}) {
    if (totalItems == 0) {
      _activeDraftId = null;
      _activeDraftName = null;
    }
    if (markDirty) {
      _isDirty = true;
    }
    ScanDraftsService.instance.saveActiveSession(
      _queuedItems,
      _manualItems,
      activeDraftId: _activeDraftId,
      activeDraftName: _activeDraftName,
    );
  }
```
*Note: Everywhere `_autoSave()` is called, it will default to marking the session dirty, except when loading a draft where we will call `_autoSave(markDirty: false)`.*

- [ ] **Step 3: Reset Dirty State on Load Draft**
Update the draft loading function `_loadDraft` to reset dirty state to `false`:
```dart
  void _loadDraft(Map<String, dynamic> draft) {
    setState(() {
      _queuedItems.clear();
      _queuedItems.addAll((draft['queued_items'] as List?)?.cast<Map<String, dynamic>>() ?? []);
      _manualItems.clear();
      _manualItems.addAll((draft['manual_items'] as List?)?.cast<Map<String, dynamic>>() ?? []);
      _activeDraftId = draft['id'];
      _activeDraftName = draft['name'];
      _isDirty = false;
    });
    _autoSave(markDirty: false);
  }
```

- [ ] **Step 4: Implement Exit Interception Dialog**
Add the exit confirmation alert builder inside the `_ScanListingScreenState` class:
```dart
  Future<bool> _handleExitWarning() async {
    final hasUnsavedSession = _activeDraftId == null && totalItems > 0;
    final hasModifiedDraft = _activeDraftId != null && _isDirty;

    if (!hasUnsavedSession && !hasModifiedDraft) {
      return true; // Safe to exit
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF27272A) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            hasModifiedDraft ? 'Unsaved Changes' : 'Unsaved Queue',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.5),
          ),
          content: Text(
            hasModifiedDraft
                ? 'Would you like to save changes to "${_activeDraftName}" before leaving?'
                : 'Would you like to save this scanning queue as a draft before leaving?',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.black54,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'cancel'),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? Colors.white54 : Colors.black54,
              ),
              child: const Text('CANCEL', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'discard'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.redAccent,
              ),
              child: const Text('DISCARD', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'save'),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
              ),
              child: const Text('SAVE', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        );
      },
    );

    if (result == 'save') {
      setState(() => _isLoading = true);
      if (hasModifiedDraft) {
        await ScanDraftsService.instance.updateDraft(_activeDraftId!, _queuedItems, _manualItems);
      } else {
        final nextName = _generateNextDraftName();
        await ScanDraftsService.instance.saveDraft(nextName, _queuedItems, _manualItems);
      }
      await ScanDraftsService.instance.clearActiveSession();
      setState(() {
        _queuedItems.clear();
        _manualItems.clear();
        _activeDraftId = null;
        _activeDraftName = null;
        _isDirty = false;
        _isLoading = false;
      });
      return true;
    } else if (result == 'discard') {
      await ScanDraftsService.instance.clearActiveSession();
      setState(() {
        _queuedItems.clear();
        _manualItems.clear();
        _activeDraftId = null;
        _activeDraftName = null;
        _isDirty = false;
      });
      return true;
    }

    return false; // Do not exit (Cancel tapped)
  }
```

- [ ] **Step 5: Apply `PopScope` to Scaffold**
Wrap the top-level returned widget in `build()` with `PopScope`:
```dart
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _handleExitWarning();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          ...
```

- [ ] **Step 6: Update Header Back Arrow Action**
Locate the back button arrow `GestureDetector` in the UI (around line 1024) and change `Navigator.pop(context)` to `Navigator.maybePop(context)` so it passes through the same `PopScope` handler:
```dart
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.maybePop(context);
                      },
```

- [ ] **Step 7: Verify all tests pass**
Run: `flutter test`
Expected: ALL PASS

- [ ] **Step 8: Commit**
```bash
git add lib/screens/scan_listing_screen.dart
git commit -m "feat(scan): intercept exits with PopScope and add dirty draft warning modal"
```
