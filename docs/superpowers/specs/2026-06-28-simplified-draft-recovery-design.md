# Design Spec: Simplified Scan Queue Drafts & Exit Recovery Flow

**Date:** 2026-06-28  
**Status:** Approved  
**Topic:** Scan Listing Screen Draft Management and Exit Interception  

---

## 1. Context & Objectives

The current scanning and draft management systems are overdeveloped and introduce cognitive load to the seller by auto-restoring previous sessions directly on the camera view. This design simplifies the MVP by ensuring the scan queue is always empty on opening, while providing robust crash recovery, exit interception for unsaved changes, auto-generated names, and visual previews.

### Goals:
1. **Pristine Entry:** Open the scanner screen to an empty queue by default so sellers start with a clean slate.
2. **Auto-Naming:** Remove the manual naming dialog; instead, auto-generate sequential names like `Draft 1`, `Draft 2`.
3. **Dirty-State Exit Interception:** Intercept navigation (back button and system gestures) when the queue is modified (dirty) to prevent accidental loss.
4. **Visual Previews (Spotify-Style Collage):** Replace the generic folder icon in the Drafts list with a dynamic collage of the 4 most recently scanned items (using cover art or custom images).
5. **Robust Crash Recovery:** Automatically migrate any interrupted background active session into a `Recovered Session` draft on app startup, preserving progress without cluttering the scanner UI.

---

## 2. Architecture & Data Flow

### A. Crash Recovery Migration on Initial Init
```mermaid
sequenceDiagram
    participant App as Flutter Client
    participant Hive as Hive Storage (active_session)
    participant Drafts as Hive Storage (saved_drafts)
    
    App->>Hive: loadActiveSession()
    alt active_session is NOT empty
        App->>App: Generate name "Recovered Session - DateTime"
        App->>Drafts: saveDraft(name, queued, manual)
        App->>Hive: clearActiveSession()
    end
    App->>App: Open Scanner with empty queue
```

### B. Exit Interception Flow
```mermaid
graph TD
    A[User triggers Exit/Pop] --> B{Queue Modified / Dirty?}
    B -- No --> C[Exit Screen]
    B -- Yes --> D{Is a Draft Loaded?}
    
    D -- Yes --> E["Show Alert: Save changes to Draft?"]
    E --> E1["Save (Update loaded draft) -> Exit"]
    E --> E2["Discard changes -> Exit"]
    E --> E3["Cancel -> Stay"]
    
    D -- No --> F["Show Alert: Save queue as draft?"]
    F --> F1["Save as Draft (Auto-named Draft N) -> Exit"]
    F --> F2["Discard -> Exit"]
    F --> F3["Cancel -> Stay"]
```

---

## 3. Detailed Component Designs

### A. Spotify-Style Collage Previews (`_buildDraftPreviewCollage`)
Instead of a static icon, the draft thumbnail will dynamically construct a 2x2 collage or split grid of up to the 4 latest scanned items.
* **1 item:** Render full square.
* **2 items:** Side-by-side split (`Row`).
* **3 items:** 1 vertical split on left, 2 stacked square splits on the right (`Row` + `Column`).
* **4+ items:** 2x2 grid (`Column` of `Row`s).
* **Placeholder:** Fall back to a grey container with a Lucide CD (`LucideIcons.disc`) or Music Note (`LucideIcons.music`) icon. Discogs URLs must fetch using `SupabaseService.instance.authHeaders`.

### B. Auto-Generated Naming Logic
To find the next available sequential draft name:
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

### C. Dirty-State Tracking
A boolean `_isDirty` tracks modifications:
* **Initialized** to `false` when entering, loading a draft, or successfully saving/updating a draft.
* **Flipped** to `true` inside `_autoSave` whenever items are added, modified, split, or deleted.

---

## 4. Testing & Verification Plan

1. **Clean Entry Test:** Verify entering the scan page always shows an empty queue, even if the app was exited with items in the queue (since they should have migrated to drafts).
2. **Auto-Naming Test:** Save multiple drafts and confirm they are named sequentially: `Draft 1`, `Draft 2`, etc.
3. **Collage Preview Test:** Scans items, saves drafts with 1, 2, 3, and 4 items, and visually checks that collage layouts render correctly with appropriate icons/images.
4. **Dirty Exit Warning Test:**
   * Load draft -> edit item -> exit -> alert triggers.
   * Load draft -> do not edit -> exit -> closes immediately.
   * Start clean -> scan 1 item -> exit -> alert triggers.
5. **Crash Migration Test:** Simulate a crash by manually putting an active session in Hive, restarting the app, and verifying the scanner opens empty and a new `Recovered Session` draft appears.
