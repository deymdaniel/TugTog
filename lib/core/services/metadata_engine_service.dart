import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'package:http/http.dart' as http;
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tugtog/core/services/supabase_service.dart';

class MetadataSearchRequest {
  final String id;
  final String? barcode;
  final String? query;
  final String? catno;

  MetadataSearchRequest({
    required this.id,
    this.barcode,
    this.query,
    this.catno,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'barcode': barcode,
    'query': query,
    'catno': catno,
  };
}

class MetadataSearchResponse {
  final String id;
  final String? barcode;
  final String? query;
  final String? catno;
  final bool success;
  final Map<String, dynamic>? data;
  final String? errorMessage;
  final DateTime timestamp;

  MetadataSearchResponse({
    required this.id,
    this.barcode,
    this.query,
    this.catno,
    required this.success,
    this.data,
    this.errorMessage,
  }) : timestamp = DateTime.now();
}

class MetadataEngineService {
  static final MetadataEngineService instance =
      MetadataEngineService._internal();

  MetadataEngineService._internal();

  Isolate? _isolate;
  SendPort? _isolateSendPort;
  ReceivePort? _receivePort;
  Box<String>? _queueBox;
  StreamController<MetadataSearchResponse> _resultController =
      StreamController<MetadataSearchResponse>.broadcast();

  Stream<MetadataSearchResponse> get results {
    if (_resultController.isClosed) {
      _resultController = StreamController<MetadataSearchResponse>.broadcast();
    }
    return _resultController.stream;
  }

  void _emitResult(MetadataSearchResponse response) {
    if (!_resultController.isClosed) {
      _resultController.add(response);
    }
  }

  bool get isInitialized => _isolate != null;

  Future<void> initialize() async {
    if (isInitialized) return;
    if (_resultController.isClosed) {
      _resultController = StreamController<MetadataSearchResponse>.broadcast();
    }

    if (Hive.isBoxOpen('metadata_queue')) {
      _queueBox = Hive.box<String>('metadata_queue');
    } else {
      _queueBox = await Hive.openBox<String>('metadata_queue');
    }
    _receivePort = ReceivePort();
    final completer = Completer<void>();

    _isolate = await Isolate.spawn(_isolateEntry, _receivePort!.sendPort);

    _receivePort!.listen((message) async {
      if (message is SendPort) {
        _isolateSendPort = message;
        if (!completer.isCompleted) completer.complete();
      } else if (message is MetadataSearchResponse) {
        try {
          // Step C: Fallback to Discogs Edge Function if MusicBrainz failed
          if (!message.success && message.barcode != null) {
            try {
              final cleanBarcode = message.barcode!.replaceAll(
                RegExp(r'[^0-9]'),
                '',
              );
              final fallback = await SupabaseService.instance.client.functions
                  .invoke('discogs-fallback', body: {'barcode': cleanBarcode});
              if (fallback.data != null && fallback.data['success'] == true) {
                final discogsData =
                    fallback.data['data'] as Map<String, dynamic>?;
                final newRes = MetadataSearchResponse(
                  id: message.id,
                  barcode: message.barcode,
                  success: true,
                  data: discogsData,
                );

                // Cache Discogs result (Step D)
                try {
                  if (discogsData != null) {
                    await SupabaseService.instance.client
                        .from('musicbrainz_cache')
                        .insert({
                          'barcode': cleanBarcode,
                          'title': discogsData['title'],
                          'artist': discogsData['artist'],
                          'format': discogsData['format'],
                          'cover_image': discogsData['cover_image'],
                          'genres': discogsData['genre'],
                          'discovered_by': SupabaseService
                              .instance
                              .client
                              .auth
                              .currentUser
                              ?.id,
                        });
                  }
                } catch (e) {
                  // Ignore cache insertion errors
                }

                await _queueBox?.delete(newRes.id);
                _emitResult(newRes);
                return; // Discogs fallback succeeded, skip emitting original failure
              }
            } catch (fallbackErr) {
              // Fallback failed, continue to emit the original MusicBrainz error
            }
          }

          await _queueBox?.delete(message.id);

          // If it was a successful external fetch via barcode, cache it permanently in Supabase
          if (message.success &&
              message.data != null &&
              message.barcode != null) {
            try {
              final results = message.data!['results'];
              final genres = (results is List && results.isNotEmpty)
                  ? results[0]['genre']
                  : null;
              final cleanBarcode = message.barcode!.replaceAll(
                RegExp(r'[^0-9]'),
                '',
              );
              await SupabaseService.instance.client
                  .from('musicbrainz_cache')
                  .insert({
                    'barcode': cleanBarcode,
                    'musicbrainz_id': message.data!['musicbrainz_id'],
                    'title': message.data!['title'],
                    'artist': message.data!['artist'],
                    'format': message.data!['format'],
                    'cover_image': message.data!['cover_image'],
                    'genres': genres,
                    'discovered_by':
                        SupabaseService.instance.client.auth.currentUser?.id,
                  });
            } catch (e) {
              // Already cached or insert failed due to duplicate PK, safe to ignore
            }
          }
        } catch (e) {
          // Safety net: catch ANY unexpected error in the handler
        } finally {
          // ALWAYS emit the response — never let any error block the scanner UI
          _emitResult(message);
        }
      }
    });

    await completer.future;

    if (_queueBox != null && _queueBox!.isNotEmpty) {
      for (var key in _queueBox!.keys) {
        final jsonString = _queueBox!.get(key);
        if (jsonString != null) {
          try {
            final map = jsonDecode(jsonString) as Map<String, dynamic>;
            _isolateSendPort!.send(
              MetadataSearchRequest(
                id: map['id'] as String,
                barcode: map['barcode'] as String?,
                query: map['query'] as String?,
                catno: map['catno'] as String?,
              ),
            );
          } catch (e) {
            await _queueBox!.delete(key);
          }
        }
      }
    }
  }

