# Fix: Network images pop in abruptly, show distracting spinners, or fail silently

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/smooth-image-loading
- **Needs new dependency**: `image_fade` — required by the article to show a calm placeholder while loading and cross-fade to the loaded network image or a subtle error widget.

## Why

Across TugTog, album covers, listing photos, and user avatars loaded over the network either pop in with no transition, show spinning `CircularProgressIndicator` loaders, or fail with no error state at all. Replacing them with `ImageFade` gives users a calm solid placeholder until each picture is ready, a smooth cross-fade when it loads, and a subtle icon if loading fails—never a technical message or a distracting spinner.

## Where

Every affected network image call site in `lib/` (19 locations across 11 files):

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:432-444 — current (no fade, no placeholder, no error state)
                                  image: coverUrl != null
                                      ? DecorationImage(
                                          image: ResizeImage(
                                            CachedNetworkImageProvider(
                                              coverUrl,
                                            ),
                                            width: 112,
                                            height: 112,
                                          ),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:464-485 — current (no fade, no error state)
                                  child: CircleAvatar(
                                    radius: 14,
                                    backgroundColor: isDark
                                        ? Colors.white24
                                        : Colors.black26,
                                    backgroundImage: avatarUrl != null
                                        ? ResizeImage(
                                            CachedNetworkImageProvider(
                                              avatarUrl,
                                            ),
                                            width: 56,
                                            height: 56,
                                          )
                                        : null,
                                    child: avatarUrl == null
                                        ? const Icon(
                                            LucideIcons.user,
                                            size: 14,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
```

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:206-221 — current (missing errorWidget)
                          child: CachedNetworkImage(
                            imageUrl: coverUrl,
                            httpHeaders: SupabaseService.instance.authHeaders,
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            memCacheWidth: 100,
                            memCacheHeight: 100,
                            placeholder: (context, url) => Container(
                              width: 40,
                              height: 40,
                              color: isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.04),
                            ),
                          ),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:629-654 — current (CircularProgressIndicator placeholder)
                                ? CachedNetworkImage(
                                    imageUrl: coverUrl,
                                    httpHeaders:
                                        SupabaseService.instance.authHeaders,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 150,
                                    memCacheHeight: 150,
                                    placeholder: (c, u) => Container(
                                      color: isDark
                                          ? Colors.white10
                                          : Colors.black.withValues(
                                              alpha: 0.04,
                                            ),
                                      child: Center(
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.5,
                                            color: isDark
                                                ? Colors.white24
                                                : Colors.black12,
                                          ),
                                        ),
                                      ),
                                    ),
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1796-1814 — current (no fade, no error state)
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.04),
                              backgroundImage:
                                  avatarUrl != null && avatarUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(avatarUrl)
                                  : null,
                              child: avatarUrl == null || avatarUrl.isEmpty
                                  ? Icon(
                                      LucideIcons.user,
                                      size: 24,
                                      color: isDark
                                          ? Colors.white60
                                          : Colors.black54,
                                    )
                                  : null,
                            ),
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1935-1941 — current (no placeholder, no errorWidget)
                                    ? CachedNetworkImage(
                                        imageUrl: coverUrl,
                                        httpHeaders: SupabaseService
                                            .instance
                                            .authHeaders,
                                        fit: BoxFit.cover,
                                      )
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:644-652 — current (CircularProgressIndicator placeholder)
                                            return CachedNetworkImage(
                                              imageUrl: _carouselImages[index],
                                              httpHeaders: imageHeaders,
                                              fit: BoxFit.cover,
                                              placeholder: (context, url) =>
                                                  const Center(
                                                    child:
                                                        CircularProgressIndicator(),
                                                  ),
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:933-951 — current (NetworkImage, no fade, no error state)
                                CircleAvatar(
                                  radius: 32,
                                  backgroundColor: isDark
                                      ? Colors.white12
                                      : Colors.black12,
                                  backgroundImage:
                                      _listingData['profiles']?['avatar_url'] !=
                                          null
                                      ? NetworkImage(
                                          _listingData['profiles']['avatar_url']
                                              as String,
                                        )
                                      : null,
                                  child:
                                      _listingData['profiles']?['avatar_url'] ==
                                          null
                                      ? const Icon(LucideIcons.user, size: 32)
                                      : null,
                                ),
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:318-320 — current (Image.network, no fade, no placeholder, no errorBuilder)
              child: img is String
                  ? Image.network(img, headers: headers, fit: BoxFit.contain)
                  : Image.file(File((img as XFile).path), fit: BoxFit.contain),
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:444-454 — current (Image.network, no fade, no placeholder)
              img is String
                  ? Image.network(
                      img,
                      fit: BoxFit.cover,
                      headers: imageHeaders,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.album,
                        size: isLarge ? 48 : 24,
                        color: AppColors.foreground,
                      ),
                    )
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:85-98 — current (DecorationImage, no fade, no placeholder, no error state)
                          image: coverUrl != null
                              ? DecorationImage(
                                  image: ResizeImage(
                                    CachedNetworkImageProvider(
                                      coverUrl as String,
                                      headers:
                                          SupabaseService.instance.authHeaders,
                                    ),
                                    width: 96,
                                    height: 96,
                                  ),
                                  fit: BoxFit.cover,
                                )
                              : null,
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1027-1036 — current (CircularProgressIndicator placeholder)
                    ? CachedNetworkImage(
                        imageUrl: avatarUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 120,
                        memCacheHeight: 120,
                        placeholder: (context, url) =>
                            const CircularProgressIndicator(),
                        errorWidget: (context, url, err) =>
                            _buildInitialsLabel(username),
                      )
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1706-1712 — current (no placeholder)
                            ? CachedNetworkImage(
                                imageUrl: resolvedCover,
                                httpHeaders: imageHeaders,
                                fit: BoxFit.cover,
                                memCacheWidth: 150,
                                memCacheHeight: 150,
                                errorWidget: (context, url, err) =>
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:46-53 — current (Image.network, no fade, no placeholder, no errorBuilder)
        img = path.startsWith('http')
            ? Image.network(
                path,
                headers: SupabaseService.instance.authHeaders,
                fit: BoxFit.cover,
                cacheWidth: 100,
                cacheHeight: 100,
              )
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:61-68 — current (Image.network, no fade, no placeholder, no errorBuilder)
        img = customImage.startsWith('http')
            ? Image.network(
                customImage,
                headers: SupabaseService.instance.authHeaders,
                fit: BoxFit.cover,
                cacheWidth: 100,
                cacheHeight: 100,
              )
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:76-82 — current (Image.network, no fade, no placeholder, no errorBuilder)
        img = Image.network(
          coverUrl,
          headers: SupabaseService.instance.authHeaders,
          fit: BoxFit.cover,
          cacheWidth: 100,
          cacheHeight: 100,
        );
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2269-2299 — current (DecorationImage with NetworkImage, no fade, no placeholder, no error state)
                                            image:
                                                (item['custom_images'] !=
                                                        null &&
                                                    (item['custom_images']
                                                            as List)
                                                        .isNotEmpty)
                                                ? DecorationImage(
                                                    image:
                                                        ((item['custom_images']
                                                                        as List)
                                                                    .first
                                                                as String)
                                                            .startsWith('http')
                                                        ? NetworkImage(
                                                                (item['custom_images']
                                                                            as List)
                                                                        .first
                                                                    as String,
                                                              )
                                                              as ImageProvider
                                                        : FileImage(
                                                            File(
                                                              (item['custom_images']
                                                                          as List)
                                                                      .first
                                                                  as String,
                                                            ),
                                                          ),
                                                    fit: BoxFit.cover,
                                                  )
                                                : null,
```

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:188-201 — current (Image.network, no fade, no placeholder, plain grey error box)
                              ? Image.network(
                                  coverUrl,
                                  headers: SupabaseService.instance.authHeaders,
                                  width: 60,
                                  height: 60,
                                  cacheWidth: 120,
                                  cacheHeight: 120,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 60,
                                    height: 60,
                                    color: Colors.grey,
                                  ),
                                )
```

```dart
// lib/shared/widgets/listing_card.dart:96-119 — current (CircularProgressIndicator placeholder, missing errorWidget)
                              child: CachedNetworkImage(
                                imageUrl: coverUrl,
                                httpHeaders: imageHeaders,
                                fit: BoxFit.cover,
                                memCacheWidth: 350,
                                memCacheHeight: 350,
                                placeholder: (context, url) => Container(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.black.withValues(alpha: 0.04),
                                  child: Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: isDark
                                            ? Colors.white24
                                            : Colors.black12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
```

## The fix

Use `ImageFade` from the `image_fade` package at every network image call site. Pass the existing `CachedNetworkImageProvider` (wrapped in `ResizeImage` whenever the call site previously sized the decode buffer) to `image:`, show a solid muted placeholder matching light/dark mode (`Colors.grey.shade100` in light mode, `Colors.white10` in dark mode) with no spinner, and show a subtle `errorBuilder` (either a calm `Icons.error_outline` icon at size `20`, or size `14` on small avatars/thumbnails, or the existing SVG/initials fallback where the screen already provides one):

```dart
// target pattern from the article, adapted to TugTog light/dark colors
ImageFade(
  image: CachedNetworkImageProvider(
    imageUrl,
    headers: SupabaseService.instance.authHeaders,
  ),
  fit: BoxFit.cover,
  placeholder: Container(
    color: isDark ? Colors.white10 : Colors.grey.shade100,
  ),
  errorBuilder: (context, exception) => Container(
    color: isDark ? Colors.white10 : Colors.grey.shade100,
    child: Center(
      child: Icon(
        Icons.error_outline,
        size: 20,
        color: isDark ? Colors.white30 : Colors.grey.shade400,
      ),
    ),
  ),
)
```

Keep all existing `httpHeaders`, `fit`, `width`, `height`, and cache resize dimensions (`ResizeImage` width/height matching the previous `memCacheWidth`/`memCacheHeight` or `cacheWidth`/`cacheHeight`). Keep existing SVG (`assets/svg/vinyl.svg` / `assets/svg/cd.svg`) and initials fallbacks where already present in `errorWidget`.

## Steps

1. Add the `image_fade` dependency by running:
   ```bash
   flutter pub add image_fade
   ```

2. Edit `lib/features/chat/presentation/screens/chat_inbox_screen.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 12).
   - Replace the cover `Container` decoration image (lines 421–451) so it uses `ClipRRect` + `ImageFade` with `ResizeImage(CachedNetworkImageProvider(coverUrl), width: 112, height: 112)`:
     ```dart
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.black12,
                                  borderRadius: BorderRadius.circular(10.0),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.black12,
                                    width: 0.5,
                                  ),
                                ),
                                child: coverUrl != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          9.5,
                                        ),
                                        child: ImageFade(
                                          image: ResizeImage(
                                            CachedNetworkImageProvider(
                                              coverUrl,
                                            ),
                                            width: 112,
                                            height: 112,
                                          ),
                                          width: 56,
                                          height: 56,
                                          fit: BoxFit.cover,
                                          placeholder: Container(
                                            color: isDark
                                                ? Colors.white10
                                                : Colors.grey.shade100,
                                          ),
                                          errorBuilder: (context, exception) =>
                                              Container(
                                                color: isDark
                                                    ? Colors.white10
                                                    : Colors.grey.shade100,
                                                child: Center(
                                                  child: Icon(
                                                    Icons.error_outline,
                                                    size: 20,
                                                    color: isDark
                                                        ? Colors.white30
                                                        : Colors.grey.shade400,
                                                  ),
                                                ),
                                              ),
                                        ),
                                      )
                                    : const Icon(
                                        LucideIcons.disc,
                                        size: 28,
                                        color: Colors.grey,
                                      ),
     ```
   - Replace the avatar `CircleAvatar` (lines 464–485) with a `28x28` circular `ImageFade` preserving the existing fallback icon when `avatarUrl == null`:
     ```dart
                                  child: ClipOval(
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      color: isDark
                                          ? Colors.white24
                                          : Colors.black26,
                                      child: avatarUrl != null
                                          ? ImageFade(
                                              image: ResizeImage(
                                                CachedNetworkImageProvider(
                                                  avatarUrl,
                                                ),
                                                width: 56,
                                                height: 56,
                                              ),
                                              width: 28,
                                              height: 28,
                                              fit: BoxFit.cover,
                                              placeholder: Container(
                                                color: isDark
                                                    ? Colors.white10
                                                    : Colors.grey.shade100,
                                              ),
                                              errorBuilder:
                                                  (context, exception) =>
                                                      Container(
                                                        color: isDark
                                                            ? Colors.white10
                                                            : Colors
                                                                  .grey
                                                                  .shade100,
                                                        child: Center(
                                                          child: Icon(
                                                            Icons.error_outline,
                                                            size: 14,
                                                            color: isDark
                                                                ? Colors.white30
                                                                : Colors
                                                                      .grey
                                                                      .shade400,
                                                          ),
                                                        ),
                                                      ),
                                            )
                                          : const Icon(
                                              LucideIcons.user,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                    ),
                                  ),
     ```

3. Edit `lib/features/chat/presentation/screens/chat_room_screen.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 7).
   - Replace `CachedNetworkImage(...)` (lines 206–221) with:
     ```dart
                          child: ImageFade(
                            image: ResizeImage(
                              CachedNetworkImageProvider(
                                coverUrl,
                                headers: SupabaseService.instance.authHeaders,
                              ),
                              width: 100,
                              height: 100,
                            ),
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            placeholder: Container(
                              width: 40,
                              height: 40,
                              color: isDark
                                  ? Colors.white10
                                  : Colors.grey.shade100,
                            ),
                            errorBuilder: (context, exception) => Container(
                              width: 40,
                              height: 40,
                              color: isDark
                                  ? Colors.white10
                                  : Colors.grey.shade100,
                              child: Center(
                                child: Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: isDark
                                      ? Colors.white30
                                      : Colors.grey.shade400,
                                ),
                              ),
                            ),
                          ),
     ```

4. Edit `lib/features/checkout/presentation/screens/checkout_screen.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 10).
   - Replace `CachedNetworkImage(...)` (lines 629–668) with `ImageFade`, removing the `CircularProgressIndicator` and keeping the existing vinyl/CD SVG fallback in `errorBuilder`:
     ```dart
                                ? ImageFade(
                                    image: ResizeImage(
                                      CachedNetworkImageProvider(
                                        coverUrl,
                                        headers: SupabaseService
                                            .instance
                                            .authHeaders,
                                      ),
                                      width: 150,
                                      height: 150,
                                    ),
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                    placeholder: Container(
                                      color: isDark
                                          ? Colors.white10
                                          : Colors.grey.shade100,
                                    ),
                                    errorBuilder: (context, exception) =>
                                        Container(
                                          color: isDark
                                              ? Colors.white10
                                              : Colors.grey.shade100,
                                          alignment: Alignment.center,
                                          child: SvgPicture.asset(
                                            _listingData['media_type'] ==
                                                    'Vinyl'
                                                ? 'assets/svg/vinyl.svg'
                                                : 'assets/svg/cd.svg',
                                            width: 32,
                                            height: 32,
                                            colorFilter: ColorFilter.mode(
                                              isDark
                                                  ? Colors.white30
                                                  : Colors.black26,
                                              BlendMode.srcIn,
                                            ),
                                          ),
                                        ),
                                  )
     ```

5. Edit `lib/features/explore/presentation/screens/explore_screen.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 14).
   - Replace the seller `CircleAvatar` (lines 1796–1814) with a `48x48` circular `ImageFade`:
     ```dart
                            ClipOval(
                              child: Container(
                                width: 48,
                                height: 48,
                                color: isDark
                                    ? Colors.white10
                                    : Colors.black.withValues(alpha: 0.04),
                                child: avatarUrl != null && avatarUrl.isNotEmpty
                                    ? ImageFade(
                                        image: CachedNetworkImageProvider(
                                          avatarUrl,
                                        ),
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                        placeholder: Container(
                                          color: isDark
                                              ? Colors.white10
                                              : Colors.grey.shade100,
                                        ),
                                        errorBuilder: (context, exception) =>
                                            Container(
                                              color: isDark
                                                  ? Colors.white10
                                                  : Colors.grey.shade100,
                                              child: Center(
                                                child: Icon(
                                                  Icons.error_outline,
                                                  size: 20,
                                                  color: isDark
                                                      ? Colors.white30
                                                      : Colors.grey.shade400,
                                                ),
                                              ),
                                            ),
                                      )
                                    : Icon(
                                        LucideIcons.user,
                                        size: 24,
                                        color: isDark
                                            ? Colors.white60
                                            : Colors.black54,
                                      ),
                              ),
                            ),
     ```
   - Replace the seller listing thumbnail `CachedNetworkImage(...)` (lines 1935–1941) with:
     ```dart
                                    ? ImageFade(
                                        image: CachedNetworkImageProvider(
                                          coverUrl,
                                          headers: SupabaseService
                                              .instance
                                              .authHeaders,
                                        ),
                                        fit: BoxFit.cover,
                                        placeholder: Container(
                                          color: isDark
                                              ? Colors.white10
                                              : Colors.grey.shade100,
                                        ),
                                        errorBuilder: (context, exception) =>
                                            Container(
                                              color: isDark
                                                  ? Colors.white10
                                                  : Colors.grey.shade100,
                                              child: Center(
                                                child: Icon(
                                                  Icons.error_outline,
                                                  size: 16,
                                                  color: isDark
                                                      ? Colors.white30
                                                      : Colors.grey.shade400,
                                                ),
                                              ),
                                            ),
                                      )
     ```

6. Edit `lib/features/listings/presentation/screens/item_details_screen.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 11).
   - Replace the carousel `CachedNetworkImage(...)` (lines 644–672) with `ImageFade`, removing the `CircularProgressIndicator` and preserving the existing vinyl/CD SVG fallback:
     ```dart
                                            return ImageFade(
                                              image: CachedNetworkImageProvider(
                                                _carouselImages[index],
                                                headers: imageHeaders,
                                              ),
                                              fit: BoxFit.cover,
                                              placeholder: Container(
                                                color: isDark
                                                    ? Colors.white10
                                                    : Colors.grey.shade100,
                                              ),
                                              errorBuilder:
                                                  (context, exception) =>
                                                      Container(
                                                        color: isDark
                                                            ? Colors.white10
                                                            : Colors
                                                                  .grey
                                                                  .shade100,
                                                        alignment:
                                                            Alignment.center,
                                                        child: SvgPicture.asset(
                                                          mediaType == 'Vinyl'
                                                              ? 'assets/svg/vinyl.svg'
                                                              : 'assets/svg/cd.svg',
                                                          width: 90,
                                                          height: 90,
                                                          colorFilter:
                                                              ColorFilter.mode(
                                                                isDark
                                                                    ? Colors
                                                                          .white30
                                                                    : Colors
                                                                          .black26,
                                                                BlendMode.srcIn,
                                                              ),
                                                        ),
                                                      ),
                                            );
     ```
   - Replace the seller `CircleAvatar` (lines 933–951) using `NetworkImage` with a `64x64` circular `ImageFade` backed by `CachedNetworkImageProvider`:
     ```dart
                                ClipOval(
                                  child: Container(
                                    width: 64,
                                    height: 64,
                                    color: isDark
                                        ? Colors.white12
                                        : Colors.black12,
                                    child:
                                        _listingData['profiles']?['avatar_url'] !=
                                            null
                                        ? ImageFade(
                                            image: CachedNetworkImageProvider(
                                              _listingData['profiles']['avatar_url']
                                                  as String,
                                            ),
                                            width: 64,
                                            height: 64,
                                            fit: BoxFit.cover,
                                            placeholder: Container(
                                              color: isDark
                                                  ? Colors.white10
                                                  : Colors.grey.shade100,
                                            ),
                                            errorBuilder:
                                                (context, exception) =>
                                                    Container(
                                                      color: isDark
                                                          ? Colors.white10
                                                          : Colors
                                                                .grey
                                                                .shade100,
                                                      child: Center(
                                                        child: Icon(
                                                          Icons.error_outline,
                                                          size: 20,
                                                          color: isDark
                                                              ? Colors.white30
                                                              : Colors
                                                                    .grey
                                                                    .shade400,
                                                        ),
                                                      ),
                                                    ),
                                          )
                                        : const Icon(
                                            LucideIcons.user,
                                            size: 32,
                                          ),
                                  ),
                                ),
     ```

