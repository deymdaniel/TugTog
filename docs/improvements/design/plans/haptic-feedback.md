# Fix: Key actions, switches, refreshes, and snackbar results happen in silence without haptic feedback

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/haptic-feedback
- **Needs new dependency**: `haptic_feedback` (provides semantic haptic types `success`, `warning`, `error`, `light`, `medium`, `heavy`, and `selection` with `Haptics.canVibrate()` / `Haptics.vibrate()`)

## Why

TugTog already calls Flutter's generic `HapticFeedback` in some screens (navigation, scanner, listing form chips, tab bars), but key user moments still happen in complete silence: `AppSnackBar.show` (used across 9 files), auth and password-reset submits, checkout validation and failures, the Explore `Switch`, pull-to-refresh on 6 feeds, order/dispute actions, and direct error/success snackbars. Adding the article's `HapticsHelper` wrapper around `haptic_feedback` gives every result and interaction the right physical signal—success, warning, error, light, or medium—without repeating `canVibrate` checks everywhere.

## Where

Every affected location across `lib/` (36 locations across 17 files):

```dart
// lib/shared/widgets/app_snackbar.dart:8-33 — current
  static void show(
    BuildContext context, {
    required String message,
    bool isError = false,
    IconData? icon,
    String? actionLabel,
    VoidCallback? onActionPressed,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);

    // Dismiss existing snackbars immediately for premium high-velocity responsiveness
    ScaffoldMessenger.of(context).clearSnackBars();

    final Color backgroundColor = AppColors.glassFill(context, alpha: 0.8);
    final Color borderColor = AppColors.glassBorder(context);

    final Color textColor = isDark ? Colors.white : Colors.black87;

    final IconData defaultIcon = isError
        ? LucideIcons.alertTriangle
        : LucideIcons.checkCircle;

    ScaffoldMessenger.of(context).showSnackBar(
```

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:98-107 — current
        if (response.session == null) {
          if (mounted) {
            setState(() {
              _showVerification = true;
              _isLoadingAuth = false;
              _errorMessage = null;
            });
          }
          return;
        }
```

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:118-125 — current
            if (mounted) {
              setState(() {
                _showVerification = true;
                _errorMessage =
                    'Email not confirmed. A code was sent to ${_emailController.text.trim()}';
                _isLoadingAuth = false;
              });
            }
            return;
```

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:131-145 — current
      if (mounted) {
        setState(() => _isLoadingAuth = false);
        Navigator.of(context).pop();
        if (widget.onSuccess != null) {
          widget.onSuccess!();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isLoadingAuth = false;
        });
      }
    }
```

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:164-178 — current
      if (mounted) {
        setState(() => _isLoadingAuth = false);
        Navigator.of(context).pop();
        if (widget.onSuccess != null) {
          widget.onSuccess!();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isLoadingAuth = false;
        });
      }
    }
```

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:194-209 — current
      if (mounted) {
        setState(() => _isLoadingAuth = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verification code resent successfully.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isLoadingAuth = false;
        });
      }
    }
```

```dart
// lib/shared/widgets/forgot_password_sheet.dart:77-90 — current
      if (mounted) {
        setState(() {
          _isRequestingOtp = false;
          _otpSent = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isRequestingOtp = false;
        });
      }
    }