  String searchBarcode(String barcode) {
    if (_isolateSendPort == null) {
      throw StateError('MetadataEngineService not initialized.');
    }
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    _runSearchBarcode(id, barcode);
    return id;
  }

  Future<void> _runSearchBarcode(String id, String barcode) async {
    final cleanBarcode = barcode.replaceAll(RegExp(r'[^0-9]'), '');

    // Optimize database cache check to support multi-format lookups
    final List<String> barcodeOptions = [cleanBarcode];
    if (cleanBarcode.length == 13 && cleanBarcode.startsWith('0')) {
      barcodeOptions.add(cleanBarcode.substring(1));
    } else if (cleanBarcode.length == 12) {
      barcodeOptions.add('0$cleanBarcode');
    }

    // Step A: Query Supabase Cache First (Instant Returns for Cached items)
    try {
      final cachedList = await SupabaseService.instance.client
          .from('musicbrainz_cache')
          .select()
          .inFilter('barcode', barcodeOptions);

      if (cachedList.isNotEmpty) {
        final cached = cachedList.first;
        final response = MetadataSearchResponse(
          id: id,
          barcode: barcode,
          success: true,
          data: {
            'results': [
              {
                'title': cached['title'],
                'artist': cached['artist'],
                'format': [cached['format']],
                'cover_image': cached['cover_image'],
                'genre': cached['genres'] ?? <String>[],
                'id': null,
                'musicbrainz_id': cached['musicbrainz_id'],
              },
            ],
          },
        );
        _emitResult(response);
        return;
      }
    } catch (e) {
      // Supabase query failed, fallback to isolate search
    }

    // Step B: Not in cache. Send to Isolate to fetch from MusicBrainz using Device IP
    final request = MetadataSearchRequest(id: id, barcode: barcode);
    await _queueBox?.put(id, jsonEncode(request.toJson()));
    _isolateSendPort!.send(request);
  }

  String searchQuery(String query) {
    if (_isolateSendPort == null) {
      throw StateError('MetadataEngineService not initialized.');
    }
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    _runSearchQuery(id, query);
    return id;
  }

  Future<void> _runSearchQuery(String id, String query) async {
    final request = MetadataSearchRequest(id: id, query: query);
    await _queueBox?.put(id, jsonEncode(request.toJson()));
    _isolateSendPort!.send(request);
  }

  Future<void> dispose() async {
    _receivePort?.close();
    _isolate?.kill(priority: Isolate.beforeNextEvent);
    _isolate = null;
    _isolateSendPort = null;
    await _queueBox?.close();
    _queueBox = null;
    if (!_resultController.isClosed) {
      await _resultController.close();
    }
  }

  static void _isolateEntry(SendPort mainSendPort) {
    final isolateReceivePort = ReceivePort();
    mainSendPort.send(isolateReceivePort.sendPort);

    final List<MetadataSearchRequest> queue = [];
    bool isProcessing = false;
    DateTime lastRequestTime = DateTime.fromMillisecondsSinceEpoch(0);

    isolateReceivePort.listen((message) async {
      if (message is MetadataSearchRequest) {
        queue.add(message);
        if (!isProcessing) {
          isProcessing = true;
          while (queue.isNotEmpty) {
            final request = queue.removeAt(0);

            // Rate-limiting interval of 1.05s per IP to respect MusicBrainz Public API limits
            final now = DateTime.now();
            final elapsed = now.difference(lastRequestTime);
            const minInterval = Duration(milliseconds: 1050);
            if (elapsed < minInterval) {
              await Future<void>.delayed(minInterval - elapsed);
            }

            lastRequestTime = DateTime.now();
            final response = await _fetchFromMusicBrainz(request);
            mainSendPort.send(response);
          }
          isProcessing = false;
        }
      }
    });
  }

