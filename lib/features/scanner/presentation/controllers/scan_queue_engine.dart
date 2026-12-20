import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:tugtog/features/scanner/domain/scan_defaults.dart';
import 'package:tugtog/features/scanner/domain/scan_queue_item.dart';
import 'package:tugtog/features/scanner/data/scan_drafts_service.dart';
import 'package:tugtog/core/logging/app_logger.dart';

/// Deep module encapsulating scanner queue state, barcode debouncing,
/// multi-copy auto-grouping/splitting, batch mutations, and transparent
/// disk persistence behind a single clean interface.
class ScanQueueEngine extends ChangeNotifier {
  List<ScanQueueItem> _queuedItems = [];
  List<ScanQueueItem> _manualItems = [];
  ScanDefaults _defaults = ScanDefaults();
  String? _activeDraftId;
  String? _activeDraftName;
  final Set<String> _selectedItemIds = {};

  final Map<String, DateTime> _lastScannedTimes = {};
  Duration _debounceWindow = const Duration(milliseconds: 2000);
  Timer? _autoSaveTimer;

  // Getters
  List<ScanQueueItem> get queuedItems => List.unmodifiable(_queuedItems);
  List<ScanQueueItem> get manualItems => List.unmodifiable(_manualItems);
  ScanDefaults get defaults => _defaults;
  String? get activeDraftId => _activeDraftId;
  String? get activeDraftName => _activeDraftName;
  Set<String> get selectedItemIds => Set.unmodifiable(_selectedItemIds);

  int get totalItemCount => _queuedItems.length + _manualItems.length;

  int get totalCopyQuantity {
    int count = 0;
    for (final item in _queuedItems) {
      count += item.quantity;
    }
    for (final item in _manualItems) {
      count += item.quantity;
    }
    return count;
  }

  set debounceWindow(Duration window) {
    _debounceWindow = window;
  }

  void updateDefaults(ScanDefaults newDefaults) {
    _defaults = newDefaults;
    notifyListeners();
  }

