# Todo Checklist - Multi-Copy Grouping & Splitting

- [x] Step 1: Add `groupDuplicates` to `ScanDefaults` model in `lib/models/scan_defaults.dart`
- [x] Step 2: Implement "Group duplicates" switch tile in `ScanDefaultsConfigurator` in `lib/widgets/scan_defaults_configurator.dart`
- [x] Step 3: Implement auto-grouping check in `_submitBarcode` in `scan_listing_screen.dart`
- [x] Step 4: Implement `_splitItem` in `scan_listing_screen.dart` and pass it down
- [x] Step 5: Update `QueueItemCard` in `queue_item_card.dart` to show quantity badge and split button
- [x] Step 6: Map actual quantity inside `_publishAll` in `scan_listing_screen.dart`
- [x] Step 7: Run `flutter analyze` and verify functionality manually
