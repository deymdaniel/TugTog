import 'package:tugtog/core/logging/app_logger.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;
import 'package:camera/camera.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/features/scanner/domain/scan_defaults.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/core/services/metadata_engine_service.dart';
import 'package:tugtog/features/scanner/data/scan_drafts_service.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/date_time_extensions.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';
import 'package:tugtog/features/scanner/presentation/widgets/batch_action_bar.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/interactive_card.dart';
import 'package:tugtog/features/scanner/presentation/widgets/queue_item_card.dart';
import 'package:tugtog/features/scanner/presentation/widgets/price_input_sheet.dart';
import 'package:tugtog/features/scanner/presentation/controllers/scan_queue_engine.dart';
import 'package:tugtog/features/scanner/presentation/widgets/scan_defaults_configurator.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';

class ScanListingScreen extends StatefulWidget {
  const ScanListingScreen({super.key});

  @override
  State<ScanListingScreen> createState() => _ScanListingScreenState();

  static Widget buildDraftPreviewCollage(
    List<Map<String, dynamic>> items,
    bool isDark,
  ) {
    final List<Widget> cellImages = [];
    for (final item in items.take(4)) {
      final customImages = item['custom_images'] as List?;
      final customImage = item['custom_image'] as String?;
      final result = item['data'] as Map?;
      final coverUrl = result?['cover_image'] as String?;

      Widget img;
      if (customImages != null && customImages.isNotEmpty) {
        final path = customImages.first as String;
        img = path.startsWith('http')
            ? ImageFade(
                image: ResizeImage(
                  NetworkImage(
                    path,
                    headers: SupabaseService.instance.authHeaders,
                  ),
                  width: 100,
                  height: 100,
                ),
                fit: BoxFit.cover,
                placeholder: Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                ),
                errorBuilder: (context, exception) => Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                  child: Center(
                    child: Icon(
                      Icons.error_outline,
                      size: items.length > 1 ? 14 : 20,
                      color: isDark ? Colors.white30 : Colors.grey.shade400,
                    ),
                  ),
                ),
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: 100,
                cacheHeight: 100,
              );
      } else if (customImage != null) {
        img = customImage.startsWith('http')
            ? ImageFade(
                image: ResizeImage(
                  NetworkImage(
                    customImage,
                    headers: SupabaseService.instance.authHeaders,
                  ),
                  width: 100,
                  height: 100,
                ),
                fit: BoxFit.cover,
                placeholder: Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                ),
                errorBuilder: (context, exception) => Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                  child: Center(
                    child: Icon(
                      Icons.error_outline,
                      size: items.length > 1 ? 14 : 20,
                      color: isDark ? Colors.white30 : Colors.grey.shade400,
                    ),
                  ),
                ),
              )
            : Image.file(
                File(customImage),
                fit: BoxFit.cover,
                cacheWidth: 100,
                cacheHeight: 100,
              );
      } else if (coverUrl != null && coverUrl.isNotEmpty) {
        img = ImageFade(
          image: ResizeImage(
            NetworkImage(
              coverUrl,
              headers: SupabaseService.instance.authHeaders,
            ),
            width: 100,
            height: 100,
          ),
          fit: BoxFit.cover,
          placeholder: Container(
            color: isDark ? Colors.white10 : Colors.grey.shade100,
          ),
          errorBuilder: (context, exception) => Container(
            color: isDark ? Colors.white10 : Colors.grey.shade100,
            child: Center(
              child: Icon(
                Icons.error_outline,
                size: items.length > 1 ? 14 : 20,
                color: isDark ? Colors.white30 : Colors.grey.shade400,
              ),
            ),
          ),
        );
      } else {
        img = Container(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
          child: Center(
            child: Icon(
              item['media_type'] == 'Vinyl'
                  ? LucideIcons.disc
                  : LucideIcons.music,
              size: items.length > 1 ? 10 : 20,
              color: isDark ? Colors.white30 : Colors.black26,
            ),
          ),
        );
      }

      cellImages.add(SizedBox.expand(child: img));
    }

    if (cellImages.isEmpty) {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          LucideIcons.folder,
          color: isDark ? Colors.white30 : Colors.black26,
          size: 20,
        ),
      );
    }

    Widget grid;
    if (cellImages.length == 1) {
      grid = cellImages.first;
    } else if (cellImages.length == 2) {
      grid = Row(
        children: [
          Expanded(child: cellImages[0]),
          const SizedBox(width: 1),
          Expanded(child: cellImages[1]),
        ],
      );
    } else if (cellImages.length == 3) {
      grid = Row(
        children: [
          Expanded(child: cellImages[0]),
          const SizedBox(width: 1),
          Expanded(
            child: Column(
              children: [
                Expanded(child: cellImages[1]),
                const SizedBox(height: 1),
                Expanded(child: cellImages[2]),
              ],
            ),
          ),
        ],
      );
    } else {
      grid = Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(child: cellImages[0]),
                const SizedBox(width: 1),
                Expanded(child: cellImages[1]),
              ],
            ),
          ),
          const SizedBox(height: 1),
          Expanded(
            child: Row(
              children: [
                Expanded(child: cellImages[2]),
                const SizedBox(width: 1),
                Expanded(child: cellImages[3]),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: grid),
    );
  }
}