  /// Initialize engine state from persisted active session
  Future<void> initializeSession() async {
    await ScanDraftsService.instance.initialize();
    final data = ScanDraftsService.instance.loadActiveSession();

    final queuedRaw = data['queuedItems'] as List? ?? [];
    final manualRaw = data['manualItems'] as List? ?? [];

    _queuedItems = queuedRaw
        .map((e) => ScanQueueItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    _manualItems = manualRaw
        .map((e) => ScanQueueItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    _activeDraftId = data['activeDraftId'] as String?;
    _activeDraftName = data['activeDraftName'] as String?;
    _selectedItemIds.clear();

    notifyListeners();
  }

  /// Handle barcode scanned from camera with debouncing and instant duplicate grouping
  Future<bool> handleBarcodeScanned(
    String barcode, {
    ScanDefaults? overrideDefaults,
    void Function(String barcode)? customMetadataFetcher,
  }) async {
    final now = DateTime.now();
    final lastTime = _lastScannedTimes[barcode];
    if (lastTime != null && now.difference(lastTime) < _debounceWindow) {
      return false; // Debounced
    }
    _lastScannedTimes[barcode] = now;

    final currentDefaults = overrideDefaults ?? _defaults;
    final defaultPrice = currentDefaults.price != null
        ? double.tryParse(currentDefaults.price!)
        : null;
    final conditionGrade = currentDefaults.condition ?? 'VG+';
    final isPlayTested = currentDefaults.gradingMethod == 'Play-Tested';
    const mediaType = 'Vinyl';

    // 1. Multi-copy auto-grouping check: matching barcode & default attributes
    final index = _queuedItems.indexWhere(
      (item) =>
          item.barcode == barcode &&
          item.mediaType == mediaType &&
          item.conditionGrade == conditionGrade &&
          item.isPlayTested == isPlayTested &&
          item.price == defaultPrice,
    );

    if (index != -1) {
      // Instant O(1) duplicate quantity increment without network call
      final existing = _queuedItems[index];
      _queuedItems[index] = existing.copyWith(quantity: existing.quantity + 1);
      _scheduleAutoSave();
      notifyListeners();
      return true;
    }

    // 2. New scan queue item addition
    final itemId = 'scan_${DateTime.now().microsecondsSinceEpoch}';
    final newItem = ScanQueueItem(
      id: itemId,
      barcode: barcode,
      mediaType: mediaType,
      quantity: 1,
      price: defaultPrice,
      conditionGrade: conditionGrade,
      isPlayTested: isPlayTested,
    );

    _queuedItems.insert(0, newItem);
    _scheduleAutoSave();
    notifyListeners();

    // 3. Optional custom metadata trigger
    if (customMetadataFetcher != null) {
      try {
        customMetadataFetcher(barcode);
      } catch (e, st) {
        AppLogger.error(
          'Custom metadata fetcher error',
          error: e,
          stackTrace: st,
        );
      }
    }

    return true;
  }

  /// Add a manually created queue item
  void addManualItem(ScanQueueItem item) {
    _manualItems.insert(0, item);
    _scheduleAutoSave();
    notifyListeners();
  }

  /// Split multi-copy grouped item into separate copies
  bool splitGroupQuantity(String itemId) {
    final qIndex = _queuedItems.indexWhere((i) => i.id == itemId);
    if (qIndex != -1) {
      final item = _queuedItems[qIndex];
      if (item.quantity <= 1) return false;

      _queuedItems[qIndex] = item.copyWith(quantity: item.quantity - 1);
      final newItem = item.copyWith(
        id: 'split_${DateTime.now().microsecondsSinceEpoch}',
        quantity: 1,
      );
      _queuedItems.insert(qIndex + 1, newItem);
      _scheduleAutoSave();
      notifyListeners();
      return true;
    }

    final mIndex = _manualItems.indexWhere((i) => i.id == itemId);
    if (mIndex != -1) {
      final item = _manualItems[mIndex];
      if (item.quantity <= 1) return false;

      _manualItems[mIndex] = item.copyWith(quantity: item.quantity - 1);
      final newItem = item.copyWith(
        id: 'split_${DateTime.now().microsecondsSinceEpoch}',
        quantity: 1,
      );
      _manualItems.insert(mIndex + 1, newItem);
      _scheduleAutoSave();
      notifyListeners();
      return true;
    }

    return false;
  }

  /// Update single item
  void updateSingleItem(ScanQueueItem updatedItem) {
    final qIndex = _queuedItems.indexWhere((i) => i.id == updatedItem.id);
    if (qIndex != -1) {
      _queuedItems[qIndex] = updatedItem;
      _scheduleAutoSave();
      notifyListeners();
      return;
    }

    final mIndex = _manualItems.indexWhere((i) => i.id == updatedItem.id);
    if (mIndex != -1) {
      _manualItems[mIndex] = updatedItem;
      _scheduleAutoSave();
      notifyListeners();
    }
  }

  // Selection management
  void toggleSelection(String id) {
    if (_selectedItemIds.contains(id)) {
      _selectedItemIds.remove(id);
    } else {
      _selectedItemIds.add(id);
    }
    notifyListeners();
  }

  void selectAll() {
    _selectedItemIds.clear();
    for (final item in _queuedItems) {
      _selectedItemIds.add(item.id);
    }
    for (final item in _manualItems) {
      _selectedItemIds.add(item.id);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedItemIds.clear();
    notifyListeners();
  }

  // Atomic batch mutations
  void updateBatchPrice(double price) {
    if (_selectedItemIds.isEmpty) return;

    for (int i = 0; i < _queuedItems.length; i++) {
      if (_selectedItemIds.contains(_queuedItems[i].id)) {
        _queuedItems[i] = _queuedItems[i].copyWith(price: price);
      }
    }
    for (int i = 0; i < _manualItems.length; i++) {
      if (_selectedItemIds.contains(_manualItems[i].id)) {
        _manualItems[i] = _manualItems[i].copyWith(price: price);
      }
    }
    _scheduleAutoSave();
    notifyListeners();
  }

  void updateBatchCondition(String conditionGrade) {
    if (_selectedItemIds.isEmpty) return;

    for (int i = 0; i < _queuedItems.length; i++) {
      if (_selectedItemIds.contains(_queuedItems[i].id)) {
        _queuedItems[i] = _queuedItems[i].copyWith(
          conditionGrade: conditionGrade,
        );
      }
    }
    for (int i = 0; i < _manualItems.length; i++) {
      if (_selectedItemIds.contains(_manualItems[i].id)) {
        _manualItems[i] = _manualItems[i].copyWith(
          conditionGrade: conditionGrade,
        );
      }
    }
    _scheduleAutoSave();
    notifyListeners();
  }

  void updateBatchTestingTag(bool isPlayTested) {
    if (_selectedItemIds.isEmpty) return;

    for (int i = 0; i < _queuedItems.length; i++) {
      if (_selectedItemIds.contains(_queuedItems[i].id)) {
        _queuedItems[i] = _queuedItems[i].copyWith(isPlayTested: isPlayTested);
      }
    }
    for (int i = 0; i < _manualItems.length; i++) {
      if (_selectedItemIds.contains(_manualItems[i].id)) {
        _manualItems[i] = _manualItems[i].copyWith(isPlayTested: isPlayTested);
      }
    }
    _scheduleAutoSave();
    notifyListeners();
  }

  void deleteSelected() {
    if (_selectedItemIds.isEmpty) return;

    _queuedItems.removeWhere((item) => _selectedItemIds.contains(item.id));
    _manualItems.removeWhere((item) => _selectedItemIds.contains(item.id));
    _selectedItemIds.clear();
    _scheduleAutoSave();
    notifyListeners();
  }

  void deleteItem(String id) {
    _queuedItems.removeWhere((i) => i.id == id);
    _manualItems.removeWhere((i) => i.id == id);
    _selectedItemIds.remove(id);
    _scheduleAutoSave();
    notifyListeners();
  }

  // Draft Management
  Future<void> saveAsNamedDraft(String name) async {
    final queuedMaps = _queuedItems.map((e) => e.toMap()).toList();
    final manualMaps = _manualItems.map((e) => e.toMap()).toList();

    if (_activeDraftId != null) {
      await ScanDraftsService.instance.updateDraft(
        _activeDraftId!,
        queuedMaps,
        manualMaps,
      );
    } else {
      await ScanDraftsService.instance.saveDraft(name, queuedMaps, manualMaps);
    }
    _activeDraftName = name;
    await _persistActiveSession();
    notifyListeners();
  }

  Future<void> loadDraft(Map<String, dynamic> draft) async {
    final queuedRaw = draft['queued_items'] as List? ?? [];
    final manualRaw = draft['manual_items'] as List? ?? [];

    _queuedItems = queuedRaw
        .map((e) => ScanQueueItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    _manualItems = manualRaw
        .map((e) => ScanQueueItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    _activeDraftId = draft['id'] as String?;
    _activeDraftName = draft['name'] as String?;
    _selectedItemIds.clear();

    await _persistActiveSession();
    notifyListeners();
  }

  Future<void> clearSession() async {
    _queuedItems.clear();
    _manualItems.clear();
    _activeDraftId = null;
    _activeDraftName = null;
    _selectedItemIds.clear();

    await ScanDraftsService.instance.clearActiveSession();
    notifyListeners();
  }

  // Transparent debounced auto-persistence
  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 300), () {
      _persistActiveSession();
    });
  }

  Future<void> _persistActiveSession() async {
    final queuedMaps = _queuedItems.map((e) => e.toMap()).toList();
    final manualMaps = _manualItems.map((e) => e.toMap()).toList();

    await ScanDraftsService.instance.saveActiveSession(
      queuedMaps,
      manualMaps,
      activeDraftId: _activeDraftId,
      activeDraftName: _activeDraftName,
    );
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    super.dispose();
  }
}
