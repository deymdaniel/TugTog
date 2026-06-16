# Todo Checklist - Barcode Scanner perfection

- [x] Step 1: Add `soundpool` dependency to `pubspec.yaml`
- [x] Step 2: Generate `assets/sounds/beep.wav` via python and register it in `pubspec.yaml`
- [x] Step 3: Implement instant audio feedback (soundpool) and crispy visual flash overlay in `scan_listing_screen.dart`
- [x] Step 4: Constrain scanner search area (`scanWindow`) to center box to prevent mis-scans
- [x] Step 5: Implement smart debouncing (block identical barcode for 2s, scan different barcodes instantly)
- [x] Step 6: Add torch and 1x/2x zoom overlay buttons on camera feed
- [x] Step 7: Verify functionality (compilation, scan window restriction, and fast swipe/debounce)
