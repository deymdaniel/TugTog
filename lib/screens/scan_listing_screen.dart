import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:tugtog/services/discogs_queue_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'listing_form_screen.dart';
import 'spine_ocr_screen.dart';

class ScanListingScreen extends StatefulWidget {
  const ScanListingScreen({super.key});

  @override
  State<ScanListingScreen> createState() => _ScanListingScreenState();
}

class _ScanListingScreenState extends State<ScanListingScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _manualController = TextEditingController();
  StreamSubscription<DiscogsSearchResponse>? _resultsSubscription;

  bool _isLoading = false;
  String? _loadingStatus;
  String? _errorMessage;
  String? _lastScannedBarcode;

  @override
  void initState() {
    super.initState();
    // Start listening to the background Discogs Queue results
    _resultsSubscription = DiscogsQueueService.instance.results.listen(_handleSearchResult);
  }

  @override
  void dispose() {
    _resultsSubscription?.cancel();
    _scannerController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _handleSearchResult(DiscogsSearchResponse response) {
    // Only handle response if it matches the last barcode we sent
    if (response.barcode == null || response.barcode != _lastScannedBarcode) return;

    setState(() {
      _isLoading = false;
      _loadingStatus = null;
    });

    if (response.success && response.data != null) {
      // Re-enable camera scanning in case they navigate back
      _scannerController.start();

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ListingFormScreen(
            barcode: response.barcode!,
            discogsData: response.data!,
          ),
        ),
      );
    } else {
      setState(() {
        _errorMessage = response.errorMessage ?? 'No album found on Discogs for this barcode.';
      });
      // Re-enable scanner to allow rescanning
      _scannerController.start();
    }
  }

  void _submitBarcode(String barcode) {
    if (barcode.trim().isEmpty) return;

    setState(() {
      _isLoading = true;
      _loadingStatus = 'Queueing lookup for barcode $barcode...';
      _errorMessage = null;
      _lastScannedBarcode = barcode;
    });

    // Pause scanner during lookup
    _scannerController.stop();

    // Send to background queue isolate (automatically throttled to 1.5s intervals)
    DiscogsQueueService.instance.searchBarcode(barcode);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SCAN ALBUM BARCODE'),
        actions: [
          IconButton(
            icon: const Icon(Icons.camera_alt),
            tooltip: 'AI Spine OCR Scan',
            onPressed: () {
              _scannerController.stop();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SpineOcrScreen()),
              ).then((_) => _scannerController.start());
            },
          ),
          IconButton(
            icon: const Icon(Icons.flash_on),
            tooltip: 'Toggle Flash',
            onPressed: () => _scannerController.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Scanner Camera Viewport
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                      border: Border.all(color: AppColors.border, width: 3),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        MobileScanner(
                          controller: _scannerController,
                          onDetect: (capture) {
                            if (_isLoading) return;
                            final List<Barcode> barcodes = capture.barcodes;
                            for (final barcode in barcodes) {
                              if (barcode.rawValue != null) {
                                _submitBarcode(barcode.rawValue!);
                                break;
                              }
                            }
                          },
                        ),
                        // Scanner Overlay Target Frame
                        Center(
                          child: Container(
                            width: 250,
                            height: 120,
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.primary, width: 4),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const Positioned(
                          top: 12,
                          left: 12,
                          child: ContainerLabel(text: 'ML KIT ACTIVE'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Manual Input Panel
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      top: BorderSide(color: AppColors.border, width: AppTheme.borderWidth),
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'OR ENTER BARCODE MANUALLY',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _manualController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Barcode Number',
                            hintText: 'e.g., 602557123456',
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            if (_manualController.text.isNotEmpty) {
                              _submitBarcode(_manualController.text);
                            }
                          },
                          child: const Text('SEARCH BARCODE'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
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
                        onPressed: () {
                          setState(() {
                            _errorMessage = null;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Loading Overlay Modal
          if (_isLoading)
            Container(
              color: Colors.black54,
              child: Center(
                child: Card(
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 20),
                        Text(
                          'DISCOGS QUEUE RUNNING',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _loadingStatus ?? 'Searching...',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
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
