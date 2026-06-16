# Plan - Barcode Scanner Upgrades

1. **Setup Dependencies**: Add `soundpool` to `pubspec.yaml` and run `flutter pub get`.
2. **Beep Audio Generation**: Run a Python script to write a 1800Hz 80ms beep wave file to `assets/sounds/beep.wav` and register it in `pubspec.yaml`.
3. **Core Scan UI and Controller Upgrades**:
   - Limit `MobileScanner` using `scanWindow: scanBoxRect`.
   - Speed up raw detection in controller: `detectionSpeed: DetectionSpeed.normal` and `detectionTimeoutMs: 150`.
   - Implement `_isFlashing` screen overlay for visual scan feedback.
   - Implement smart debouncer: block same barcode for 2.0s, allow different barcodes instantly.
4. **Flashlight and Zoom Overlays**:
   - Add floating controls on the viewfinder.
   - Wire up `toggleTorch()` and `setZoomScale()`.
