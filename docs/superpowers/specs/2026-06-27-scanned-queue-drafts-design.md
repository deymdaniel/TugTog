# Scanned Queue Drafts Design Spec

## 1. Overview
This specification details the design of a local-first **Hybrid Batch Draft System** on the scan listing page. It enables sellers to preserve scanned item queues across app restarts, manage multiple draft batches (e.g. by genre or physical crates), and safely persist custom draft images.

## 2. User Experience & Flows

### 2.1. Active Session Auto-Save
- The active scanning queue (`_queuedItems` and `_manualItems`) is silently auto-saved to a designated local database slot (`"active_session"`) whenever items are scanned, edited, or deleted.
- When opening the scan screen, if an active session exists, the app restores it automatically.
- Publishing listings successfully clears the active session.

### 2.2. Draft Management (Folder Menu)
- **Folder Button:** A new folder button (`LucideIcons.folderClosed`) is placed on the top-right header adjacent to the settings button.
- **Drafts Bottom Sheet:** Tapping the folder opens a modal bottom sheet showing:
  - A list of saved drafts with their names (e.g., `Indie Batch - Jun 27, 23:59`), item counts, and timestamps.
  - A button to **Save Current Queue as Draft**.
- **Save Flow:** When saving:
  - Pre-populate a name input field with a smart timestamp default (e.g. `Batch - Jun 28, 12:00 AM`).
  - Upon submission, copy any custom images in the queue from the temporary directory to the persistent app documents folder (`/app_doc/draft_images/`) to prevent the OS from pruning them.
- **Load Flow:** Tapping a draft in the list loads it.
  - If the active queue is not empty, prompt the user with a dialog: *"Would you like to Merge this draft into your current queue, or Overwrite it? (Unsaved active items will be lost)*"
  - If the loaded draft is older than 14 days, show a soft warning: *"Note: This draft was saved over 14 days ago. Please double-check pricing and condition details."*
- **Delete Flow:** Tap a trash icon or swipe-to-delete to delete drafts.

## 3. Architecture & Data Structures

### 3.1. Draft Data Schema
Stored in a Hive box named `'scan_drafts'`:
```dart
class ScanDraft {
  final String id; // UUID or unique timestamp key
  final String name; // Custom or default timestamp name
  final List<Map<String, dynamic>> queuedItems;
  final List<Map<String, dynamic>> manualItems;
  final DateTime updatedAt;
}
```
For serialization simplicity, drafts will be saved as JSON-compatible maps:
```json
{
  "id": "draft_1719504000",
  "name": "Metal CDs Batch",
  "queued_items": [...],
  "manual_items": [...],
  "updated_at": "2026-06-27T23:59:00.000Z"
}
```

### 3.2. Stable Image Persistence
When saving a draft, any file paths in `custom_image` or `custom_images` that reside in the OS temporary directory are copied to:
`[Application Documents Directory]/draft_images/[filename].jpg`

## 4. Open Questions
*None. All design questions have been resolved.*

## 5. Verification Plan

### Automated Tests
- Unit tests verifying:
  - Saving and loading the `"active_session"`.
  - Creating, retrieving, and deleting named drafts.
  - Correct merge and overwrite logic.

### Manual Verification
1. Verify the drafts icon appears in the header.
2. Scan 2 items, close the page, reopen, and verify the items are automatically restored.
3. Save the queue as a draft named "Test Batch". Clear the active queue and load "Test Batch" to verify items load correctly.
4. Scan new items, load "Test Batch", select "Merge", and verify both sets of items are present.
