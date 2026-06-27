# Scanner Page Layout & Quantity Count Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Modify the scanned queue item card to relocate the Split button to the far right, remove the redundant "visual/tested" grading method text, and update all queue headers and list buttons to show the sum of item quantities rather than card count.

**Architecture:** 
1. Modify `lib/widgets/queue_item_card.dart` to remove the compact grading method text from the metadata `Wrap` and move the `Split` button out of the wrap to the right side of the card.
2. Modify `lib/screens/scan_listing_screen.dart` to define getters for total quantities and update queue list headers and the primary "List N Items" button to render these totals.
3. Update `test/listing_quantity_test.dart` to write tests for the queue quantity summation logic.

**Tech Stack:** Flutter, Dart, Lucide Icons, Gotrue/Supabase (Client-Side)

## Global Constraints
- Target platform: mac/iOS/Android
- Corner radius and layout spacing conform to `DESIGN.md` (e.g. concentric radii, minimum touch target size of 44pt).

---

### Task 1: Update Queue Card Layout and Remove Grading Text

**Files:**
- Modify: `lib/widgets/queue_item_card.dart`
- Test: `test/widget_test.dart`

**Interfaces:**
- Consumes: `widget.item`, `widget.onSplit`, `widget.isPro`
- Produces: Updated card UI layout without inline grading method text and with the Split button repositioned on the right side next to the chevron.

- [ ] **Step 1: Locate and remove the grading method text display from the Wrap widget**
  Modify [queue_item_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/queue_item_card.dart#L360-L368):
  Remove:
  ```dart
  if (widget.item['grading_method'] != null)
    Text(
      compactMethod,
      style: const TextStyle(
        fontSize: 12,
        color: AppColors.textSecondary,
      ),
    ),
  ```

- [ ] **Step 2: Remove the Split chip from the metadata Wrap**
  Modify [queue_item_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/queue_item_card.dart#L370-L405):
  Remove the conditional `GestureDetector` that renders the split chip inside the metadata `Wrap`.

- [ ] **Step 3: Insert the Split button on the far right side of the card next to the chevron**
  Modify [queue_item_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/queue_item_card.dart#L412-L420):
  Find the trailing widgets check:
  ```dart
  if (!widget.isSelectionMode)
    const Padding(
      padding: EdgeInsets.only(left: 8),
      child: Icon(
        LucideIcons.chevronRight,
        size: 20,
        color: AppColors.textSecondary,
      ),
    ),
  ```
  Replace it with:
  ```dart
  if (widget.isPro && quantity > 1 && widget.onSplit != null)
    Padding(
      padding: const EdgeInsets.only(left: 8),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onSplit!();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: primaryColor.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.scissors,
                size: 12,
                color: primaryColor,
              ),
              const SizedBox(width: 4),
              Text(
                'Split',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  if (!widget.isSelectionMode)
    const Padding(
      padding: EdgeInsets.only(left: 8),
      child: Icon(
        LucideIcons.chevronRight,
        size: 20,
        color: AppColors.textSecondary,
      ),
    ),
  ```

- [ ] **Step 4: Verify compilation succeeds**
  Run: `flutter analyze`
  Expected: No analysis errors or warnings in `lib/widgets/queue_item_card.dart`.

- [ ] **Step 5: Commit changes**
  ```bash
  git add lib/widgets/queue_item_card.dart
  git commit -m "feat: reposition split button to right and remove grading text on queue card"
  ```

---

### Task 2: Implement Quantity Calculations and Update Scanner Page Views

**Files:**
- Modify: `lib/screens/scan_listing_screen.dart`
- Modify: `test/listing_quantity_test.dart`

**Interfaces:**
- Consumes: `_queuedItems`, `_manualItems`
- Produces: Updated counters for total copy quantities in the scanner lists, headers, and the list submission button.

- [ ] **Step 1: Write a failing unit test in test/listing_quantity_test.dart for the sum calculation logic**
  Add the following test at the end of the group in [listing_quantity_test.dart](file:///Users/danielbiacan/Desktop/TugTog/test/listing_quantity_test.dart):
  ```dart
  test('calculates correct total quantity sum across queue items', () {
    final queuedItems = [
      {'quantity': 3},
      {'quantity': 1},
      {'quantity': null}, // should fallback to 1
    ];
    final manualItems = [
      {'quantity': 2},
    ];

    int sumQuantities(List<Map<String, dynamic>> list) {
      return list.fold<int>(0, (sum, item) => sum + (item['quantity'] as int? ?? 1));
    }

    final total = sumQuantities(queuedItems) + sumQuantities(manualItems);
    expect(total, equals(7));
  });
  ```

- [ ] **Step 2: Run test to verify it passes**
  Run: `flutter test test/listing_quantity_test.dart`
  Expected: All tests in `listing_quantity_test.dart` pass.

- [ ] **Step 3: Define quantity helper getters in scan_listing_screen.dart**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart):
  Under `int get totalItems => ...` add:
  ```dart
  int get totalQueuedQuantity =>
      _queuedItems.fold<int>(0, (sum, item) => sum + (item['quantity'] as int? ?? 1));

  int get totalManualQuantity =>
      _manualItems.fold<int>(0, (sum, item) => sum + (item['quantity'] as int? ?? 1));

  int get totalQuantity => totalQueuedQuantity + totalManualQuantity;
  ```

- [ ] **Step 4: Update the Scanned Queue header counter**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart#L1291-L1299):
  Replace:
  ```dart
  if (_queuedItems.isNotEmpty)
    Text(
      '${_queuedItems.length} items',
      style: TextStyle(
  ```
  With:
  ```dart
  if (_queuedItems.isNotEmpty)
    Text(
      '$totalQueuedQuantity items',
      style: TextStyle(
  ```

- [ ] **Step 5: Update the Manually Added Queue header counter**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart#L1457-L1465):
  Replace:
  ```dart
  if (_manualItems.isNotEmpty)
    Text(
      '${_manualItems.length} items',
      style: TextStyle(
  ```
  With:
  ```dart
  if (_manualItems.isNotEmpty)
    Text(
      '$totalManualQuantity items',
      style: TextStyle(
  ```

- [ ] **Step 6: Update the main List Button label count**
  Modify [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart#L1702-L1706):
  Replace:
  ```dart
  Text(
    'List $totalItems Items',
    style: const TextStyle(
        fontSize: 16, fontWeight: FontWeight.bold),
  ),
  ```
  With:
  ```dart
  Text(
    'List $totalQuantity Items',
    style: const TextStyle(
        fontSize: 16, fontWeight: FontWeight.bold),
  ),
  ```

- [ ] **Step 7: Verify all project tests pass and compiler runs cleanly**
  Run: `flutter analyze`
  Run: `flutter test`
  Expected: Compilation warning-free, all target tests pass.

- [ ] **Step 8: Update knowledge graph**
  Run: `graphify update .`

- [ ] **Step 9: Commit changes**
  ```bash
  git add lib/screens/scan_listing_screen.dart test/listing_quantity_test.dart
  git commit -m "feat: display total copy quantity on headers and submission button"
  ```
