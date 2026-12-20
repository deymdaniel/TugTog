import 'dart:io';
import 'dart:math';

void main() {
  stdout.writeln(
    '========================================================================',
  );
  stdout.writeln(
    '               TugTog Listing Velocity & Error Rate Benchmark            ',
  );
  stdout.writeln(
    '========================================================================',
  );
  stdout.writeln(
    'This benchmark simulates and compares listing workflows for physical music',
  );
  stdout.writeln('media (CDs/Vinyl) under three paradigms:');
  stdout.writeln(
    '  1. Manual Mobile Form Entry (Text typing + manual result matching)',
  );
  stdout.writeln(
    '  2. Single-Item Barcode Scanning (Camera scan + auto-fill + review)',
  );
  stdout.writeln(
    '  3. Bulk Barcode Scanning (Continuous scans + batch default configs)',
  );
  stdout.writeln('');

  // 1. Inputs & Constants
  const int targetItems = 20; // Compare listing 20 items

  // Keystrokes & typing parameters (using standard mobile typing speed: 30 WPM / ~150 CPM)
  const double keystrokeSpeedSec =
      0.4; // 0.4s per character (150 chars per minute)
  const double tapSelectorSec =
      1.5; // Time to tap dropdown, check box, or modal
  const double scrollSelectSec =
      6.0; // Time to scroll search results and pick correct press
  const double cameraScanSec = 1.2; // Time to point camera and read barcode
  const double apiRequestSec =
      1.5; // Network latency for external search/fallback
  const double localCacheRequestSec = 0.05; // Supabase cache hit latency (50ms)
  const double cacheHitRate =
      0.75; // 75% of scans hit the local cached table (musicbrainz_cache)
  const double navigationSec = 1.5; // General screen transition latency
  const double submitSec =
      1.0; // Time to tap submit and wait for server response

  // Metadata lengths (average characters)
  const int titleLength = 18;
  const int artistLength = 12;
  const int priceLength = 4;

  // Error probabilities
  const double manualTypoRatePerChar = 0.02; // 2% chance of typo per character
  const double manualWrongPressSelectRate =
      0.15; // 15% chance of picking the wrong edition from list
  const double barcodeScanErrorRate =
      0.002; // 0.2% chance of wrong mapping (Discogs DB error)

  // 2. Calculations

  // --- WORKFLOW A: MANUAL MOBILE ENTRY (Single Item) ---
  // Step 1: Nav to create listing
  const double manualNav = navigationSec;
  // Step 2: Type Title & Artist to search
  const double manualTypeSearch =
      (titleLength + artistLength) * keystrokeSpeedSec;
  // Step 3: Wait for search API
  const double manualSearchWait = apiRequestSec;
  // Step 4: Scroll and select the correct release out of 10+ matching titles
  const double manualScrollSelect = scrollSelectSec;
  // Step 5: Select Condition (Goldmine grid)
  const double manualSelectCondition = tapSelectorSec;
  // Step 6: Select grading tag (Play-tested / Visual)
  const double manualSelectGrading = tapSelectorSec;
  // Step 7: Type price
  const double manualTypePrice = priceLength * keystrokeSpeedSec;
  // Step 8: Tap publish
  const double manualPublish = submitSec;

  const double manualTimePerItem =
      manualNav +
      manualTypeSearch +
      manualSearchWait +
      manualScrollSelect +
      manualSelectCondition +
      manualSelectGrading +
      manualTypePrice +
      manualPublish;

  // Manual Error Rate calculation
  // Typo probability in Title, Artist, or Price: 1 - (1 - rate)^chars
  final double typoProb =
      1.0 -
      pow(
        1.0 - manualTypoRatePerChar,
        titleLength + artistLength + priceLength,
      ).toDouble();
  // Total manual error rate includes typos or wrong press selection
  final double totalManualErrorRate =
      1 - ((1 - typoProb) * (1 - manualWrongPressSelectRate));

  // --- WORKFLOW B: SINGLE BARCODE SCANNING (With auto-fill) ---
  // Step 1: Open scanner
  const double scanOpen = navigationSec;
  // Step 2: Camera scan barcode
  const double scanCamera = cameraScanSec;
  // Step 3: API/Cache fetch latency (weighted average)
  const double scanFetch =
      (cacheHitRate * localCacheRequestSec) +
      ((1 - cacheHitRate) * apiRequestSec);
  // Step 4: Review auto-filled metadata (Title, Artist, Format badge)
  const double scanReview = 2.0;
  // Step 5: Tap Condition
  const double scanSelectCondition = tapSelectorSec;
  // Step 6: Tap grading tag
  const double scanSelectGrading = tapSelectorSec;
  // Step 7: Type price
  const double scanTypePrice = priceLength * keystrokeSpeedSec;
  // Step 8: Tap publish
  const double scanPublish = submitSec;

  const double scanTimePerItem =
      scanOpen +
      scanCamera +
      scanFetch +
      scanReview +
      scanSelectCondition +
      scanSelectGrading +
      scanTypePrice +
      scanPublish;

  // --- WORKFLOW C: BULK BARCODE SCANNING (High-Velocity Mode) ---
  // Simulates scanning a batch of items continuously, then configuring default price/condition once.
  double calculateBulkTime(int itemCount) {
    // Step 1: Enter Scan Mode
    const double bulkInit = navigationSec;
    // Step 2: Continuous scanning of N items (haptic cue, reticle flash, queue update)
    // No screen transitions, camera stays active
    final double bulkScanning =
        itemCount * (cameraScanSec + 0.3); // 1.5s per item scan + settle
    // Step 3: API fetches running in background (overlapped during scans, but let's add final queue settle)
    const double bulkFetchSettle = apiRequestSec;
    // Step 4: Open defaults sheet and configure global defaults (applied to all)
    // (e.g. Set all as VG+, Play-Tested, Price = 1500 PHP)
    const double configureDefaults =
        tapSelectorSec * 3 + (priceLength * keystrokeSpeedSec);
    // Step 5: Review batch queue (very fast glance since all pre-populated and defaults set)
    const double bulkReview = 3.0;
    // Step 6: Submit entire batch (one database transaction / batch draft save)
    final double bulkPublish =
        submitSec + (itemCount * 0.1); // ~100ms processing per item

    final double totalBulkTime =
        bulkInit +
        bulkScanning +
        bulkFetchSettle +
        configureDefaults +
        bulkReview +
        bulkPublish;
    return totalBulkTime;
  }

  final double totalBulkTimeForTarget = calculateBulkTime(targetItems);
  final double bulkTimePerItem = totalBulkTimeForTarget / targetItems;

  // 3. Output Results
  stdout.writeln('--- WORKFLOW METRICS (Per Item) ---');
  stdout.writeln(
    '1. Manual Entry:              ${manualTimePerItem.toStringAsFixed(2)} seconds',
  );
  stdout.writeln(
    '2. Single Barcode Scan:       ${scanTimePerItem.toStringAsFixed(2)} seconds',
  );
  stdout.writeln(
    '3. Bulk Barcode Scan (Batch): ${bulkTimePerItem.toStringAsFixed(2)} seconds',
  );
  stdout.writeln('');

  stdout.writeln(
    '--- BATCH EFFICIENCY COMPARISON (Listing $targetItems Items) ---',
  );
  const double totalManualTime = manualTimePerItem * targetItems;
  const double totalScanTime = scanTimePerItem * targetItems;
  final double totalBulkTime = totalBulkTimeForTarget;

  stdout.writeln('Total Time to list $targetItems items:');
  stdout.writeln(
    '  * Manual Entry:              ${(totalManualTime / 60).toStringAsFixed(2)} minutes (${totalManualTime.toStringAsFixed(0)}s)',
  );
  stdout.writeln(
    '  * Single Barcode Scan:       ${(totalScanTime / 60).toStringAsFixed(2)} minutes (${totalScanTime.toStringAsFixed(0)}s)',
  );
  stdout.writeln(
    '  * Bulk Barcode Scan:         ${(totalBulkTime / 60).toStringAsFixed(2)} minutes (${totalBulkTime.toStringAsFixed(0)}s)',
  );
  stdout.writeln('');

  // Calculations for Resume Bullets
  const double singleScanTimeSpeedup =
      ((manualTimePerItem - scanTimePerItem) / manualTimePerItem) * 100;
  final double bulkScanTimeSpeedup =
      ((manualTimePerItem - bulkTimePerItem) / manualTimePerItem) * 100;

  const double singleScanRatePerHour = 3600 / scanTimePerItem;
  final double bulkScanRatePerHour = 3600 / bulkTimePerItem;
  const double manualRatePerHour = 3600 / manualTimePerItem;

  const double throughputIncreaseSingle =
      (singleScanRatePerHour - manualRatePerHour) / manualRatePerHour * 100;
  final double throughputIncreaseBulk =
      (bulkScanRatePerHour - manualRatePerHour) / manualRatePerHour * 100;

  stdout.writeln('--- SPEEDUP & THROUGHPUT METRICS ---');
  stdout.writeln('Single-Item Scanner:');
  stdout.writeln(
    '  * Reduction in listing creation time: ${singleScanTimeSpeedup.toStringAsFixed(1)}%',
  );
  stdout.writeln(
    '  * Increase in throughput (items/hr):   ${throughputIncreaseSingle.toStringAsFixed(0)}% (${manualRatePerHour.toStringAsFixed(1)} -> ${singleScanRatePerHour.toStringAsFixed(1)} items/hr)',
  );
  stdout.writeln('');
  stdout.writeln('Bulk Scanner Mode (Pro Feature):');
  stdout.writeln(
    '  * Reduction in listing creation time: ${bulkScanTimeSpeedup.toStringAsFixed(1)}%',
  );
  stdout.writeln(
    '  * Increase in throughput (items/hr):   ${throughputIncreaseBulk.toStringAsFixed(0)}% (${manualRatePerHour.toStringAsFixed(1)} -> ${bulkScanRatePerHour.toStringAsFixed(1)} items/hr)',
  );
  stdout.writeln('');

  stdout.writeln('--- ACCURACY & ERROR RATE METRICS ---');
  stdout.writeln(
    'Manual Entry Error Rate (Typos or wrong release edition selected):',
  );
  stdout.writeln(
    '  * Estimated: ${(totalManualErrorRate * 100).toStringAsFixed(1)}%',
  );
  stdout.writeln(
    'Barcode Scanning Error Rate (Checksum validation + exact identifier match):',
  );
  stdout.writeln(
    '  * Estimated: ${(barcodeScanErrorRate * 100).toStringAsFixed(1)}%',
  );
  stdout.writeln('Error Rate Reduction:');
  final double errorReduction =
      ((totalManualErrorRate - barcodeScanErrorRate) / totalManualErrorRate) *
      100;
  stdout.writeln(
    '  * Barcode scanning reduces listing errors by: ${errorReduction.toStringAsFixed(1)}%',
  );
  stdout.writeln(
    '========================================================================',
  );
}