```

```dart
// lib/shared/widgets/forgot_password_sheet.dart:108-126 — current
      if (mounted) {
        setState(() => _isVerifyingOtp = false);
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Password reset successfully. You are now signed in.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isVerifyingOtp = false;
        });
      }
    }
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:468-477 — current
    if (_isCalculatingShipping || _shippingError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please wait for shipping calculation to complete successfully.',
          ),
        ),
      );
      return;
    }
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:528-530 — current
      if (mounted) {
        HapticFeedback.mediumImpact();
        // Direct to real-time status tracker screen and clear the shopping stack
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:558-564 — current
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Checkout failed: ${errorMessage ?? e.reasonPhrase ?? 'Unknown server error'}',
              ),
            ),
          );
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:571-574 — current
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Checkout failed: ${e.toString()}')),
        );
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1022-1024 — current
                : RefreshIndicator(
                    onRefresh: () => _fetchListings(page: 0),
                    child: CustomScrollView(
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1175-1183 — current
    return RefreshIndicator(
      onRefresh: () async {
        await _fetchSavedSearches();
        await _fetchTrending();
        await _fetchRecentlySold();
        await _fetchFavorites();
        await _fetchNewReleases();
        await _fetchRecommendedSellers();
      },
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:2180-2190 — current
                              Switch(
                                value: _includeSold,
                                activeThumbColor: isDark
                                    ? AppColors.darkPrimary
                                    : AppColors.primary,
                                onChanged: (val) {
                                  setSheetState(() => _includeSold = val);
                                  setState(() {});
                                  _fetchListings();
                                },
                              ),
```

```dart
// lib/features/explore/presentation/screens/watchlist_screen.dart:211-219 — current
    if (sellerId != null && sellerId == user.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot favorite your own listing.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
```

```dart
// lib/features/explore/presentation/screens/watchlist_screen.dart:319-321 — current
      body: RefreshIndicator(
        onRefresh: _fetchWatchlist,
        color: isDark ? AppColors.darkPrimary : AppColors.primary,
```

```dart
// lib/features/marketplace/presentation/screens/favorites_screen.dart:252-254 — current
      bodyWidget = RefreshIndicator(
        onRefresh: _fetchFavorites,
        child: GridView.builder(
```

```dart
// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:499-501 — current
      body: RefreshIndicator(
        onRefresh: () => _fetchListings(isRefresh: true),
        child: CustomScrollView(
```

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:205-207 — current
          : RefreshIndicator(
              onRefresh: _fetchNotifications,
              child: ListView.separated(
```

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:366-370 — current
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Item no longer available')),
                );
              }
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1242-1245 — current
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _fetchProfileData,
          child: CustomScrollView(
```

```dart
// lib/features/profile/presentation/screens/settings_screen.dart:212-220 — current
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Subscription management is unavailable in mockup mode.',
                              ),
                            ),
                          );
                        }
```

```dart
// lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart:82-94 — current
    if (_reasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe the issue.')),
      );
      return;
    }

    if (_videoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload an evidence video.')),
      );
      return;
    }
```

```dart
// lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart:164-168 — current
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
```

```dart
// lib/features/orders/presentation/widgets/phase_delivered.dart:65-75 — current
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order marked as received! Funds released.'),
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error releasing escrow: $e')));
```

```dart
// lib/features/orders/presentation/widgets/phase_paid_escrow.dart:79-91 — current
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Lalamove Rider Dispatched Successfully!',
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to dispatch: $e')),
                      );
```

```dart
// lib/features/orders/presentation/widgets/phase_pending_payment.dart:65-68 — current
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to cancel order: $e')));
```

```dart
// lib/features/orders/presentation/widgets/phase_shipped.dart:98-101 — current
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not open tracking link')),
                );
```

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:108-111 — current
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
```

```dart
// lib/features/chat/presentation/widgets/chat_offer_bubble.dart:114-118 — current
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update offer: $e')));
      }
```

```dart
// lib/features/chat/presentation/widgets/chat_offer_bubble.dart:134-138 — current
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to retract offer: $e')));
      }
```

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:200-204 — current
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('Failed to send offer: $e')),
                      );
                    }
```

```dart
// lib/features/listings/presentation/screens/in_app_camera_screen.dart:116-120 — current
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:1261-1268 — current
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Listing updated successfully',
                                      ),
                                    ),
                                  );
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:1300-1305 — current
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to update: $e'),
                                    ),
                                  );
```

## The fix

Add the `haptic_feedback` package and wrap it in `HapticsHelper` at `lib/core/utils/haptics_helper.dart` (next to `lib/core/utils/device_performance.dart`):

```dart
// lib/core/utils/haptics_helper.dart — target
import 'package:haptic_feedback/haptic_feedback.dart';

