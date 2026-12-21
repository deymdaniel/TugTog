# Fix: Tapping the Inbox tab again doesn't scroll it to the top, and dragging on the bottom bar keeps re-triggering reselect

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/bottom-nav-reselect
- **Needs new dependency**: none

## Why

Tapping the bottom nav tab you are already on should smoothly scroll that page back to the top — both Apple HIG and Material expect it, so users reach for it by muscle memory. In TugTog, Home, Explore, and Profile already scroll to the top when reselected, but Inbox does nothing because it neither owns a `ScrollController` nor listens to `SupabaseService.instance.navigationTabTaps`. At the same time, `MainNavigationScreen._handleSlide` fires `notifyNavigationTabTapped` on every pan update whenever `_currentIndex == newIndex`, so dragging slightly within a tab or dragging onto a new tab repeatedly triggers reselect instead of firing only once on a reselect tap.

## Where

Two files need changes:

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:31-71 — current
class _ChatInboxScreenState extends State<ChatInboxScreen> {
  List<ChatRoom> _rooms = [];
  bool _isLoading = true;
  String? _error;
  int _currentTab = 0; // 0 for Buying, 1 for Selling
  RealtimeChannel? _chatChannel;
  StreamSubscription<AuthState>? _authStateSubscription;

  @override
  void initState() {
    super.initState();
    _authStateSubscription = SupabaseService
        .instance
        .client
        .auth
        .onAuthStateChange
        .listen((data) {
          if (mounted) {
            setState(() {});
            if (data.session != null) {
              _loadRooms();
              _subscribeToChatUpdates();
            } else {
              _chatChannel?.unsubscribe();
              _chatChannel = null;
              setState(() {
                _rooms = [];
              });
            }
          }
        });
    _loadRooms();
    _subscribeToChatUpdates();
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    _chatChannel?.unsubscribe();
    super.dispose();
  }
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:302-308 — current
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
```

```dart
// lib/app/presentation/main_navigation_screen.dart:132-156 — current
  void _handleSlide(Offset localPosition, double width) {
    final segmentWidth = width / 4;
    int newIndex = (localPosition.dx / segmentWidth).floor().clamp(0, 3);

    if (_currentIndex == newIndex) {
      SupabaseService.instance.notifyNavigationTabTapped(newIndex);
    }

    if (_pressedIndex != newIndex) {
      if (_pressedIndex != null) HapticFeedback.selectionClick();
      setState(() {
        _pressedIndex = newIndex;
        _currentIndex = newIndex;
      });

      // If we enter the inbox, immediately optimistically clear the badge
      if (newIndex == 2) {
        setState(() {
          _hasUnreadMessages = false;
        });
      } else {
        _checkUnreadMessages();
      }
    }
  }
```

## The fix

Keep TugTog's existing `SupabaseService.instance.navigationTabTaps` broadcast stream (used by Home, Explore, and Profile) instead of introducing a separate static controller class:

1. In `ChatInboxScreen` (`tab index 2`), create and dispose a `ScrollController` and a `StreamSubscription<int>? _navigationSubscription`, attach `controller: _scrollController` to the `CustomScrollView`, and animate to `0.0` over `300ms` with `Curves.easeOutCubic` when `index == 2 && mounted && _scrollController.hasClients && _scrollController.offset > 0`. (`ChatInboxScreen` has no search field, so no `FocusNode` is needed when already at the top.)
2. In `MainNavigationScreen._handleSlide`, guard `notifyNavigationTabTapped(newIndex)` with `_pressedIndex == null && _currentIndex == newIndex` so reselect fires only on the initial touch-down on the already-active tab, not continuously during `onPanUpdate` or after sliding from another tab.

Imitate `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:48-87` and `lib/features/explore/presentation/screens/explore_screen.dart:170-186`, which already wire `navigationTabTaps` the same way:

```dart
// target — lib/features/chat/presentation/screens/chat_inbox_screen.dart
  final ScrollController _scrollController = ScrollController();
  StreamSubscription<int>? _navigationSubscription;

