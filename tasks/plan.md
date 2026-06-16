# Plan - Barcode Scanner Controls & Multi-Copy Support

1. **Reposition Camera Controls**:
   - Move the floating controls `Positioned` widget in `scan_listing_screen.dart` from the bottom-right of the viewfinder to the middle-right (`top: 100` or similar), preventing sheet overlap.
2. **Enable Multi-Copy Scanning**:
   - Modify `_submitBarcode` to remove the hard queue-wide duplicate check `_queuedItems.any(...)`.
   - Preserve consecutive 2.0s debouncer logic to protect against accidental rapid double-scans of the same item.
3. **Resolve Scanner Spamming & False Positives**:
   - **Strict Camera Scan Validation**: In `_submitBarcode()`, bypass healing for camera scans, requiring them to pass `isValidBarcodeChecksum` directly.
   - **Double-Frame Consolidation**: Track `_pendingBarcode` and `_pendingCount` in the state. In `MobileScanner(onDetect)`, require the same valid barcode on 2 consecutive frames before submitting it.
