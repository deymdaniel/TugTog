import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_fade/image_fade.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/date_time_extensions.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/interactive_card.dart';
import 'package:tugtog/shared/widgets/listing_card.dart';
import 'package:tugtog/shared/widgets/empty_state_view.dart';
import 'package:tugtog/shared/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/features/profile/presentation/screens/settings_screen.dart';
import 'package:tugtog/features/profile/presentation/screens/reviews_screen.dart';
import 'package:flutter/services.dart';

class ProfileScreen extends StatefulWidget {
  final String? userId;
  final String? currentUserIdOverride;
  final Future<Map<String, dynamic>?> Function(String userId)?
  fetchProfileOverride;
  final Future<Map<String, dynamic>?> Function(String userId)?
  fetchStatsOverride;
  final Future<List<dynamic>?> Function(String userId, int start, int end)?
  fetchActiveListingsOverride;
  final Future<List<dynamic>?> Function(String userId, int start, int end)?
  fetchSoldListingsOverride;
  final Future<List<dynamic>?> Function(String userId, int start, int end)?
  fetchSalesOverride;
  final Future<List<dynamic>?> Function(String userId, int start, int end)?
  fetchPurchasesOverride;
  final Future<Set<String>?> Function(String userId)? fetchFavoritesOverride;
  final Future<bool?> Function(String followerId, String targetUserId)?
  followCheckOverride;
  final Future<int?> Function(String userId)? reviewsCountOverride;

  const ProfileScreen({
    super.key,
    this.userId,
    this.currentUserIdOverride,
    this.fetchProfileOverride,
    this.fetchStatsOverride,
    this.fetchActiveListingsOverride,
    this.fetchSoldListingsOverride,
    this.fetchSalesOverride,
    this.fetchPurchasesOverride,
    this.fetchFavoritesOverride,
    this.followCheckOverride,
    this.reviewsCountOverride,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  StreamSubscription<AuthState>? _authStateSubscription;
  StreamSubscription<Map<String, dynamic>>? _listingUpdatesSubscription;
  StreamSubscription<int>? _navigationSubscription;

  Map<String, dynamic> _stats = {
    'avg_rating': 0.0,
    'transactions': 0,
    'likes': 0,
    'followers': 0,
    'following': 0,
  };

  int _reviewsCount = 0;
  List<dynamic> _activeListings = [];
  List<dynamic> _soldListings = [];
  List<dynamic> _salesHistory = [];
  List<dynamic> _orderHistory = [];
  Set<String> _favoritedIds = {};
  bool _isLoadingTabs = true;
  bool _hasFetched = false;

  // Lazy loading flags
  bool _isActiveListingsLoaded = false;
  bool _isSoldListingsLoaded = false;
  bool _isSalesHistoryLoaded = false;
  bool _isOrderHistoryLoaded = false;

  bool _isLoadingActiveListings = false;
  bool _isLoadingSoldListings = false;
  bool _isLoadingSalesHistory = false;
  bool _isLoadingOrderHistory = false;

  // Pagination states
  int _activePage = 0;
  bool _activeHasMore = true;
  int _soldPage = 0;
  bool _soldHasMore = true;
  int _salesPage = 0;
  bool _salesHasMore = true;
  int _orderPage = 0;
  bool _orderHasMore = true;

  // View states
  String? _targetUsername;
  String? _targetAvatarUrl;
  String? _targetBio;
  DateTime? _memberSinceDate;
  bool _isFollowing = false;

  late TabController _tabController;
  late ScrollController _scrollController;

  bool get _isSelf {
    final currentUserId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id;
    return widget.userId == null || widget.userId == currentUserId;
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_scrollListener);

    _tabController = TabController(length: _isSelf ? 3 : 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
        _fetchActiveTabIfNeeded();
      }
    });

    if (widget.currentUserIdOverride == null) {
      _authStateSubscription = SupabaseService
          .instance
          .client
          .auth
          .onAuthStateChange
          .listen((data) {
            if (mounted) {
              setState(() {});
              _updateTabControllerIfNeeded();
              if (data.session != null) {
                _fetchProfileData();
              } else {
                _targetUsername = null;
                _targetAvatarUrl = null;
                _targetBio = null;
                _memberSinceDate = null;
                _stats = {};
              }
            }
          });
    }

