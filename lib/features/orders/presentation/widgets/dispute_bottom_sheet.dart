import 'dart:io';
import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:video_compress/video_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DisputeBottomSheet extends StatefulWidget {
  final String orderId;

  const DisputeBottomSheet({super.key, required this.orderId});

  @override
  State<DisputeBottomSheet> createState() => _DisputeBottomSheetState();
}

class _DisputeBottomSheetState extends State<DisputeBottomSheet> {
  final _reasonController = TextEditingController();
  File? _videoFile;
  bool _isCompressing = false;
  bool _isSubmitting = false;
  double _uploadProgress = 0.0;
  String _statusText = '';
  Subscription? _compressionSubscription;

  @override
  void initState() {
    super.initState();
    _compressionSubscription = VideoCompress.compressProgress$.subscribe((
      progress,
    ) {
      if (mounted) {
        setState(() {
          _uploadProgress = progress / 100.0;
        });
      }
    });
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _compressionSubscription?.unsubscribe();
    VideoCompress.cancelCompression();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 15),
    );

    if (pickedFile != null) {
      setState(() {
        _videoFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _recordVideo() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickVideo(
      source: ImageSource.camera,
      maxDuration: const Duration(seconds: 15),
    );

    if (pickedFile != null) {
      setState(() {
        _videoFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _submitDispute() async {
    if (_reasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe the issue.')),
      );
      return;
    }

    if (_videoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload an evidence video.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _isCompressing = true;
      _statusText = 'Compressing video...';
    });

    try {
      // 1. Compress Video
      final info = await VideoCompress.compressVideo(
        _videoFile!.path,
        quality: VideoQuality
            .LowQuality, // Equivalent to low/480p suitable for small uploads
        deleteOrigin: false,
        includeAudio: true,
      );

      if (info == null || info.file == null) {
        throw Exception('Failed to compress video');
      }

      setState(() {
        _isCompressing = false;
        _statusText = 'Uploading evidence...';
      });

      final client = SupabaseService.instance.client;
      final userId = client.auth.currentUser!.id;
      final fileExt = info.file!.path.split('.').last;
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.$fileExt';
      final filePath = '${widget.orderId}/$fileName';

      // 2. Upload to Storage Bucket 'disputes'
      await client.storage
          .from('disputes')
          .upload(
            filePath,
            info.file!,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
          );

      final videoUrl = client.storage.from('disputes').getPublicUrl(filePath);

      setState(() {
        _statusText = 'Submitting dispute...';
      });

      // 3. Insert Dispute Record
      await client.from('disputes').insert({
        'order_id': widget.orderId,
        'reporter_id': userId,
        'reason': _reasonController.text.trim(),
        'video_proof_url': videoUrl,
        'status': 'pending',
      });

      // 4. Update Order Status
      await client
          .from('orders')
          .update({
            'status': 'disputed',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', widget.orderId);

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mq = MediaQuery.of(context);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
        child: Container(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: mq.viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF18181B).withValues(alpha: 0.8)
                : const Color(0xFFFAFAFA).withValues(alpha: 0.9),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white24 : Colors.black12,
                width: 1,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Row(
                children: [
                  Icon(LucideIcons.shieldAlert, color: Colors.red),
                  SizedBox(width: 8),
                  Text(
                    'File a Dispute',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Please describe the issue and upload a single, continuous video showing the unboxing or the defect. Max length is 15 seconds.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 24),

              // Reason Input
              TextFormField(
                controller: _reasonController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'REASON FOR DISPUTE',
                  alignLabelWithHint: true,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white70 : Colors.black87,
                    fontSize: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: isDark ? Colors.white30 : Colors.black26,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: isDark ? Colors.white24 : Colors.black12,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Video Picker Area
              if (_videoFile != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF27272A) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? Colors.white24 : Colors.black12,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.video, color: Colors.green),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Video Evidence Attached',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                setState(() {
                                  _videoFile = null;
                                });
                              },
                        icon: const Icon(LucideIcons.x, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: BouncingButton(
                        onPressed: _pickVideo,
                        backgroundColor: isDark
                            ? const Color(0xFF27272A)
                            : Colors.white,
                        border: Border.all(
                          color: isDark ? Colors.white24 : Colors.black12,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        borderRadius: 16,
                        child: const Column(
                          children: [
                            Icon(
                              LucideIcons.image,
                              size: 24,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Gallery',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: BouncingButton(
                        onPressed: _recordVideo,
                        backgroundColor: isDark
                            ? const Color(0xFF27272A)
                            : Colors.white,
                        border: Border.all(
                          color: isDark ? Colors.white24 : Colors.black12,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        borderRadius: 16,
                        child: const Column(
                          children: [
                            Icon(
                              LucideIcons.camera,
                              size: 24,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Record',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 32),

              // Submit Button
              if (_isSubmitting)
                Column(
                  children: [
                    Text(
                      _statusText,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_isCompressing)
                      LinearProgressIndicator(
                        value: _uploadProgress,
                        backgroundColor: isDark
                            ? Colors.white12
                            : Colors.black12,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.red,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      )
                    else
                      const CircularProgressIndicator(color: Colors.red),
                  ],
                )
              else
                BouncingButton(
                  onPressed: _submitDispute,
                  backgroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  borderRadius: 16,
                  child: const Text(
                    'SUBMIT DISPUTE',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
