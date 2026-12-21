# Fix: Tapping the iOS status bar doesn't scroll back to the top

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/statusbar-tap-scroll
- **Needs new dependency**: none

## Why

On iOS, tapping the status bar is expected to scroll the current screen back to the top. Flutter handles this automatically for `Scaffold`, but passing a custom `ScrollController` to a vertical scrollable breaks that link unless the `Scaffold` is wrapped in a `PrimaryScrollController` providing that same controller. Five screens in TugTog attach their own `ScrollController` to a vertical scrollable inside a `Scaffold` with no `PrimaryScrollController` above it, so status-bar taps do nothing on those screens.

## Where

Every affected location in `lib/` (5 screens total):

```dart
// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:48 — current
final ScrollController _scrollController = ScrollController();

// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:461 — current
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,

// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:499-504 — current
      body: RefreshIndicator(
        onRefresh: () => _fetchListings(isRefresh: true),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [

// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:593-597 — current (nested skeleton grid)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(

// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:836-839 — current
        ),
      ),
    );
  }
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:98 — current
final ScrollController _scrollController = ScrollController();

// lib/features/explore/presentation/screens/explore_screen.dart:834-836 — current
    return Scaffold(
      appBar: AppBar(
        backgroundColor: isDark

// lib/features/explore/presentation/screens/explore_screen.dart:1022-1026 — current
                : RefreshIndicator(
                    onRefresh: () => _fetchListings(page: 0),
                    child: CustomScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior:

// lib/features/explore/presentation/screens/explore_screen.dart:1054-1057 — current (nested skeleton grid)
                                child: GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:

// lib/features/explore/presentation/screens/explore_screen.dart:1167-1170 — current
          ),
        ],
      ),
    );
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:113,128 — current
  late ScrollController _scrollController;
    _scrollController = ScrollController();

// lib/features/profile/presentation/screens/profile_screen.dart:1179-1182 — current (authenticated branch)
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,

// lib/features/profile/presentation/screens/profile_screen.dart:1242-1249 — current
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _fetchProfileData,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),

// lib/features/profile/presentation/screens/profile_screen.dart:1460-1464 — current
            ],
          ),
        ),
      );
    }
```

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:24 — current
final ScrollController _scrollController = ScrollController();

// lib/features/notifications/presentation/screens/notifications_screen.dart:173-176 — current
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark

// lib/features/notifications/presentation/screens/notifications_screen.dart:205-209 — current
          : RefreshIndicator(
              onRefresh: _fetchNotifications,
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8),

// lib/features/notifications/presentation/screens/notifications_screen.dart:222-225 — current
              ),
            ),
    );
  }
```

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:40 — current
final _scrollController = ScrollController();

// lib/features/chat/presentation/screens/chat_room_screen.dart:172-174 — current
    return Scaffold(
      appBar: AppBar(title: Text(otherName)),
      body: Column(

// lib/features/chat/presentation/screens/chat_room_screen.dart:373-376 — current
                return ListView.builder(
                  reverse: true,
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),

// lib/features/chat/presentation/screens/chat_room_screen.dart:625-628 — current
        ],
      ),
    );
  }
```

## The fix

Wrap each screen's `Scaffold` in a `PrimaryScrollController` and pass that screen's existing `_scrollController` to it while keeping `controller: _scrollController` on the vertical scrollable.

```dart
// target
return PrimaryScrollController(
  controller: _scrollController,
  child: Scaffold(
    // ... existing Scaffold properties and body unchanged
  ),
);
```

Two of those screens (`marketplace_feed_screen.dart` and `explore_screen.dart`) also contain a nested loading-skeleton `GridView.builder` with `shrinkWrap: true` and `physics: const NeverScrollableScrollPhysics()` inside their `CustomScrollView`. Because `GridView.builder` defaults to inheriting `PrimaryScrollController` when `controller` is `null`, set `primary: false` on both nested skeleton grids so they never attach to `_scrollController` alongside the outer `CustomScrollView` (which would throw `"ScrollController attached to multiple scroll views"` while loading).

