import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'package:http/http.dart' as http;
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tugtog/services/supabase_service.dart';

/// Data class representing a search request sent to the isolate.
class DiscogsSearchRequest {
  final String id;
  final String? barcode;
  final String? query;
  final String? catno;
  final String accessToken;
  final String supabaseUrl;

  DiscogsSearchRequest({
    required this.id,
    this.barcode,
    this.query,
    this.catno,
    required this.accessToken,
    required this.supabaseUrl,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'barcode': barcode,
        'query': query,
        'catno': catno,
      };
}

/// Data class representing a search response sent back from the isolate.
class DiscogsSearchResponse {
  final String id;
  final String? barcode;
  final String? query;
  final String? catno;
  final bool success;
  final Map<String, dynamic>? data;
  final String? errorMessage;
  final DateTime timestamp;

  DiscogsSearchResponse({
    required this.id,
    this.barcode,
    this.query,
    this.catno,
    required this.success,
    this.data,
    this.errorMessage,
  }) : timestamp = DateTime.now();
}

class DiscogsQueueService {
  static final DiscogsQueueService instance = DiscogsQueueService._internal();

  DiscogsQueueService._internal();

  Isolate? _isolate;
  SendPort? _isolateSendPort;
  ReceivePort? _receivePort;
  Box<String>? _queueBox;
  final StreamController<DiscogsSearchResponse> _resultController =
      StreamController<DiscogsSearchResponse>.broadcast();

  /// Stream emitting results of lookups processed by the background isolate.
  Stream<DiscogsSearchResponse> get results => _resultController.stream;

  /// Whether the service has been initialized.
  bool get isInitialized => _isolate != null;

  String get _supabaseUrl => SupabaseService.instance.resolvedUrl;
  String get _currentAccessToken => SupabaseService.instance.client.auth.currentSession?.accessToken ?? '';

  /// Initializes the service by spawning the background isolate.
  Future<void> initialize() async {
    if (isInitialized) return;

    _queueBox = await Hive.openBox<String>('discogs_queue');

    _receivePort = ReceivePort();
    final completer = Completer<void>();

    // Spawn the background isolate
    _isolate = await Isolate.spawn(_isolateEntry, _receivePort!.sendPort);

    // Listen to messages from the isolate
    _receivePort!.listen((message) async {
      if (message is SendPort) {
        _isolateSendPort = message;
        if (!completer.isCompleted) {
          completer.complete();
        }
      } else if (message is DiscogsSearchResponse) {
        await _queueBox?.delete(message.id);
        _resultController.add(message);
      }
    });

    await completer.future;

    // Load and resume pending requests from Hive box on startup
    if (_queueBox != null && _queueBox!.isNotEmpty) {
      for (var key in _queueBox!.keys) {
        final jsonString = _queueBox!.get(key);
        if (jsonString != null) {
          try {
            final Map<String, dynamic> map = jsonDecode(jsonString);
            final request = DiscogsSearchRequest(
              id: map['id'],
              barcode: map['barcode'],
              query: map['query'],
              catno: map['catno'],
              accessToken: _currentAccessToken,
              supabaseUrl: _supabaseUrl, // Temporary mapping to avoid breaking old hive data
            );
            _isolateSendPort!.send(request);
          } catch (e) {
            // If data is corrupted, clear it to prevent infinite failure loops
            await _queueBox!.delete(key);
          }
        }
      }
    }
  }

  /// Adds a barcode search request to the background isolate queue.
  Future<void> searchBarcode(String barcode) async {
    if (_isolateSendPort == null) {
      throw StateError('DiscogsQueueService is not initialized or isolate has not established ports.');
    }

    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final request = DiscogsSearchRequest(
      id: id,
      barcode: barcode,
      accessToken: _currentAccessToken,
      supabaseUrl: _supabaseUrl,
    );

    await _queueBox?.put(id, jsonEncode(request.toJson()));
    _isolateSendPort!.send(request);
  }

  /// Adds a text query search request to the background isolate queue.
  Future<void> searchQuery(String query) async {
    if (_isolateSendPort == null) {
      throw StateError('DiscogsQueueService is not initialized or isolate has not established ports.');
    }

    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final request = DiscogsSearchRequest(
      id: id,
      query: query,
      accessToken: _currentAccessToken,
      supabaseUrl: _supabaseUrl,
    );

    await _queueBox?.put(id, jsonEncode(request.toJson()));
    _isolateSendPort!.send(request);
  }