7. Edit `lib/features/listings/presentation/screens/listing_form_screen.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the existing package imports (line 8).
   - Replace `Image.network(img, headers: headers, fit: BoxFit.contain)` in `_showExpandedImage` (line 319) with `ImageFade` (uses dark-overlay neutral colors because the dialog background is `Colors.black87` and `isDark` is not in scope in `_showExpandedImage`):
     ```dart
              child: img is String
                  ? ImageFade(
                      image: NetworkImage(img, headers: headers),
                      fit: BoxFit.contain,
                      placeholder: Container(color: Colors.white10),
                      errorBuilder: (context, exception) => Container(
                        color: Colors.white10,
                        child: const Center(
                          child: Icon(
                            Icons.error_outline,
                            size: 24,
                            color: Colors.white30,
                          ),
                        ),
                      ),
                    )
                  : Image.file(File((img as XFile).path), fit: BoxFit.contain),
     ```
   - In `_buildImageSlot` (right after `final bool hasImage = slotIndex < _images.length;`), add:
     ```dart
     final isDark = Theme.of(context).brightness == Brightness.dark;
     ```
   - Replace `Image.network(...)` in `_buildImageSlot` (lines 444–454) with:
     ```dart
              img is String
                  ? ImageFade(
                      image: NetworkImage(img, headers: imageHeaders),
                      fit: BoxFit.cover,
                      placeholder: Container(
                        color: isDark ? Colors.white10 : Colors.grey.shade100,
                      ),
                      errorBuilder: (context, exception) => Container(
                        color: isDark ? Colors.white10 : Colors.grey.shade100,
                        child: Center(
                          child: Icon(
                            Icons.error_outline,
                            size: isLarge ? 24 : 20,
                            color: isDark
                                ? Colors.white30
                                : Colors.grey.shade400,
                          ),
                        ),
                      ),
                    )
     ```

8. Edit `lib/features/orders/presentation/widgets/order_summary_panel.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 3).
   - Replace the cover `Container` (lines 79–108) so it uses `ClipRRect` + `ImageFade` instead of `DecorationImage`:
     ```dart
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : Colors.black12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: coverUrl != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: ImageFade(
                                  image: ResizeImage(
                                    CachedNetworkImageProvider(
                                      coverUrl as String,
                                      headers:
                                          SupabaseService.instance.authHeaders,
                                    ),
                                    width: 96,
                                    height: 96,
                                  ),
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  placeholder: Container(
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.grey.shade100,
                                  ),
                                  errorBuilder: (context, exception) =>
                                      Container(
                                        color: isDark
                                            ? Colors.white10
                                            : Colors.grey.shade100,
                                        child: Center(
                                          child: Icon(
                                            Icons.error_outline,
                                            size: 20,
                                            color: isDark
                                                ? Colors.white30
                                                : Colors.grey.shade400,
                                          ),
                                        ),
                                      ),
                                ),
                              )
                            : Icon(
                                Icons.album,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                      ),
     ```

