import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/services/discogs_queue_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'premium_paywall_screen.dart';


class SpineOcrScreen extends StatefulWidget {
  const SpineOcrScreen({super.key});

  @override
  State<SpineOcrScreen> createState() => _SpineOcrScreenState();
}

class _SpineOcrScreenState extends State<SpineOcrScreen> {
  bool _isLoading = false;
  String? _errorMessage;
  List<OcrSpineItem> _detectedItems = [];
  StreamSubscription<DiscogsSearchResponse>? _discogsSubscription;

  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _discogsSubscription = DiscogsQueueService.instance.results.listen(_handleDiscogsResult);
  }


  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() {
          _errorMessage = 'No cameras found on this device.';
        });
        return;
      }

      final rearCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        rearCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await _cameraController!.initialize();

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to initialize camera: ${e.toString()}';
        });
      }
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _discogsSubscription?.cancel();
    super.dispose();
  }


  Future<void> _performOcrAnalysis(String imageBase64, {int retryCount = 0}) async {
    try {
      final client = SupabaseService.instance.client;

      // Ensure logged in for RLS
      if (client.auth.currentUser == null) {
        throw Exception('User must be logged in to perform OCR analysis.');
      }

      // Call Deno Edge Function
      final response = await client.functions.invoke(
        'spine-ocr',
        body: {'imageBase64': imageBase64},
      );

      // Handle successful detection
      if (response.status == 200) {
        final Map<String, dynamic> body = response.data as Map<String, dynamic>;
        final List<dynamic> spines = body['spines'] ?? [];

        setState(() {
          _isLoading = false;
          _detectedItems = spines.map((title) {
            final raw = title.toString();
            final parts = raw.split(' - ');
            final artist = parts.isNotEmpty ? parts[0].trim() : 'Unknown Artist';
            final album = parts.length > 1 ? parts[1].trim() : raw.trim();

            final bool isBarcode = RegExp(r'^\d+$').hasMatch(raw) && raw.length >= 8;
            final bool isCatalogNumber = !isBarcode && (
              RegExp(r'^[a-z]{2,4}\s?\d{3,6}$', caseSensitive: false).hasMatch(raw) || 
              RegExp(r'^[a-z0-9]{3,8}-\d{4,6}$', caseSensitive: false).hasMatch(raw) || 
              RegExp(r'^[a-z0-9-]{5,15}$', caseSensitive: false).hasMatch(raw)
            );

            // Queue the appropriate Discogs search query
            if (isBarcode) {
              DiscogsQueueService.instance.searchBarcode(raw);
            } else if (isCatalogNumber) {
              DiscogsQueueService.instance.searchCatalogNumber(raw);
            } else {
              DiscogsQueueService.instance.searchQuery(raw);
            }

            return OcrSpineItem(
              rawTitle: raw,
              displayArtist: artist,
              displayTitle: album,
              isSelected: true,
              priceController: TextEditingController(text: '350.00'), // Default 350 PHP
              isSearchingDiscogs: true,
            );
          }).toList();
        });
      } else {

        throw Exception('Edge function returned status ${response.status}: ${response.data}');
      }
    } catch (e) {
      final client = SupabaseService.instance.client;
      if ((e.toString().contains('401') || e.toString().contains('Invalid token or user session')) && retryCount < 1) {
        // Auto-recover once by signing out and retrying
        try {
          await client.auth.signOut();
        } catch (_) {
          // Ignore errors since token is already invalid
        }
        await _performOcrAnalysis(imageBase64, retryCount: retryCount + 1);
        return;
      }


      setState(() {
        _isLoading = false;
      });

      if (e.toString().contains('402') || e.toString().contains('limit_exceeded')) {
        _showPaywall();
      } else {
        setState(() {
          _errorMessage = 'OCR Analysis Error: ${e.toString()}';
        });
      }
    }
  }

  void _handleDiscogsResult(DiscogsSearchResponse response) {
    if (!mounted) return;

    final searchKey = response.barcode ?? response.catno ?? response.query;
    if (searchKey == null) return;

    setState(() {
      int itemIndex = -1;
      for (int i = 0; i < _detectedItems.length; i++) {
        if (_detectedItems[i].rawTitle == searchKey) {
          itemIndex = i;
          break;
        }
      }

      if (itemIndex != -1) {
        final item = _detectedItems[itemIndex];
        item.isSearchingDiscogs = false;

        if (response.success && response.data != null) {
          final results = response.data!['results'] as List?;
          if (results != null && results.isNotEmpty) {
            final result = results.first as Map;
            final int? discogsId = result['id'] as int?;

            // Check duplicate
            final hasDuplicate = discogsId != null && _detectedItems.any((other) => other != item && other.discogsId == discogsId);
            if (hasDuplicate) {
              _detectedItems.removeAt(itemIndex);
              return;
            }

            final String fullTitle = result['title'] as String? ?? '';
            final parts = fullTitle.split(' - ');
            if (parts.length > 1) {
              item.displayArtist = parts[0].trim();
              item.displayTitle = parts[1].trim();
            } else if (fullTitle.isNotEmpty) {
              item.displayTitle = fullTitle.trim();
            }
            item.coverArtUrl = result['cover_image']?.toString();
            item.discogsId = discogsId;
            item.releaseYear = int.tryParse(result['year']?.toString() ?? '');
            item.genres = List<String>.from(result['genre'] ?? []);
          }
        }
      }
    });
  }

  Future<void> _captureAndAnalyze() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _detectedItems = [];
    });

    try {
      String imageBase64;

      if (_isCameraInitialized && _cameraController != null) {
        // Capture using device camera
        final XFile file = await _cameraController!.takePicture();
        final bytes = await file.readAsBytes();
        imageBase64 = base64Encode(bytes);
      } else {
        // Fallback to dummy base64 if camera is not available/simulated
        imageBase64 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
      }

      await _performOcrAnalysis(imageBase64);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Camera capture failed: ${e.toString()}';
      });
    }
  }

  Future<void> _pickAndAnalyze() async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file == null) return;

      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _detectedItems = [];
      });

      final bytes = await file.readAsBytes();
      final imageBase64 = base64Encode(bytes);

      await _performOcrAnalysis(imageBase64);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gallery pick failed: ${e.toString()}';
      });
    }
  }

  void _showPaywall() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PremiumPaywallScreen()),
    );

    if (result == true) {
      // User upgraded, retry scan
      _captureAndAnalyze();
    }
  }

  Future<void> _bulkPublish() async {
    final selectedItems = _detectedItems.where((item) => item.isSelected).toList();
    if (selectedItems.isEmpty) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final client = SupabaseService.instance.client;
      final sellerId = client.auth.currentUser!.id;

      // Loop and insert each listing into the listings table
      for (final item in selectedItems) {
        final priceCents = (double.parse(item.priceController.text) * 100).toInt();

        await client.from('listings').insert({
          'seller_id': sellerId,
          'title': item.displayTitle,
          'artist': item.displayArtist,
          'media_type': 'CD',
          'release_year': item.releaseYear,
          'genre': item.genres,
          'condition_grade': 'VG+', // Default Goldmine
          'grading_method': 'Visual Grade Only',
          'price_cents': priceCents,
          'quantity': 1,
          'cover_art_url': item.coverArtUrl,
          'discogs_id': item.discogsId,
          'is_sold': false,
        });
      }

      setState(() {
        _isLoading = false;
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully listed ${selectedItems.length} albums!'),
          backgroundColor: Colors.green.shade600,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Bulk list failed: ${e.toString()}';
      });
    }
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI SPINE OCR SCAN'),
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Display Camera Simulator OR Results List
                Expanded(
                  child: _detectedItems.isEmpty
                      ? _buildCameraSimulator(theme)
                      : _buildResultsList(theme),
                ),
                const SizedBox(height: 16),

                // Button Actions
                if (_detectedItems.isEmpty)
                  ElevatedButton(
                    onPressed: _isLoading ? null : _captureAndAnalyze,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('CAPTURE & ANALYZE SPINES'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => _detectedItems = []),
                          child: const Text('RESCAN'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _bulkPublish,
                          child: _isLoading
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Text('BULK LIST SELECTED'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Error Overlay Banner
          if (_errorMessage != null)
            Positioned(
              left: 16,
              right: 16,
              top: 16,
              child: Card(
                color: AppColors.primary,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => setState(() => _errorMessage = null),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCameraSimulator(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(AppTheme.borderRadius),
        border: Border.all(color: AppColors.border, width: 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_isCameraInitialized && _cameraController != null)
            CameraPreview(_cameraController!)
          else
            const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),

          // Shutter Overlay Guides
          Positioned(
            left: 20,
            right: 20,
            top: 60,
            bottom: 60,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.accent, width: 2),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),

          // Button to pick from gallery
          Positioned(
            bottom: 12,
            left: 12,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _pickAndAnalyze,
              icon: const Icon(Icons.photo_library),
              label: const Text('GALLERY'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          const Positioned(
            bottom: 12,
            right: 12,
            child: ContainerLabel(text: 'CAMERA ACTIVE'),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList(ThemeData theme) {
    // Discogs token/headers setup for authenticated network images
    const discogsToken = String.fromEnvironment('DISCOGS_TOKEN');
    final Map<String, String> imageHeaders = {
      if (discogsToken.isNotEmpty) 'Authorization': 'Discogs token=$discogsToken',
      'User-Agent': 'TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'SPINES DETECTED (${_detectedItems.length})',
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            itemCount: _detectedItems.length,
            itemBuilder: (context, index) {
              final item = _detectedItems[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                  child: Row(
                    children: [
                      // Checkbox selection
                      Checkbox(
                        value: item.isSelected,
                        activeColor: AppColors.primary,
                        onChanged: (val) {
                          setState(() {
                            item.isSelected = val ?? false;
                          });
                        },
                      ),
                      const SizedBox(width: 4),

                      // CD Cover Art / Spinner
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.border, width: 1.5),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: item.isSearchingDiscogs
                            ? const Padding(
                                padding: EdgeInsets.all(12.0),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            : item.coverArtUrl != null
                                ? Image.network(
                                    item.coverArtUrl!,
                                    headers: imageHeaders,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => const Icon(
                                      Icons.album,
                                      size: 24,
                                      color: AppColors.foreground,
                                    ),
                                  )
                                : const Icon(
                                    Icons.album,
                                    size: 24,
                                    color: AppColors.foreground,
                                  ),
                      ),
                      const SizedBox(width: 12),

                      // CD details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.displayTitle,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              item.displayArtist,
                              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (item.releaseYear != null)
                              Text(
                                'Year: ${item.releaseYear} | VG+ (Goldmine)',
                                style: const TextStyle(fontSize: 9, color: AppColors.textSecondary),
                              )
                            else
                              const Text(
                                'Condition: VG+ (Goldmine)',
                                style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Editable Price field for bulk list
                      SizedBox(
                        width: 75,
                        child: TextField(
                          controller: item.priceController,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          decoration: const InputDecoration(
                            prefixText: '₱',
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class OcrSpineItem {
  final String rawTitle;
  String displayArtist;
  String displayTitle;
  bool isSelected;
  final TextEditingController priceController;
  
  // Discogs fields
  int? discogsId;
  String? coverArtUrl;
  int? releaseYear;
  List<String> genres;
  bool isSearchingDiscogs;

  OcrSpineItem({
    required this.rawTitle,
    required this.displayArtist,
    required this.displayTitle,
    required this.isSelected,
    required this.priceController,
    this.discogsId,
    this.coverArtUrl,
    this.releaseYear,
    this.genres = const [],
    this.isSearchingDiscogs = false,
  });
}

class ContainerLabel extends StatelessWidget {
  final String text;
  const ContainerLabel({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.white, width: 1),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