class _ScanListingScreenState extends State<ScanListingScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final MobileScannerController _scannerController = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 250,
    cameraResolution: const Size(1280, 720),
  );
  static const double _sheetMinSize = 0.30;
  static const double _sheetMidSize = 0.52;
  static const double _sheetMaxSize = 0.88;

  final TextEditingController _manualController = TextEditingController();
  final FocusNode _manualFocusNode = FocusNode();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  ScrollController? _listScrollController;
  StreamSubscription<MetadataSearchResponse>? _resultsSubscription;
  late AnimationController _laserController;

  bool _isLoading = false;
  bool _isScannerPaused = false;
  bool _showValidationErrors = false;
  String? _loadingStatus;
  String? _errorMessage;
  String? _lastScannedBarcode;
  DateTime? _lastScanTime;

  bool _isFlashing = false;
  String? _pendingBarcode;
  int _pendingCount = 0;

  bool _isScannerRunning = true;

  Future<void> _startScanner() async {
    if (_isScannerRunning) return;
    try {
      _isScannerRunning = true;
      _startLaser();
      await _scannerController.start();
    } catch (e) {
      AppLogger.debug('Error starting scanner: $e');
    }
  }

  Future<void> _stopScanner() async {
    if (!_isScannerRunning) return;
    try {
      _isScannerRunning = false;
      _stopLaser();
      await _scannerController.stop();
    } catch (e) {
      AppLogger.debug('Error stopping scanner: $e');
    }
  }

  void _startLaser() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) {
      _laserController.stop();
      return;
    }
    if (!_laserController.isAnimating) {
      _laserController.repeat(reverse: true);
    }
  }

  void _stopLaser() {
    _laserController.stop();
  }

  ScanDefaults? _scanDefaults;
  final ScanQueueEngine _queueEngine = ScanQueueEngine();
  final Set<int> _selectedIndexes = {};

  // Local state for the queues
  final List<Map<String, dynamic>> _queuedItems = [];
  final List<Map<String, dynamic>> _manualItems = [];
  String? _activeDraftId;
  String? _activeDraftName;

  bool _isPro = false;
  bool _isDirty = false;
  bool _allowPop = false;

  int get totalItems => _queuedItems.length + _manualItems.length;

  int get totalQueuedQuantity => _queuedItems.fold<int>(
    0,
    (sum, item) => sum + (item['quantity'] as int? ?? 1),
  );

  int get totalManualQuantity => _manualItems.fold<int>(
    0,
    (sum, item) => sum + (item['quantity'] as int? ?? 1),
  );

  int get totalQuantity => totalQueuedQuantity + totalManualQuantity;

  String _generateNextDraftName() {
    final drafts = ScanDraftsService.instance.getDrafts();
    final existingNames = drafts.map((d) => d['name'] as String? ?? '').toSet();
    int i = 1;
    while (existingNames.contains('Draft $i')) {
      i++;
    }
    return 'Draft $i';
  }

  @override
  void initState() {
    super.initState();
    _checkProStatus();
    _startScanner();
    _resultsSubscription = MetadataEngineService.instance.results.listen(
      _handleSearchResult,
    );
    _sheetController.addListener(_onSheetScroll);
    _manualFocusNode.addListener(_onManualFocusChanged);
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    WidgetsBinding.instance.addObserver(this);

    // Crash recovery check: if session exists, migrate it to drafts immediately
    final active = ScanDraftsService.instance.loadActiveSession();
    final activeQueued =
        (active['queuedItems'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final activeManual =
        (active['manualItems'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final activeDraftId = active['activeDraftId'] as String?;

    if (activeQueued.isNotEmpty || activeManual.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (activeDraftId != null) {
          // Unsaved changes to a previously loaded draft
          await ScanDraftsService.instance.updateDraft(
            activeDraftId,
            activeQueued,
            activeManual,
          );
        } else {
          // Completely new unsaved session -> generate sequential name and save
          final nextName = _generateNextDraftName();
          await ScanDraftsService.instance.saveDraft(
            nextName,
            activeQueued,
            activeManual,
          );
        }
        await ScanDraftsService.instance.clearActiveSession();
      });
    }

    // Force scanner screen to start fresh and empty
    _queuedItems.clear();
    _manualItems.clear();
    _activeDraftId = null;
    _activeDraftName = null;
    _isDirty = false;
  }

  void _autoSave({bool markDirty = true}) {
    if (totalItems == 0) {
      _activeDraftId = null;
      _activeDraftName = null;
    }
    if (markDirty) {
      _isDirty = true;
    }
    ScanDraftsService.instance.saveActiveSession(
      _queuedItems,
      _manualItems,
      activeDraftId: _activeDraftId,
      activeDraftName: _activeDraftName,
    );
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
            _isPro =
                profile['role'] == 'seller_pro' || profile['role'] == 'admin';
          });
        }
      }
    } catch (e) {
      AppLogger.debug('Error checking pro status: $e');
    }
  }

  Future<void> _showPaywall() async {
    HapticFeedback.heavyImpact();
    _stopScanner();
    final result = await Navigator.pushNamed<bool>(context, AppRoutes.paywall);
    if (result == true) {
      _checkProStatus();
    }
    _startScanner();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _stopLaser();
    } else if (_isScannerRunning) {
      _startLaser();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _stopScanner();
    } else if (state == AppLifecycleState.resumed) {
      if (_sheetController.isAttached &&
          _sheetController.size <= 0.55 &&
          !_isScannerPaused) {
        _startScanner();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resultsSubscription?.cancel();
    _scannerController.dispose();
    _manualFocusNode.removeListener(_onManualFocusChanged);
    _manualFocusNode.dispose();
    _manualController.dispose();
    _sheetController.removeListener(_onSheetScroll);
    _sheetController.dispose();
    _laserController.dispose();
    _queueEngine.dispose();
    super.dispose();
  }

  void _onSheetScroll() {
    if (_sheetController.size > 0.55 && !_isScannerPaused) {
      _isScannerPaused = true;
      _stopScanner();
    } else if (_sheetController.size <= 0.55 && _isScannerPaused) {
      _isScannerPaused = false;
      _startScanner();
    }
  }

  void _onManualFocusChanged() {
    if (_manualFocusNode.hasFocus &&
        _sheetController.isAttached &&
        _sheetController.size < _sheetMaxSize) {
      _sheetController.animateTo(
        _sheetMaxSize,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 380),
        curve: AppMotion.easeDrawer,
      );
    }
  }

  void _collapseSheet() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        _sheetMinSize,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 380),
        curve: AppMotion.easeDrawer,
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

  void _submitManualBarcode() {
    final rawInput = _manualController.text;
    final sanitizedInput = rawInput.replaceAll(RegExp(r'[^0-9]'), '');
    _submitBarcode(
      sanitizedInput,
      showDuplicateSnackBar: true,
      isManual: true,
    );
    _manualController.clear();
  }

  void _handleSearchResult(MetadataSearchResponse response) {
    final index = _queuedItems.indexWhere((item) => item['id'] == response.id);
    if (index == -1) return;

    if (response.success && response.data != null) {
      HapticFeedback.mediumImpact();

      // Combine tags from Discogs and ScanDefaults (defaults prioritized first)
      List<dynamic> combinedTags = [];

      if (_scanDefaults?.tags != null) {
        combinedTags.addAll(_scanDefaults!.tags!);
      }

      if (response.data!['results'] != null &&
          (response.data!['results'] as List).isNotEmpty) {
        final result = response.data!['results'][0];
        if (result['genre'] != null) {
          combinedTags.addAll(result['genre'] as List);
        }
        if (result['style'] != null) {
          combinedTags.addAll(result['style'] as List);
        }
      }

      var finalTags = SupabaseService.instance.normalizeGenres(combinedTags);
      if (finalTags.length > 8) {
        finalTags = finalTags.sublist(0, 8);
      }

      String mediaType = 'Vinyl';
      if (response.data!['results'] != null &&
          (response.data!['results'] as List).isNotEmpty) {
        final result = response.data!['results'][0];
        if (result['format'] != null) {
          final formats = (result['format'] as List)
              .map((e) => e.toString())
              .toList();
          if (formats.contains('CD')) {
            mediaType = 'CD';
          }
        }
      }

      final results = response.data!['results'] as List?;
      final result = (results != null && results.isNotEmpty)
          ? results.first as Map<dynamic, dynamic>
          : <dynamic, dynamic>{};
      final title = result['title'] as String? ?? 'Unknown Title';
      final artist = result['artist'] as String? ?? 'Unknown Artist';

      setState(() {
        _queuedItems[index]['status'] = 'success';
        _queuedItems[index]['data'] = response.data;
        _queuedItems[index]['title'] = title;
        _queuedItems[index]['artist'] = artist;
        _queuedItems[index]['genres'] = finalTags.isNotEmpty ? finalTags : null;
        _queuedItems[index]['media_type'] = mediaType;
        _autoSave();
      });

      if (_scanDefaults?.takePhotoAfterScan == true) {
        _editPhoto(index);
      }

      AppSnackBar.show(
        context,
        message: 'Successfully loaded metadata for $title!',
        icon: LucideIcons.plusCircle,
      );
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _queuedItems[index]['status'] = 'failed';
        _queuedItems[index]['title'] = 'Metadata not found';
        _queuedItems[index]['artist'] = 'Tap to edit manually';
        _queuedItems[index]['errorMessage'] =
            response.errorMessage ?? 'No album found.';
        _autoSave();
      });
    }
  }

  void _splitItem(int index) {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    final item = _queuedItems[index];
    final int qty = (item['quantity'] as int?) ?? 1;
    if (qty <= 1) return; // Cannot split single items

    HapticFeedback.mediumImpact();
    setState(() {
      // Decrement original stack
      _queuedItems[index]['quantity'] = qty - 1;

      // Clone original item with quantity: 1
      final Map<String, dynamic> clone = {
        'id': 'split_${item['id']}_${DateTime.now().millisecondsSinceEpoch}',
        'barcode': item['barcode'],
        'status': item['status'],
        'title': item['title'],
        'artist': item['artist'],
        'scannedAt': DateTime.now(),
        'price': item['price'],
        'condition': item['condition'],
        'grading_method': item['grading_method'],
        'notes': item['notes'],
        'genres': item['genres'] != null
            ? List<String>.from(item['genres'] as Iterable<Object?>)
            : null,
        'media_type': item['media_type'],
        'custom_image': item['custom_image'],
        'custom_images': item['custom_images'] != null
            ? List<String>.from(item['custom_images'] as Iterable<Object?>)
            : null,
        'quantity': 1,
        'data': item['data'],
      };

      // Insert clone right next to the original item
      _queuedItems.insert(index, clone);
      _selectedIndexes
          .clear(); // Clear selections to prevent indices matching wrong cards
      _autoSave();
    });
  }

  void _editPrice(int index, String? initialPrice) {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    showSpringBottomSheet<String>(
      context: context,
      builder: (context) => PriceInputSheet(
        title: 'Set Price',
        submitLabel: 'SAVE PRICE',
        initialValue: initialPrice,
      ),
    ).then((value) {
      if (value != null && mounted) {
        setState(() {
          _queuedItems[index]['price'] = value.isEmpty
              ? null
              : double.tryParse(value);
          _autoSave();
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
      'Poor (P)',
    ];
    FocusManager.instance.primaryFocus?.unfocus();
    showSpringBottomSheet<dynamic>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Padding(
          padding: const EdgeInsets.all(24),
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
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : Colors.black.withValues(alpha: 0.03)),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : (isDark ? Colors.white70 : Colors.black87),
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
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
          _autoSave();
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
    _stopScanner();
    final result = await Navigator.pushNamed<List<XFile>>(
      context,
      AppRoutes.camera,
      arguments: const CameraRouteArgs(maxPhotos: 1),
    );
    _startScanner();

    if (result != null && result.isNotEmpty) {
      setState(() {
        _queuedItems[index]['custom_image'] = result.first.path;
        _autoSave();
      });
    }
  }

  void _batchEditPrice() {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    showSpringBottomSheet<String>(
      context: context,
      builder: (context) => PriceInputSheet(
        title: 'Set Price for Selected',
        submitLabel: 'APPLY TO ${_selectedIndexes.length.humanizedCount()} ITEMS',
      ),
    ).then((value) {
      if (value != null && value.isNotEmpty && mounted) {
        final price = double.tryParse(value);
        setState(() {
          for (final index in _selectedIndexes) {
            _queuedItems[index]['price'] = price;
          }
          _selectedIndexes.clear();
          _autoSave();
        });
        AppSnackBar.show(context, message: 'Price applied to selected items');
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
      'Poor (P)',
    ];
    FocusManager.instance.primaryFocus?.unfocus();
    showSpringBottomSheet<dynamic>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Padding(
          padding: const EdgeInsets.all(24),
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
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.03),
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
          _autoSave();
        });
        if (mounted) {
          AppSnackBar.show(
            context,
            message: 'Condition applied to selected items',
          );
        }
      }
    });
  }

  void _batchDelete() {
    HapticFeedback.lightImpact();
    setState(() {
      final sortedIndexes = _selectedIndexes.toList()
        ..sort((a, b) => b.compareTo(a));
      for (final index in sortedIndexes) {
        _queuedItems.removeAt(index);
      }
      _selectedIndexes.clear();
      _autoSave();
    });
  }

  bool _submitBarcode(
    String rawBarcode, {
    bool showDuplicateSnackBar = false,
    bool isManual = false,
  }) {
    final cleanBarcode = rawBarcode.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanBarcode.isEmpty) return false;

    final String? barcode;
    if (isManual) {
      // Manual entry allows check-digit healing
      barcode = MetadataEngineService.tryToHealOrValidateBarcode(cleanBarcode);
    } else {
      // Camera scans must already be strictly complete and valid
      barcode = MetadataEngineService.isValidBarcodeChecksum(cleanBarcode)
          ? cleanBarcode
          : null;
    }

    if (barcode == null) {
      if (isManual) {
        AppSnackBar.show(
          context,
          message:
              'Invalid barcode format or checksum. Please verify (e.g. 12-digit UPC or 13-digit EAN).',
          isError: true,
        );
      }
      return false; // Silently reject camera scans or block invalid manual scans
    }

    // Smart Debouncing for Camera Scans:
    // If not manual scan, block scanning the exact same barcode within 2 seconds.
    if (!isManual && barcode == _lastScannedBarcode && _lastScanTime != null) {
      final elapsed = DateTime.now().difference(_lastScanTime!);
      if (elapsed < const Duration(seconds: 2)) {
        return false; // Silently skip duplicate scans of the same barcode
      }
    }

    // Update last scanned details
    if (!isManual) {
      _lastScannedBarcode = barcode;
      _lastScanTime = DateTime.now();
    }

    // Trigger haptic feedback confirmation
    HapticFeedback.mediumImpact();

    // Trigger visual reticle flash
    setState(() {
      _isFlashing = true;
    });
    Timer(const Duration(milliseconds: 150), () {
      if (mounted) {
        setState(() {
          _isFlashing = false;
        });
      }
    });

    // If Pro and grouping is enabled, check if we should group this scan
    if (_isPro && (_scanDefaults?.groupDuplicates != false)) {
      final targetPrice = _scanDefaults?.price;
      final targetCondition = _scanDefaults?.condition;
      final targetGrading = _scanDefaults?.gradingMethod ?? 'Visual Grade Only';

      final matchIndex = _queuedItems.indexWhere(
        (item) =>
            item['barcode'] == barcode &&
            item['price'] == targetPrice &&
            item['condition'] == targetCondition &&
            item['grading_method'] == targetGrading,
      );

      if (matchIndex != -1) {
        setState(() {
          final currentQty = _queuedItems[matchIndex]['quantity'] ?? 1;
          _queuedItems[matchIndex]['quantity'] = currentQty + 1;
          _autoSave();
        });
        HapticFeedback.lightImpact();
        return true;
      }
    }

    // Call isolate and retrieve request ID
    final requestId = MetadataEngineService.instance.searchBarcode(barcode);

    // Instant haptic feedback
    HapticFeedback.lightImpact();

    // Insert placeholder loading card
    setState(() {
      _queuedItems.insert(0, {
        'id': requestId,
        'barcode': barcode,
        'status': 'loading', // status: 'loading', 'success', 'failed'
        'title': 'Searching barcode...',
        'artist': 'Barcode: $barcode',
        'scannedAt': DateTime.now(),
        'price': _scanDefaults?.price,
        'condition': _scanDefaults?.condition,
        'grading_method': _scanDefaults?.gradingMethod ?? 'Visual Grade Only',
        'notes': _scanDefaults?.notes,
        'genres': _scanDefaults?.tags,
        'media_type': 'CD',
        'quantity': 1,
        'data': null,
      });
      _autoSave();
    });

    return true;
  }

  Future<bool> _handleExitWarning() async {
    final hasUnsavedSession = _activeDraftId == null && totalItems > 0;
    final hasModifiedDraft = _activeDraftId != null && _isDirty;

    if (!hasUnsavedSession && !hasModifiedDraft) {
      return true; // Safe to exit
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF27272A) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            hasModifiedDraft ? 'Unsaved Changes' : 'Unsaved Queue',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          content: Text(
            hasModifiedDraft
                ? 'Would you like to save changes to "$_activeDraftName" before leaving?'
                : 'Would you like to save this scanning queue as a draft before leaving?',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.black54,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'cancel'),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? Colors.white54 : Colors.black54,
              ),
              child: const Text(
                'CANCEL',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'discard'),
              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              child: const Text(
                'DISCARD',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'save'),
              style: TextButton.styleFrom(
                foregroundColor: isDark
                    ? AppColors.darkPrimary
                    : AppColors.primary,
              ),
              child: const Text(
                'SAVE',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );

    if (result == 'save') {
      setState(() => _isLoading = true);
      if (hasModifiedDraft) {
        await ScanDraftsService.instance.updateDraft(
          _activeDraftId!,
          _queuedItems,
          _manualItems,
        );
      } else {
        final nextName = _generateNextDraftName();
        await ScanDraftsService.instance.saveDraft(
          nextName,
          _queuedItems,
          _manualItems,
        );
      }
      await ScanDraftsService.instance.clearActiveSession();
      setState(() {
        _queuedItems.clear();
        _manualItems.clear();
        _activeDraftId = null;
        _activeDraftName = null;
        _isDirty = false;
        _isLoading = false;
      });
      return true;
    } else if (result == 'discard') {
      await ScanDraftsService.instance.clearActiveSession();
      setState(() {
        _queuedItems.clear();
        _manualItems.clear();
        _activeDraftId = null;
        _activeDraftName = null;
        _isDirty = false;
      });
      return true;
    }

    return false; // Do not exit (Cancel tapped)
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _handleExitWarning();
        if (shouldPop && context.mounted) {
          setState(() {
            _allowPop = true;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          });
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black, // Dark behind camera
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            // 1. Camera View (Full-bleed behind floating drawer)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _collapseSheet,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final viewportWidth = constraints.maxWidth;
                    final viewportHeight = constraints.maxHeight;
                    final topSafe = MediaQuery.paddingOf(context).top + 64;
                    final visibleCameraBottom =
                        viewportHeight * (1.0 - _sheetMinSize);
                    final scanCenterY =
                        topSafe + (visibleCameraBottom - topSafe) / 2;
                    final scanBoxRect = Rect.fromCenter(
                      center: Offset(viewportWidth / 2, scanCenterY),
                      width: 250,
                      height: 120,
                    );

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _scannerController,
                          scanWindow: scanBoxRect,
                          errorBuilder: (context, error) {
                            return Container(
                              color: Colors.black,
                              padding: EdgeInsets.fromLTRB(
                                32,
                                topSafe,
                                32,
                                viewportHeight * _sheetMinSize,
                              ),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.triangleAlert,
                                    color: Colors.white70,
                                    size: 32,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    error.errorDetails?.message ??
                                        'Camera unavailable on this device.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                          onDetect: (capture) {
                            if (_isLoading || _isScannerPaused) return;
                            final List<Barcode> barcodes = capture.barcodes;
                            for (final barcode in barcodes) {
                              final rawVal = barcode.rawValue;
                              if (rawVal != null) {
                                final cleanBarcode = rawVal.replaceAll(
                                  RegExp(r'[^0-9]'),
                                  '',
                                );

                                // 1. Strict validation: skip partial scans that fail checksum directly
                                if (!MetadataEngineService.isValidBarcodeChecksum(
                                  cleanBarcode,
                                )) {
                                  _pendingBarcode = null;
                                  _pendingCount = 0;
                                  continue;
                                }

                                // 2. Double-frame agreement check (requires 2 consecutive identical frames)
                                if (cleanBarcode == _pendingBarcode) {
                                  _pendingCount++;
                                } else {
                                  _pendingBarcode = cleanBarcode;
                                  _pendingCount = 1;
                                }

                                if (_pendingCount >= 2) {
                                  _pendingBarcode = null;
                                  _pendingCount = 0;
                                  if (_submitBarcode(cleanBarcode)) break;
                                }
                              }
                            }
                          },
                        ),
                        // Viewport mask overlay
                        CustomPaint(
                          painter: ScannerOverlayPainter(
                            scanBoxRect: scanBoxRect,
                          ),
                        ),
                        // Overlay frame and Animated Laser
                        Positioned.fromRect(
                          rect: scanBoxRect,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: 250,
                              height: 120,
                              decoration: BoxDecoration(
                                color: _isFlashing
                                    ? Colors.green.withValues(alpha: 0.25)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: _isFlashing
                                      ? Colors.greenAccent
                                      : (isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.primary),
                                  width: 2.5,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Stack(
                                children: [
                                  if (disableAnimations)
                                    Positioned(
                                      top: 58,
                                      left: 0,
                                      right: 0,
                                      child: Container(
                                        height: 3,
                                        decoration: BoxDecoration(
                                          boxShadow: [
                                            BoxShadow(
                                              color:
                                                  (isDark
                                                          ? AppColors
                                                                .darkPrimary
                                                          : AppColors.primary)
                                                      .withValues(alpha: 0.8),
                                              blurRadius: 8,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                          gradient: LinearGradient(
                                            colors: [
                                              (isDark
                                                      ? AppColors.darkPrimary
                                                      : AppColors.primary)
                                                  .withValues(alpha: 0.1),
                                              isDark
                                                  ? AppColors.darkPrimary
                                                  : AppColors.primary,
                                              (isDark
                                                      ? AppColors.darkPrimary
                                                      : AppColors.primary)
                                                  .withValues(alpha: 0.1),
                                            ],
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    AnimatedBuilder(
                                      animation: _laserController,
                                      builder: (context, child) {
                                        return Positioned(
                                          top: _laserController.value * 115,
                                          left: 0,
                                          right: 0,
                                          child: Container(
                                            height: 3,
                                            decoration: BoxDecoration(
                                              boxShadow: [
                                                BoxShadow(
                                                  color:
                                                      (isDark
                                                              ? AppColors
                                                                    .darkPrimary
                                                              : AppColors
                                                                    .primary)
                                                          .withValues(
                                                            alpha: 0.8,
                                                          ),
                                                  blurRadius: 8,
                                                  spreadRadius: 2,
                                                ),
                                              ],
                                              gradient: LinearGradient(
                                                colors: [
                                                  (isDark
                                                          ? AppColors
                                                                .darkPrimary
                                                          : AppColors.primary)
                                                      .withValues(alpha: 0.1),
                                                  isDark
                                                      ? AppColors.darkPrimary
                                                      : AppColors.primary,
                                                  (isDark
                                                          ? AppColors
                                                                .darkPrimary
                                                          : AppColors.primary)
                                                      .withValues(alpha: 0.1),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Camera controls (Torch)
                        Positioned(
                          top: MediaQuery.of(context).padding.top + 72,
                          right: 16,
                          child: Semantics(
                            button: true,
                            label: 'Toggle flashlight',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(100),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: 10,
                                  sigmaY: 10,
                                ),
                                child:
                                    ValueListenableBuilder<MobileScannerState>(
                                      valueListenable: _scannerController,
                                      builder: (context, state, child) {
                                        final isTorchOn =
                                            state.torchState == TorchState.on;
                                        return GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            _scannerController.toggleTorch();
                                          },
                                          child: Container(
                                            constraints: const BoxConstraints(
                                              minWidth: 44,
                                              minHeight: 44,
                                            ),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: isTorchOn
                                                  ? AppColors.primary
                                                        .withValues(alpha: 0.8)
                                                  : Colors.black.withValues(
                                                      alpha: 0.4,
                                                    ),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white.withValues(
                                                  alpha: 0.15,
                                                ),
                                                width: 0.5,
                                              ),
                                            ),
                                            child: Icon(
                                              isTorchOn
                                                  ? LucideIcons.zap
                                                  : LucideIcons.zapOff,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                              ),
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
                                color: Colors.redAccent.withValues(alpha: 0.9),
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
                                    behavior: HitTestBehavior.opaque,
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
                    );
                  },
                ),
              ),
            ),

            // 2. Custom Header (Close button + Title)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Close',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.maybePop(context);
                          },
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.15),
                                width: 0.5,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.x,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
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
                  Semantics(
                    button: true,
                    label: 'Saved draft batches',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () async {
                            HapticFeedback.lightImpact();
                            FocusManager.instance.primaryFocus?.unfocus();
                            _stopScanner();
                            await _showDraftsSheet();
                            if (_sheetController.isAttached &&
                                _sheetController.size <= 0.55) {
                              _startScanner();
                            }
                          },
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.15),
                                width: 0.5,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.folderClosed,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    button: true,
                    label: 'Pre-scan defaults',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () async {
                            if (!_isPro) {
                              _showPaywall();
                              return;
                            }
                            _stopScanner();
                            FocusManager.instance.primaryFocus?.unfocus();
                            final result =
                                await showSpringBottomSheet<ScanDefaults>(
                                  context: context,
                                  useSheetContainer: false,
                                  builder: (context) =>
                                      ScanDefaultsConfigurator(
                                        initialDefaults: _scanDefaults,
                                      ),
                                );
                            _startScanner();
                            if (result != null) {
                              setState(() {
                                _scanDefaults = result;
                              });
                            }
                          },
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color:
                                  (_scanDefaults != null &&
                                      !_scanDefaults!.isEmpty)
                                  ? AppColors.primary.withValues(alpha: 0.85)
                                  : Colors.black.withValues(alpha: 0.4),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    (_scanDefaults != null &&
                                        !_scanDefaults!.isEmpty)
                                    ? Colors.white.withValues(alpha: 0.24)
                                    : Colors.white.withValues(alpha: 0.15),
                                width: 0.5,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.settings2,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Draggable Scrollable Sheet (Queue & Manual Entry)
            DraggableScrollableSheet(
              controller: _sheetController,
              initialChildSize: _sheetMinSize,
              minChildSize: _sheetMinSize,
              maxChildSize: _sheetMaxSize,
              snap: true,
              snapSizes: const [_sheetMinSize, _sheetMidSize, _sheetMaxSize],
              snapAnimationDuration: const Duration(milliseconds: 350),
              builder: (context, scrollController) {
                _listScrollController = scrollController;
                final sheetContainer = Container(
                  decoration: BoxDecoration(
                    color: highContrast
                        ? (isDark ? AppColors.darkSurface : Colors.white)
                        : (isDark
                              ? AppColors.darkSurface.withValues(alpha: 0.85)
                              : Colors.white.withValues(alpha: 0.85)),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.15)
                            : Colors.black.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Scrollbar(
                    controller: scrollController,
                    child: CustomScrollView(
                      controller: scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: GestureDetector(
                              onTap: () {
                                if (_sheetController.isAttached) {
                                  if (_sheetController.size <
                                      _sheetMaxSize - 0.05) {
                                    _sheetController.animateTo(
                                      _sheetMaxSize,
                                      duration:
                                          MediaQuery.disableAnimationsOf(
                                            context,
                                          )
                                          ? Duration.zero
                                          : const Duration(milliseconds: 380),
                                      curve: AppMotion.easeDrawer,
                                    );
                                  } else {
                                    _collapseSheet();
                                  }
                                }
                              },
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.only(
                                top: 8,
                                bottom: 24,
                              ),
                              child: Center(
                                child: Container(
                                  width: 40,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white30
                                        : Colors.black26,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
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
                                      focusNode: _manualFocusNode,
                                      keyboardType: TextInputType.number,
                                      textInputAction: TextInputAction.search,
                                      autocorrect: false,
                                      onSubmitted: (_) =>
                                          _submitManualBarcode(),
                                      decoration: InputDecoration(
                                        labelText: 'BARCODE',
                                        labelStyle: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isDark
                                              ? Colors.white70
                                              : Colors.black87,
                                          fontSize: 12,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide(
                                            color: isDark
                                                ? Colors.white30
                                                : Colors.black26,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide(
                                            color: isDark
                                                ? Colors.white24
                                                : Colors.black12,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          borderSide: BorderSide(
                                            color: isDark
                                                ? AppColors.darkPrimary
                                                : AppColors.primary,
                                            width: 1.5,
                                          ),
                                        ),
                                        filled: true,
                                        fillColor: isDark
                                            ? AppColors.darkSurface.withValues(
                                                alpha: 0.5,
                                              )
                                            : AppColors.surface.withValues(
                                                alpha: 0.5,
                                              ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 14,
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 52,
                                    height: 52,
                                      child: BouncingButton(
                                        onPressed: _submitManualBarcode,
                                        padding: EdgeInsets.zero,
                                      borderRadius: 16,
                                      child: const Icon(
                                        LucideIcons.search,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 52,
                                    height: 52,
                                      child: BouncingButton(
                                        onPressed: () {
                                          FocusManager.instance.primaryFocus
                                              ?.unfocus();
                                          _stopScanner();
                                          Navigator.pushNamed<dynamic>(
                                          context,
                                          AppRoutes.listingForm,
                                          arguments: const ListingFormRouteArgs(
                                            barcode: '',
                                            discogsData: <dynamic, dynamic>{},
                                          ),
                                        ).then((result) {
                                          if (result != null && result is Map) {
                                            setState(() {
                                              _manualItems.insert(0, {
                                                'barcode': '',
                                                'data': <String, dynamic>{},
                                                'scannedAt': DateTime.now(),
                                                'price': result['price'],
                                                'condition':
                                                    result['condition'],
                                                'grading_method':
                                                    result['grading_method'],
                                                'does_skip':
                                                    result['does_skip'],
                                                'notes': result['notes'],
                                                'title': result['title'],
                                                'artist': result['artist'],
                                                'genres': result['genres'],
                                                'media_type':
                                                    result['media_type'],
                                                'custom_images':
                                                    result['custom_images'],
                                                'quantity': 1,
                                              });
                                              _autoSave();
                                            });
                                          }
                                          _startScanner();
                                        });
                                      },
                                      backgroundColor: isDark
                                          ? const Color(0xFF27272A)
                                          : const Color(0xFFE4E4E7),
                                      foregroundColor: isDark
                                          ? Colors.white
                                          : Colors.black,
                                      padding: EdgeInsets.zero,
                                      borderRadius: 16,
                                      child: Icon(
                                        LucideIcons.filePlus,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 32),

                              // Scanned Queue Section
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                      '${totalQueuedQuantity.humanizedCount()} items',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ),

                      if (_queuedItems.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Center(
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
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList.builder(
                            itemCount: _queuedItems.length,
                            itemBuilder: (context, index) {
                              final item = _queuedItems[index];
                              final data = item['data'] ?? <String, dynamic>{};

                              final bool isInvalid =
                                  _showValidationErrors &&
                                  (item['price'] == null ||
                                      item['condition'] == null);

                              return QueueItemCard(
                                key: Key(
                                  item['id']?.toString() ??
                                      UniqueKey().toString(),
                                ),
                                item: item,
                                isFirst: index == 0,
                                isSelected: _selectedIndexes.contains(index),
                                isSelectionMode: _selectedIndexes.isNotEmpty,
                                isInvalid: isInvalid,
                                isPro: _isPro,
                                onSplit: () => _splitItem(index),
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
                                onPriceTapped: () => _editPrice(
                                  index,
                                  item['price']?.toString(),
                                ),
                                onConditionTapped: () => _editCondition(
                                  index,
                                  item['condition'] as String?,
                                ),
                                onPhotoTapped: () => _editPhoto(index),
                                onDelete: () {
                                  final deletedItem = _queuedItems[index];
                                  final wasSelected = _selectedIndexes.contains(
                                    index,
                                  );
                                  final title =
                                      deletedItem['title'] ??
                                      (deletedItem['data']?['results']
                                                  ?.isNotEmpty ==
                                              true
                                          ? deletedItem['data']['results'][0]['title']
                                          : 'Album');

                                  setState(() {
                                    _queuedItems.removeAt(index);
                                    _selectedIndexes.remove(index);
                                    _autoSave();
                                  });

                                  bool undone = false;
                                  AppSnackBar.show(
                                    context,
                                    message: 'Deleted "$title"',
                                    actionLabel: 'Undo',
                                    onActionPressed: () {
                                      if (undone) return;
                                      undone = true;
                                      setState(() {
                                        _queuedItems.insert(index, deletedItem);
                                        if (wasSelected) {
                                          _selectedIndexes.add(index);
                                        }
                                        _autoSave();
                                      });
                                    },
                                  );
                                },
                                onTap: () {
                                  _stopScanner();
                                  Navigator.pushNamed<dynamic>(
                                    context,
                                    AppRoutes.listingForm,
                                    arguments: ListingFormRouteArgs(
                                      barcode: item['barcode'] as String? ?? '',
                                      discogsData:
                                          data as Map<dynamic, dynamic>,
                                      initialPrice: item['price']?.toString(),
                                      initialCondition:
                                          item['condition'] as String?,
                                      initialGradingMethod:
                                          item['grading_method'] as String?,
                                      initialDoesSkip:
                                          item['does_skip'] as bool?,
                                      initialNotes: item['notes'] as String?,
                                      initialGenres: item['genres'] != null
                                          ? List<String>.from(
                                              item['genres']
                                                  as Iterable<Object?>,
                                            )
                                          : null,
                                      initialMediaType:
                                          item['media_type'] as String?,
                                      initialCustomImages:
                                          item['custom_images'] != null
                                          ? List<String>.from(
                                              item['custom_images']
                                                  as Iterable<Object?>,
                                            )
                                          : null,
                                      initialTitle: item['title'] as String?,
                                      initialArtist: item['artist'] as String?,
                                    ),
                                  ).then((result) {
                                    if (result != null && result is Map) {
                                      if (result['published'] == true) {
                                        setState(() {
                                          _queuedItems.removeAt(index);
                                          _selectedIndexes.remove(index);
                                          _autoSave();
                                        });
                                      } else {
                                        setState(() {
                                          item['price'] = result['price'];
                                          item['condition'] =
                                              result['condition'];
                                          item['grading_method'] =
                                              result['grading_method'];
                                          item['does_skip'] =
                                              result['does_skip'];
                                          item['notes'] = result['notes'];
                                          item['title'] = result['title'];
                                          item['artist'] = result['artist'];
                                          item['genres'] = result['genres'];
                                          item['media_type'] =
                                              result['media_type'];
                                          item['custom_images'] =
                                              result['custom_images'];
                                          item['status'] =
                                              'success'; // Manually resolved, mark success
                                          _autoSave();
                                        });
                                      }
                                    }
                                    if (_sheetController.size <= 0.55) {
                                      _startScanner();
                                    }
                                  });
                                },
                              );
                            },
                          ),
                        ),

                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 32),

                              // Manually Added Queue Section
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                        '${totalManualQuantity.humanizedCount()} items',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ),

                      if (_manualItems.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Center(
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
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList.builder(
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
                                child: InteractiveCard(
                                  onTap: () {
                                    _stopScanner();
                                    Navigator.pushNamed<dynamic>(
                                      context,
                                      AppRoutes.listingForm,
                                      arguments: ListingFormRouteArgs(
                                        barcode: '',
                                        discogsData: const <dynamic, dynamic>{},
                                        initialPrice: item['price']?.toString(),
                                        initialCondition:
                                            item['condition'] as String?,
                                        initialGradingMethod:
                                            item['grading_method'] as String?,
                                        initialDoesSkip:
                                            item['does_skip'] as bool?,
                                        initialNotes: item['notes'] as String?,
                                        initialGenres: item['genres'] != null
                                            ? List<String>.from(
                                                item['genres']
                                                    as Iterable<Object?>,
                                              )
                                            : null,
                                        initialMediaType:
                                            item['media_type'] as String?,
                                        initialTitle: item['title'] as String?,
                                        initialArtist:
                                            item['artist'] as String?,
                                        initialCustomImages:
                                            item['custom_images'] != null
                                            ? List<String>.from(
                                                item['custom_images']
                                                    as Iterable<Object?>,
                                              )
                                            : null,
                                      ),
                                    ).then((result) {
                                      if (result != null && result is Map) {
                                        if (result['published'] == true) {
                                          setState(() {
                                            _manualItems.removeAt(index);
                                            _autoSave();
                                          });
                                        } else {
                                          setState(() {
                                            item['price'] = result['price'];
                                            item['condition'] =
                                                result['condition'];
                                            item['grading_method'] =
                                                result['grading_method'];
                                            item['does_skip'] =
                                                result['does_skip'];
                                            item['notes'] = result['notes'];
                                            item['title'] = result['title'];
                                            item['artist'] = result['artist'];
                                            item['genres'] = result['genres'];
                                            item['custom_images'] =
                                                result['custom_images'];
                                            _autoSave();
                                          });
                                        }
                                      }
                                      if (_sheetController.size <= 0.55) {
                                        _startScanner();
                                      }
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isInvalid
                                          ? Colors.redAccent.withValues(
                                              alpha: 0.05,
                                            )
                                          : (isDark
                                                ? Colors.white.withValues(
                                                    alpha: 0.05,
                                                  )
                                                : const Color(0xFFF4F4F5)),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isInvalid
                                            ? Colors.redAccent
                                            : (isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.1,
                                                    )
                                                  : Colors.black.withValues(
                                                      alpha: 0.05,
                                                    )),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            setState(() {
                                              _manualItems.removeAt(index);
                                              _autoSave();
                                            });
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.only(right: 12),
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
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child:
                                              (item['custom_images'] != null &&
                                                  (item['custom_images']
                                                          as List)
                                                      .isNotEmpty)
                                              ? ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child:
                                                      ((item['custom_images']
                                                                      as List)
                                                                  .first
                                                              as String)
                                                          .startsWith('http')
                                                      ? ImageFade(
                                                          image: NetworkImage(
                                                            (item['custom_images']
                                                                        as List)
                                                                    .first
                                                                as String,
                                                          ),
                                                          width: 50,
                                                          height: 50,
                                                          fit: BoxFit.cover,
                                                          placeholder: Container(
                                                            color: isDark
                                                                ? Colors.white10
                                                                : Colors
                                                                      .grey
                                                                      .shade100,
                                                          ),
                                                          errorBuilder:
                                                              (
                                                                context,
                                                                exception,
                                                              ) => Container(
                                                                color: isDark
                                                                    ? Colors
                                                                          .white10
                                                                    : Colors
                                                                          .grey
                                                                          .shade100,
                                                                child: Center(
                                                                  child: Icon(
                                                                    Icons
                                                                        .error_outline,
                                                                    size: 20,
                                                                    color: isDark
                                                                        ? Colors
                                                                              .white30
                                                                        : Colors
                                                                              .grey
                                                                              .shade400,
                                                                  ),
                                                                ),
                                                              ),
                                                        )
                                                      : Image.file(
                                                          File(
                                                            (item['custom_images']
                                                                        as List)
                                                                    .first
                                                                as String,
                                                          ),
                                                          width: 50,
                                                          height: 50,
                                                          fit: BoxFit.cover,
                                                        ),
                                                )
                                              : const Icon(
                                                  LucideIcons.edit3,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                (item['title'] == null ||
                                                        item['title']
                                                            .toString()
                                                            .trim()
                                                            .isEmpty)
                                                    ? 'Blank Draft'
                                                    : item['title'] as String,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                (item['artist'] == null ||
                                                        item['artist']
                                                            .toString()
                                                            .trim()
                                                            .isEmpty)
                                                    ? 'Manual entry required'
                                                    : item['artist'] as String,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppColors.textSecondary,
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
                        ),

                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 20),
                              if (_queuedItems.isNotEmpty ||
                                  _manualItems.isNotEmpty)
                                BouncingButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () {
                                          bool hasErrors = false;
                                          for (var item in _queuedItems) {
                                            if (item['grading_method'] ==
                                                null) {
                                              item['grading_method'] =
                                                  'Visual Grade Only';
                                            }
                                            if (item['price'] == null ||
                                                item['condition'] == null ||
                                                item['status'] == 'loading' ||
                                                item['status'] == 'failed') {
                                              hasErrors = true;
                                            }
                                          }
                                          for (var item in _manualItems) {
                                            if (item['grading_method'] ==
                                                null) {
                                              item['grading_method'] =
                                                  'Visual Grade Only';
                                            }
                                            if (item['price'] == null ||
                                                item['condition'] == null) {
                                              hasErrors = true;
                                            }
                                          }

                                          if (hasErrors) {
                                            setState(
                                              () =>
                                                  _showValidationErrors = true,
                                            );
                                            AppSnackBar.show(
                                              context,
                                              message:
                                                  'Please add missing info to highlighted listings.',
                                              isError: true,
                                            );
                                          } else {
                                            setState(
                                              () =>
                                                  _showValidationErrors = false,
                                            );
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
                                          'List ${totalQuantity.humanizedCount()} Items',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              SizedBox(
                                height:
                                    100 +
                                    BottomPadding.of(context) +
                                    MediaQuery.viewInsetsOf(context).bottom,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                );
                return ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: highContrast
                      ? sheetContainer
                      : BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: sheetContainer,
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
      ),
    );
  }

  Future<void> _publishAll() async {
    final client = SupabaseService.instance.client;
    final sellerId = client.auth.currentUser?.id;
    if (sellerId == null) {
      AppSnackBar.show(
        context,
        message: 'Error: Not logged in.',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final allItems = [..._queuedItems, ..._manualItems];
      for (final item in allItems) {
        final data = item['data'] ?? <String, dynamic>{};
        final results = data['results'] as List?;
        final result = (results != null && results.isNotEmpty)
            ? results.first as Map<dynamic, dynamic>
            : <dynamic, dynamic>{};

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

        final rawGenres = item['genres'] != null
            ? List<dynamic>.from(item['genres'] as Iterable<Object?>)
            : (result['genre'] != null
                  ? List<dynamic>.from(result['genre'] as Iterable<Object?>)
                  : <dynamic>[]);
        if (item['genres'] == null && result['style'] != null) {
          rawGenres.addAll(result['style'] as List);
        }
        final genres = SupabaseService.instance.normalizeGenres(rawGenres);
        final discogsId = result['id'] as int?;
        final musicbrainzId = result['musicbrainz_id'] as String?;
        final coverArtUrl = result['cover_image'] as String?;
        final priceCents = (double.parse(item['price']!.toString()) * 100)
            .toInt();

        List<String> imageUrls = [];
        if (item['custom_images'] != null) {
          final customImages = List<String>.from(
            item['custom_images'] as Iterable<Object?>,
          );
          for (int i = 0; i < customImages.length; i++) {
            final path = customImages[i];
            if (path.startsWith('http')) {
              imageUrls.add(path);
            } else {
              final file = File(path);
              final fileName =
                  '${DateTime.now().millisecondsSinceEpoch}_custom_$i.jpg';
              final filePath = '$sellerId/$fileName';
              await client.storage
                  .from('listing_images')
                  .upload(filePath, file);
              final url = client.storage
                  .from('listing_images')
                  .getPublicUrl(filePath);
              imageUrls.add(url);
            }
          }
        }

        final int quantity = (item['quantity'] as int?) ?? 1;
        final List<Map<String, dynamic>> inserts = [];
        for (int q = 0; q < quantity; q++) {
          inserts.add({
            'seller_id': sellerId,
            'title': title,
            'artist': artist,
            'media_type': item['media_type'] ?? 'CD',
            'release_year': releaseYear,
            'genre': genres,
            'barcode': item['barcode'],
            'condition_grade': item['condition'],
            'grading_method': item['grading_method'],
            'price_cents': priceCents,
            'quantity': 1,
            'cover_art_url': coverArtUrl,
            'image_urls': imageUrls,
            'discogs_id': discogsId == 0 ? null : discogsId,
            'musicbrainz_id': musicbrainzId,
            'is_sold': false,
            'does_skip': item['does_skip'],
            'notes': item['notes'] ?? '',
          });
        }
        await client.from('listings').insert(inserts);
      }

      setState(() {
        _queuedItems.clear();
        _manualItems.clear();
        _activeDraftId = null;
        _activeDraftName = null;
        _isLoading = false;
        _showValidationErrors = false;
      });
      await ScanDraftsService.instance.clearActiveSession();

      int totalCopies = 0;
      for (final item in allItems) {
        totalCopies += (item['quantity'] as int? ?? 1);
      }

      if (mounted) {
        AppSnackBar.show(
          context,
          message:
              'Successfully published ${totalCopies.humanizedCount()} listings!',
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        AppSnackBar.show(
          context,
          message: 'Error publishing listings: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _showDraftsSheet() {
    FocusManager.instance.primaryFocus?.unfocus();
    return showSpringBottomSheet<dynamic>(
      context: context,
      useSheetContainer: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final theme = Theme.of(context);
            final isDark = theme.brightness == Brightness.dark;
            final highContrast = MediaQuery.highContrastOf(context);
            final drafts = ScanDraftsService.instance.getDrafts();

            final sheetBody = Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 20,
                right: 20,
                top: 10, // Reduced from 24 to accommodate handle space nicely
              ),
              decoration: BoxDecoration(
                color: highContrast
                    ? (isDark ? const Color(0xFF18181B) : Colors.white)
                    : (isDark
                          ? const Color(0xFF18181B).withValues(alpha: 0.85)
                          : Colors.white.withValues(alpha: 0.85)),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black12,
                  width: 0.5,
                ),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Draggable Handle
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Center(
                      child: Text(
                        'Draft Batches',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (totalItems > 0) ...[
                      if (_activeDraftId != null) ...[
                        BouncingButton(
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            Navigator.pop(context); // Close bottom sheet
                            setState(() => _isLoading = true);
                            await ScanDraftsService.instance.updateDraft(
                              _activeDraftId!,
                              _queuedItems,
                              _manualItems,
                            );
                            if (!mounted) return;
                            setState(() {
                              _queuedItems.clear();
                              _manualItems.clear();
                              _activeDraftId = null;
                              _activeDraftName = null;
                              _isLoading = false;
                            });
                            await ScanDraftsService.instance
                                .clearActiveSession();
                            if (context.mounted) {
                              AppSnackBar.show(
                                context,
                                message: 'Draft updated successfully!',
                              );
                            }
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                LucideIcons.save,
                                size: 18,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'UPDATE "${_activeDraftName?.toUpperCase()}"',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      BouncingButton(
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          Navigator.pop(context); // Close bottom sheet
                          setState(() => _isLoading = true);
                          final nextName = _generateNextDraftName();
                          await ScanDraftsService.instance.saveDraft(
                            nextName,
                            _queuedItems,
                            _manualItems,
                          );
                          if (!mounted) return;
                          setState(() {
                            _queuedItems.clear();
                            _manualItems.clear();
                            _activeDraftId = null;
                            _activeDraftName = null;
                            _isDirty = false;
                            _isLoading = false;
                          });
                          await ScanDraftsService.instance.clearActiveSession();
                          if (context.mounted) {
                            AppSnackBar.show(
                              context,
                              message: 'Saved as "$nextName"!',
                            );
                          }
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              LucideIcons.folderPlus,
                              size: 18,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _activeDraftId != null
                                  ? 'SAVE AS NEW BATCH'
                                  : 'SAVE CURRENT QUEUE AS DRAFT (${totalItems.humanizedCount()})',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    const Text(
                      'SAVED DRAFTS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textSecondary,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (drafts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.03)
                                    : Colors.black.withValues(alpha: 0.03),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                LucideIcons.folderOpen,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.3)
                                    : Colors.black.withValues(alpha: 0.3),
                                size: 40,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No Saved Batches',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white54 : Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Scanned queues you save will appear here.',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.3)
                                    : Colors.black.withValues(alpha: 0.3),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.45,
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: drafts.length,
                          itemBuilder: (context, index) {
                            final draft = drafts[index];
                            final title = draft['name'] ?? 'Untitled Batch';
                            final qItems =
                                (draft['queued_items'] as List?)?.length ?? 0;
                            final mItems =
                                (draft['manual_items'] as List?)?.length ?? 0;
                            final total = qItems + mItems;
                            final updatedStr = draft['updated_at'] as String?;
                            final updatedAt = updatedStr != null
                                ? DateTime.tryParse(updatedStr)
                                : null;
                            final List<Map<String, dynamic>> allItems = [
                              ...((draft['queued_items'] as List?)?.map(
                                    (e) => Map<String, dynamic>.from(e as Map),
                                  ) ??
                                  []),
                              ...((draft['manual_items'] as List?)?.map(
                                    (e) => Map<String, dynamic>.from(e as Map),
                                  ) ??
                                  []),
                            ];

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(
                                        0xFF27272A,
                                      ).withValues(alpha: 0.4)
                                    : Colors.white.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.black.withValues(alpha: 0.05),
                                  width: 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      Navigator.pop(context);
                                      _loadDraft(draft);
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 14,
                                      ),
                                      child: Row(
                                        children: [
                                          _buildDraftPreviewCollage(
                                            allItems,
                                            isDark,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  title as String,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    letterSpacing: -0.2,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${(total as num).humanizedCount()} items • Saved ${updatedAt != null ? updatedAt.formattedDateTime(Localizations.localeOf(context).languageCode) : "unknown"}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: isDark
                                                        ? Colors.white60
                                                        : Colors.black54,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              LucideIcons.trash2,
                                              color: Colors.redAccent,
                                              size: 20,
                                            ),
                                            onPressed: () async {
                                              HapticFeedback.mediumImpact();
                                              await ScanDraftsService.instance
                                                  .deleteDraft(
                                                    draft['id'] as String,
                                                  );
                                              if (mounted) {
                                                try {
                                                  setSheetState(() {});
                                                } catch (_) {}
                                              }
                                            },
                                          ),
                                          Icon(
                                            LucideIcons.chevronRight,
                                            color: isDark
                                                ? Colors.white.withValues(
                                                    alpha: 0.3,
                                                  )
                                                : Colors.black.withValues(
                                                    alpha: 0.3,
                                                  ),
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: highContrast
                  ? sheetBody
                  : BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: sheetBody,
                    ),
            );
          },
        );
      },
    );
  }

  void _loadDraft(Map<String, dynamic> draft) {
    setState(() {
      _queuedItems.clear();
      _queuedItems.addAll(
        ((draft['queued_items'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            []),
      );
      _manualItems.clear();
      _manualItems.addAll(
        ((draft['manual_items'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            []),
      );
      _activeDraftId = draft['id'] as String?;
      _activeDraftName = draft['name'] as String?;
      _isDirty = false;
    });
    _autoSave(markDirty: false);
    _checkStaleDraft(draft);
  }

  void _checkStaleDraft(Map<String, dynamic> draft) {
    final updatedStr = draft['updated_at'] as String?;
    if (updatedStr != null) {
      final updatedAt = DateTime.tryParse(updatedStr);
      if (updatedAt != null) {
        final age = DateTime.now().difference(updatedAt);
        if (age.inDays >= 14) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            AppSnackBar.show(
              context,
              message:
                  'Note: loaded draft is over 14 days old. Double-check prices and condition grading.',
            );
          });
        }
      }
    }
  }

  Widget _buildDraftPreviewCollage(
    List<Map<String, dynamic>> items,
    bool isDark,
  ) {
    return ScanListingScreen.buildDraftPreviewCollage(items, isDark);
  }
}

class ScannerOverlayPainter extends CustomPainter {
  final Rect scanBoxRect;
  final double borderRadius;

  ScannerOverlayPainter({required this.scanBoxRect, this.borderRadius = 16.0});

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(scanBoxRect, Radius.circular(borderRadius)),
      );

    // Combine them to get the background mask with a hole
    final maskPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );

    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;

    canvas.drawPath(maskPath, paint);
  }

  @override
  bool shouldRepaint(covariant ScannerOverlayPainter oldDelegate) {
    return oldDelegate.scanBoxRect != scanBoxRect ||
        oldDelegate.borderRadius != borderRadius;
  }
}