9. Edit `lib/features/profile/presentation/screens/profile_screen.dart`:
   - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 6).
   - Replace the avatar `CachedNetworkImage(...)` (lines 1027–1036) with `ImageFade`, removing the `CircularProgressIndicator` and preserving `_buildInitialsLabel(username)` on error:
     ```dart
                    ? ImageFade(
                        image: ResizeImage(
                          CachedNetworkImageProvider(avatarUrl),
                          width: 120,
                          height: 120,
                        ),
                        fit: BoxFit.cover,
                        placeholder: Container(
                          color: isDark ? Colors.white10 : Colors.grey.shade100,
                        ),
                        errorBuilder: (context, exception) =>
                            _buildInitialsLabel(username),
                      )
     ```
   - Replace the listing cover `CachedNetworkImage(...)` (lines 1706–1726) with `ImageFade`, adding a calm placeholder and preserving the existing vinyl/CD SVG fallback:
     ```dart
                            ? ImageFade(
                                image: ResizeImage(
                                  CachedNetworkImageProvider(
                                    resolvedCover,
                                    headers: imageHeaders,
                                  ),
                                  width: 150,
                                  height: 150,
                                ),
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                                placeholder: Container(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.grey.shade100,
                                ),
                                errorBuilder: (context, exception) => Container(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.grey.shade100,
                                  alignment: Alignment.center,
                                  child: SvgPicture.asset(
                                    mediaType == 'Vinyl'
                                        ? 'assets/svg/vinyl.svg'
                                        : 'assets/svg/cd.svg',
                                    width: 30,
                                    height: 30,
                                    colorFilter: ColorFilter.mode(
                                      isDark ? Colors.white30 : Colors.black26,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ),
                              )
     ```

