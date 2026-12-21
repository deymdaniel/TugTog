# Fix: Horizontal lists and chip rows don't show that they scroll

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/shader-mask
- **Needs new dependency**: none

## Why

Across TugTog, horizontal carousels, metadata chip rows, condition-grade pickers, and the order status stepper end abruptly at the screen edge with no visual hint that more items sit off-screen. When visible items happen to align near the edge, users can miss scrollable shelves, genres, Goldmine grades, or later order steps. Adding an alpha-only right-edge fade with `ShaderMask` (`BlendMode.dstIn`) signals scrollability in both light and dark mode with zero extra packages.

## Where

Every affected horizontal scrollable across `lib/` (10 locations in 6 files; the Staff Picks loading shimmer skeleton in `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:556` is intentionally excluded — see **Don't touch**):

1. Explore — Trending Items shelf:

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1400-1406 — current
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _trendingListings.length,
            itemBuilder: (context, index) {
```

2. Explore — Watchlist shelf:

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1521-1527 — current
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: listings.length > 8 ? 8 : listings.length,
            itemBuilder: (context, index) {
```

3. Explore — Recently Sold shelf:

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1592-1598 — current
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recentlySoldListings.length,
            itemBuilder: (context, index) {
```

4. Explore — New Releases shelf:

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1671-1677 — current
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _newReleases.length,
            itemBuilder: (context, index) {
```

5. Explore — Recommended Sellers shelf:

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1750-1756 — current
        SizedBox(
          height: 230,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recommendedSellers.length,
            itemBuilder: (context, index) {
```

6. Item Details — Metadata chips row:

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:753-775 — current
                      // Metadata Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildMetadataChip(
                              mediaType,
                              isDark,
                              primary: true,
                            ),
                            if (year != null) ...[
                              const SizedBox(width: 8),
                              _buildMetadataChip('Year: $year', isDark),
                            ],
                            ...genres.map(
                              (g) => Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: _buildMetadataChip(g, isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
```

7. Listing Form — Goldmine condition grade selector:

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:1222-1228 — current
                    // Condition Grade Selection (horizontal scrollable row)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _goldmineGrades.map((grade) {
                          final isSelected = _conditionGrade == grade;
```

8. Marketplace Feed — Staff Picks carousel:

```dart
// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:652-658 — current
                      SizedBox(
                        height: 280,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: _staffPicks.length,
                          itemBuilder: (context, index) {
```

9. Order Status Stepper:

```dart
// lib/features/orders/presentation/widgets/status_stepper.dart:63-69 — current
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(steps.length, (index) {
          final step = steps[index];
```

10. Scan Defaults Configurator — Default condition grade selector:

```dart
// lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:401-407 — current
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: _goldmineGrades.map((grade) {
                        final isSelected = _conditionGrade == grade;
```

## The fix

Add the article's reusable `Edgy` widget in `lib/shared/widgets/edgy.dart` using `ShaderMask` with `BlendMode.dstIn` and an alpha-only `LinearGradient`, adapted with explicit Dart enum names to match TugTog's existing widgets (such as `lib/shared/widgets/bouncing_button.dart`). Wrap each of the 10 horizontal scrollables in `Edgy(axis: Axis.horizontal, fadeStart: false, child: ...)` so only the trailing (right) edge fades out over the final 12% (`stops: const <double>[0.0, 0.12, 0.88, 1.0]`).

```dart
// target: lib/shared/widgets/edgy.dart
import 'package:flutter/material.dart';

class Edgy extends StatelessWidget {
  final Widget child;
  final Axis axis;
  final bool fadeStart;
  final bool fadeEnd;

  const Edgy({
    super.key,
    required this.child,
    this.axis = Axis.vertical,
    this.fadeStart = true,
    this.fadeEnd = true,
  });

  @override
  Widget build(BuildContext context) {
    final bool isVertical = axis == Axis.vertical;

    return ShaderMask(
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: isVertical ? Alignment.topCenter : Alignment.centerLeft,
          end: isVertical ? Alignment.bottomCenter : Alignment.centerRight,
          colors: <Color>[
            fadeStart ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            fadeEnd ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
          ],
          stops: const <double>[0.0, 0.12, 0.88, 1.0],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
```

Usage at every horizontal scrollable site:

```dart
// target wrapper for each horizontal scrollable
Edgy(
  axis: Axis.horizontal,
  fadeStart: false,
  child: /* existing ListView.builder or SingleChildScrollView */,
)
```

Because `BlendMode.dstIn` masks alpha only using opaque/transparent white (`0xFFFFFFFF` / `0x00FFFFFF`), it works identically in both light and dark themes.

## Steps

1. **Create `lib/shared/widgets/edgy.dart`** with this exact content:

```dart
import 'package:flutter/material.dart';

class Edgy extends StatelessWidget {
  final Widget child;
  final Axis axis;
  final bool fadeStart;
  final bool fadeEnd;

  const Edgy({
    super.key,
    required this.child,
    this.axis = Axis.vertical,
    this.fadeStart = true,
    this.fadeEnd = true,
  });

  @override
  Widget build(BuildContext context) {
    final bool isVertical = axis == Axis.vertical;

    return ShaderMask(
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: isVertical ? Alignment.topCenter : Alignment.centerLeft,
          end: isVertical ? Alignment.bottomCenter : Alignment.centerRight,
          colors: <Color>[
            fadeStart ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            fadeEnd ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
          ],
          stops: const <double>[0.0, 0.12, 0.88, 1.0],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
```

2. **Edit `lib/features/explore/presentation/screens/explore_screen.dart`**:
   - Add this import next to the other `package:tugtog/shared/widgets/` imports (line 27):

```dart
import 'package:tugtog/shared/widgets/edgy.dart';
```

   - **Trending Items shelf** (lines 1400–1441): replace `child: ListView.builder(` inside `SizedBox(height: 250, ...)` with `Edgy(axis: Axis.horizontal, fadeStart: false, child: ListView.builder(...))`.

Target:
```dart
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _trendingListings.length,
            itemBuilder: (context, index) {
```
Replacement (and add the matching closing `),` right before the closing `),` of `SizedBox` at line 1441):
```dart
        SizedBox(
          height: 250,
          child: Edgy(
            axis: Axis.horizontal,
            fadeStart: false,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _trendingListings.length,
              itemBuilder: (context, index) {
```
Closing lines:
```dart
              );
            },
          ),
          ),
        ),
```

   - **Watchlist shelf** (lines 1521–1562): wrap the `ListView.builder` inside `SizedBox(height: 250, ...)` in `Edgy(axis: Axis.horizontal, fadeStart: false, child: ...)`.

Target:
```dart
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: listings.length > 8 ? 8 : listings.length,
            itemBuilder: (context, index) {
```
Replacement (and add the matching closing `),` right before the closing `),` of `SizedBox` at line 1562):
```dart
        SizedBox(
          height: 250,
          child: Edgy(
            axis: Axis.horizontal,
            fadeStart: false,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: listings.length > 8 ? 8 : listings.length,
              itemBuilder: (context, index) {
```

   - **Recently Sold shelf** (lines 1592–1633): wrap the `ListView.builder` inside `SizedBox(height: 250, ...)` in `Edgy(axis: Axis.horizontal, fadeStart: false, child: ...)`.

Target:
```dart
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recentlySoldListings.length,
            itemBuilder: (context, index) {
```
Replacement (and add the matching closing `),` right before the closing `),` of `SizedBox` at line 1633):
```dart
        SizedBox(
          height: 250,
          child: Edgy(
            axis: Axis.horizontal,
            fadeStart: false,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _recentlySoldListings.length,
              itemBuilder: (context, index) {
```

   - **New Releases shelf** (lines 1671–1712): wrap the `ListView.builder` inside `SizedBox(height: 250, ...)` in `Edgy(axis: Axis.horizontal, fadeStart: false, child: ...)`.

Target:
```dart
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _newReleases.length,
            itemBuilder: (context, index) {
```
Replacement (and add the matching closing `),` right before the closing `),` of `SizedBox` at line 1712):
```dart
        SizedBox(
          height: 250,
          child: Edgy(
            axis: Axis.horizontal,
            fadeStart: false,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _newReleases.length,
              itemBuilder: (context, index) {
```

   - **Recommended Sellers shelf** (lines 1750–2004): wrap the `ListView.builder` inside `SizedBox(height: 230, ...)` in `Edgy(axis: Axis.horizontal, fadeStart: false, child: ...)`.

Target:
```dart
        SizedBox(
          height: 230,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recommendedSellers.length,
            itemBuilder: (context, index) {
```
Replacement (and add the matching closing `),` right before the closing `),` of `SizedBox` at line 2004):
```dart
        SizedBox(
          height: 230,
          child: Edgy(
            axis: Axis.horizontal,
            fadeStart: false,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _recommendedSellers.length,
              itemBuilder: (context, index) {
```

3. **Edit `lib/features/listings/presentation/screens/item_details_screen.dart`**:
   - Add this import next to the other `package:tugtog/shared/widgets/` imports (line 15):

```dart
import 'package:tugtog/shared/widgets/edgy.dart';
```

   - Replace lines 753–775:

Target:
```dart
                      // Metadata Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildMetadataChip(
                              mediaType,
                              isDark,
                              primary: true,
                            ),
                            if (year != null) ...[
                              const SizedBox(width: 8),
                              _buildMetadataChip('Year: $year', isDark),
                            ],
                            ...genres.map(
                              (g) => Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: _buildMetadataChip(g, isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
```
Replacement:
```dart
                      // Metadata Chips
                      Edgy(
                        axis: Axis.horizontal,
                        fadeStart: false,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildMetadataChip(
                                mediaType,
                                isDark,
                                primary: true,
                              ),
                              if (year != null) ...[
                                const SizedBox(width: 8),
                                _buildMetadataChip('Year: $year', isDark),
                              ],
                              ...genres.map(
                                (g) => Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: _buildMetadataChip(g, isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
```

4. **Edit `lib/features/listings/presentation/screens/listing_form_screen.dart`**:
   - Add this import next to the other `package:tugtog/shared/widgets/` imports (line 13):

```dart
import 'package:tugtog/shared/widgets/edgy.dart';
```

   - Wrap the condition grade `SingleChildScrollView` (lines 1222–1280):

Target (opening):
```dart
                    // Condition Grade Selection (horizontal scrollable row)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _goldmineGrades.map((grade) {
```
Replacement (opening):
```dart
                    // Condition Grade Selection (horizontal scrollable row)
                    Edgy(
                      axis: Axis.horizontal,
                      fadeStart: false,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: _goldmineGrades.map((grade) {
```
Target (closing, lines 1278–1281):
```dart
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 24),
```
Replacement (closing):
```dart
                        }).toList(),
                      ),
                      ),
                    ),
                    const SizedBox(height: 24),
```

5. **Edit `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart`**:
   - Add this import next to the other `package:tugtog/shared/widgets/` imports (line 20):

```dart
import 'package:tugtog/shared/widgets/edgy.dart';
```

   - Wrap the **Staff Picks carousel** `ListView.builder` (lines 652–712) — NOT the skeleton loader at line 556:

Target (opening):
```dart
                      SizedBox(
                        height: 280,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: _staffPicks.length,
                          itemBuilder: (context, index) {
```
Replacement (opening):
```dart
                      SizedBox(
                        height: 280,
                        child: Edgy(
                          axis: Axis.horizontal,
                          fadeStart: false,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            itemCount: _staffPicks.length,
                            itemBuilder: (context, index) {
```
Target (closing, lines 710–713):
```dart
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
```
Replacement (closing):
```dart
                          },
                        ),
                        ),
                      ),
                      const SizedBox(height: 24),
```

6. **Edit `lib/features/orders/presentation/widgets/status_stepper.dart`**:
   - Add this import after `package:tugtog/core/theme/app_colors.dart` (line 4):

```dart
import 'package:tugtog/shared/widgets/edgy.dart';
```

   - Wrap the returned `SingleChildScrollView` (lines 63–158):

Target (opening):
```dart
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
```
Replacement (opening):
```dart
    return Edgy(
      axis: Axis.horizontal,
      fadeStart: false,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
```
Target (closing, lines 156–159):
```dart
        }),
      ),
    );
  }
```
Replacement (closing):
```dart
        }),
      ),
      ),
    );
  }
```

7. **Edit `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart`**:
   - Add this import next to the other `package:tugtog/shared/widgets/` imports (line 7):

```dart
import 'package:tugtog/shared/widgets/edgy.dart';
```

   - Wrap the default condition grade `SingleChildScrollView` (lines 401–458):

Target (opening):
```dart
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: _goldmineGrades.map((grade) {
```
Replacement (opening):
```dart
                  Edgy(
                    axis: Axis.horizontal,
                    fadeStart: false,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _goldmineGrades.map((grade) {
```
Target (closing, lines 456–459):
```dart
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
```
Replacement (closing):
```dart
                      }).toList(),
                    ),
                    ),
                  ),
                  const SizedBox(height: 12),
```

## Check it

- `dart analyze` exits clean.
- `grep -c "class Edgy" lib/shared/widgets/edgy.dart` → `1`
- `grep -c "BlendMode.dstIn" lib/shared/widgets/edgy.dart` → `1`
- `grep -c "Edgy(" lib/features/explore/presentation/screens/explore_screen.dart` → `5`
- `grep -c "Edgy(" lib/features/listings/presentation/screens/item_details_screen.dart` → `1`
- `grep -c "Edgy(" lib/features/listings/presentation/screens/listing_form_screen.dart` → `1`
- `grep -c "Edgy(" lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` → `1`
- `grep -c "Edgy(" lib/features/orders/presentation/widgets/status_stepper.dart` → `1`
- `grep -c "Edgy(" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `1`

## Don't touch

- `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:556` — the Staff Picks loading skeleton (`Shimmer` with 3 `ListingSkeletonCard` items). It is a transient loading placeholder, not scrollable user content, and adding a `ShaderMask` layer on top of shimmer adds unnecessary offscreen compositing.
- No vertical scrollables are modified by this rule; this plan only covers horizontal scrollables (`Axis.horizontal`).
- No new dependencies in `pubspec.yaml`.
- No refactors, formatting-only edits, renames, or cleanups beyond wrapping the 10 listed horizontal scrollables in `Edgy`.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that every horizontal shelf, chip row, condition-grade picker, and the order status stepper now softly fade out along their right edge in both light and dark mode so users can immediately tell there is more to scroll. Point them to the **Explore** screen (Trending Items, Watchlist, Recently Sold, New Releases, and Recommended Sellers shelves) to see the fade in action.
