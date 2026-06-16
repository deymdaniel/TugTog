# Todo Checklist - Barcode Scanner Controls & Multi-Copy Support

- [x] Step 1: Reposition Torch & Zoom floating overlay buttons in `scan_listing_screen.dart` to prevent overlap with the minimized bottom sheet
- [x] Step 2: Remove queue-wide duplicate barcode check in `_submitBarcode` to allow multiple copies of the same album
- [x] Step 3: Implement strict direct validation for camera scans in `_submitBarcode` (no healing)
- [x] Step 4: Implement 2-frame agreement buffer in `onDetect` before registering scans
- [x] Step 5: Run `flutter analyze` to verify compilation and verify changes manually