class HapticsHelper {
  HapticsHelper._();

  static bool? _canVibrate;

  static Future<void> _vibrate(HapticsType type) async {
    _canVibrate ??= await Haptics.canVibrate();

    if (_canVibrate ?? false) {
      await Haptics.vibrate(type);
    }
  }

  // Declarative shorthand for each type
  static Future<void> success() => _vibrate(HapticsType.success);
  static Future<void> warning() => _vibrate(HapticsType.warning);
  static Future<void> error() => _vibrate(HapticsType.error);
  static Future<void> light() => _vibrate(HapticsType.light);
  static Future<void> medium() => _vibrate(HapticsType.medium);
  static Future<void> heavy() => _vibrate(HapticsType.heavy);
  static Future<void> selection() => _vibrate(HapticsType.selection);
}
```

Then fire the article's semantic haptic pairings at each missing moment (`unawaited` / fire-and-forget since `showSnackBar`, `onChanged`, and synchronous branches do not need to await platform haptic completion):
- **success**: `AppSnackBar.show` when `isError == false`, auth sign-in/sign-up/verify/resend success, password reset request/verify success, escrow released, Lalamove rider dispatched, listing updated.
- **warning**: email verification required, shipping calculation incomplete, favoriting own listing, subscription unavailable in mockup mode, dispute missing description or video.
- **error**: `AppSnackBar.show` when `isError == true`, auth/password-reset errors, checkout failures, item no longer available, dispute/escrow/dispatch/cancel/tracking failures, chat message/offer failures, camera error, listing update failure.
- **light**: `Switch` ("INCLUDE SOLD LISTINGS") toggle.
- **medium**: `RefreshIndicator` `onRefresh` triggers.
- **heavy**: checkout high-value transaction launch (replaces generic `HapticFeedback.mediumImpact()`).

Note: `HapticsHelper` caches `_canVibrate` after the first `Haptics.canVibrate()` call, matching the article verbatim.

## Steps

1. **Add `haptic_feedback` to `pubspec.yaml`**: run `flutter pub add haptic_feedback` (so `pubspec.yaml` and `pubspec.lock` resolve the latest compatible version).

2. **Create `lib/core/utils/haptics_helper.dart`** with the exact class shown below:
```dart
import 'package:haptic_feedback/haptic_feedback.dart';

class HapticsHelper {
  HapticsHelper._();

  static bool? _canVibrate;

  static Future<void> _vibrate(HapticsType type) async {
    _canVibrate ??= await Haptics.canVibrate();

    if (_canVibrate ?? false) {
      await Haptics.vibrate(type);
    }
  }

  // Declarative shorthand for each type
  static Future<void> success() => _vibrate(HapticsType.success);
  static Future<void> warning() => _vibrate(HapticsType.warning);
  static Future<void> error() => _vibrate(HapticsType.error);
  static Future<void> light() => _vibrate(HapticsType.light);
  static Future<void> medium() => _vibrate(HapticsType.medium);
  static Future<void> heavy() => _vibrate(HapticsType.heavy);
  static Future<void> selection() => _vibrate(HapticsType.selection);
}
```

3. **`lib/shared/widgets/app_snackbar.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';` at the top, and inside `AppSnackBar.show(...)` trigger `error()` or `success()` right before `ScaffoldMessenger.of(context).showSnackBar(`:
```dart
    if (isError) {
      HapticsHelper.error();
    } else {
      HapticsHelper.success();
    }

    ScaffoldMessenger.of(context).showSnackBar(
```

4. **`lib/shared/widgets/auth_bottom_sheet.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then add haptic calls to:
   - Line 98 (`if (response.session == null)`):
```dart
        if (response.session == null) {
          if (mounted) {
            HapticsHelper.warning();
            setState(() {
              _showVerification = true;
              _isLoadingAuth = false;
              _errorMessage = null;
            });
          }
          return;
        }
