# Local Synchronization Queue Design Document

## 1. Goal Description
The objective is to upgrade the existing in-memory queue inside `DiscogsQueueService` to a persistent local synchronization queue using Hive. This ensures search requests (barcodes, spine queries, catalog numbers) are not lost if the app is suspended, terminated, or restarted while processing. It continues to adhere to the strict 1 request per 1.5 seconds rate limit of the Discogs API using a background Dart Isolate.

## 2. Architecture & Design Details

We utilize a dual-component architecture consisting of:
1. **Main Isolate (Persistence and Stream Dispatcher):** Handles app-side service initialization, manages the `discogs_queue` Hive box, saves pending search requests, and deletes them upon successful processing. It exposes a broadcast stream for the UI.
2. **Background Isolate (Worker Thread):** Listens to incoming requests from the main isolate, enforces the sequential 1.5-second throttling delay, executes API searches via HTTP, and returns responses back to the main isolate.

### Data Flow Diagram
```
[UI / Scanner] 
     │
     ▼ (searchBarcode / searchQuery / searchCatalog)
[Main Isolate: DiscogsQueueService] ───(write request JSON)───► [Hive Box: discogs_queue]
     │
     ▼ (send DiscogsSearchRequest over SendPort)
[Background Isolate: Isolate Entry]
     │
     ▼ (Sequential execution with 1.5s delay)
[Discogs API HTTP request]
     │
     ▼ (return DiscogsSearchResponse over mainSendPort)
[Main Isolate: ReceivePort Listener] ───(delete from Hive box)───► [Hive Box: discogs_queue]
     │
     ▼ (emit DiscogsSearchResponse)
[StreamController.broadcast] ───► [UI Screens: ScanListingScreen / SpineOcrScreen]
```

## 3. Data Model Changes

We add a unique identifier `id` to both `DiscogsSearchRequest` and `DiscogsSearchResponse` to map responses back to requests and delete them from Hive.

### `DiscogsSearchRequest` (Updated)
```dart
class DiscogsSearchRequest {
  final String id;
  final String? barcode;
  final String? query;
  final String? catno;
  final String token;
  final String userAgent;

  DiscogsSearchRequest({
    required this.id,
    this.barcode,
    this.query,
    this.catno,
    required this.token,
    required this.userAgent,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'barcode': barcode,
        'query': query,
        'catno': catno,
      };

  factory DiscogsSearchRequest.fromJson(Map<String, dynamic> json, String token, String userAgent) {
    return DiscogsSearchRequest(
      id: json['id'] as String,
      barcode: json['barcode'] as String?,
      query: json['query'] as String?,
      catno: json['catno'] as String?,
      token: token,
      userAgent: userAgent,
    );
  }
}
```

### `DiscogsSearchResponse` (Updated)
```dart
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
```

## 4. Hive Setup and Lifecycle

1. **Hive Initialization:** In `lib/main.dart`, we add `await Hive.initFlutter();` before initializing core services.
2. **Hive Box opening:** In `DiscogsQueueService.initialize()`, we open a Box of type `String` with the name `discogs_queue`.
3. **Persisting Requests:** When `searchBarcode()`, `searchQuery()`, or `searchCatalogNumber()` is called:
   - Generate a unique ID: `DateTime.now().microsecondsSinceEpoch.toString()`.
   - Instantiate `DiscogsSearchRequest`.
   - Store serialized request in Hive: `await _queueBox.put(id, jsonEncode(request.toJson()))`.
   - Send the request to the background isolate.
4. **Deleting Completed Requests:** On receiving a response, the main isolate calls `await _queueBox.delete(response.id)`.

## 5. App Startup / Recovery Flow

Upon `initialize()` of the `DiscogsQueueService`:
1. Initialize the background isolate.
2. Open the `discogs_queue` Hive box.
3. Check for any leftover keys in the Hive box.
4. For each key, deserialize the request, construct the `DiscogsSearchRequest` using current environment tokens, and send it to the background isolate for processing.

## 6. Verification and Testing Plan
1. **Queue Execution Test:** Verify scans function correctly and sequence at the correct 1.5-second interval.
2. **Persistence Test:** Trigger a bulk Spine scan (e.g. 10 items) to load requests into the queue. Restart/kill the app while scanning. Reopen the app and confirm that the remaining scans resume and complete processing automatically.
