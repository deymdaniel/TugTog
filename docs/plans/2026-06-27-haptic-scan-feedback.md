# Barcode Scanner Haptic Feedback Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Transition the barcode scanner scan confirmation from audio beep to pure haptic feedback, removing the audio assets and `soundpool` dependency.

**Architecture:** We will clean up the `soundpool` dependency from `pubspec.yaml`, delete the sound files, remove soundpool imports and variables from the scan screen, and invoke `HapticFeedback.mediumImpact()` upon successful scans.

**Tech Stack:** Flutter (Dart), HapticFeedback.

## Global Constraints
- Avoid introducing any unused imports or variables.
- Maintain existing barcode scanning debouncer (2.0s duplicate lock) and green visual reticle confirmation.

---

### Task 1: Dependency & Audio Asset Cleanup

**Files:**
- Modify: [pubspec.yaml](file:///Users/danielbiacan/Desktop/TugTog/pubspec.yaml)
- Delete: `assets/sounds/beep.wav`

**Interfaces:**
- Consumes: None
- Produces: Cleaned project dependencies without `soundpool` and audio files

- [ ] **Step 1: Edit `pubspec.yaml` to remove `soundpool` and assets entry**
  Remove the `soundpool: ^2.3.0` dependency under `dependencies` and the `assets/sounds/` folder under `flutter -> assets`.
- [ ] **Step 2: Delete `assets/sounds/beep.wav`**
  Remove the file `assets/sounds/beep.wav` from the filesystem.
- [ ] **Step 3: Run `flutter pub get`**
  Run `flutter pub get` to clean up and synchronize the package dependencies.
  Run command: `flutter pub get`
  Expected output: Process finishes with code 0.
- [ ] **Step 4: Commit changes**
  Run: `git add pubspec.yaml assets/sounds/beep.wav && git commit -m "chore: remove soundpool package and beep sound asset"`

---

### Task 2: Update Scanner Logic to Use Haptic Feedback

**Files:**
- Modify: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart)

**Interfaces:**
- Consumes: Scanner workflow and framework imports
- Produces: Updated scan screen that vibrates instead of playing beep sound

- [ ] **Step 1: Remove soundpool import**
  Remove `import 'package:soundpool/soundpool.dart';` from `lib/screens/scan_listing_screen.dart:9`.
- [ ] **Step 2: Remove soundpool state variables**
  Remove the state variables `_soundpool` and `_beepSoundId` defined around lines 51-52.
- [ ] **Step 3: Remove soundpool init and release logic**
  Remove the private method `_initSound()` and its call inside `initState()`. Also remove `_soundpool?.release()` from `dispose()`.
- [ ] **Step 4: Replace sound playback with haptic feedback**
  In the success callback (where `_soundpool?.play(_beepSoundId!)` was called around line 687), replace it with:
  ```dart
  HapticFeedback.mediumImpact();
  ```
- [ ] **Step 5: Verify building and check analyzer**
  Run `flutter analyze` to ensure there are no compilation errors or unused/broken references.
  Run command: `flutter analyze`
  Expected output: No issues found.
- [ ] **Step 6: Commit changes**
  Run: `git add lib/screens/scan_listing_screen.dart && git commit -m "feat: replace scan beep audio with haptic feedback"`