  static Future<MetadataSearchResponse> _fetchFromMusicBrainz(
    MetadataSearchRequest request,
  ) async {
    try {
      String queryStr = '';
      if (request.barcode != null) {
        final cleanBarcode = request.barcode!.replaceAll(RegExp(r'[^0-9]'), '');
        if (cleanBarcode.length == 13 && cleanBarcode.startsWith('0')) {
          final upcBarcode = cleanBarcode.substring(1);
          queryStr = 'barcode:$cleanBarcode OR barcode:$upcBarcode';
        } else if (cleanBarcode.length == 12) {
          queryStr = 'barcode:$cleanBarcode OR barcode:0$cleanBarcode';
        } else {
          queryStr = 'barcode:$cleanBarcode';
        }
      } else if (request.query != null) {
        queryStr = request.query!;
      } else if (request.catno != null) {
        queryStr = 'catno:${request.catno}';
      }

      final searchStartTime = DateTime.now();
      final url = Uri.https('musicbrainz.org', '/ws/2/release/', {
        'query': queryStr,
        'fmt': 'json',
      });
      final response = await http.get(
        url,
        headers: {'User-Agent': 'TugTogApp/1.0.0 ( contact@tugtog.com )'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final releases = data['releases'] as List<dynamic>?;

        if (releases != null && releases.isNotEmpty) {
          final firstRelease = releases[0] as Map<String, dynamic>;

          final artistCredits = firstRelease['artist-credit'] as List<dynamic>?;
          String artistName = 'Unknown Artist';
          if (artistCredits != null && artistCredits.isNotEmpty) {
            final firstCredit = artistCredits[0] as Map<String, dynamic>;
            artistName = firstCredit['name'] as String? ?? 'Unknown Artist';
          }

          final title = firstRelease['title'] as String? ?? 'Unknown Title';
          final mbId = firstRelease['id'];

          String formatName = 'CD';
          final media = firstRelease['media'] as List<dynamic>?;
          if (media != null && media.isNotEmpty) {
            final firstMedia = media[0] as Map<String, dynamic>;
            formatName = firstMedia['format'] as String? ?? 'CD';
          }

          final releaseGroup =
              firstRelease['release-group'] as Map<String, dynamic>?;
          String? coverImageUrl;
          if (releaseGroup != null && releaseGroup['id'] != null) {
            coverImageUrl =
                'https://coverartarchive.org/release-group/${releaseGroup['id']}/front';
          } else if (mbId != null) {
            coverImageUrl = 'https://coverartarchive.org/release/$mbId/front';
          }

          // Delay to respect MusicBrainz rate limit of 1 request per second
          final searchElapsed = DateTime.now().difference(searchStartTime);
          if (searchElapsed < const Duration(milliseconds: 1050)) {
            await Future<void>.delayed(
              const Duration(milliseconds: 1050) - searchElapsed,
            );
          }

          final List<String> genres = [];
          if (releaseGroup != null && releaseGroup['id'] != null) {
            try {
              final lookupUrl = Uri.https(
                'musicbrainz.org',
                '/ws/2/release-group/${releaseGroup['id']}',
                {'inc': 'genres+tags', 'fmt': 'json'},
              );
              final lookupRes = await http.get(
                lookupUrl,
                headers: {
                  'User-Agent': 'TugTogApp/1.0.0 ( contact@tugtog.com )',
                },
              );
              if (lookupRes.statusCode == 200) {
                final lookupData =
                    json.decode(lookupRes.body) as Map<String, dynamic>;
                final lookupGenres = lookupData['genres'] as List<dynamic>?;
                if (lookupGenres != null) {
                  for (final g in lookupGenres) {
                    if (g is Map && g['name'] != null) {
                      genres.add(g['name'].toString());
                    }
                  }
                }
                final lookupTags = lookupData['tags'] as List<dynamic>?;
                if (lookupTags != null) {
                  for (final t in lookupTags) {
                    if (t is Map && t['name'] != null) {
                      genres.add(t['name'].toString());
                    }
                  }
                }
              }
            } catch (_) {
              // Ignore lookup errors
            }
          }

          if (genres.isEmpty && mbId != null) {
            try {
              final lookupUrl = Uri.https(
                'musicbrainz.org',
                '/ws/2/release/$mbId',
                {'inc': 'genres+tags', 'fmt': 'json'},
              );
              final lookupRes = await http.get(
                lookupUrl,
                headers: {
                  'User-Agent': 'TugTogApp/1.0.0 ( contact@tugtog.com )',
                },
              );
              if (lookupRes.statusCode == 200) {
                final lookupData =
                    json.decode(lookupRes.body) as Map<String, dynamic>;
                final lookupGenres = lookupData['genres'] as List<dynamic>?;
                if (lookupGenres != null) {
                  for (final g in lookupGenres) {
                    if (g is Map && g['name'] != null) {
                      genres.add(g['name'].toString());
                    }
                  }
                }
                final lookupTags = lookupData['tags'] as List<dynamic>?;
                if (lookupTags != null) {
                  for (final t in lookupTags) {
                    if (t is Map && t['name'] != null) {
                      genres.add(t['name'].toString());
                    }
                  }
                }
              }
            } catch (_) {
              // Ignore lookup errors
            }
          }

          final mappedData = {
            'title': title,
            'artist': artistName,
            'format': formatName,
            'cover_image': coverImageUrl,
            'musicbrainz_id': mbId,
          };

          return MetadataSearchResponse(
            id: request.id,
            barcode: request.barcode,
            query: request.query,
            catno: request.catno,
            success: true,
            data: {
              ...mappedData,
              'results': [
                {
                  'title': title,
                  'artist': artistName,
                  'format': [formatName],
                  'cover_image': coverImageUrl,
                  'genre': genres,
                  'musicbrainz_id': mbId,
                },
              ],
            },
          );
        } else {
          return MetadataSearchResponse(
            id: request.id,
            barcode: request.barcode,
            query: request.query,
            catno: request.catno,
            success: false,
            errorMessage: 'No results found',
          );
        }
      } else {
        return MetadataSearchResponse(
          id: request.id,
          barcode: request.barcode,
          success: false,
          errorMessage: 'MusicBrainz API Error ${response.statusCode}',
        );
      }
    } catch (e) {
      return MetadataSearchResponse(
        id: request.id,
        barcode: request.barcode,
        success: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// Verifies standard Modulo 10 check digit for EAN-13, UPC-A, EAN-8, GTIN-14
  static bool isValidBarcodeChecksum(String barcode) {
    final clean = barcode.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.length != 8 &&
        clean.length != 12 &&
        clean.length != 13 &&
        clean.length != 14) {
      return false;
    }

    int sum = 0;
    final reversedDigits = clean.split('').reversed.toList();
    for (int i = 0; i < reversedDigits.length; i++) {
      final digit = int.parse(reversedDigits[i]);
      if (i % 2 == 0) {
        sum += digit * 1;
      } else {
        sum += digit * 3;
      }
    }
    return sum % 10 == 0;
  }

  /// Computes and appends missing check digit if validation passes, otherwise returns null
  static String? tryToHealOrValidateBarcode(String barcode) {
    final clean = barcode.replaceAll(RegExp(r'[^0-9]'), '');

    if (isValidBarcodeChecksum(clean)) {
      return clean;
    }

    // Try to heal missing check digit:
    // If length is 11, it might be UPC-A missing its check digit
    if (clean.length == 11) {
      final checkDigit = _calculateModulo10CheckDigit(clean);
      final healed = '$clean$checkDigit';
      if (isValidBarcodeChecksum(healed)) return healed;
    }

    // If length is 12, and it wasn't valid as UPC-A, it might be EAN-13 missing its check digit
    if (clean.length == 12) {
      final checkDigit = _calculateModulo10CheckDigit(clean);
      final healed = '$clean$checkDigit';
      if (isValidBarcodeChecksum(healed)) return healed;
    }

    // If length is 7, it might be EAN-8 missing its check digit
    if (clean.length == 7) {
      final checkDigit = _calculateModulo10CheckDigit(clean);
      final healed = '$clean$checkDigit';
      if (isValidBarcodeChecksum(healed)) return healed;
    }

    // If length is 13, it might be GTIN-14 missing its check digit
    if (clean.length == 13) {
      final checkDigit = _calculateModulo10CheckDigit(clean);
      final healed = '$clean$checkDigit';
      if (isValidBarcodeChecksum(healed)) return healed;
    }

    return null;
  }

  static int _calculateModulo10CheckDigit(String data) {
    int sum = 0;
    final reversedDigits = data.split('').reversed.toList();
    for (int i = 0; i < reversedDigits.length; i++) {
      final digit = int.parse(reversedDigits[i]);
      if (i % 2 == 0) {
        sum += digit * 3;
      } else {
        sum += digit * 1;
      }
    }
    final remainder = sum % 10;
    return remainder == 0 ? 0 : 10 - remainder;
  }
}