```
   - Line 118 (email not confirmed):
```dart
            if (mounted) {
              HapticsHelper.warning();
              setState(() {
                _showVerification = true;
                _errorMessage =
                    'Email not confirmed. A code was sent to ${_emailController.text.trim()}';
                _isLoadingAuth = false;
              });
            }
            return;
```
   - Line 131 (`_handleAuth` success & catch):
```dart
      if (mounted) {
        HapticsHelper.success();
        setState(() => _isLoadingAuth = false);
        Navigator.of(context).pop();
        if (widget.onSuccess != null) {
          widget.onSuccess!();
        }
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isLoadingAuth = false;
        });
      }
    }
```
   - Line 164 (`_handleVerifyEmail` success & catch):
```dart
      if (mounted) {
        HapticsHelper.success();
        setState(() => _isLoadingAuth = false);
        Navigator.of(context).pop();
        if (widget.onSuccess != null) {
          widget.onSuccess!();
        }
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isLoadingAuth = false;
        });
      }
    }
```
   - Line 194 (`_handleResendOtp` success & catch):
```dart
      if (mounted) {
        HapticsHelper.success();
        setState(() => _isLoadingAuth = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verification code resent successfully.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isLoadingAuth = false;
        });
      }
    }
```

5. **`lib/shared/widgets/forgot_password_sheet.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then add haptic calls to:
   - Line 77 (`_handleRequestOtp` success & catch):
```dart
      if (mounted) {
        HapticsHelper.success();
        setState(() {
          _isRequestingOtp = false;
          _otpSent = true;
        });
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isRequestingOtp = false;
        });
      }
    }
```
   - Line 108 (`_handleVerifyAndReset` success & catch):
```dart
      if (mounted) {
        HapticsHelper.success();
        setState(() => _isVerifyingOtp = false);
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Password reset successfully. You are now signed in.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        setState(() {
          _errorMessage = _mapAuthError(e.toString());
          _isVerifyingOtp = false;
        });
      }
    }
```

6. **`lib/features/checkout/presentation/screens/checkout_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then:
   - Shipping error warning (line 468):
```dart
    if (_isCalculatingShipping || _shippingError != null) {
      HapticsHelper.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please wait for shipping calculation to complete successfully.',
          ),
        ),
      );
      return;
    }
```
   - Upgrade checkout success (line 529) from `HapticFeedback.mediumImpact()` to `HapticsHelper.heavy()`:
```dart
      if (mounted) {
        HapticsHelper.heavy();
        // Direct to real-time status tracker screen and clear the shopping stack
```
   - Add `HapticsHelper.error();` before `ScaffoldMessenger.of(context).showSnackBar(` on both lines 558 and 572:
```dart
          HapticsHelper.error();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Checkout failed: ${errorMessage ?? e.reasonPhrase ?? 'Unknown server error'}',
              ),
            ),
          );
```
```dart
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Checkout failed: ${e.toString()}')),
        );
```

7. **`lib/features/explore/presentation/screens/explore_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then:
   - Search results `RefreshIndicator` (line 1022):
```dart
                : RefreshIndicator(
                    onRefresh: () {
                      HapticsHelper.medium();
                      return _fetchListings(page: 0);
                    },
                    child: CustomScrollView(
```
   - Initial feed `RefreshIndicator` (line 1175):
```dart
    return RefreshIndicator(
      onRefresh: () async {
        HapticsHelper.medium();
        await _fetchSavedSearches();
        await _fetchTrending();
        await _fetchRecentlySold();
        await _fetchFavorites();
        await _fetchNewReleases();
        await _fetchRecommendedSellers();
      },
```
   - `Switch` (line 2180):
```dart
                              Switch(
                                value: _includeSold,
                                activeThumbColor: isDark
                                    ? AppColors.darkPrimary
                                    : AppColors.primary,
                                onChanged: (val) {
                                  HapticsHelper.light();
                                  setSheetState(() => _includeSold = val);
                                  setState(() {});
                                  _fetchListings();
                                },
                              ),
```

