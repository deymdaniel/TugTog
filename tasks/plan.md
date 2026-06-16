# Plan - Barcode Scanner Controls & Multi-Copy Support

1. **Reposition Camera Controls**:
   - Move the floating controls `Positioned` widget in `scan_listing_screen.dart` from the bottom-right of the viewfinder to the middle-right (`top: 100` or similar), preventing sheet overlap.
2. **Enable Multi-Copy Scanning**:
   - Modify `_submitBarcode` to remove the hard queue-wide duplicate check `_queuedItems.any(...)`.
   - Preserve the consecutive 2.0s debouncer logic to protect against accidental rapid double-scans of the same item.
