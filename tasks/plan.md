# Plan - Multi-Copy Grouping & Splitting (Pro Feature)

1. **Add config field to ScanDefaults**:
   - Update `ScanDefaults` model class in `lib/models/scan_defaults.dart` with the `groupDuplicates` field.
2. **Add toggle switch to ScanDefaultsConfigurator**:
   - Add switch tile for grouping in `lib/widgets/scan_defaults_configurator.dart`.
3. **Update Scanner Screen (`scan_listing_screen.dart`)**:
   - Modify `_submitBarcode` to look for existing drafts with matching barcode/defaults to increment quantity instead of adding a new card when grouping is enabled.
   - Implement `_splitItem` method to split a copy off a grouped draft.
   - Pass quantity and split callbacks down to `QueueItemCard`.
   - Update publishing logic in `_publishAll` to submit actual quantity.
4. **Update Queue Card UI (`queue_item_card.dart`)**:
   - Add visual badge for quantity.
   - Add split button for Pro-tier users when quantity > 1.
5. **Verify**:
   - Run `flutter analyze`.
   - Test free tier scan behaviour (duplicates create new cards).
   - Test pro tier scan behaviour (duplicates group).
   - Test split behaviour (splits copies and copies metadata).
   - Verify Supabase publishing maps quantity.