8. **`lib/features/explore/presentation/screens/watchlist_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then:
   - Own-listing warning (line 211):
```dart
    if (sellerId != null && sellerId == user.id) {
      HapticsHelper.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot favorite your own listing.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
```
   - Watchlist `RefreshIndicator` (line 319):
```dart
      body: RefreshIndicator(
        onRefresh: () {
          HapticsHelper.medium();
          return _fetchWatchlist();
        },
        color: isDark ? AppColors.darkPrimary : AppColors.primary,
```

9. **`lib/features/marketplace/presentation/screens/favorites_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update line 252:
```dart
      bodyWidget = RefreshIndicator(
        onRefresh: () {
          HapticsHelper.medium();
          return _fetchFavorites();
        },
        child: GridView.builder(
```

10. **`lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update line 499:
```dart
      body: RefreshIndicator(
        onRefresh: () {
          HapticsHelper.medium();
          return _fetchListings(isRefresh: true);
        },
        child: CustomScrollView(
```

11. **`lib/features/notifications/presentation/screens/notifications_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then:
   - `RefreshIndicator` (line 205):
```dart
          : RefreshIndicator(
              onRefresh: () {
                HapticsHelper.medium();
                return _fetchNotifications();
              },
              child: ListView.separated(
```
   - Item no longer available error (line 366):
```dart
              if (mounted) {
                HapticsHelper.error();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Item no longer available')),
                );
              }
```

12. **`lib/features/profile/presentation/screens/profile_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update line 1242:
```dart
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () {
            HapticsHelper.medium();
            return _fetchProfileData();
          },
          child: CustomScrollView(
```

13. **`lib/features/profile/presentation/screens/settings_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update line 212:
```dart
                        if (context.mounted) {
                          HapticsHelper.warning();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Subscription management is unavailable in mockup mode.',
                              ),
                            ),
                          );
                        }
```

14. **`lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then:
   - Validation warnings (lines 82–94):
```dart
    if (_reasonController.text.trim().isEmpty) {
      HapticsHelper.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe the issue.')),
      );
      return;
    }

    if (_videoFile == null) {
      HapticsHelper.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload an evidence video.')),
      );
      return;
    }
```
   - Error catch (line 164):
```dart
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
```

15. **`lib/features/orders/presentation/widgets/phase_delivered.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 65–75:
```dart
        if (!context.mounted) return;
        HapticsHelper.success();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order marked as received! Funds released.'),
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error releasing escrow: $e')));
```

16. **`lib/features/orders/presentation/widgets/phase_paid_escrow.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 79–91:
```dart
                      if (!context.mounted) return;
                      HapticsHelper.success();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Lalamove Rider Dispatched Successfully!',
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      HapticsHelper.error();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to dispatch: $e')),
                      );
```

17. **`lib/features/orders/presentation/widgets/phase_pending_payment.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 65–68:
```dart
      if (!mounted) return;
      HapticsHelper.error();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to cancel order: $e')));
```

18. **`lib/features/orders/presentation/widgets/phase_shipped.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 98–101:
```dart
                if (!context.mounted) return;
                HapticsHelper.error();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not open tracking link')),
                );
```

19. **`lib/features/chat/presentation/screens/chat_room_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update line 108:
```dart
        HapticsHelper.error();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
```

20. **`lib/features/chat/presentation/widgets/chat_offer_bubble.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 114–118 and 134–138:
```dart
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update offer: $e')));
      }
```
```dart
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to retract offer: $e')));
      }
```

21. **`lib/features/chat/presentation/widgets/offer_dialog_sheet.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 200–204:
```dart
                    } catch (e) {
                      HapticsHelper.error();
                      messenger.showSnackBar(
                        SnackBar(content: Text('Failed to send offer: $e')),
                      );
                    }
```