```dart
// target (nested skeleton GridView.builder)
GridView.builder(
  primary: false,
  shrinkWrap: true,
  physics: const NeverScrollableScrollPhysics(),
  // ... existing properties unchanged
)
```

Note on `explore_screen.dart`: `_buildInitialFeed` uses a `SingleChildScrollView` with no controller, rendered exclusively when `showHomepage` is `true` (never mounted at the same time as the `CustomScrollView`). Wrapping `Scaffold` in `PrimaryScrollController` lets both the homepage feed and the search/genre `CustomScrollView` share `_scrollController` safely one at a time.

Note on `chat_room_screen.dart`: the `ListView.builder` has `reverse: true`, so scrolling `_scrollController` to offset `0.0` jumps to the newest message at the bottom—the same behavior Flutter provides by default for reversed scrollables without a custom controller.

## Steps

1. In `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart`, wrap the `Scaffold` returned at line 461 in `PrimaryScrollController(controller: _scrollController, child: ...)` and add `primary: false,` to the nested skeleton `GridView.builder` at line 593.

   Replace lines 461-462:
   ```dart
       return Scaffold(
         backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
   ```
   With:
   ```dart
       return PrimaryScrollController(
         controller: _scrollController,
         child: Scaffold(
           backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
   ```

   Replace lines 593-596:
   ```dart
                         GridView.builder(
                           shrinkWrap: true,
                           physics: const NeverScrollableScrollPhysics(),
                           padding: const EdgeInsets.symmetric(horizontal: 16),
   ```
   With:
   ```dart
                         GridView.builder(
                           primary: false,
                           shrinkWrap: true,
                           physics: const NeverScrollableScrollPhysics(),
                           padding: const EdgeInsets.symmetric(horizontal: 16),
   ```

   Replace lines 836-839 (closing the added `PrimaryScrollController`):
   ```dart
           ),
         ),
       );
     }
   ```
   With:
   ```dart
           ),
         ),
       ),
       );
     }
   ```
   (Re-indent the inner `Scaffold` lines by 2 spaces as needed to match Dart formatting.)

2. In `lib/features/explore/presentation/screens/explore_screen.dart`, wrap the `Scaffold` returned at line 834 in `PrimaryScrollController(controller: _scrollController, child: ...)` and add `primary: false,` to the nested skeleton `GridView.builder` at line 1054.

   Replace lines 834-836:
   ```dart
       return Scaffold(
         appBar: AppBar(
           backgroundColor: isDark
   ```
   With:
   ```dart
       return PrimaryScrollController(
         controller: _scrollController,
         child: Scaffold(
           appBar: AppBar(
             backgroundColor: isDark
   ```

   Replace lines 1054-1057:
   ```dart
                                   child: GridView.builder(
                                     shrinkWrap: true,
                                     physics: const NeverScrollableScrollPhysics(),
                                     gridDelegate:
   ```
   With:
   ```dart
                                   child: GridView.builder(
                                     primary: false,
                                     shrinkWrap: true,
                                     physics: const NeverScrollableScrollPhysics(),
                                     gridDelegate:
   ```

   Replace lines 1167-1170 (closing the added `PrimaryScrollController`):
   ```dart
             ),
           ],
         ),
       );
   ```
   With:
   ```dart
             ),
           ],
         ),
       ),
       );
   ```
   (Re-indent the inner `Scaffold` lines by 2 spaces as needed to match Dart formatting.)

3. In `lib/features/profile/presentation/screens/profile_screen.dart`, wrap the authenticated `Scaffold` returned at line 1179 in `PrimaryScrollController(controller: _scrollController, child: ...)`. Do not wrap the unauthenticated `Scaffold` at line 1467.

   Replace lines 1179-1182:
   ```dart
         return Scaffold(
           backgroundColor: isDark
               ? AppColors.darkBackground
               : AppColors.background,
   ```
   With:
   ```dart
         return PrimaryScrollController(
           controller: _scrollController,
           child: Scaffold(
             backgroundColor: isDark
                 ? AppColors.darkBackground
                 : AppColors.background,
   ```

   Replace lines 1460-1464 (closing the added `PrimaryScrollController`):
   ```dart
               ],
             ),
           ),
         );
       }
   ```
   With:
   ```dart
               ],
             ),
           ),
         ),
         );
       }
   ```
   (Re-indent the inner `Scaffold` lines by 2 spaces as needed to match Dart formatting.)

