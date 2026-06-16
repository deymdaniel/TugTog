# Plan - Scan Queue Card Polish & Slide-to-Dismiss

1. **Implement Slide-to-Dismiss in QueueItemCard**:
   - Wrap the main card widget inside a `Dismissible` in `lib/widgets/queue_item_card.dart` when selection mode is inactive.
   - Design a premium red, right-aligned background matching the rounded borders of the card.
2. **De-clutter Card Layout**:
   - Remove the trash button from the left side of the card.
   - Change chip border radii from `BorderRadius.circular(4)` to `BorderRadius.circular(8)` for a modern aesthetic.
   - Remove the dot separator columns between badges/chips inside the Wrap.
   - Increase wrap spacing to compensate.
3. **Change Currency Sign**:
   - Update `$` to `₱` in the price badge interpolation.
4. **Verify**:
   - Verify static code compilation via `flutter analyze`.
   - Verify swipe-to-remove gesture behaves correctly.
   - Verify selection mode prevents swiping.
