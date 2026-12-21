# 005 — Unify modal bottom sheets onto showSpringBottomSheet

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: MEDIUM
- **Category**: Cohesion & tokens
- **Estimated scope**: 6 files (8 call sites)

## Problem

Eight modal bottom sheets still use Material's `showModalBottomSheet` (fixed curve, no fling-velocity carryover), while seven others use `showSpringBottomSheet` (`SpringSheetRoute`), splitting sheet physics across the app.

## Target

Replace all 8 `showModalBottomSheet` call sites with `showSpringBottomSheet(..., useSheetContainer: false)`:
1. `lib/features/chat/presentation/screens/chat_room_screen.dart:665` (`_showOfferDialog`)
2. `lib/features/explore/presentation/screens/explore_screen.dart:2150` (`_showSavedSearchesBottomSheet`)
3. `lib/features/explore/presentation/screens/explore_screen.dart:2167` (`_showFilterBottomSheet`)
4. `lib/shared/widgets/auth_bottom_sheet.dart:24` (`AuthBottomSheet.show`)
5. `lib/shared/widgets/forgot_password_sheet.dart:17` (`ForgotPasswordSheet.show`)
6. `lib/shared/widgets/changelog_sheet.dart:23` (`ChangelogSheet.show`)
7. `lib/features/scanner/presentation/screens/scan_listing_screen.dart:1658` (`ScanDefaultsConfigurator` sheet)
8. `lib/features/scanner/presentation/screens/scan_listing_screen.dart:2791` (`_showDraftsSheet`)

## Repo conventions to follow

- Existing sheets call `showSpringBottomSheet` from `package:tugtog/shared/widgets/spring_bottom_sheet.dart`. Pass `useSheetContainer: false` because these 8 sheets already render their own rounded/translucent surfaces.

## Steps

1. Add `import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';` to each file that lacks it.
2. Replace each `showModalBottomSheet` call with `showSpringBottomSheet(..., useSheetContainer: false)`.

## Boundaries

- Do NOT modify sheet content widgets or `SpringSheetRoute` internals.

## Verification

- **Mechanical**: `flutter analyze` and grep for `showModalBottomSheet` in `lib/` returns 0 hits.
- **Feel check**: Open and fling-dismiss each sheet on a real device; verify spring motion and velocity carryover match Settings/Listing Form sheets, and keyboard insets still clear form inputs in Auth/Forgot Password/Offer sheets.
- **Done when**: Zero `showModalBottomSheet` calls remain in `lib/`.
