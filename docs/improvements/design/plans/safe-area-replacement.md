# Fix: Don't let the system navigation bar cover the bottom of scrollable lists

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/safe-area-replacement
- **Needs new dependency**: none

## Why

The last item of vertical scrollable lists in TugTog either sits flush against a fixed bottom inset or gets hidden behind the device's system navigation bar (or floating bottom navigation bar on taller gesture bars like Android 3-button nav). Wrapping a scrollable in `SafeArea` does not fix this because it shrinks the viewport and clips items as they scroll instead of letting them slide cleanly under the bar. Adding a dynamic `BottomPadding` widget powered by `MediaQuery.viewPaddingOf(context).bottom` keeps the full edge-to-edge scrolling viewport while guaranteeing breathing room at the end of every list.

## Where

19 affected locations across 14 files (plus 1 new shared widget `lib/shared/widgets/bottom_padding.dart`):

```dart
// lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:178-181 — current
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:604-606 — current
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:474-477 — current
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
```

```dart
// lib/features/profile/presentation/screens/reviews_screen.dart:88-89 — current
          : ListView.separated(
              padding: const EdgeInsets.all(16.0),
```

```dart
// lib/features/profile/presentation/screens/settings_screen.dart:154-155 — current
          child: ListView(
            padding: const EdgeInsets.all(16.0),
```

```dart
// lib/features/marketplace/presentation/screens/favorites_screen.dart:254-256 — current
        child: GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
```

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:207-209 — current
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8),
```

```dart
// lib/features/orders/presentation/screens/order_status_screen.dart:147-148 — current
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
```

```dart
// lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart:942-943 — current
                      const SizedBox(height: 32),
                    ],
```

```dart
// lib/features/explore/presentation/screens/watchlist_screen.dart:337-338 — current
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
```

```dart
// lib/features/explore/presentation/screens/watchlist_screen.dart:396-397 — current
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:623-627 — current
                }, childCount: filteredRooms.length),
              ),
            ),
        ],
      ),
```

```dart
// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:832-834 — current
              // Bottom padding spacing to account for floating frosted glass navigation bar
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1163-1164 — current
                        const SliverToBoxAdapter(child: SizedBox(height: 120)),
                      ],
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1184-1186 — current
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1551-1556 — current
    return const SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: 120),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1590-1592 — current
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 100),
      sliver: SliverGrid(
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1654-1656 — current
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 100),
      sliver: SliverList(
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2443-2445 — current
                              const SizedBox(height: 100),
                            ],
                          ),
```

## The fix

Add `BottomPadding` in `lib/shared/widgets/bottom_padding.dart` following the article's exact implementation:

```dart
import 'package:flutter/widgets.dart';

class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(
    BuildContext context, {
    double minimum = 16,
  }) {
    // Get size of the bottom system bar
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;

    // Use the system bar size if it's bigger than the minimum,
    // otherwise fall back to the minimum.
    final double height = viewPadding > minimum ? viewPadding : minimum;

    return height;
  }

  @override
  Widget build(BuildContext context) {
    final double height = of(context);

    // Return a box of that height.
    return SizedBox(height: height);
  }
}
```

Then:
- Remove `SafeArea` around `SingleChildScrollView` in `scan_defaults_configurator.dart` and apply dynamic bottom padding via `BottomPadding.of(context, minimum: 20)`.
- For standalone screens whose vertical scrollables run to the bottom edge, replace fixed bottom padding with `BottomPadding.of(context)` (or `BottomPadding.of(context, minimum: <existing_min>)` where the existing design uses more than `16`).
- For tabs sitting behind `MainNavigationScreen`'s floating bottom navigation bar (`chat_inbox_screen.dart`, `marketplace_feed_screen.dart`, `explore_screen.dart`, `profile_screen.dart`) and the draggable scanner sheet (`scan_listing_screen.dart`), add `BottomPadding.of(context)` on top of the `100` clearance so content always clears both the floating bar and the device's system navigation bar.

Match TugTog's existing package import style (`import 'package:tugtog/shared/widgets/bottom_padding.dart';`) and explicit `EdgeInsets` constructors.

## Steps

1. Create `lib/shared/widgets/bottom_padding.dart` with the exact contents:

```dart
import 'package:flutter/widgets.dart';

class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(
    BuildContext context, {
    double minimum = 16,
  }) {
    // Get size of the bottom system bar
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;

    // Use the system bar size if it's bigger than the minimum,
    // otherwise fall back to the minimum.
    final double height = viewPadding > minimum ? viewPadding : minimum;

    return height;
  }

  @override
  Widget build(BuildContext context) {
    final double height = of(context);

    // Return a box of that height.
    return SizedBox(height: height);
  }
}
```

2. Edit `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports at the top.
   - Replace the `SafeArea` wrapping `SingleChildScrollView` (lines 178-181) and remove its matching closing parenthesis at line 733 so the `SingleChildScrollView` is directly the `child` of the `Container`:

   Target (lines 178-181):
```dart
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
```
   Replacement:
```dart
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20)
                .copyWith(bottom: BottomPadding.of(context, minimum: 20)),
            child: Column(
```
   Target (lines 727-735):
```dart
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```
   Replacement:
```dart
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

3. Edit `lib/features/checkout/presentation/screens/checkout_screen.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
   - Target (lines 604-606):
```dart
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
```
   - Replacement:
```dart
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32).copyWith(
            bottom: BottomPadding.of(context, minimum: 32),
          ),
```

4. Edit `lib/features/profile/presentation/screens/edit_profile_screen.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
   - Target (lines 474-477):
```dart
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
```
   - Replacement:
```dart
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40).copyWith(
                  bottom: BottomPadding.of(context, minimum: 40),
                ),
```

5. Edit `lib/features/profile/presentation/screens/reviews_screen.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
   - Target (lines 88-89):
```dart
          : ListView.separated(
              padding: const EdgeInsets.all(16.0),
```
   - Replacement:
```dart
          : ListView.separated(
              padding: const EdgeInsets.all(16.0).copyWith(
                bottom: BottomPadding.of(context),
              ),
```

6. Edit `lib/features/profile/presentation/screens/settings_screen.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
   - Target (lines 154-155):
```dart
          child: ListView(
            padding: const EdgeInsets.all(16.0),
```
   - Replacement:
```dart
          child: ListView(
            padding: const EdgeInsets.all(16.0).copyWith(
              bottom: BottomPadding.of(context),
            ),
```

7. Edit `lib/features/marketplace/presentation/screens/favorites_screen.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
   - Target (lines 254-256):
```dart
        child: GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
```
   - Replacement:
```dart
        child: GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16)
              .copyWith(bottom: BottomPadding.of(context)),
```

8. Edit `lib/features/notifications/presentation/screens/notifications_screen.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
   - Target (lines 207-209):
```dart
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8),
```
   - Replacement:
```dart
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8).copyWith(
                  bottom: BottomPadding.of(context),
                ),
```

9. Edit `lib/features/orders/presentation/screens/order_status_screen.dart`:
   - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
   - Target (lines 147-148):
```dart
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
```
   - Replacement:
```dart
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0).copyWith(
                      bottom: BottomPadding.of(context, minimum: 24),
                    ),
```

10. Edit `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart`:
    - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
    - Target (lines 942-943):
```dart
                      const SizedBox(height: 32),
                    ],
```
    - Replacement:
```dart
                      SizedBox(height: BottomPadding.of(context, minimum: 32)),
                    ],
```

11. Edit `lib/features/explore/presentation/screens/watchlist_screen.dart`:
    - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
    - Target 1 (lines 337-338):
```dart
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
```
    - Replacement 1:
```dart
      child: GridView.builder(
        padding: const EdgeInsets.all(16).copyWith(
          bottom: BottomPadding.of(context),
        ),
```
    - Target 2 (lines 396-397):
```dart
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
```
    - Replacement 2:
```dart
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80).copyWith(
        bottom: BottomPadding.of(context, minimum: 80),
      ),
```

12. Edit `lib/features/chat/presentation/screens/chat_inbox_screen.dart`:
    - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
    - Target (lines 623-627):
```dart
                }, childCount: filteredRooms.length),
              ),
            ),
        ],
      ),
```
    - Replacement:
```dart
                }, childCount: filteredRooms.length),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: 100 + BottomPadding.of(context)),
          ),
        ],
      ),
```

13. Edit `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart`:
    - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
    - Target (lines 832-834):
```dart
              // Bottom padding spacing to account for floating frosted glass navigation bar
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
```
    - Replacement:
```dart
              // Bottom padding spacing to account for floating frosted glass navigation bar
              SliverToBoxAdapter(
                child: SizedBox(height: 100 + BottomPadding.of(context)),
              ),
            ],
```

14. Edit `lib/features/explore/presentation/screens/explore_screen.dart`:
    - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
    - Target 1 (lines 1163-1164):
```dart
                        const SliverToBoxAdapter(child: SizedBox(height: 120)),
                      ],
```
    - Replacement 1:
```dart
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 100 + BottomPadding.of(context),
                          ),
                        ),
                      ],
```
    - Target 2 (lines 1184-1186):
```dart
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
```
    - Replacement 2:
```dart
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110).copyWith(
          bottom: 100 + BottomPadding.of(context),
        ),
```

15. Edit `lib/features/profile/presentation/screens/profile_screen.dart`:
    - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
    - Target 1 (lines 1551-1556):
```dart
    return const SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: 120),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
```
    - Replacement 1:
```dart
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: 100 + BottomPadding.of(context)),
        child: const Center(child: CircularProgressIndicator()),
      ),
    );