22. **`lib/features/listings/presentation/screens/in_app_camera_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 116–120:
```dart
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
```

23. **`lib/features/listings/presentation/screens/item_details_screen.dart`**: add `import 'package:tugtog/core/utils/haptics_helper.dart';`, then update lines 1261–1268 and 1300–1305:
```dart
                                  Navigator.pop(context);
                                  HapticsHelper.success();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Listing updated successfully',
                                      ),
                                    ),
                                  );
```
```dart
                                  Navigator.pop(context);
                                  HapticsHelper.error();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to update: $e'),
                                    ),
                                  );
```

## Check it

- `dart analyze` exits clean.
- `grep -c "haptic_feedback" pubspec.yaml` → `1`
- `grep -c "class HapticsHelper" lib/core/utils/haptics_helper.dart` → `1`
- `grep -c "HapticsHelper\." lib/shared/widgets/app_snackbar.dart` → `2`
- `grep -c "HapticsHelper\." lib/shared/widgets/auth_bottom_sheet.dart` → `8`
- `grep -c "HapticsHelper\." lib/shared/widgets/forgot_password_sheet.dart` → `4`
- `grep -c "HapticsHelper\." lib/features/checkout/presentation/screens/checkout_screen.dart` → `4`
- `grep -c "HapticFeedback.mediumImpact" lib/features/checkout/presentation/screens/checkout_screen.dart` → `0`
- `grep -c "HapticsHelper\." lib/features/explore/presentation/screens/explore_screen.dart` → `3`
- `grep -c "HapticsHelper\." lib/features/explore/presentation/screens/watchlist_screen.dart` → `2`
- `grep -c "HapticsHelper\." lib/features/marketplace/presentation/screens/favorites_screen.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/notifications/presentation/screens/notifications_screen.dart` → `2`
- `grep -c "HapticsHelper\." lib/features/profile/presentation/screens/profile_screen.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/profile/presentation/screens/settings_screen.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart` → `3`
- `grep -c "HapticsHelper\." lib/features/orders/presentation/widgets/phase_delivered.dart` → `2`
- `grep -c "HapticsHelper\." lib/features/orders/presentation/widgets/phase_paid_escrow.dart` → `2`
- `grep -c "HapticsHelper\." lib/features/orders/presentation/widgets/phase_pending_payment.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/orders/presentation/widgets/phase_shipped.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/chat/presentation/screens/chat_room_screen.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/chat/presentation/widgets/chat_offer_bubble.dart` → `2`
- `grep -c "HapticsHelper\." lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/listings/presentation/screens/in_app_camera_screen.dart` → `1`
- `grep -c "HapticsHelper\." lib/features/listings/presentation/screens/item_details_screen.dart` → `2`

## Don't touch

- `lib/app/presentation/main_navigation_screen.dart`, `lib/features/profile/presentation/screens/profile_screen.dart` (`ProfileTabBar`), `lib/features/explore/presentation/widgets/saved_searches_sheet.dart` (`SavedSearchSheetTabBar`), `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, `lib/features/scanner/presentation/widgets/queue_item_card.dart`, `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart`, `lib/shared/widgets/bouncing_button.dart`, `lib/shared/widgets/interactive_card.dart`, `lib/shared/widgets/media_type_selector.dart` — already have `HapticFeedback` calls; migrating existing working haptics is out of scope.
- `AppSnackBar.showTopNotification` in `lib/shared/widgets/app_snackbar.dart` — passive realtime notification banners should not buzz unprompted without an explicit product decision.
- Do not add any dependency other than `haptic_feedback` declared in the header.
- No refactors, renames, or cleanups beyond the haptic additions above.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that key actions across the app now trigger appropriate haptic feedback—success, warning, error, light taps on switches, medium pulses on pull-to-refresh, and a heavy confirmation on checkout—and suggest opening Explore and toggling the "INCLUDE SOLD LISTINGS" switch or pulling down to refresh to feel it.