10. Edit `lib/features/scanner/presentation/screens/scan_listing_screen.dart`:
    - Add `import 'package:image_fade/image_fade.dart';` next to the `mobile_scanner` import (line 10).
    - Replace all three `Image.network(...)` calls in `buildDraftPreviewCollage` (lines 46–53, 61–68, and 76–82) with `ImageFade` using `ResizeImage(NetworkImage(url, headers: SupabaseService.instance.authHeaders), width: 100, height: 100)`, `fit: BoxFit.cover`, `placeholder: Container(color: isDark ? Colors.white10 : Colors.grey.shade100)`, and `errorBuilder` returning a muted container with `Icon(Icons.error_outline, size: items.length > 1 ? 14 : 20, color: isDark ? Colors.white30 : Colors.grey.shade400)`:
      ```dart
      if (customImages != null && customImages.isNotEmpty) {
        final path = customImages.first as String;
        img = path.startsWith('http')
            ? ImageFade(
                image: ResizeImage(
                  NetworkImage(
                    path,
                    headers: SupabaseService.instance.authHeaders,
                  ),
                  width: 100,
                  height: 100,
                ),
                fit: BoxFit.cover,
                placeholder: Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                ),
                errorBuilder: (context, exception) => Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                  child: Center(
                    child: Icon(
                      Icons.error_outline,
                      size: items.length > 1 ? 14 : 20,
                      color: isDark ? Colors.white30 : Colors.grey.shade400,
                    ),
                  ),
                ),
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: 100,
                cacheHeight: 100,
              );
      } else if (customImage != null) {
        img = customImage.startsWith('http')
            ? ImageFade(
                image: ResizeImage(
                  NetworkImage(
                    customImage,
                    headers: SupabaseService.instance.authHeaders,
                  ),
                  width: 100,
                  height: 100,
                ),
                fit: BoxFit.cover,
                placeholder: Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                ),
                errorBuilder: (context, exception) => Container(
                  color: isDark ? Colors.white10 : Colors.grey.shade100,
                  child: Center(
                    child: Icon(
                      Icons.error_outline,
                      size: items.length > 1 ? 14 : 20,
                      color: isDark ? Colors.white30 : Colors.grey.shade400,
                    ),
                  ),
                ),
              )
            : Image.file(
                File(customImage),
                fit: BoxFit.cover,
                cacheWidth: 100,
                cacheHeight: 100,
              );
      } else if (coverUrl != null && coverUrl.isNotEmpty) {
        img = ImageFade(
          image: ResizeImage(
            NetworkImage(
              coverUrl,
              headers: SupabaseService.instance.authHeaders,
            ),
            width: 100,
            height: 100,
          ),
          fit: BoxFit.cover,
          placeholder: Container(
            color: isDark ? Colors.white10 : Colors.grey.shade100,
          ),
          errorBuilder: (context, exception) => Container(
            color: isDark ? Colors.white10 : Colors.grey.shade100,
            child: Center(
              child: Icon(
                Icons.error_outline,
                size: items.length > 1 ? 14 : 20,
                color: isDark ? Colors.white30 : Colors.grey.shade400,
              ),
            ),
          ),
        );
      }
      ```
    - Replace the manual draft list thumbnail `Container` with `DecorationImage` (lines 2259–2312) so network URLs use `ImageFade`:
      ```dart
                                        Container(
                                          width: 50,
                                          height: 50,
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? Colors.white10
                                                : Colors.black12,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child:
                                              (item['custom_images'] != null &&
                                                  (item['custom_images']
                                                          as List)
                                                      .isNotEmpty)
                                              ? ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child:
                                                      ((item['custom_images']
                                                                      as List)
                                                                  .first
                                                              as String)
                                                          .startsWith('http')
                                                      ? ImageFade(
                                                          image: NetworkImage(
                                                            (item['custom_images']
                                                                        as List)
                                                                    .first
                                                                as String,
                                                          ),
                                                          width: 50,
                                                          height: 50,
                                                          fit: BoxFit.cover,
                                                          placeholder: Container(
                                                            color: isDark
                                                                ? Colors.white10
                                                                : Colors
                                                                      .grey
                                                                      .shade100,
                                                          ),
                                                          errorBuilder:
                                                              (
                                                                context,
                                                                exception,
                                                              ) => Container(
                                                                color: isDark
                                                                    ? Colors
                                                                          .white10
                                                                    : Colors
                                                                          .grey
                                                                          .shade100,
                                                                child: Center(
                                                                  child: Icon(
                                                                    Icons
                                                                        .error_outline,
                                                                    size: 20,
                                                                    color: isDark
                                                                        ? Colors
                                                                              .white30
                                                                        : Colors
                                                                              .grey
                                                                              .shade400,
                                                                  ),
                                                                ),
                                                              ),
                                                        )
                                                      : Image.file(
                                                          File(
                                                            (item['custom_images']
                                                                        as List)
                                                                    .first
                                                                as String,
                                                          ),
                                                          width: 50,
                                                          height: 50,
                                                          fit: BoxFit.cover,
                                                        ),
                                                )
                                              : const Icon(
                                                  LucideIcons.edit3,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                        ),
      ```