    _fetchProfileData();
    _setupListingUpdatesSubscription();
    _setupNavigationSubscription();
  }

  void _updateTabControllerIfNeeded() {
    final expectedLength = _isSelf ? 3 : 2;
    if (_tabController.length != expectedLength) {
      _tabController.dispose();
      _tabController = TabController(
        length: expectedLength,
        vsync: this,
        initialIndex: 0,
      );
      _tabController.addListener(() {
        if (!_tabController.indexIsChanging && mounted) {
          setState(() {});
          _fetchActiveTabIfNeeded();
        }
      });
    }
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId ||
        widget.currentUserIdOverride != oldWidget.currentUserIdOverride) {
      _updateTabControllerIfNeeded();
      _fetchProfileData();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    _authStateSubscription?.cancel();
    _listingUpdatesSubscription?.cancel();
    _navigationSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _setupNavigationSubscription() {
    _navigationSubscription = SupabaseService.instance.navigationTabTaps.listen(
      (index) {
        if (index == 3 && mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      },
    );
  }

  void _setupListingUpdatesSubscription() {
    _listingUpdatesSubscription = SupabaseService.instance.listingUpdates
        .listen((update) {
          if (!mounted) return;
          final listingId = update['id'] as String?;
          if (listingId == null) return;

          bool didChange = false;

          void updateInList(List<dynamic> list) {
            for (var i = 0; i < list.length; i++) {
              if (list[i]['id'] == listingId) {
                final copy = Map<String, dynamic>.from(list[i] as Map);
                update.forEach((key, value) {
                  if (key != 'id' && key != 'is_favorited') {
                    copy[key] = value;
                  }
                });
                if (update.containsKey('is_favorited') &&
                    !update.containsKey('favorite_count')) {
                  final isFavorited = update['is_favorited'] as bool;
                  final wasFavorited = _favoritedIds.contains(listingId);
                  if (isFavorited != wasFavorited) {
                    final currentCount = copy['favorite_count'] as int? ?? 0;
                    copy['favorite_count'] = isFavorited
                        ? currentCount + 1
                        : (currentCount - 1).clamp(0, double.infinity).toInt();
                  }
                }
                list[i] = copy;
                didChange = true;
              }
            }
          }

          void updateInOrderList(List<dynamic> list) {
            for (var i = 0; i < list.length; i++) {
              final order = list[i];
              final listingsList = order['listings'] as List?;
              if (listingsList != null && listingsList.isNotEmpty) {
                final listing = listingsList.first;
                if (listing != null && listing['id'] == listingId) {
                  final copyListing = Map<String, dynamic>.from(listing as Map);
                  update.forEach((key, value) {
                    if (key != 'id' && key != 'is_favorited') {
                      copyListing[key] = value;
                    }
                  });
                  final copyOrder = Map<String, dynamic>.from(order as Map);
                  copyOrder['listings'] = [copyListing];
                  list[i] = copyOrder;
                  didChange = true;
                }
              }
            }
          }

          updateInList(_activeListings);
          updateInList(_soldListings);
          updateInOrderList(_salesHistory);
          updateInOrderList(_orderHistory);

          if (update.containsKey('is_favorited')) {
            final isFavorited = update['is_favorited'] as bool;
            final wasFavorited = _favoritedIds.contains(listingId);
            if (isFavorited != wasFavorited) {
              if (isFavorited) {
                _favoritedIds.add(listingId);
              } else {
                _favoritedIds.remove(listingId);
              }
              didChange = true;
            }
          }

          if (didChange) {
            setState(() {});
          }
        });
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMoreForActiveTab();
    }
  }

  void _fetchActiveTabIfNeeded() {
    final index = _tabController.index;
    if (_isSelf) {
      if (index == 0 && !_isActiveListingsLoaded) {
        _fetchActiveListings();
      } else if (index == 1 && !_isSalesHistoryLoaded) {
        _fetchSalesHistory();
      } else if (index == 2 && !_isOrderHistoryLoaded) {
        _fetchOrderHistory();
      }
    } else {
      if (index == 0 && !_isActiveListingsLoaded) {
        _fetchActiveListings();
      } else if (index == 1 && !_isSoldListingsLoaded) {
        _fetchSoldListings();
      }
    }
  }

  void _loadMoreForActiveTab() {
    final index = _tabController.index;
    if (_isSelf) {
      if (index == 0) {
        _fetchActiveListings();
      } else if (index == 1) {
        _fetchSalesHistory();
      } else if (index == 2) {
        _fetchOrderHistory();
      }
    } else {
      if (index == 0) {
        _fetchActiveListings();
      } else if (index == 1) {
        _fetchSoldListings();
      }
    }
  }

  void _markOtherTabsNeedsLoad() {
    final index = _tabController.index;
    if (_isSelf) {
      if (index != 0) _isActiveListingsLoaded = false;
      if (index != 1) _isSalesHistoryLoaded = false;
      if (index != 2) _isOrderHistoryLoaded = false;
    } else {
      if (index != 0) _isActiveListingsLoaded = false;
      if (index != 1) _isSoldListingsLoaded = false;
    }
  }

  Future<void> _fetchActiveTab({bool refresh = false}) async {
    final index = _tabController.index;
    if (_isSelf) {
      if (index == 0) {
        await _fetchActiveListings(refresh: refresh);
      } else if (index == 1) {
        await _fetchSalesHistory(refresh: refresh);
      } else if (index == 2) {
        await _fetchOrderHistory(refresh: refresh);
      }
    } else {
      if (index == 0) {
        await _fetchActiveListings(refresh: refresh);
      } else if (index == 1) {
        await _fetchSoldListings(refresh: refresh);
      }
    }
  }

  Future<void> _fetchActiveListings({bool refresh = false}) async {
    if (refresh) {
      _activePage = 0;
      _activeHasMore = true;
      _activeListings = [];
      _isActiveListingsLoaded = false;
    }

    if (_isLoadingActiveListings || !_activeHasMore) return;

    setState(() {
      _isLoadingActiveListings = true;
    });

    final client = SupabaseService.instance.client;
    final currentUserId =
        widget.currentUserIdOverride ?? client.auth.currentUser?.id;
    final targetUserId = widget.userId ?? currentUserId;
    if (targetUserId == null) return;

    final start = _activePage * 20;
    final end = start + 19;

    try {
      final List<dynamic> listings;
      if (widget.fetchActiveListingsOverride != null) {
        listings =
            await widget.fetchActiveListingsOverride!(
              targetUserId,
              start,
              end,
            ) ??
            [];
      } else {
        final response = await client
            .from('listings')
            .select('*, profiles:seller_id(username, avatar_url)')
            .eq('seller_id', targetUserId)
            .eq('is_sold', false)
            .order('created_at', ascending: false)
            .range(start, end);
        listings = response as List<dynamic>;
      }

      if (mounted) {
        setState(() {
          _activeListings.addAll(listings);
          _activePage++;
          _activeHasMore = listings.length == 20;
          _isActiveListingsLoaded = true;
          _isLoadingActiveListings = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingActiveListings = false;
        });
      }
    }
  }

  Future<void> _fetchSoldListings({bool refresh = false}) async {
    if (refresh) {
      _soldPage = 0;
      _soldHasMore = true;
      _soldListings = [];
      _isSoldListingsLoaded = false;
    }

    if (_isLoadingSoldListings || !_soldHasMore) return;

    setState(() {
      _isLoadingSoldListings = true;
    });

    final client = SupabaseService.instance.client;
    final currentUserId =
        widget.currentUserIdOverride ?? client.auth.currentUser?.id;
    final targetUserId = widget.userId ?? currentUserId;
    if (targetUserId == null) return;

    final start = _soldPage * 20;
    final end = start + 19;

    try {
      final List<dynamic> listings;
      if (widget.fetchSoldListingsOverride != null) {
        listings =
            await widget.fetchSoldListingsOverride!(targetUserId, start, end) ??
            [];
      } else {
        final response = await client
            .from('listings')
            .select('*, profiles:seller_id(username, avatar_url)')
            .eq('seller_id', targetUserId)
            .eq('is_sold', true)
            .order('created_at', ascending: false)
            .range(start, end);
        listings = response as List<dynamic>;
      }

      if (mounted) {
        setState(() {
          _soldListings.addAll(listings);
          _soldPage++;
          _soldHasMore = listings.length == 20;
          _isSoldListingsLoaded = true;
          _isLoadingSoldListings = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingSoldListings = false;
        });
      }
    }
  }

  Future<void> _fetchSalesHistory({bool refresh = false}) async {
    if (refresh) {
      _salesPage = 0;
      _salesHasMore = true;
      _salesHistory = [];
      _isSalesHistoryLoaded = false;
    }

    if (_isLoadingSalesHistory || !_salesHasMore) return;

    setState(() {
      _isLoadingSalesHistory = true;
    });

    final client = SupabaseService.instance.client;
    final currentUserId =
        widget.currentUserIdOverride ?? client.auth.currentUser?.id;
    if (currentUserId == null) return;
    final targetUserId = widget.userId ?? currentUserId;

    final start = _salesPage * 20;
    final end = start + 19;

    try {
      final List<dynamic> sales;
      if (widget.fetchSalesOverride != null) {
        sales =
            await widget.fetchSalesOverride!(targetUserId, start, end) ?? [];
      } else {
        final response = await client
            .from('orders')
            .select('*, listings(*)')
            .eq('seller_id', targetUserId)
            .neq('status', 'cancelled_abandoned')
            .order('created_at', ascending: false)
            .range(start, end);
        sales = response as List<dynamic>;
      }

      if (mounted) {
        setState(() {
          _salesHistory.addAll(sales);
          _salesPage++;
          _salesHasMore = sales.length == 20;
          _isSalesHistoryLoaded = true;
          _isLoadingSalesHistory = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingSalesHistory = false;
        });
      }
    }
  }

  Future<void> _fetchOrderHistory({bool refresh = false}) async {
    if (refresh) {
      _orderPage = 0;
      _orderHasMore = true;
      _orderHistory = [];
      _isOrderHistoryLoaded = false;
    }

    if (_isLoadingOrderHistory || !_orderHasMore) return;

    setState(() {
      _isLoadingOrderHistory = true;
    });

    final client = SupabaseService.instance.client;
    final currentUserId =
        widget.currentUserIdOverride ?? client.auth.currentUser?.id;
    if (currentUserId == null) return;
    final targetUserId = widget.userId ?? currentUserId;

    final start = _orderPage * 20;
    final end = start + 19;

    try {
      final List<dynamic> orders;
      if (widget.fetchPurchasesOverride != null) {
        orders =
            await widget.fetchPurchasesOverride!(targetUserId, start, end) ??
            [];
      } else {
        final response = await client
            .from('orders')
            .select('*, listings(*)')
            .eq('buyer_id', targetUserId)
            .neq('status', 'cancelled_abandoned')
            .order('created_at', ascending: false)
            .range(start, end);
        orders = response as List<dynamic>;
      }

      if (mounted) {
        setState(() {
          _orderHistory.addAll(orders);
          _orderPage++;
          _orderHasMore = orders.length == 20;
          _isOrderHistoryLoaded = true;
          _isLoadingOrderHistory = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingOrderHistory = false;
        });
      }
    }
  }

  Future<void> _fetchFavorites() async {
    final currentUserId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id;
    if (currentUserId == null) return;

    if (widget.fetchFavoritesOverride != null) {
      final favs = await widget.fetchFavoritesOverride!(currentUserId);
      if (favs != null && mounted) {
        setState(() {
          _favoritedIds = favs;
        });
      }
      return;
    }

    try {
      final response = await SupabaseService.instance.client
          .from('favorites')
          .select('listing_id')
          .eq('user_id', currentUserId);
      if (mounted) {
        setState(() {
          _favoritedIds = List<Map<String, dynamic>>.from(
            response,
          ).map((item) => item['listing_id'] as String).toSet();
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleFavorite(String listingId, String? sellerId) async {
    final currentUserId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id;
    if (currentUserId == null) {
      AuthBottomSheet.show(
        context,
        onSuccess: () {
          _fetchProfileData();
        },
      );
      return;
    }

    if (sellerId != null && sellerId == currentUserId) {
      AppSnackBar.show(
        context,
        message: 'You cannot favorite your own listing.',
        isError: true,
      );
      return;
    }

    final isAlreadyFavorited = _favoritedIds.contains(listingId);
    final client = SupabaseService.instance.client;
    setState(() {
      if (isAlreadyFavorited) {
        _favoritedIds.remove(listingId);
        for (var l in _activeListings) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
        }
        for (var l in _soldListings) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
        }
      } else {
        _favoritedIds.add(listingId);
        for (var l in _activeListings) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
        }
        for (var l in _soldListings) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
        }
      }
    });

    SupabaseService.instance.notifyListingUpdated({
      'id': listingId,
      'is_favorited': !isAlreadyFavorited,
    });

    try {
      if (isAlreadyFavorited) {
        await client
            .from('favorites')
            .delete()
            .eq('user_id', currentUserId)
            .eq('listing_id', listingId);
      } else {
        await client.from('favorites').insert({
          'user_id': currentUserId,
          'listing_id': listingId,
        });
      }
      _fetchProfileData();
    } catch (e) {
      if (!isAlreadyFavorited &&
          (e.toString().contains('23505') ||
              e.toString().contains('unique constraint'))) {
        if (mounted) {
          setState(() {
            _favoritedIds.add(listingId);
          });
        }
        SupabaseService.instance.notifyListingUpdated({
          'id': listingId,
          'is_favorited': true,
        });
        _fetchProfileData();
        return;
      }
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
          for (var l in _activeListings) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
            }
          }
          for (var l in _soldListings) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
            }
          }
        } else {
          _favoritedIds.remove(listingId);
          for (var l in _activeListings) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
            }
          }
          for (var l in _soldListings) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
            }
          }
        }
      });
      SupabaseService.instance.notifyListingUpdated({
        'id': listingId,
        'is_favorited': isAlreadyFavorited,
      });
    }
  }

  Future<void> _fetchProfileData() async {
    final client = SupabaseService.instance.client;
    final currentUserId =
        widget.currentUserIdOverride ?? client.auth.currentUser?.id;
    final targetUserId = widget.userId ?? currentUserId;
    if (targetUserId == null) return;

    if (mounted && !_hasFetched) {
      setState(() {
        _isLoadingTabs = true;
      });
    }

    // Fetch target user profile details
    try {
      final Map<String, dynamic>? profileRes;
      if (widget.fetchProfileOverride != null) {
        profileRes = await widget.fetchProfileOverride!(targetUserId);
      } else {
        profileRes = await client
            .from('profiles')
            .select('username, avatar_url, bio, created_at')
            .eq('id', targetUserId)
            .single();
      }
      if (profileRes != null) {
        final data = profileRes;
        if (mounted) {
          setState(() {
            _targetUsername = data['username'] as String?;
            _targetAvatarUrl = data['avatar_url'] as String?;
            _targetBio = data['bio'] as String?;
            if (data['created_at'] != null) {
              _memberSinceDate = DateTime.tryParse(
                data['created_at'] as String,
              );
            }
          });
        }
      }
    } catch (_) {}

    // Check if following target user
    if (!_isSelf && currentUserId != null) {
      try {
        final bool isFollowing;
        if (widget.followCheckOverride != null) {
          isFollowing =
              await widget.followCheckOverride!(currentUserId, targetUserId) ??
              false;
        } else {
          final followCheck = await client
              .from('follows')
              .select()
              .eq('follower_id', currentUserId)
              .eq('following_id', targetUserId)
              .maybeSingle();
          isFollowing = followCheck != null;
        }
        if (mounted) {
          setState(() {
            _isFollowing = isFollowing;
          });
        }
      } catch (_) {}
    }

    int reviewsCount = 0;
    try {
      if (widget.reviewsCountOverride != null) {
        reviewsCount = await widget.reviewsCountOverride!(targetUserId) ?? 0;
      } else {
        final reviewsRes = await client
            .from('reviews')
            .select('id')
            .eq('reviewee_id', targetUserId);
        reviewsCount = (reviewsRes as List).length;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _reviewsCount = reviewsCount;
      });
    }

    try {
      // Fetch stats
      final dynamic statsResponse;
      if (widget.fetchStatsOverride != null) {
        statsResponse = await widget.fetchStatsOverride!(targetUserId);
      } else {
        statsResponse = await client.rpc<dynamic>(
          'get_profile_stats',
          params: {'target_user_id': targetUserId},
        );
      }
      if (mounted && statsResponse != null) {
        setState(() {
          _stats = statsResponse as Map<String, dynamic>;
        });
      }
    } catch (e) {
      // Ignored for stats
    }

    try {
      await _fetchFavorites();

      if (mounted) {
        setState(() {
          _isLoadingTabs = false;
          _hasFetched = true;
        });
      }

      await _fetchActiveTab(refresh: true);
      _markOtherTabsNeedsLoad();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingTabs = false;
          _hasFetched = true;
        });
      }
    }
  }

  Future<void> _toggleFollow() async {
    final client = SupabaseService.instance.client;
    final currentUserId =
        widget.currentUserIdOverride ?? client.auth.currentUser?.id;
    if (_isSelf) return;

    if (currentUserId == null) {
      AuthBottomSheet.show(
        context,
        onSuccess: () {
          _fetchProfileData();
        },
      );
      return;
    }

    final targetUserId = widget.userId!;
    final wasFollowing = _isFollowing;

    // Optimistic UI update
    setState(() {
      _isFollowing = !wasFollowing;
      if (wasFollowing) {
        _stats['followers'] = (_stats['followers'] as int? ?? 1) - 1;
      } else {
        _stats['followers'] = (_stats['followers'] as int? ?? 0) + 1;
      }
    });

    try {
      if (wasFollowing) {
        await client
            .from('follows')
            .delete()
            .eq('follower_id', currentUserId)
            .eq('following_id', targetUserId);
      } else {
        await client.from('follows').insert({
          'follower_id': currentUserId,
          'following_id': targetUserId,
        });
      }
    } catch (e) {
      // Revert optimistic update on failure
      if (mounted) {
        setState(() {
          _isFollowing = wasFollowing;
          if (wasFollowing) {
            _stats['followers'] = (_stats['followers'] as int? ?? 0) + 1;
          } else {
            _stats['followers'] = (_stats['followers'] as int? ?? 1) - 1;
          }
        });
        AppSnackBar.show(
          context,
          message: 'Failed to update follow: $e',
          isError: true,
        );
      }
    }
  }

  Widget _buildVinylAvatar(String? avatarUrl, String username, bool isDark) {
    return Semantics(
      label: '$username profile avatar',
      image: true,
      child: Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF111111),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ...List.generate(4, (index) {
              final double size = 84.0 - (index * 12);
              return Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: 0.05 + (index * 0.02),
                    ),
                    width: 0.5,
                  ),
                ),
              );
            }),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? AppColors.darkPrimary : AppColors.primary,
                border: Border.all(color: Colors.black, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: ClipOval(
                child: avatarUrl != null && avatarUrl.isNotEmpty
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
                    : _buildInitialsLabel(username),
              ),
            ),
            Container(
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialsLabel(String username) {
    return Center(
      child: Text(
        username.isNotEmpty ? username.substring(0, 1).toUpperCase() : 'C',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status, bool isDark) {
    Color color;
    String label;
    switch (status) {
      case 'pending_payment':
        color = Colors.amber;
        label = 'Pending';
        break;
      case 'paid_escrow':
        color = Colors.teal;
        label = 'Escrow';
        break;
      case 'shipped':
        color = Colors.blue;
        label = 'Shipped';
        break;
      case 'delivered':
        color = Colors.indigo;
        label = 'Delivered';
        break;
      case 'completed':
        color = Colors.green;
        label = 'Completed';
        break;
      case 'disputed':
        color = Colors.red;
        label = 'Disputed';
        break;
      case 'refunded':
        color = Colors.orange;
        label = 'Refunded';
        break;
      default:
        color = Colors.grey;
        label = status.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildFollowButton(bool isDark) {
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    return BouncingButton(
      onPressed: _toggleFollow,
      padding: EdgeInsets.zero,
      borderRadius: 100,
      backgroundColor: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _isFollowing
              ? (isDark ? Colors.white10 : Colors.black12)
              : activeColor,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: _isFollowing
                ? (isDark ? Colors.white24 : Colors.black26)
                : Colors.transparent,
            width: 1,
          ),
        ),
        child: Text(
          _isFollowing ? 'Following' : 'Follow',
          style: TextStyle(
            color: _isFollowing
                ? (isDark ? Colors.white70 : Colors.black87)
                : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentUserId =
        widget.currentUserIdOverride ??
        SupabaseService.instance.client.auth.currentUser?.id;
    final targetUserId = widget.userId ?? currentUserId;

    if (targetUserId != null) {
      final String username = _targetUsername.orPlaceholder('Collector');
      final String bio = _targetBio.orPlaceholder(
        'Avid music collector and TugTog member.',
      );
      final String? avatarUrl = _targetAvatarUrl;

      final rating = (_stats['avg_rating'] as num?)?.toDouble() ?? 0.0;
      final likes = _stats['likes'] as int? ?? 0;
      final followers = _stats['followers'] as int? ?? 0;
      final following = _stats['following'] as int? ?? 0;

      return PrimaryScrollController(
        controller: _scrollController,
        child: Scaffold(
          backgroundColor: isDark
              ? AppColors.darkBackground
              : AppColors.background,
        appBar: AppBar(
          backgroundColor: isDark
              ? AppColors.darkBackground
              : AppColors.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: !_isSelf
              ? IconButton(
                  icon: const Icon(LucideIcons.arrowLeft, size: 24),
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                )
              : null,
          title: Text(
            _isSelf ? 'Profile' : "$username's Profile",
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
          ),
          actions: [
            Semantics(
              button: true,
              label: 'Share profile',
              child: IconButton(
                icon: const Icon(LucideIcons.share2, size: 22),
                tooltip: 'Share profile',
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: 'https://tugtog.app/u/$username'),
                  );
                  if (context.mounted) {
                    AppSnackBar.show(
                      context,
                      message: 'Profile link copied to clipboard.',
                    );
                  }
                },
              ),
            ),
            if (_isSelf)
              Semantics(
                button: true,
                label: 'Settings',
                child: IconButton(
                  icon: const Icon(LucideIcons.settings, size: 24),
                  tooltip: 'Settings',
                  onPressed: () async {
                    final result = await Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    );
                    if (result == true) {
                      _fetchProfileData();
                    }
                  },
                ),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () {
            HapticsHelper.medium();
            return _fetchProfileData();
          },
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MediaQuery.disableAnimationsOf(context)
                              ? _buildVinylAvatar(avatarUrl, username, isDark)
                              : _buildVinylAvatar(
                                  avatarUrl,
                                  username,
                                  isDark,
                                ).animate().scale(
                                  delay: 100.ms,
                                  duration: 300.ms,
                                  curve: Curves.easeOutBack,
                                ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            username,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: -0.5,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Semantics(
                                            button: true,
                                            label:
                                                'View ${_reviewsCount.humanizedCount()} reviews',
                                            child: GestureDetector(
                                              onTap: () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute<void>(
                                                    builder: (_) =>
                                                        ReviewsScreen(
                                                          userId: targetUserId,
                                                          username: username,
                                                        ),
                                                  ),
                                                );
                                              },
                                              behavior: HitTestBehavior.opaque,
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  _buildStarRating(rating),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    '(${_reviewsCount.humanizedCount()} reviews)',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: isDark
                                                          ? AppColors
                                                                .darkPrimary
                                                          : AppColors.primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!_isSelf) ...[
                                      const SizedBox(width: 12),
                                      _buildFollowButton(isDark),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      followers.humanizedCompact(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'followers',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      following.humanizedCompact(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'following',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                    const Spacer(),
                                    const Icon(
                                      LucideIcons.heart,
                                      size: 14,
                                      color: Colors.redAccent,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      likes.humanizedCompact(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'likes',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        bio,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      if (_memberSinceDate != null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.calendar,
                              size: 14,
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Member since ${_memberSinceDate.formattedMonthYear(Localizations.localeOf(context).languageCode)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white54 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverAppBarDelegate(
                  ProfileTabBar(
                    controller: _tabController,
                    tabs: _isSelf
                        ? const ['Listings', 'Sales', 'Purchases']
                        : const ['Listings', 'Sold'],
                  ),
                ),
              ),
              _buildActiveTabSliver(),
              _buildLoadingMoreSliver(),
            ],
          ),
        ),
      ),
      );
    }

    // Unauthenticated fallback
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Profile',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: Center(
        child: EmptyStateView(
          icon: LucideIcons.user,
          title: 'Sign In Required',
          message:
              'Create an account to track orders, save your favorite listings, and start selling your media.',
          buttonText: 'Log In',
          onButtonPressed: () {
            AuthBottomSheet.show(
              context,
              onSuccess: () {
                _fetchProfileData();
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildStarRating(double rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        if (index < rating.floor()) {
          return const Icon(Icons.star, color: Colors.amber, size: 12);
        } else if (index < rating && (rating - index) >= 0.5) {
          return const Icon(Icons.star_half, color: Colors.amber, size: 12);
        } else {
          return const Icon(Icons.star_border, color: Colors.amber, size: 12);
        }
      }),
    );
  }

  Widget _buildActiveTabSliver() {
    if (_isLoadingTabs) {
      return const SliverFillRemaining(
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final index = _tabController.index;
    if (_isSelf) {
      if (index == 0) return _buildListingsSliver(_activeListings);
      if (index == 1) return _buildOrdersSliver(_salesHistory, isSales: true);
      return _buildOrdersSliver(_orderHistory, isSales: false);
    } else {
      if (index == 0) return _buildListingsSliver(_activeListings);
      return _buildListingsSliver(_soldListings);
    }
  }

  Widget _buildLoadingMoreSliver() {
    final index = _tabController.index;
    bool show = false;
    if (_isSelf) {
      if (index == 0) {
        show = _isLoadingActiveListings && _activeListings.isNotEmpty;
      }
      if (index == 1) show = _isLoadingSalesHistory && _salesHistory.isNotEmpty;
      if (index == 2) show = _isLoadingOrderHistory && _orderHistory.isNotEmpty;
    } else {
      if (index == 0) {
        show = _isLoadingActiveListings && _activeListings.isNotEmpty;
      }
      if (index == 1) show = _isLoadingSoldListings && _soldListings.isNotEmpty;
    }

    if (!show) return const SliverToBoxAdapter(child: SizedBox.shrink());

    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: 100 + BottomPadding.of(context)),
        child: const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildListingsSliver(List<dynamic> listings) {
    final index = _tabController.index;
    final isLoading = _isSelf
        ? (index == 0 ? _isLoadingActiveListings : false)
        : (index == 0 ? _isLoadingActiveListings : _isLoadingSoldListings);

    if (listings.isEmpty) {
      if (isLoading) {
        return const SliverFillRemaining(
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return SliverToBoxAdapter(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.45,
          child: const EmptyStateView(
            icon: LucideIcons.disc,
            title: 'No listings here yet',
            message: 'Physical CDs or Vinyl drops will appear in this space.',
          ),
        ),
      );
    }

    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= 900
        ? 4
        : width >= 600
        ? 3
        : 2;

    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(
        bottom: 100 + BottomPadding.of(context),
      ),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          childAspectRatio: 0.62,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final item = Map<String, dynamic>.from(listings[index] as Map);
          final listingId = item['id'] as String;
          final isFavorited = _favoritedIds.contains(listingId);

          int favoriteCount = item['favorite_count'] as int? ?? 0;

          return ListingCard(
            listing: item,
            heroTag: 'profile_listing_${item['id']}',
            isFavorited: isFavorited,
            favoriteCount: favoriteCount,
            onTap: () async {
              await Navigator.pushNamed<void>(
                context,
                AppRoutes.itemDetails,
                arguments: ItemDetailsRouteArgs(
                  listing: item,
                  heroTag: 'profile_listing_${item['id']}',
                ),
              );
              _fetchProfileData();
            },
            onFavoriteTap: () =>
                _toggleFavorite(listingId, item['seller_id'] as String?),
          );
        }, childCount: listings.length),
      ),
    );
  }

  Widget _buildOrdersSliver(List<dynamic> orders, {bool isSales = false}) {
    final isLoading = isSales ? _isLoadingSalesHistory : _isLoadingOrderHistory;

    if (orders.isEmpty) {
      if (isLoading) {
        return const SliverFillRemaining(
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return SliverToBoxAdapter(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.45,
          child: EmptyStateView(
            icon: LucideIcons.package,
            title: isSales ? 'No sales yet' : 'No order history',
            message: isSales
                ? 'Your ongoing and completed sales will appear here.'
                : 'Your ongoing and completed purchases will appear here.',
          ),
        ),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(
        bottom: 100 + BottomPadding.of(context),
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final order = orders[index];
          final total = (order['total_price_cents'] as int) / 100;
          final listingsList = order['listings'] as List?;
          final listing = (listingsList != null && listingsList.isNotEmpty)
              ? listingsList.first
              : null;

          final String title = (listing?['title'] as String?).orPlaceholder(
            'Physical Media',
          );
          final String artist = (listing?['artist'] as String?).orPlaceholder(
            'Various Artists',
          );
          final String? coverUrl = listing?['cover_art_url'] as String?;
          final String mediaType = (listing?['media_type'] as String?)
              .orPlaceholder('CD');
          final String status = (order['status'] as String?).orPlaceholder(
            'pending_payment',
          );

          final resolvedCover = coverUrl != null
              ? SupabaseService.instance.getImageUrl(coverUrl)
              : null;
          final imageHeaders = SupabaseService.instance.authHeaders;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: InteractiveCard(
              onTap: () async {
                await Navigator.pushNamed<void>(
                  context,
                  AppRoutes.orderStatus,
                  arguments: order['id'] as String,
                );
                _fetchProfileData();
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black12,
                  ),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 60,
                        height: 60,
                        color: isDark ? Colors.white10 : Colors.black12,
                        child: resolvedCover != null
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
                            : SvgPicture.asset(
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
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _buildStatusBadge(status, isDark),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.black.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  mediaType,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? Colors.grey.shade300
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          total.humanizedCurrency('PHP'),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: isDark
                                ? AppColors.darkPrimary
                                : AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '#${order['id'].toString().substring(0, 6).toUpperCase()}',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }, childCount: orders.length),
      ),
    );
  }
}

class ProfileTabBar extends StatefulWidget {
  final TabController controller;
  final List<String> tabs;

  const ProfileTabBar({
    super.key,
    required this.controller,
    required this.tabs,
  });

  @override
  State<ProfileTabBar> createState() => _ProfileTabBarState();
}

class _ProfileTabBarState extends State<ProfileTabBar> {
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.animation?.addListener(_handleTabChange);
  }

  @override
  void didUpdateWidget(ProfileTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.animation?.removeListener(_handleTabChange);
      widget.controller.animation?.addListener(_handleTabChange);
    }
  }

  @override
  void dispose() {
    widget.controller.animation?.removeListener(_handleTabChange);
    super.dispose();
  }

  void _handleTabChange() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.black.withValues(alpha: 0.05),
          width: 1.0,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / widget.tabs.length;
          final selectedIndex = widget.controller.index;
          final animationValue =
              widget.controller.animation?.value ?? selectedIndex.toDouble();

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (_) => setState(() => _isPressed = true),
            onHorizontalDragStart: (_) => setState(() => _isPressed = true),
            onHorizontalDragUpdate: (details) {
              final index = (details.localPosition.dx / itemWidth)
                  .floor()
                  .clamp(0, widget.tabs.length - 1);
              if (widget.controller.index != index) {
                HapticFeedback.selectionClick();
                widget.controller.animateTo(index);
              }
            },
            onHorizontalDragEnd: (_) => setState(() => _isPressed = false),
            onHorizontalDragCancel: () => setState(() => _isPressed = false),
            child: Stack(
              children: [
                Positioned(
                  left: animationValue * itemWidth,
                  top: 0,
                  bottom: 0,
                  width: itemWidth,
                  child: AnimatedScale(
                    scale: _isPressed ? 0.90 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: Container(
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(100),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(widget.tabs.length, (index) {
                    final isSelected = selectedIndex == index;
                    return Expanded(
                      child: Semantics(
                        button: true,
                        selected: isSelected,
                        label: widget.tabs[index],
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (_) => setState(() => _isPressed = true),
                          onTapUp: (_) => setState(() => _isPressed = false),
                          onTapCancel: () => setState(() => _isPressed = false),
                          onTap: () {
                            if (!isSelected) {
                              HapticFeedback.selectionClick();
                              widget.controller.animateTo(index);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            alignment: Alignment.center,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.tabs[index],
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white
                                      : (isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  _SliverAppBarDelegate(this.child);

  @override
  double get minExtent => 48.0 + 16.0;
  @override
  double get maxExtent => 48.0 + 16.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark ? AppColors.darkBackground : AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return true;
  }
}