  void _setupNavigationSubscription() {
    _navigationSubscription = SupabaseService.instance.navigationTabTaps.listen(
      (index) {
        if (index == 2 &&
            mounted &&
            _scrollController.hasClients &&
            _scrollController.offset > 0) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      },
    );
  }
```

```dart
// target — lib/app/presentation/main_navigation_screen.dart
    if (_pressedIndex == null && _currentIndex == newIndex) {
      SupabaseService.instance.notifyNavigationTabTapped(newIndex);
    }
```

## Steps

1. In `lib/features/chat/presentation/screens/chat_inbox_screen.dart`, add `_scrollController` and `_navigationSubscription` to `_ChatInboxScreenState`, initialize `_setupNavigationSubscription()` in `initState()`, dispose both in `dispose()`, and add the `_setupNavigationSubscription()` method. Replace lines 31–71 with:

```dart
class _ChatInboxScreenState extends State<ChatInboxScreen> {
  List<ChatRoom> _rooms = [];
  bool _isLoading = true;
  String? _error;
  int _currentTab = 0; // 0 for Buying, 1 for Selling
  final ScrollController _scrollController = ScrollController();
  RealtimeChannel? _chatChannel;
  StreamSubscription<AuthState>? _authStateSubscription;
  StreamSubscription<int>? _navigationSubscription;

  @override
  void initState() {
    super.initState();
    _authStateSubscription = SupabaseService
        .instance
        .client
        .auth
        .onAuthStateChange
        .listen((data) {
          if (mounted) {
            setState(() {});
            if (data.session != null) {
              _loadRooms();
              _subscribeToChatUpdates();
            } else {
              _chatChannel?.unsubscribe();
              _chatChannel = null;
              setState(() {
                _rooms = [];
              });
            }
          }
        });
    _loadRooms();
    _subscribeToChatUpdates();
    _setupNavigationSubscription();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _authStateSubscription?.cancel();
    _navigationSubscription?.cancel();
    _chatChannel?.unsubscribe();
    super.dispose();
  }

  void _setupNavigationSubscription() {
    _navigationSubscription = SupabaseService.instance.navigationTabTaps.listen(
      (index) {
        if (index == 2 &&
            mounted &&
            _scrollController.hasClients &&
            _scrollController.offset > 0) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      },
    );
  }
```

2. In `lib/features/chat/presentation/screens/chat_inbox_screen.dart`, attach `controller: _scrollController` to the `CustomScrollView`. Replace lines 302–308 with:

```dart
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: CustomScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
```

3. In `lib/app/presentation/main_navigation_screen.dart`, update `_handleSlide` so `notifyNavigationTabTapped` fires only on the initial touch-down on the already-selected tab (`_pressedIndex == null && _currentIndex == newIndex`). Replace lines 136–138 with:

```dart
    if (_pressedIndex == null && _currentIndex == newIndex) {
      SupabaseService.instance.notifyNavigationTabTapped(newIndex);
    }
```

## Check it

- `dart analyze` exits clean.
- `grep -c "navigationTabTaps" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `1`
- `grep -c "controller: _scrollController," lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `1`
- `grep -c "_scrollController.dispose();" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `1`
- `grep -c "_navigationSubscription?.cancel();" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `1`
- `grep -c "if (_pressedIndex == null && _currentIndex == newIndex)" lib/app/presentation/main_navigation_screen.dart` → `1`

## Don't touch

- `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` — already listens to `navigationTabTaps` for `index == 0` and scrolls `_scrollController` to `0.0`.
- `lib/features/explore/presentation/screens/explore_screen.dart` — already listens to `navigationTabTaps` for `index == 1`, scrolls `_scrollController` to `0.0` when scrolled, and calls `resetFilters()` when already at the top.
- `lib/features/profile/presentation/screens/profile_screen.dart` — already listens to `navigationTabTaps` for `index == 3` and scrolls `_scrollController` to `0.0`.
- `lib/core/services/supabase_service.dart` — `navigationTabTaps` and `notifyNavigationTabTapped` already work as designed.
- `lib/features/listings/presentation/screens/listing_form_screen.dart` — its `bottomNavigationBar` slot is a sticky action bar, not a tab bar.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that tapping the Inbox tab while already on it now smoothly scrolls the conversation list back to the top (matching Home, Explore, and Profile), and that dragging on the floating bottom bar no longer fires repeated reselect events mid-drag. To see it, open the Inbox tab with enough conversations to scroll, scroll down, and tap the Inbox icon again.