11. Edit `lib/features/scanner/presentation/widgets/queue_item_card.dart`:
    - Add `import 'package:image_fade/image_fade.dart';` next to the `shimmer` import (line 6).
    - Replace `Image.network(...)` (lines 188–201) with:
      ```dart
                              ? ImageFade(
                                  image: ResizeImage(
                                    NetworkImage(
                                      coverUrl,
                                      headers:
                                          SupabaseService.instance.authHeaders,
                                    ),
                                    width: 120,
                                    height: 120,
                                  ),
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  placeholder: Container(
                                    width: 60,
                                    height: 60,
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.grey.shade100,
                                  ),
                                  errorBuilder: (context, exception) =>
                                      Container(
                                        width: 60,
                                        height: 60,
                                        color: isDark
                                            ? Colors.white10
                                            : Colors.grey.shade100,
                                        child: Center(
                                          child: Icon(
                                            Icons.error_outline,
                                            size: 20,
                                            color: isDark
                                                ? Colors.white30
                                                : Colors.grey.shade400,
                                          ),
                                        ),
                                      ),
                                )
      ```

12. Edit `lib/shared/widgets/listing_card.dart`:
    - Add `import 'package:image_fade/image_fade.dart';` next to the `cached_network_image` import (line 3).
    - Replace `CachedNetworkImage(...)` (lines 96–119) with `ImageFade`, removing the `CircularProgressIndicator` and adding a subtle `errorBuilder`:
      ```dart
                              child: ImageFade(
                                image: ResizeImage(
                                  CachedNetworkImageProvider(
                                    coverUrl,
                                    headers: imageHeaders,
                                  ),
                                  width: 350,
                                  height: 350,
                                ),
                                fit: BoxFit.cover,
                                placeholder: Container(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.grey.shade100,
                                ),
                                errorBuilder: (context, exception) => Container(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.grey.shade100,
                                  child: Center(
                                    child: Icon(
                                      Icons.error_outline,
                                      size: 20,
                                      color: isDark
                                          ? Colors.white30
                                          : Colors.grey.shade400,
                                    ),
                                  ),
                                ),
                              ),
      ```

