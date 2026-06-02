import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:tugtog/services/discogs_queue_service.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/models/scan_defaults.dart';
import 'package:tugtog/widgets/scan_defaults_configurator.dart';
import 'package:tugtog/widgets/queue_item_card.dart';
import 'package:tugtog/widgets/batch_action_bar.dart';
import 'package:tugtog/screens/in_app_camera_screen.dart';
import 'package:camera/camera.dart';
import 'dart:io';
import 'listing_form_screen.dart';
import 'package:tugtog/screens/premium_paywall_screen.dart';

class ScanListingScreen extends StatefulWidget {
  const ScanListingScreen({super.key});

  @override
  State<ScanListingScreen> createState() => _ScanListingScreenState();
}

class _ScanListingScreenState extends State<ScanListingScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _manualController = TextEditingController();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  ScrollController? _listScrollController;
  StreamSubscription<DiscogsSearchResponse>? _resultsSubscription;

  bool _isLoading = false;
  bool _isScannerPaused = false;
  bool _showValidationErrors = false;
  String? _loadingStatus;
  String? _errorMessage;
  String? _lastScannedBarcode;

  ScanDefaults? _scanDefaults;
  final Set<int> _selectedIndexes = {};

  // Local state for the queues
  final List<Map<String, dynamic>> _queuedItems = [];
  final List<Map<String, dynamic>> _manualItems = [];

  bool _isPro = false;

  int get totalItems => _queuedItems.length + _manualItems.length;

  @override
  void initState() {
    super.initState();
    _checkProStatus();
    _resultsSubscription = DiscogsQueueService.instance.results.listen(
      _handleSearchResult,
    );
    _sheetController.addListener(_onSheetScroll);
  }

  Future<void> _checkProStatus() async {
    try {
      final client = SupabaseService.instance.client;
      if (client.auth.currentUser != null) {
        final profile = await client
            .from('profiles')
            .select('role')
            .eq('id', client.auth.currentUser!.id)
            .single();
        if (mounted) {
          setState(() {
            _isPro = profile['role'] == 'seller_pro' || profile['role'] == 'admin';
          });
        }
      }
    } catch (e) {
      debugPrint('Error checking pro status: $e');
    }
  }

  Future<void> _showPaywall() async {
    HapticFeedback.heavyImpact();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PremiumPaywallScreen()),
    );
    if (result == true) {
      _checkProStatus();
    }
  }

  @override
  void dispose() {
    _resultsSubscription?.cancel();
    _scannerController.dispose();
    _manualController.dispose();
    _sheetController.removeListener(_onSheetScroll);
    _sheetController.dispose();
    super.dispose();
  }

  void _onSheetScroll() {
    if (_sheetController.size > 0.55 && !_isScannerPaused) {
      _isScannerPaused = true;
    } else if (_sheetController.size <= 0.55 && _isScannerPaused) {
      _isScannerPaused = false;
    }
  }

  void _collapseSheet() {
    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        0.5,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
    if (_listScrollController != null && _listScrollController!.hasClients) {
      _listScrollController!.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handleSearchResult(DiscogsSearchResponse response) {
    if (response.barcode == null || response.barcode != _lastScannedBarcode)
      return;

    setState(() {
      _isLoading = false;
      _loadingStatus = null;
    });

    if (response.success && response.data != null) {
      // Re-enable camera scanning
      _scannerController.start();
      HapticFeedback.mediumImpact();

      // Combine tags from Discogs and ScanDefaults
      List<String> combinedTags = [];
      
      if (response.data!['results'] != null && (response.data!['results'] as List).isNotEmpty) {
        final result = response.data!['results'][0];
        if (result['genre'] != null) {
          combinedTags.addAll((result['genre'] as List).map((e) => e.toString()));
        }
        if (result['style'] != null) {
          combinedTags.addAll((result['style'] as List).map((e) => e.toString()));
        }
      }
      
      if (_scanDefaults?.tags != null) {
        combinedTags.addAll(_scanDefaults!.tags!);
      }
      
      // Case-insensitive deduplication, prioritizing original casing
      final Map<String, String> uniqueTags = {};
      for (var tag in combinedTags) {
        final lower = tag.toLowerCase().trim();
        if (lower.isNotEmpty && !uniqueTags.containsKey(lower)) {
          uniqueTags[lower] = tag.trim();
        }
      }
      final finalTags = uniqueTags.values.toList();

      setState(() {
        _queuedItems.insert(0, {
          'barcode': response.barcode,
          'data': response.data,
          'scannedAt': DateTime.now(),
          'price': _scanDefaults?.price,
          'condition': _scanDefaults?.condition,
          'grading_method': _scanDefaults?.gradingMethod ?? 'Visual Grade Only',
          'notes': _scanDefaults?.notes,
          'genres': finalTags.isNotEmpty ? finalTags : null,
        });
      });

      if (_scanDefaults?.takePhotoAfterScan == true) {
        _editPhoto(0);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Added to queue!'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      setState(() {
        _errorMessage = response.errorMessage ?? 'No album found on Discogs.';
      });
      _scannerController.start();
    }
  }

  void _editPrice(int index, String? initialPrice) {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    HapticFeedback.selectionClick();
    final controller = TextEditingController(text: initialPrice ?? '');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Set Price',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  autofocus: true,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    prefixText: '₱ ',
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withOpacity(0.05)
                        : Colors.black.withOpacity(0.03),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (val) {
                    Navigator.pop(context, val);
                  },
                ),
                const SizedBox(height: 24),
                BouncingButton(
                  onPressed: () {
                    Navigator.pop(context, controller.text);
                  },
                  child: const Text('SAVE PRICE'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    ).then((value) {
      if (value != null) {
        setState(() {
          _queuedItems[index]['price'] = value.toString().isEmpty ? null : double.tryParse(value);
        });
      }
    });
  }

  void _editCondition(int index, String? initialCondition) {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    HapticFeedback.selectionClick();
    final grades = [
      'Mint (M)',
      'Near Mint (NM)',
      'Very Good Plus (VG+)',
      'Very Good (VG)',
      'Good (G)',
      'Fair (F)',
      'Poor (P)'
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Set Condition',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: grades.map((grade) {
                    final isSelected = grade == initialCondition;
                    return InkWell(
                      onTap: () {
                        Navigator.pop(context, grade);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : (isDark
                                  ? Colors.white.withOpacity(0.05)
                                  : Colors.black.withOpacity(0.03)),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : (isDark ? Colors.white70 : Colors.black87),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    ).then((value) {
      if (value != null) {
        setState(() {
          _queuedItems[index]['condition'] = value;
        });
      }
    });
  }

  void _editPhoto(int index) async {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    HapticFeedback.selectionClick();
    _scannerController.stop();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const InAppCameraScreen(maxPhotos: 1),
      ),
    );
    _scannerController.start();

    if (result != null && result is List<XFile> && result.isNotEmpty) {
      setState(() {
        _queuedItems[index]['custom_image'] = result.first.path;
      });
    }
  }

  void _batchEditPrice() {
    HapticFeedback.selectionClick();
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Set Price for Selected',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  autofocus: true,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    prefixText: '₱ ',
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withOpacity(0.05)
                        : Colors.black.withOpacity(0.03),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (val) {
                    Navigator.pop(context, val);
                  },
                ),
                const SizedBox(height: 24),
                BouncingButton(
                  onPressed: () {
                    Navigator.pop(context, controller.text);
                  },
                  child: Text('APPLY TO ${_selectedIndexes.length} ITEMS'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    ).then((value) {
      if (value != null && value.toString().isNotEmpty) {
        final price = double.tryParse(value.toString());
        setState(() {
          for (final index in _selectedIndexes) {
            _queuedItems[index]['price'] = price;
          }
          _selectedIndexes.clear();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Price applied to selected items')),
        );
      }
    });
  }

  void _batchEditCondition() {
    HapticFeedback.selectionClick();
    final grades = [
      'Mint (M)',
      'Near Mint (NM)',
      'Very Good Plus (VG+)',
      'Very Good (VG)',
      'Good (G)',
      'Fair (F)',
      'Poor (P)'
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Set Condition for Selected',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: grades.map((grade) {
                    return InkWell(
                      onTap: () {
                        Navigator.pop(context, grade);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withOpacity(0.05)
                              : Colors.black.withOpacity(0.03),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black87,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    ).then((value) {
      if (value != null) {
        setState(() {
          for (final index in _selectedIndexes) {
            _queuedItems[index]['condition'] = value;
          }
          _selectedIndexes.clear();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Condition applied to selected items')),
        );
      }
    });
  }

  void _batchDelete() {
    HapticFeedback.lightImpact();
    setState(() {
      final sortedIndexes = _selectedIndexes.toList()..sort((a, b) => b.compareTo(a));
      for (final index in sortedIndexes) {
        _queuedItems.removeAt(index);
      }
      _selectedIndexes.clear();
    });
  }

  void _submitBarcode(String barcode) {
    if (barcode.trim().isEmpty) return;

    // Check if already in queue
    if (_queuedItems.any((item) => item['barcode'] == barcode)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Item already in queue!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingStatus = 'Looking up $barcode...';
      _errorMessage = null;
      _lastScannedBarcode = barcode;
    });

    _scannerController.stop();
    DiscogsQueueService.instance.searchBarcode(barcode);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.black, // Dark behind camera
      body: Stack(
        children: [
          // 1. Camera View
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height * 0.55, // Top portion
            child: GestureDetector(
              onTap: _collapseSheet,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _scannerController,
                    onDetect: (capture) {
                      if (_isLoading || _isScannerPaused) return;
                      final List<Barcode> barcodes = capture.barcodes;
                      for (final barcode in barcodes) {
                        if (barcode.rawValue != null) {
                          _submitBarcode(barcode.rawValue!);
                          break;
                        }
                      }
                    },
                  ),
                  // Overlay frame
                  Center(
                    child: Container(
                      width: 250,
                      height: 120,
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.primary, width: 4),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  // Status overlay
                  if (_isLoading)
                    Container(
                      color: Colors.black54,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _loadingStatus ?? 'Loading...',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_errorMessage != null)
                    Positioned(
                      top: 100,
                      left: 24,
                      right: 24,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withOpacity(0.9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _errorMessage ?? 'Not found',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() => _errorMessage = null);
                              },
                              child: const Icon(
                                LucideIcons.x,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 2. Custom Header (Back button + Title)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            right: 16,
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.4),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.arrowLeft,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const Expanded(
                  child: Text(
                    'Scan Barcode',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () async {
                    if (!_isPro) {
                      _showPaywall();
                      return;
                    }
                    _scannerController.stop();
                    final result = await showModalBottomSheet<ScanDefaults>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => ScanDefaultsConfigurator(
                        initialDefaults: _scanDefaults,
                      ),
                    );
                    _scannerController.start();
                    if (result != null) {
                      setState(() {
                        _scanDefaults = result;
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_scanDefaults != null && !_scanDefaults!.isEmpty)
                          ? AppColors.primary
                          : Colors.black.withOpacity(0.4),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: (_scanDefaults != null && !_scanDefaults!.isEmpty)
                            ? Colors.white24
                            : Colors.transparent,
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.settings2,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3. Draggable Scrollable Sheet (Queue & Manual Entry)
          DraggableScrollableSheet(
            controller: _sheetController,
            initialChildSize: 0.5,
            minChildSize: 0.5,
            maxChildSize: 0.88,
            snap: true,
            snapSizes: const [0.5, 0.88],
            builder: (context, scrollController) {
              _listScrollController = scrollController;
              return Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF18181B) : Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.only(top: 12, bottom: 40),
                  children: [
                    // Drag Handle
                    GestureDetector(
                      onTap: () {
                        if (_sheetController.isAttached) {
                          if (_sheetController.size < 0.88) {
                            _sheetController.animateTo(0.88, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
                          } else {
                            _collapseSheet();
                          }
                        }
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.only(top: 8, bottom: 24),
                        child: Center(
                          child: Container(
                            width: 40,
                            height: 5,
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white30 : Colors.black26,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Manual Add Section
                          const Text(
                            'MANUAL ADD',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _manualController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    hintText: 'Enter Barcode',
                                    filled: true,
                                    fillColor: isDark
                                        ? Colors.white10
                                        : Colors.black.withOpacity(0.04),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      borderSide: BorderSide.none,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: () {
                                  _submitBarcode(_manualController.text);
                                  _manualController.clear();
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(
                                    LucideIcons.search,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: () {
                                  _scannerController.stop();
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ListingFormScreen(
                                            barcode: '',
                                            discogsData: {},
                                          ),
                                    ),
                                  ).then((result) {
                                    if (result != null && result is Map) {
                                      setState(() {
                                        _manualItems.insert(0, {
                                          'barcode': '',
                                          'data': {},
                                          'scannedAt': DateTime.now(),
                                          'price': result['price'],
                                          'condition': result['condition'],
                                          'grading_method': result['grading_method'],
                                          'does_skip': result['does_skip'],
                                          'notes': result['notes'],
                                          'title': result['title'],
                                          'artist': result['artist'],
                                          'genres': result['genres'],
                                          'custom_images': result['custom_images'],
                                        });
                                      });
                                    }
                                    _scannerController.start();
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.black.withOpacity(0.04),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(
                                    LucideIcons.filePlus,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 32),

                          // Scanned Queue Section
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'SCANNED QUEUE',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (_queuedItems.isNotEmpty)
                                Text(
                                  '${_queuedItems.length} items',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          if (_queuedItems.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 40,
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      LucideIcons.inbox,
                                      size: 48,
                                      color: isDark
                                          ? Colors.white24
                                          : Colors.black26,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Queue is empty',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white54
                                            : Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            ListView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _queuedItems.length,
                              itemBuilder: (context, index) {
                                final item = _queuedItems[index];
                                final data = item['data'] ?? {};
                                final results = data['results'] as List?;
                                final result =
                                    (results != null && results.isNotEmpty)
                                    ? results.first as Map
                                    : {};
                                final fullTitle =
                                    result['title'] as String? ??
                                    'Unknown Release';
                                final coverUrl =
                                    result['cover_image'] as String?;

                                final bool isInvalid =
                                    _showValidationErrors &&
                                    (item['price'] == null ||
                                        item['condition'] == null);

                                return QueueItemCard(
                                  item: item,
                                  isSelected: _selectedIndexes.contains(index),
                                  isSelectionMode: _selectedIndexes.isNotEmpty,
                                  isInvalid: isInvalid,
                                  onSelect: () {
                                    if (!_isPro) {
                                      _showPaywall();
                                      return;
                                    }
                                    setState(() {
                                      if (_selectedIndexes.contains(index)) {
                                        _selectedIndexes.remove(index);
                                      } else {
                                        _selectedIndexes.add(index);
                                      }
                                    });
                                  },
                                  onLongPress: () {
                                    if (!_isPro) {
                                      _showPaywall();
                                      return;
                                    }
                                    HapticFeedback.heavyImpact();
                                    setState(() {
                                      _selectedIndexes.add(index);
                                    });
                                  },
                                  onPriceTapped: () => _editPrice(index, item['price']?.toString()),
                                  onConditionTapped: () => _editCondition(index, item['condition']),
                                  onPhotoTapped: () => _editPhoto(index),
                                  onDelete: () {
                                    setState(() {
                                      _queuedItems.removeAt(index);
                                      _selectedIndexes.remove(index);
                                    });
                                  },
                                  onTap: () {
                                    // Complete listing process
                                    _scannerController.stop();
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => ListingFormScreen(
                                          barcode: item['barcode'],
                                          discogsData: data,
                                          initialPrice: item['price']?.toString(),
                                          initialCondition: item['condition'],
                                          initialGradingMethod: item['grading_method'],
                                          initialDoesSkip: item['does_skip'],
                                          initialNotes: item['notes'],
                                          initialGenres: item['genres'] != null
                                              ? List<String>.from(item['genres'])
                                              : null,
                                          initialCustomImages: item['custom_images'] != null ? List<String>.from(item['custom_images']) : null,
                                          initialTitle: item['title'],
                                          initialArtist: item['artist'],
                                        ),
                                      ),
                                    ).then((result) {
                                      if (result != null && result is Map) {
                                        if (result['published'] == true) {
                                          setState(() {
                                            _queuedItems.removeAt(index);
                                            _selectedIndexes.remove(index);
                                          });
                                        } else {
                                          setState(() {
                                            item['price'] = result['price'];
                                            item['condition'] = result['condition'];
                                            item['grading_method'] = result['grading_method'];
                                            item['does_skip'] = result['does_skip'];
                                            item['notes'] = result['notes'];
                                            item['title'] = result['title'];
                                            item['artist'] = result['artist'];
                                            item['genres'] = result['genres'];
                                            item['custom_images'] = result['custom_images'];
                                          });
                                        }
                                      }
                                      if (_sheetController.size <= 0.55) {
                                        _scannerController.start();
                                      }
                                    });
                                  },
                                );
                              },
                            ),

                          const SizedBox(height: 32),

                          // Manually Added Queue Section
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'MANUALLY ADDED QUEUE',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (_manualItems.isNotEmpty)
                                Text(
                                  '${_manualItems.length} items',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          if (_manualItems.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 20,
                                ),
                                child: Text(
                                  'No manual drafts',
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white54
                                        : Colors.black54,
                                  ),
                                ),
                              ),
                            )
                          else
                            ListView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _manualItems.length,
                              itemBuilder: (context, index) {
                                final item = _manualItems[index];
                                final bool isInvalid =
                                    _showValidationErrors &&
                                    (item['price'] == null ||
                                        item['condition'] == null ||
                                        item['grading_method'] == null);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: GestureDetector(
                                    onTap: () {
                                      _scannerController.stop();
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              ListingFormScreen(
                                                barcode: '',
                                                discogsData: const {},
                                                initialPrice: item['price']?.toString(),
                                                initialCondition: item['condition'],
                                                initialGradingMethod: item['grading_method'],
                                                initialDoesSkip: item['does_skip'],
                                                initialNotes: item['notes'],
                                                initialGenres: item['genres'] != null ? List<String>.from(item['genres']) : null,
                                                initialTitle: item['title'],
                                                initialArtist: item['artist'],
                                                initialCustomImages: item['custom_images'] != null ? List<String>.from(item['custom_images']) : null,
                                              ),
                                        ),
                                      ).then((result) {
                                        if (result != null && result is Map) {
                                          if (result['published'] == true) {
                                            setState(() {
                                              _manualItems.removeAt(index);
                                            });
                                          } else {
                                            setState(() {
                                              item['price'] = result['price'];
                                              item['condition'] =
                                                  result['condition'];
                                              item['grading_method'] =
                                                  result['grading_method'];
                                              item['does_skip'] = result['does_skip'];
                                              item['notes'] = result['notes'];
                                              item['title'] = result['title'];
                                              item['artist'] = result['artist'];
                                              item['genres'] = result['genres'];
                                              item['custom_images'] = result['custom_images'];
                                            });
                                          }
                                        }
                                        if (_sheetController.size <= 0.55) {
                                          _scannerController.start();
                                        }
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isInvalid
                                            ? Colors.redAccent.withOpacity(0.05)
                                            : (isDark
                                                  ? Colors.white.withOpacity(
                                                      0.05,
                                                    )
                                                  : Colors.black.withOpacity(
                                                      0.03,
                                                    )),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isInvalid
                                              ? Colors.redAccent
                                              : (isDark
                                                    ? Colors.white10
                                                    : Colors.black.withOpacity(
                                                        0.05,
                                                      )),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          GestureDetector(
                                            onTap: () {
                                              setState(() {
                                                _manualItems.removeAt(index);
                                              });
                                            },
                                            child: const Padding(
                                              padding: EdgeInsets.only(
                                                right: 12,
                                              ),
                                              child: Icon(
                                                LucideIcons.trash2,
                                                color: Colors.redAccent,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            width: 50,
                                            height: 50,
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.white10
                                                  : Colors.black12,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              image: (item['custom_images'] != null && (item['custom_images'] as List).isNotEmpty)
                                                  ? DecorationImage(
                                                      image: (item['custom_images'] as List).first.startsWith('http')
                                                        ? NetworkImage((item['custom_images'] as List).first) as ImageProvider
                                                        : FileImage(File((item['custom_images'] as List).first)),
                                                      fit: BoxFit.cover,
                                                    )
                                                  : null,
                                            ),
                                            child: (item['custom_images'] == null || (item['custom_images'] as List).isEmpty)
                                                ? const Icon(
                                                    LucideIcons.edit3,
                                                    color: AppColors.textSecondary,
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  (item['title'] == null || item['title'].toString().trim().isEmpty) ? 'Blank Draft' : item['title'],
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  (item['artist'] == null || item['artist'].toString().trim().isEmpty) ? 'Manual entry required' : item['artist'],
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.textSecondary,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            LucideIcons.chevronRight,
                                            size: 20,
                                            color: AppColors.textSecondary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                          const SizedBox(height: 20),
                          if (_queuedItems.isNotEmpty ||
                              _manualItems.isNotEmpty)
                            BouncingButton(
                              onPressed: _isLoading
                                  ? null
                                  : () {
                                      bool hasErrors = false;
                                      for (var item in _queuedItems) {
                                        if (item['grading_method'] == null) {
                                          item['grading_method'] = 'Visual Grade Only';
                                        }
                                        if (item['price'] == null ||
                                            item['condition'] == null) {
                                          hasErrors = true;
                                        }
                                      }
                                      for (var item in _manualItems) {
                                        if (item['grading_method'] == null) {
                                          item['grading_method'] = 'Visual Grade Only';
                                        }
                                        if (item['price'] == null ||
                                            item['condition'] == null) {
                                          hasErrors = true;
                                        }
                                      }

                                      if (hasErrors) {
                                        setState(() => _showValidationErrors = true);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Please add missing info to highlighted listings.',
                                            ),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      } else {
                                        setState(() => _showValidationErrors = false);
                                        _publishAll();
                                      }
                                    },
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      'List $totalItems Items',
                                      style: const TextStyle(
                                          fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                            ),
                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          BatchActionBar(
            selectedCount: _selectedIndexes.length,
            onClearSelection: () {
              setState(() => _selectedIndexes.clear());
            },
            onEditPrice: _batchEditPrice,
            onEditCondition: _batchEditCondition,
            onDelete: _batchDelete,
          ),
        ],
      ),
    );
  }

  Future<void> _publishAll() async {
    final client = SupabaseService.instance.client;
    final sellerId = client.auth.currentUser?.id;
    if (sellerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: Not logged in.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final allItems = [..._queuedItems, ..._manualItems];
      for (final item in allItems) {
        final data = item['data'] ?? {};
        final results = data['results'] as List?;
        final result = (results != null && results.isNotEmpty) ? results.first as Map : {};
        
        final fullTitle = result['title'] as String? ?? 'Unknown Release';
        String parsedTitle = fullTitle;
        String parsedArtist = 'Unknown Artist';
        if (fullTitle.contains(' - ')) {
          final parts = fullTitle.split(' - ');
          parsedArtist = parts.first.trim();
          parsedTitle = parts.sublist(1).join(' - ').trim();
        }
        
        final title = item['title'] ?? parsedTitle;
        final artist = item['artist'] ?? parsedArtist;

        int? releaseYear;
        final yearStr = result['year']?.toString();
        if (yearStr != null) {
           releaseYear = int.tryParse(yearStr);
        }
        
        final genres = item['genres'] != null ? List<String>.from(item['genres']) : List<String>.from(result['genre'] ?? []);
        final discogsId = result['id'] as int?;
        final coverArtUrl = result['cover_image'] as String?;
        final priceCents = (double.parse(item['price']!.toString()) * 100).toInt();

        List<String> imageUrls = [];
        if (item['custom_images'] != null) {
          final customImages = List<String>.from(item['custom_images']);
          for (int i = 0; i < customImages.length; i++) {
            final path = customImages[i];
            if (path.startsWith('http')) {
              imageUrls.add(path);
            } else {
              final file = File(path);
              final fileName = '${DateTime.now().millisecondsSinceEpoch}_custom_$i.jpg';
              final filePath = '$sellerId/$fileName';
              await client.storage.from('listing_images').upload(
                filePath,
                file,
              );
              final url = client.storage.from('listing_images').getPublicUrl(filePath);
              imageUrls.add(url);
            }
          }
        }

        await client.from('listings').insert({
          'seller_id': sellerId,
          'title': title,
          'artist': artist,
          'media_type': 'CD',
          'release_year': releaseYear,
          'genre': genres,
          'barcode': item['barcode'],
          'condition_grade': item['condition'],
          'grading_method': item['grading_method'],
          'price_cents': priceCents,
          'quantity': 1,
          'cover_art_url': coverArtUrl,
          'image_urls': imageUrls,
          'discogs_id': discogsId,
          'is_sold': false,
          'does_skip': item['does_skip'],
          'notes': item['notes'] ?? '',
        });
      }

      setState(() {
        _queuedItems.clear();
        _manualItems.clear();
        _isLoading = false;
        _showValidationErrors = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Successfully published ${allItems.length} listings!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error publishing listings: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
}