  /// Adds a catalog number search request to the background isolate queue.
  Future<void> searchCatalogNumber(String catno) async {
    if (_isolateSendPort == null) {
      throw StateError('DiscogsQueueService is not initialized or isolate has not established ports.');
    }

    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final request = DiscogsSearchRequest(
      id: id,
      catno: catno,
      accessToken: _currentAccessToken,
      supabaseUrl: _supabaseUrl,
    );

    await _queueBox?.put(id, jsonEncode(request.toJson()));
    _isolateSendPort!.send(request);
  }

  /// Cleans up resources, closing ports and killing the background isolate.
  Future<void> dispose() async {
    _receivePort?.close();
    _isolate?.kill(priority: Isolate.beforeNextEvent);
    _isolate = null;
    _isolateSendPort = null;
    await _queueBox?.close();
    _queueBox = null;
  }

  // -------------------------------------------------------------
  // ISOLATE ENTRY POINT & LOGIC (Runs in a separate thread)
  // -------------------------------------------------------------

  static void _isolateEntry(SendPort mainSendPort) {
    final isolateReceivePort = ReceivePort();
    mainSendPort.send(isolateReceivePort.sendPort);

    final List<DiscogsSearchRequest> queue = [];
    bool isProcessing = false;
    DateTime lastRequestTime = DateTime.fromMillisecondsSinceEpoch(0);

    isolateReceivePort.listen((message) async {
      if (message is DiscogsSearchRequest) {
        queue.add(message);
        if (!isProcessing) {
          isProcessing = true;
          // Sequential queue processor
          while (queue.isNotEmpty) {
            final request = queue.removeAt(0);

            // Enforce strict rate-limiting interval of 3s (edge function now makes up to 3 Discogs calls per scan)
            final now = DateTime.now();
            final elapsed = now.difference(lastRequestTime);
            const minInterval = Duration(milliseconds: 3000);
            if (elapsed < minInterval) {
              await Future.delayed(minInterval - elapsed);
            }

            // Update timestamp to execution time
            lastRequestTime = DateTime.now();

            // Execute the request
            final response = await _executeSearch(request);
            mainSendPort.send(response);
          }
          isProcessing = false;
        }
      }
    });
  }

  static Future<DiscogsSearchResponse> _executeSearch(
      DiscogsSearchRequest request) async {
    final bool isBarcode = request.barcode != null;
    final bool isCatno = request.catno != null;
    final String searchParam = isBarcode
        ? request.barcode!
        : (isCatno ? request.catno! : request.query!);

    if (request.accessToken == 'mock_test' || searchParam.startsWith('mock_')) {
      return DiscogsSearchResponse(
        id: request.id,
        barcode: request.barcode,
        query: request.query,
        catno: request.catno,
        success: true,
        data: {
          'results': [
            {
              'title': searchParam.contains(' - ') ? searchParam : 'Mock Artist - $searchParam',
              'id': 12345,
              'year': '2024',
              'genre': ['Rock'],
              'cover_image': null
            }
          ]
        },
      );
    }

    try {
      final url = Uri.parse('${request.supabaseUrl}/functions/v1/discogs-proxy');
      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer ${request.accessToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'action': isBarcode ? 'search_barcode' : (isCatno ? 'search_catno' : 'search_query'),
          'barcode': request.barcode,
          'catno': request.catno,
          'query': request.query,
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        return DiscogsSearchResponse(
          id: request.id,
          barcode: request.barcode,
          query: request.query,
          catno: request.catno,
          success: true,
          data: data,
        );
      } else {
        return DiscogsSearchResponse(
          id: request.id,
          barcode: request.barcode,
          query: request.query,
          catno: request.catno,
          success: false,
          errorMessage: 'HTTP ${response.statusCode}: ${response.reasonPhrase}',
        );
      }
    } catch (e) {
      return DiscogsSearchResponse(
        id: request.id,
        barcode: request.barcode,
        query: request.query,
        catno: request.catno,
        success: false,
        errorMessage: e.toString(),
      );
    }
  }
}