## Check it

`dart analyze` exits clean.

Run each file-scoped check (must match the expected count):
- `grep -c "ImageFade(" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `2`
- `grep -c "CachedNetworkImageProvider" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `2`
- `grep -c "ImageFade(" lib/features/chat/presentation/screens/chat_room_screen.dart` → `1`
- `grep -c "CachedNetworkImage(" lib/features/chat/presentation/screens/chat_room_screen.dart` → `0`
- `grep -c "ImageFade(" lib/features/checkout/presentation/screens/checkout_screen.dart` → `1`
- `grep -c "CachedNetworkImage(" lib/features/checkout/presentation/screens/checkout_screen.dart` → `0`
- `grep -c "ImageFade(" lib/features/explore/presentation/screens/explore_screen.dart` → `2`
- `grep -c "CachedNetworkImage(" lib/features/explore/presentation/screens/explore_screen.dart` → `0`
- `grep -c "ImageFade(" lib/features/listings/presentation/screens/item_details_screen.dart` → `2`
- `grep -c "CachedNetworkImage(" lib/features/listings/presentation/screens/item_details_screen.dart` → `0`
- `grep -c "ImageFade(" lib/features/listings/presentation/screens/listing_form_screen.dart` → `2`
- `grep -c "Image.network(" lib/features/listings/presentation/screens/listing_form_screen.dart` → `0`
- `grep -c "ImageFade(" lib/features/orders/presentation/widgets/order_summary_panel.dart` → `1`
- `grep -c "DecorationImage(" lib/features/orders/presentation/widgets/order_summary_panel.dart` → `0`
- `grep -c "ImageFade(" lib/features/profile/presentation/screens/profile_screen.dart` → `2`
- `grep -c "CachedNetworkImage(" lib/features/profile/presentation/screens/profile_screen.dart` → `0`
- `grep -c "ImageFade(" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `4`
- `grep -c "Image.network(" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `0`
- `grep -c "ImageFade(" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `1`
- `grep -c "Image.network(" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `0`
- `grep -c "ImageFade(" lib/shared/widgets/listing_card.dart` → `1`
- `grep -c "CachedNetworkImage(" lib/shared/widgets/listing_card.dart` → `0`

## Don't touch

- Local `Image.file(...)` and `FileImage(...)` calls (local disk files, out of scope).
- Bundled assets (`SvgPicture.asset(...)`, `assets/svg/vinyl.svg`, `assets/svg/cd.svg`) — bundled assets load instantly and are explicitly out of scope per the rule.
- `lib/features/listings/presentation/screens/in_app_camera_screen.dart` — uses camera preview/local image only, no network images.
- `test/` files unless a widget test fails solely due to the `image_fade` dependency import.
- No new dependencies other than `image_fade` declared in the header.
- No refactors, helper extractions, renames, or cleanups beyond replacing the 19 network image call sites.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that every network album cover, listing photo, and avatar in the app now shows a calm solid placeholder while loading, cross-fades smoothly into view once ready, and displays a subtle icon (or the existing vinyl/CD/initials fallback) if it fails—with no spinners or abrupt pop-ins. Suggest opening the Explore feed or any item details screen to see the smoother image transitions.
