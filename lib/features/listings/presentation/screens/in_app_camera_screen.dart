import 'dart:io';
import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;
import 'package:dotted_border/dotted_border.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';

// Background isolate function for cropping to perfectly match the 1:1 preview
Future<String> _processImageCrop(List<String> args) async {
  final sourcePath = args[0];
  final tempDirPath = args[1];

  final bytes = await File(sourcePath).readAsBytes();
  final original = img.decodeImage(bytes);
  if (original == null) throw Exception('Failed to decode image');

  final size = math.min(original.width, original.height);
  final x = (original.width - size) ~/ 2;
  final y = (original.height - size) ~/ 2;

  final cropped = img.copyCrop(original, x: x, y: y, width: size, height: size);

  // Compress to protect storage
  final jpegBytes = img.encodeJpg(cropped, quality: 70);

  final timestamp = DateTime.now().millisecondsSinceEpoch;
  final outPath = '$tempDirPath/cropped_$timestamp.jpg';

  await File(outPath).writeAsBytes(jpegBytes);

  return outPath;
}

class InAppCameraScreen extends StatefulWidget {
  final int maxPhotos;

  const InAppCameraScreen({super.key, required this.maxPhotos});

  @override
  State<InAppCameraScreen> createState() => _InAppCameraScreenState();
}

class _InAppCameraScreenState extends State<InAppCameraScreen> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isInit = false;
  final List<XFile> _capturedImages = [];
  bool _isProcessing = false;
  FlashMode _flashMode = FlashMode.off;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    _cameras = await availableCameras();
    if (_cameras != null && _cameras!.isNotEmpty) {
      final backCamera = _cameras!.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );
      _controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await _controller!.initialize();
      if (mounted) setState(() => _isInit = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    if (_controller == null ||
        !_controller!.value.isInitialized ||
        _isProcessing) {
      return;
    }
    if (_capturedImages.length >= widget.maxPhotos) return;

    setState(() => _isProcessing = true);

    try {
      final rawPhoto = await _controller!.takePicture();

      // Get the temp directory on the main UI thread (Isolates cannot use platform channels by default)
      final tempDir = await getTemporaryDirectory();

      // Offload massive image processing to background isolate to prevent UI stutter
      final processedPath = await compute(_processImageCrop, [
        rawPhoto.path,
        tempDir.path,
      ]);

      if (mounted) {
        setState(() {
          _capturedImages.add(XFile(processedPath));
        });
        HapticFeedback.mediumImpact();
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _capturedImages.removeAt(index);
    });
  }

  Future<void> _toggleFlash() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    final nextMode = _flashMode == FlashMode.off
        ? FlashMode.torch
        : FlashMode.off;
    try {
      await _controller!.setFlashMode(nextMode);
      HapticFeedback.selectionClick();
      if (mounted) {
        setState(() => _flashMode = nextMode);
      }
    } catch (e) {
      debugPrint('Error toggling flash: $e');
    }
  }

  Widget _buildGlassButton(
    IconData icon,
    VoidCallback onTap, {
    required String semanticLabel,
  }) {
    final highContrast = MediaQuery.highContrastOf(context);
    final buttonContainer = Container(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highContrast
            ? const Color(0xFF18181B)
            : Colors.white.withValues(alpha: 0.1),
        shape: BoxShape.circle,
        border: Border.all(
          color: highContrast
              ? Colors.white
              : Colors.white.withValues(alpha: 0.2),
        ),
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );

    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipOval(
          child: highContrast
              ? buttonContainer
              : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: buttonContainer,
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInit || _controller == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          children: [
            // Custom Glassy Header
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 12.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildGlassButton(
                    Icons.arrow_back_ios_new_rounded,
                    () => Navigator.pop(context, <XFile>[]),
                    semanticLabel: 'Close camera',
                  ),
                  _buildGlassButton(
                    _flashMode == FlashMode.torch
                        ? LucideIcons.zap
                        : LucideIcons.zapOff,
                    _toggleFlash,
                    semanticLabel: 'Toggle flash',
                  ),
                ],
              ),
            ),

            // 1:1 Viewfinder Mask with Premium Padding and Borders
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 8.0,
                ),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 2,
                          strokeAlign: BorderSide.strokeAlignOutside,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 30,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          // Inverse dimension to maintain aspect ratio safely
                          width: _controller!.value.previewSize?.height ?? 100,
                          height: _controller!.value.previewSize?.width ?? 100,
                          child: CameraPreview(_controller!),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Thumbnails Dock
            Container(
              height: 100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(widget.maxPhotos, (index) {
                  final hasImage = index < _capturedImages.length;

                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    width: 60,
                    height: 60,
                    child: hasImage
                        ? Stack(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.primary,
                                    width: 2,
                                  ),
                                  image: DecorationImage(
                                    image: FileImage(
                                      File(_capturedImages[index].path),
                                    ),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Semantics(
                                  button: true,
                                  label: 'Remove captured photo',
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _removePhoto(index),
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Align(
                                        alignment: Alignment.topRight,
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Container(
                                            width: 24,
                                            height: 24,
                                            decoration: const BoxDecoration(
                                              color: Colors.redAccent,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.close,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : DottedBorder(
                            options: RoundedRectDottedBorderOptions(
                              radius: const Radius.circular(12),
                              color: Colors.white.withValues(alpha: 0.2),
                              strokeWidth: 2,
                              dashPattern: const [6, 4],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.add_photo_alternate,
                                color: Colors.white24,
                                size: 24,
                              ),
                            ),
                          ),
                  );
                }),
              ),
            ),

            // Shutter Area
            Container(
              height: 140,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Center: Shutter Button or Done Button
                  _capturedImages.length >= widget.maxPhotos
                      ? Semantics(
                          button: true,
                          label: 'Confirm photos',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                Navigator.pop(context, _capturedImages),
                            child: ClipOval(
                              child: MediaQuery.highContrastOf(context)
                                  ? Container(
                                      padding: const EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF18181B),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.primary,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        LucideIcons.check,
                                        color: AppColors.primary,
                                        size: 40,
                                      ),
                                    )
                                  : BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: 10,
                                        sigmaY: 10,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(24),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.2,
                                          ),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.primary.withValues(
                                              alpha: 0.5,
                                            ),
                                            width: 2,
                                          ),
                                        ),
                                        child: const Icon(
                                          LucideIcons.check,
                                          color: AppColors.primary,
                                          size: 40,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        )
                      : Semantics(
                          button: true,
                          label: 'Take photo',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _takePhoto,
                            child: Container(
                              width: 84,
                              height: 84,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.1),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  width: 4,
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: _isProcessing
                                        ? Colors.white30
                                        : Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      if (!_isProcessing)
                                        BoxShadow(
                                          color: Colors.white.withValues(
                                            alpha: 0.3,
                                          ),
                                          blurRadius: 15,
                                          spreadRadius: 2,
                                        ),
                                    ],
                                  ),
                                  child: _isProcessing
                                      ? const CircularProgressIndicator(
                                          color: AppColors.primary,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),

                  // Right: Early Done Button (if has images but not maxed)
                  if (_capturedImages.isNotEmpty &&
                      _capturedImages.length < widget.maxPhotos)
                    Positioned(
                      right: 0,
                      child: Semantics(
                        button: true,
                        label: 'Confirm photos',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.pop(context, _capturedImages),
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.4),
                              ),
                            ),
                            child: const Text(
                              'DONE',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
