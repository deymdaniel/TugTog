# Fix: Horizontal carousels and chip rows clip at the page margin instead of scrolling to the screen edges

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/horizontal-list-padding
- **Needs new dependency**: none

## Why

When a page's outer `SingleChildScrollView` adds horizontal padding, every horizontal list or chip strip nested inside it gets clipped at that padding line instead of sliding smoothly to the edges of the screen. Dropping the horizontal padding from the outer scrollable and giving the horizontal list (and its non-scrolling sibling sections) their own horizontal padding makes Explore shelves, listing metadata chips, and condition grade strips feel native and edge-to-edge while keeping all text and cards aligned on the exact same grid line.

## Where

8 horizontal lists across 4 files are nested inside a horizontally padded `SingleChildScrollView`:

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1184-1200 — current enclosing page scrollable
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: user == null
              ? [
                  _buildCTABanner(isDark),
                  const SizedBox(height: 24),
                  _buildNewReleasesShelf(isDark),
                  const SizedBox(height: 24),
                  _buildTrendingShelf(isDark),
                  const SizedBox(height: 24),
                  _buildRecommendedSellersShelf(isDark),
                  const SizedBox(height: 24),
                  _buildRecentlySoldShelf(isDark),
                ]
```

```dart
// 1. lib/features/explore/presentation/screens/explore_screen.dart:1381-1416 — current (_buildTrendingShelf)
        Row(
          children: [
            Icon(
              LucideIcons.trendingUp,
              size: 18,
              color: isDark ? AppColors.darkPrimary : AppColors.primary,
            ),
            const SizedBox(width: 8),
            const Text(
              'TRENDING ITEMS',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _trendingListings.length,
            itemBuilder: (context, index) {
              final listing = _trendingListings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
```

```dart
// 2. lib/features/explore/presentation/screens/explore_screen.dart:1454-1536 — current (_buildWatchlistShelf)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.eye,
                  size: 18,
                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                ),
                const SizedBox(width: 8),
                const Text(
                  'YOUR WATCHLIST',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            ...
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: listings.length > 8 ? 8 : listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
```

```dart
// 3. lib/features/explore/presentation/screens/explore_screen.dart:1573-1607 — current (_buildRecentlySoldShelf)
        Row(
          children: [
            Icon(
              LucideIcons.history,
              size: 18,
              color: isDark ? AppColors.darkPrimary : AppColors.primary,
            ),
            const SizedBox(width: 8),
            const Text(
              'RECENTLY SOLD',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recentlySoldListings.length,
            itemBuilder: (context, index) {
              final listing = _recentlySoldListings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
```

```dart
// 4. lib/features/explore/presentation/screens/explore_screen.dart:1652-1686 — current (_buildNewReleasesShelf)
        Row(
          children: [
            Icon(
              LucideIcons.sparkles,
              size: 18,
              color: isDark ? AppColors.darkPrimary : AppColors.primary,
            ),
            const SizedBox(width: 8),
            const Text(
              'NEW RELEASES',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _newReleases.length,
            itemBuilder: (context, index) {
              final listing = _newReleases[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
```

```dart
// 5. lib/features/explore/presentation/screens/explore_screen.dart:1731-1767 — current (_buildRecommendedSellersShelf)
        Row(
          children: [
            Icon(
              LucideIcons.users,
              size: 18,
              color: isDark ? AppColors.darkPrimary : AppColors.primary,
            ),
            const SizedBox(width: 8),
            const Text(
              'RECOMMENDED SELLERS',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 230,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recommendedSellers.length,
            itemBuilder: (context, index) {
              final seller = _recommendedSellers[index];
              final sellerId = seller['id'] as String;
              final username = seller['username'] as String? ?? 'seller';
              final avatarUrl = seller['avatar_url'] as String?;
              final sellerListings =
                  seller['listings'] as List<Map<String, dynamic>>? ?? [];

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(right: 12),
```

```dart
// 6. lib/features/listings/presentation/screens/item_details_screen.dart:482-489 & 753-775 — current
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...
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

```dart
// 7. lib/features/listings/presentation/screens/listing_form_screen.dart:812-827 & 1222-1230 — current
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            16.0,
            16.0,
            16.0,
            108.0 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...
                    // Condition Grade Selection (horizontal scrollable row)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _goldmineGrades.map((grade) {
                          final isSelected = _conditionGrade == grade;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
```

```dart
// 8. lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:179-184 & 401-409 — current
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: _goldmineGrades.map((grade) {
                        final isSelected = _conditionGrade == grade;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
```

## The fix

Keep every page's outer scrollable edge to edge (zero horizontal padding), and move horizontal padding onto each horizontal list and its non-scrolling siblings. For card shelves, use `ListView.separated` with `padding: const EdgeInsets.symmetric(horizontal: 16)` and `separatorBuilder: (_, _) => const SizedBox(width: 12)` (removing per-item trailing `margin: const EdgeInsets.only(right: 12)`). For horizontal chip rows, keep `SingleChildScrollView(scrollDirection: Axis.horizontal)` and add `padding: const EdgeInsets.symmetric(horizontal: 16)` (or `24` in the pre-scan bottom sheet to match its existing side margin).

```dart
// target pattern for card shelves (from https://flutterpro.design/details/md/horizontal-list-padding)
SizedBox(
  height: 250,
  child: ListView.separated(
    scrollDirection: Axis.horizontal,
    physics: const BouncingScrollPhysics(),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    itemCount: listings.length,
    separatorBuilder: (_, _) => const SizedBox(width: 12),
    itemBuilder: (context, index) {
      // ... card with no outer right margin
    },
  ),
),
```

Imitate `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:652-658`, which already keeps its outer `CustomScrollView` edge to edge and gives its horizontal `ListView` its own `padding` while padding the section header row separately.

## Steps

1. **`lib/features/explore/presentation/screens/explore_screen.dart` — drop horizontal padding from `_buildInitialFeed` and pad its non-shelf children.**
   Replace lines 1184-1284's outer `padding: const EdgeInsets.fromLTRB(16, 12, 16, 110)` with `padding: const EdgeInsets.fromLTRB(0, 12, 0, 110)`. Wrap `_buildCTABanner(isDark)` and the empty saved-searches `Container` (lines 1219-1276) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ...)`.
   - Target (`explore_screen.dart:1184-1195`):
   ```dart
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: user == null
              ? [
                  _buildCTABanner(isDark),
                  const SizedBox(height: 24),
                  _buildNewReleasesShelf(isDark),
   ```
   - Replacement:
   ```dart
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: user == null
              ? [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _buildCTABanner(isDark),
                  ),
                  const SizedBox(height: 24),
                  _buildNewReleasesShelf(isDark),
   ```
   - Also wrap the `Container(...)` in the `else` branch at `explore_screen.dart:1219-1276` in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Container(...))`.

2. **`lib/features/explore/presentation/screens/explore_screen.dart` — pad the header row and switch `_buildTrendingShelf` to edge-to-edge `ListView.separated`.**
   - Wrap the header `Row` (`explore_screen.dart:1381-1398`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ...)`.
   - Target (`explore_screen.dart:1402-1416`):
   ```dart
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _trendingListings.length,
            itemBuilder: (context, index) {
              final listing = _trendingListings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
   ```
   - Replacement:
   ```dart
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _trendingListings.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final listing = _trendingListings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return SizedBox(
                width: 170,
   ```

3. **`lib/features/explore/presentation/screens/explore_screen.dart` — pad the header row and switch `_buildWatchlistShelf` to edge-to-edge `ListView.separated`.**
   - Wrap the header `Row` (`explore_screen.dart:1454-1519`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ...)`.
   - Target (`explore_screen.dart:1523-1536`):
   ```dart
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: listings.length > 8 ? 8 : listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
   ```
   - Replacement:
   ```dart
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: listings.length > 8 ? 8 : listings.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final listing = listings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return SizedBox(
                width: 170,
   ```

4. **`lib/features/explore/presentation/screens/explore_screen.dart` — pad the header row and switch `_buildRecentlySoldShelf` to edge-to-edge `ListView.separated`.**
   - Wrap the header `Row` (`explore_screen.dart:1573-1590`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ...)`.
   - Target (`explore_screen.dart:1594-1607`):
   ```dart
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recentlySoldListings.length,
            itemBuilder: (context, index) {
              final listing = _recentlySoldListings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
   ```
   - Replacement:
   ```dart
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _recentlySoldListings.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final listing = _recentlySoldListings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return SizedBox(
                width: 170,
   ```

5. **`lib/features/explore/presentation/screens/explore_screen.dart` — pad the header row and switch `_buildNewReleasesShelf` to edge-to-edge `ListView.separated`.**
   - Wrap the header `Row` (`explore_screen.dart:1652-1669`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ...)`.
   - Target (`explore_screen.dart:1673-1686`):
   ```dart
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _newReleases.length,
            itemBuilder: (context, index) {
              final listing = _newReleases[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
   ```
   - Replacement:
   ```dart
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _newReleases.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final listing = _newReleases[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return SizedBox(
                width: 170,
   ```

6. **`lib/features/explore/presentation/screens/explore_screen.dart` — pad the header row and switch `_buildRecommendedSellersShelf` to edge-to-edge `ListView.separated`.**
   - Wrap the header `Row` (`explore_screen.dart:1731-1748`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ...)`.
   - Target (`explore_screen.dart:1752-1767`):
   ```dart
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _recommendedSellers.length,
            itemBuilder: (context, index) {
              final seller = _recommendedSellers[index];
              final sellerId = seller['id'] as String;
              final username = seller['username'] as String? ?? 'seller';
              final avatarUrl = seller['avatar_url'] as String?;
              final sellerListings =
                  seller['listings'] as List<Map<String, dynamic>>? ?? [];

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(right: 12),
   ```
   - Replacement:
   ```dart
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _recommendedSellers.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final seller = _recommendedSellers[index];
              final sellerId = seller['id'] as String;
              final username = seller['username'] as String? ?? 'seller';
              final avatarUrl = seller['avatar_url'] as String?;
              final sellerListings =
                  seller['listings'] as List<Map<String, dynamic>>? ?? [];

              return Card(
                elevation: 0,
                margin: EdgeInsets.zero,
   ```

7. **`lib/features/listings/presentation/screens/item_details_screen.dart` — drop horizontal padding from the outer `SingleChildScrollView` and add it to the metadata chip strip and sibling blocks.**
   - Change `item_details_screen.dart:482-483`:
   ```dart
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
   ```
   - Inside the `Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...])` starting at line 487:
     1. Wrap all children from line 490 (`if (isHighlyInactiveSeller && !_isSelfSeller)`) through line 751 (`const SizedBox(height: 16),`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...]))`.
     2. Leave the metadata chips `SingleChildScrollView` (line 754) directly in the outer `Column` and add `padding: const EdgeInsets.symmetric(horizontal: 16.0)`:
     ```dart
                      // Metadata Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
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
     3. Wrap all children from line 776 (`if (_listingData['created_at'] != null) ...[`) through line 1091 (`const SizedBox(height: 16),`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...]))`.

8. **`lib/features/listings/presentation/screens/listing_form_screen.dart` — drop horizontal padding from the outer `SingleChildScrollView` and add it to the condition grade chip strip and sibling blocks.**
   - Change `listing_form_screen.dart:812-819`:
   ```dart
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            0,
            16.0,
            0,
            108.0 + MediaQuery.paddingOf(context).bottom,
          ),
   ```
   - Inside the `Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...])` starting at line 825:
     1. Wrap all children from line 828 (`// 5-Slot Image Grid`) through line 1220 (`const SizedBox(height: 12),`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...]))`.
     2. Leave the condition grade `SingleChildScrollView` (line 1223) directly in the outer `Column` and add `padding: const EdgeInsets.symmetric(horizontal: 16.0)`:
     ```dart
                    // Condition Grade Selection (horizontal scrollable row)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Row(
                        children: _goldmineGrades.map((grade) {
                          final isSelected = _conditionGrade == grade;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
     ```
     3. Wrap all children from line 1281 (`const SizedBox(height: 24),`) through line 1425 (`const SizedBox(height: 16),`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 16.0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...]))`.

9. **`lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` — drop horizontal padding from the sheet's `SingleChildScrollView` and add it to the default condition chip strip and sibling blocks.**
   - Change `scan_defaults_configurator.dart:179-180`:
   ```dart
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 20),
   ```
   - Inside the `Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [...])` starting at line 181:
     1. Wrap all children from line 185 (`// Drag Handle`) through line 400 (`const SizedBox(height: 8),`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [...]))`.
     2. Leave the default condition `SingleChildScrollView` (line 401) directly in the outer `Column` and add `padding: const EdgeInsets.symmetric(horizontal: 24)`:
     ```dart
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      children: _goldmineGrades.map((grade) {
                        final isSelected = _conditionGrade == grade;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
     ```
     3. Wrap all children from line 459 (`const SizedBox(height: 12),`) through line 727 (`const SizedBox(height: 8),`) in `Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [...]))`.

## Check it

- `dart analyze` exits clean.
- `grep -c "EdgeInsets.fromLTRB(16, 12, 16, 110)" lib/features/explore/presentation/screens/explore_screen.dart` → `0`
- `grep -c "ListView.separated" lib/features/explore/presentation/screens/explore_screen.dart` → `5`
- `grep -c "padding: const EdgeInsets.all(16.0)," lib/features/listings/presentation/screens/item_details_screen.dart` → verify the outer `SingleChildScrollView` at line 483 no longer has it (replace with `padding: const EdgeInsets.symmetric(vertical: 16.0),`)
- `grep -c "padding: const EdgeInsets.symmetric(vertical: 16.0)," lib/features/listings/presentation/screens/item_details_screen.dart` → `1`
- `grep -c "padding: const EdgeInsets.symmetric(horizontal: 16.0)," lib/features/listings/presentation/screens/listing_form_screen.dart` → at least `3`
- `grep -c "padding: const EdgeInsets.symmetric(vertical: 20)," lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `1`
- `grep -c "padding: const EdgeInsets.symmetric(horizontal: 24)," lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `3`

## Don't touch

- `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` — already places its horizontal `ListView.builder` carousels in `SliverToBoxAdapter` inside a `CustomScrollView` with no page horizontal padding and carries its own `padding: const EdgeInsets.symmetric(horizontal: 12)`.
- `lib/features/orders/presentation/widgets/status_stepper.dart` and `lib/features/orders/presentation/screens/order_status_screen.dart` — `StatusStepper` is placed directly inside a non-padded `Column` and already carries its own `padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16)`.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, what's different in the app now and one place to open to see it. Not a list of files, the steps already have those.