4. In `lib/features/notifications/presentation/screens/notifications_screen.dart`, wrap the `Scaffold` returned at line 173 in `PrimaryScrollController(controller: _scrollController, child: ...)`.

   Replace lines 173-176:
   ```dart
       return Scaffold(
         backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
         appBar: AppBar(
           backgroundColor: isDark
   ```
   With:
   ```dart
       return PrimaryScrollController(
         controller: _scrollController,
         child: Scaffold(
           backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
           appBar: AppBar(
             backgroundColor: isDark
   ```

   Replace lines 222-225 (closing the added `PrimaryScrollController`):
   ```dart
                 ),
               ),
       );
     }
   ```
   With:
   ```dart
                 ),
               ),
       ),
       );
     }
   ```
   (Re-indent the inner `Scaffold` lines by 2 spaces as needed to match Dart formatting.)

5. In `lib/features/chat/presentation/screens/chat_room_screen.dart`, wrap the `Scaffold` returned at line 172 in `PrimaryScrollController(controller: _scrollController, child: ...)`.

   Replace lines 172-174:
   ```dart
       return Scaffold(
         appBar: AppBar(title: Text(otherName)),
         body: Column(
   ```
   With:
   ```dart
       return PrimaryScrollController(
         controller: _scrollController,
         child: Scaffold(
           appBar: AppBar(title: Text(otherName)),
           body: Column(
   ```

   Replace lines 625-628 (closing the added `PrimaryScrollController`):
   ```dart
           ],
         ),
       );
     }
   ```
   With:
   ```dart
           ],
         ),
       ),
       );
     }
   ```
   (Re-indent the inner `Scaffold` lines by 2 spaces as needed to match Dart formatting.)

## Check it

`dart analyze` exits clean.

Run each file-scoped check and confirm the expected count:

- `grep -c "PrimaryScrollController(" lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` → `1`
- `grep -c "primary: false," lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` → `1`
- `grep -c "PrimaryScrollController(" lib/features/explore/presentation/screens/explore_screen.dart` → `1`
- `grep -c "primary: false," lib/features/explore/presentation/screens/explore_screen.dart` → `1`
- `grep -c "PrimaryScrollController(" lib/features/profile/presentation/screens/profile_screen.dart` → `1`
- `grep -c "PrimaryScrollController(" lib/features/notifications/presentation/screens/notifications_screen.dart` → `1`
- `grep -c "PrimaryScrollController(" lib/features/chat/presentation/screens/chat_room_screen.dart` → `1`

## Don't touch

- `lib/features/scanner/presentation/screens/scan_listing_screen.dart` — `_listScrollController` is not a custom `ScrollController(`; it only stores the controller passed by `DraggableScrollableSheet`'s builder for the half-screen scanner sheet overlay.
- The unauthenticated fallback `Scaffold` in `lib/features/profile/presentation/screens/profile_screen.dart` (line 1467) — it renders a static `EmptyStateView` with no scrollable.
- The horizontal `ListView.builder` shelves in `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` and `lib/features/explore/presentation/screens/explore_screen.dart` — they use `scrollDirection: Axis.horizontal`, so they do not inherit a vertical `PrimaryScrollController`.
- The filter modal bottom sheet `SingleChildScrollView` widgets in `lib/features/explore/presentation/screens/explore_screen.dart` (lines 2085 and 2211) — they are pushed on the modal route outside the screen's `PrimaryScrollController` subtree.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that tapping the iOS status bar now scrolls the main feed, search results, profile, notifications, and chat back to their starting position instead of doing nothing. Suggest opening the Browse feed on iOS, scrolling down, and tapping the status bar to see it smoothly return to the top.