```
    - Target 2 (lines 1590-1592):
```dart
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 100),
      sliver: SliverGrid(
```
    - Replacement 2:
```dart
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(
        bottom: 100 + BottomPadding.of(context),
      ),
      sliver: SliverGrid(
```
    - Target 3 (lines 1654-1656):
```dart
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 100),
      sliver: SliverList(
```
    - Replacement 3:
```dart
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(
        bottom: 100 + BottomPadding.of(context),
      ),
      sliver: SliverList(
```

16. Edit `lib/features/scanner/presentation/screens/scan_listing_screen.dart`:
    - Add `import 'package:tugtog/shared/widgets/bottom_padding.dart';` to the imports.
    - Target (lines 2443-2445):
```dart
                              const SizedBox(height: 100),
                            ],
                          ),
```
    - Replacement:
```dart
                              SizedBox(height: 100 + BottomPadding.of(context)),
                            ],
                          ),
```

## Check it

- `dart analyze` exits clean (no errors or warnings).
- `grep -c "MediaQuery.viewPaddingOf(context).bottom" lib/shared/widgets/bottom_padding.dart` → `1`
- `grep -c "SafeArea" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `0`
- `grep -c "BottomPadding.of(context, minimum: 20)" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `1`
- `grep -c "BottomPadding.of(context, minimum: 32)" lib/features/checkout/presentation/screens/checkout_screen.dart` → `1`
- `grep -c "BottomPadding.of(context, minimum: 40)" lib/features/profile/presentation/screens/edit_profile_screen.dart` → `1`
- `grep -c "BottomPadding.of(context)" lib/features/profile/presentation/screens/reviews_screen.dart` → `1`
- `grep -c "BottomPadding.of(context)" lib/features/profile/presentation/screens/settings_screen.dart` → `1`
- `grep -c "BottomPadding.of(context)" lib/features/marketplace/presentation/screens/favorites_screen.dart` → `1`
- `grep -c "BottomPadding.of(context)" lib/features/notifications/presentation/screens/notifications_screen.dart` → `1`
- `grep -c "BottomPadding.of(context, minimum: 24)" lib/features/orders/presentation/screens/order_status_screen.dart` → `1`
- `grep -c "BottomPadding.of(context, minimum: 32)" lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` → `1`
- `grep -c "BottomPadding.of(context" lib/features/explore/presentation/screens/watchlist_screen.dart` → `2`
- `grep -c "BottomPadding.of(context)" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `1`
- `grep -c "BottomPadding.of(context)" lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` → `1`
- `grep -c "BottomPadding.of(context)" lib/features/explore/presentation/screens/explore_screen.dart` → `2`
- `grep -c "BottomPadding.of(context)" lib/features/profile/presentation/screens/profile_screen.dart` → `3`
- `grep -c "BottomPadding.of(context)" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `1`

## Don't touch

- `lib/features/listings/presentation/screens/listing_form_screen.dart` — already uses dynamic `108.0 + MediaQuery.paddingOf(context).bottom`.
- `lib/features/chat/presentation/screens/chat_room_screen.dart` — `ListView.builder` sits above a pinned input bar wrapped in `SafeArea(top: false, ...)`; it does not run to the bottom edge.
- `lib/features/listings/presentation/screens/item_details_screen.dart` — vertical `SingleChildScrollView` sits inside `Expanded` above the pinned price/CTA bar; inner `SingleChildScrollView` at line 754 is horizontal.
- Horizontal scrollables (`lib/features/orders/presentation/widgets/status_stepper.dart:63`, `lib/features/listings/presentation/screens/listing_form_screen.dart:1223`, `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:401`, `lib/features/explore/presentation/screens/explore_screen.dart:1402/1523/1594/1673/1752`, `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:556/654`) — horizontal lists do not scroll under the bottom system bar.
- Nested/bounded scrollables (`shrinkWrap: true` or `maxHeight` constrained boxes in `explore_screen.dart:1054/2211`, `saved_searches_sheet.dart:153`, `marketplace_feed_screen.dart:593`, `edit_profile_screen.dart:592`, `scan_listing_screen.dart:2841`) — they do not run to the bottom edge of the screen.
- Keyboard-aware modal bottom sheets (`offer_dialog_sheet.dart`, `explore_screen.dart:2091`, `saved_searches_sheet.dart:73`, `auth_bottom_sheet.dart`, `forgot_password_sheet.dart`) — already apply dynamic `MediaQuery.of(context).viewInsets.bottom` plus bottom padding.
- `watchlist_screen.dart:357` and `:376` (`_buildErrorView` and `_buildEmptyState`) — centered empty/error states that do not scroll items to the bottom edge.
- Non-scrollable `SafeArea` usages (`lib/app/widgets/force_update_gate.dart:70`, `lib/features/listings/presentation/screens/in_app_camera_screen.dart:204`, `lib/features/scanner/presentation/widgets/price_input_sheet.dart:50`, `lib/features/profile/presentation/screens/settings_screen.dart:69`).
- `lib/app/presentation/main_navigation_screen.dart` — defines the floating navigation bar; do not change its height or layout.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Scrollable screens and sheets now run cleanly edge-to-edge while dynamically leaving enough space at the end so the last item or action button never gets tucked behind the device's system navigation bar or the floating tab bar. Open the Pre-Scan Defaults sheet in the scanner or scroll to the bottom of the Inbox tab on a device with a gesture or 3-button navigation bar to see items slide under the bar while resting comfortably above it at the end of the list.
