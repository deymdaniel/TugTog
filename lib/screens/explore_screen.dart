import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show ImageFilter;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/empty_state_view.dart';
import 'item_details_screen.dart';
import 'watchlist_screen.dart';
import 'package:tugtog/widgets/listing_card.dart';
import 'package:tugtog/models/saved_search.dart';
import 'package:tugtog/widgets/media_type_selector.dart';
import 'package:tugtog/widgets/interactive_card.dart';
import 'package:tugtog/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/widgets/app_snackbar.dart';
import 'package:tugtog/widgets/notification_bell.dart';
import 'package:tugtog/utils/device_performance.dart';
import 'profile_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => ExploreScreenState();
}

class ExploreScreenState extends State<ExploreScreen>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _selectedMediaType = 'All'; // 'All', 'CD', 'Vinyl'
  List<Map<String, dynamic>> _listings = [];
  Set<String> _favoritedIds = {};
  String? _selectedGenre;
  bool _isBrowsingGenre = false;

  final List<String> _parentGenres = const [
    'Rock',
    'Pop',
    'Hip Hop',
    'Electronic',
    'Jazz',
    'Metal',
    'Punk',
    'Alternative',
    'R&B / Soul',
    'Reggae',
    'Country',
    'Folk',
  ];

  final List<String> _genres = const [
    'Rock',
    'Pop',
    'Hip Hop',
    'Electronic',
    'Jazz',
    'R&B / Soul',
    'Classical',
    'Blues',
    'Reggae',
    'Funk',
    'Country',
    'Folk',
    'Metal',
    'Punk',
    'Alternative',
    'Indie',
    'Post-Hardcore',
    'Latin',
    'World',
    'Soundtrack',
    'Experimental',
    'Ambient',
    'Ska',
    'Disco',
    'Gospel',
    'Vocal',
    'K-Pop',
    'J-Pop',
    'New Age',
  ];
  bool _isLoading = true;
  String? _errorMessage;
  int _currentPage = 0;
  bool _hasMore = true;
  bool _isFetchingMore = false;
  final ScrollController _scrollController = ScrollController();

  bool _includeSold = false;
  List<SavedSearch> _savedSearches = [];
  Map<String, List<Map<String, dynamic>>> _savedSearchListings = {};
  List<Map<String, dynamic>> _recentlySoldListings = [];
  List<Map<String, dynamic>> _trendingListings = [];
  List<Map<String, dynamic>> _newReleases = [];
  List<Map<String, dynamic>> _recommendedSellers = [];
  bool _isLoadingShelves = false;
  bool _isLoadingTrending = false;
  bool _isLoadingNewReleases = false;
  bool _isLoadingSellers = false;
  StreamSubscription? _authSubscription;
  StreamSubscription<Map<String, dynamic>>? _listingUpdatesSubscription;
  StreamSubscription<int>? _navigationSubscription;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initData();
    _fetchListings(showSkeleton: false);
    _scrollController.addListener(_onScroll);
    _authSubscription = SupabaseService.instance.client.auth.onAuthStateChange
        .listen((data) {
          if (mounted) {
            _initData();
          }
        });
    _setupListingUpdatesSubscription();
    _setupNavigationSubscription();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && !_isFetchingMore && _hasMore && _searchController.text.isNotEmpty) {
        _loadMoreListings();
      } else if (!_isLoading && !_isFetchingMore && _hasMore && _isBrowsingGenre) {
        _loadMoreListings();
      }
    }
  }

  Future<void> _loadMoreListings() async {
    if (!mounted || !_hasMore) return;
    setState(() {
      _isFetchingMore = true;
    });
    await _fetchListings(showSkeleton: false, page: _currentPage + 1);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _debounce?.cancel();
    _searchController.dispose();
    _authSubscription?.cancel();
    _listingUpdatesSubscription?.cancel();
    _navigationSubscription?.cancel();
    super.dispose();
  }

  void _setupNavigationSubscription() {
    _navigationSubscription = SupabaseService.instance.navigationTabTaps.listen((index) {
      if (index == 1 && mounted) {
        if (_scrollController.hasClients && _scrollController.offset > 0) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        } else {
          resetFilters();
        }
      }
    });
  }

  void _setupListingUpdatesSubscription() {
    _listingUpdatesSubscription = SupabaseService.instance.listingUpdates.listen((update) {
      if (!mounted) return;
      final listingId = update['id'] as String?;
      if (listingId == null) return;

      bool didChange = false;

      void updateInList(List<Map<String, dynamic>> list) {
        for (var i = 0; i < list.length; i++) {
          if (list[i]['id'] == listingId) {
            final copy = Map<String, dynamic>.from(list[i]);
            update.forEach((key, value) {
              if (key != 'id' && key != 'is_favorited') {
                copy[key] = value;
              }
            });
            if (update.containsKey('is_favorited') && !update.containsKey('favorite_count')) {
              final isFavorited = update['is_favorited'] as bool;
              final wasFavorited = _favoritedIds.contains(listingId);
              if (isFavorited != wasFavorited) {
                final currentCount = copy['favorite_count'] as int? ?? 0;
                copy['favorite_count'] = isFavorited ? currentCount + 1 : (currentCount - 1).clamp(0, double.infinity).toInt();
              }
            }
            list[i] = copy;
            didChange = true;
          }
        }
      }

      updateInList(_listings);
      updateInList(_trendingListings);
      updateInList(_recentlySoldListings);

      _savedSearchListings.forEach((searchId, list) {
        updateInList(list);
      });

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

  Future<void> _initData() async {
    if (mounted) {
      _fetchSavedSearches();
      _fetchTrending();
      _fetchRecentlySold();
      _fetchNewReleases();
      _fetchRecommendedSellers();
    }
  }

  void resetFilters() {
    if (mounted) {
      setState(() {
        _searchController.clear();
        _selectedGenre = null;
        _selectedMediaType = 'All';
        _isBrowsingGenre = false;
      });
      _fetchListings();
    }
  }

  String _getSavedSearchKey(SavedSearch savedSearch) =>
      '${savedSearch.searchType}:${savedSearch.searchQuery}';

  List<Map<String, dynamic>> get _watchlistListings {
    final List<Map<String, dynamic>> allListings = [];
    final Set<String> seenIds = {};

    // We want to pull up to 4 items from each of their active saved searches
    const int maxItemsPerSearch = 4;
    for (var savedSearch in _savedSearches) {
      final key = _getSavedSearchKey(savedSearch);
      final listings = _savedSearchListings[key] ?? [];
      int added = 0;
      for (var item in listings) {
        if (added >= maxItemsPerSearch) break;
        final id = item['id'] as String;
        if (!seenIds.contains(id)) {
          seenIds.add(id);
          allListings.add(item);
          added++;
        }
      }
    }

    // Sort allListings by created_at descending to show a combined feed
    allListings.sort((a, b) {
      final aTime = DateTime.parse(a['created_at'] as String);
      final bTime = DateTime.parse(b['created_at'] as String);
      return bTime.compareTo(aTime);
    });

    return allListings;
  }

  Future<void> _fetchSavedSearches() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _savedSearches = [];
          _savedSearchListings = {};
        });
      }
      return;
    }

    try {
      final response = await SupabaseService.instance.client
          .from('saved_searches')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: true);

      if (mounted) {
        setState(() {
          _savedSearches = List<Map<String, dynamic>>.from(
            response,
          ).map((json) => SavedSearch.fromJson(json)).toList();
        });
        _fetchSavedSearchListings();
      }
    } catch (e) {
      debugPrint('Error fetching saved searches: $e');
    }
  }

  Future<void> _fetchSavedSearchListings() async {
    if (_savedSearches.isEmpty) {
      if (mounted) setState(() => _savedSearchListings = {});
      return;
    }

    if (mounted) setState(() => _isLoadingShelves = true);

    final client = SupabaseService.instance.client;
    final Map<String, List<Map<String, dynamic>>> tempSearchListings = {};

    try {
      final futures = _savedSearches.map((savedSearch) async {
        final key = _getSavedSearchKey(savedSearch);
        if (savedSearch.isGenre) {
          final thirtyDaysAgoIso = DateTime.now().subtract(const Duration(days: 30)).toUtc().toIso8601String();
          final response = await client
              .from('listings')
              .select(
                '*, profiles!inner(username, avatar_url, last_seen_at)',
              )
              .eq('is_sold', false)
              .contains('genre', [savedSearch.searchQuery])
              .gte('profiles.last_seen_at', thirtyDaysAgoIso)
              .order('created_at', ascending: false)
              .limit(6);
          return MapEntry(key, List<Map<String, dynamic>>.from(response));
        } else {
          final response = await client
              .rpc(
                'search_listings',
                params: {
                  'search_query': savedSearch.searchQuery,
                  'include_sold': false,
                },
              )
              .select(
                '*, profiles:seller_id(username, avatar_url, last_seen_at)',
              )
              .limit(6);
          return MapEntry(key, List<Map<String, dynamic>>.from(response));
        }
      }).toList();

      final entries = await Future.wait(futures);
      for (final entry in entries) {
        tempSearchListings[entry.key] = entry.value;
      }

      if (mounted) {
        setState(() {
          _savedSearchListings = tempSearchListings;
          _isLoadingShelves = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingShelves = false);
      }
    }
  }

  Future<void> _addSavedSearch(String type, String value) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      AppSnackBar.show(context, message: 'Please sign in to personalize your feed.');
      return;
    }

    if (_savedSearches.length >= 3) {
      AppSnackBar.show(
        context,
        message: 'You can only have up to 3 saved searches. Delete one to add another.',
        isError: true,
      );
      return;
    }

    final isDuplicate = _savedSearches.any(
      (c) =>
          c.searchType == type &&
          c.searchQuery.toLowerCase() == value.toLowerCase(),
    );
    if (isDuplicate) {
      AppSnackBar.show(context, message: 'This saved search already exists.', isError: true);
      return;
    }

    try {
      await SupabaseService.instance.client.from('saved_searches').insert({
        'user_id': user.id,
        'search_type': type,
        'search_query': value,
      });
      await _fetchSavedSearches();
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.show(context, message: 'Failed to save search: $e', isError: true);
    }
  }

  Future<void> _deleteSavedSearch(String searchId) async {
    try {
      await SupabaseService.instance.client
          .from('saved_searches')
          .delete()
          .eq('id', searchId);
      await _fetchSavedSearches();
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.show(context, message: 'Failed to delete saved search: $e', isError: true);
    }
  }

  Future<void> _fetchNewReleases() async {
    if (mounted) setState(() => _isLoadingNewReleases = true);
    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url, last_seen_at)')
          .eq('is_sold', false)
          .order('created_at', ascending: false)
          .limit(10);
      if (mounted) {
        setState(() {
          _newReleases = List<Map<String, dynamic>>.from(response);
          _isLoadingNewReleases = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching new releases: $e');
      if (mounted) {
        setState(() => _isLoadingNewReleases = false);
      }
    }
  }

  Future<void> _fetchRecommendedSellers() async {
    if (mounted) setState(() => _isLoadingSellers = true);
    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('listings')
          .select('*, profiles:seller_id(id, username, avatar_url, last_seen_at)')
          .eq('is_sold', false)
          .order('created_at', ascending: false)
          .limit(60);

      final List<Map<String, dynamic>> listings = List<Map<String, dynamic>>.from(response);
      final Map<String, Map<String, dynamic>> sellerMap = {};
      
      for (var listing in listings) {
        final sellerProfile = listing['profiles'] as Map<String, dynamic>?;
        if (sellerProfile == null) continue;
        
        final sellerId = sellerProfile['id'] as String;
        if (!sellerMap.containsKey(sellerId)) {
          sellerMap[sellerId] = {
            'id': sellerId,
            'username': sellerProfile['username'],
            'avatar_url': sellerProfile['avatar_url'],
            'last_seen_at': sellerProfile['last_seen_at'],
            'listings': <Map<String, dynamic>>[],
          };
        }
        
        final sellerListings = sellerMap[sellerId]!['listings'] as List<Map<String, dynamic>>;
        if (sellerListings.length < 3) {
          sellerListings.add(listing);
        }
      }
      
      final sellersList = sellerMap.values.toList();
      sellersList.sort((a, b) {
        final aTime = DateTime.tryParse(a['last_seen_at'] ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = DateTime.tryParse(b['last_seen_at'] ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      
      if (mounted) {
        setState(() {
          _recommendedSellers = sellersList.take(5).toList();
          _isLoadingSellers = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching recommended sellers: $e');
      if (mounted) {
        setState(() => _isLoadingSellers = false);
      }
    }
  }

  Future<void> _fetchTrending() async {
    if (mounted) setState(() => _isLoadingTrending = true);
    try {
      final response = await SupabaseService.instance.client
          .rpc('get_trending_listings')
          .select(
            '*, profiles:seller_id(username, avatar_url, last_seen_at)',
          );

      if (mounted) {
        setState(() {
          _trendingListings = List<Map<String, dynamic>>.from(response);
          _isLoadingTrending = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching trending listings: $e');
      if (mounted) {
        setState(() => _isLoadingTrending = false);
      }
    }
  }

  Future<void> _fetchRecentlySold() async {
    final client = SupabaseService.instance.client;
    try {
      final response = await client
          .from('listings')
          .select(
            '*, profiles:seller_id(username, avatar_url, last_seen_at)',
          )
          .eq('is_sold', true)
          .order('updated_at', ascending: false)
          .limit(6);

      if (mounted) {
        setState(() {
          _recentlySoldListings = List<Map<String, dynamic>>.from(response);
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchFavorites() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() => _favoritedIds = {});
      }
      return;
    }

    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('favorites')
          .select('listing_id')
          .eq('user_id', user.id);

      if (mounted) {
        setState(() {
          _favoritedIds = List<Map<String, dynamic>>.from(
            response,
          ).map((item) => item['listing_id'] as String).toSet();
        });
      }
    } catch (_) {
      // Fail silently
    }
  }

  Future<void> _toggleFavorite(String listingId, String? sellerId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      AuthBottomSheet.show(context, onSuccess: () {
        _fetchFavorites();
      });
      return;
    }

    if (sellerId != null && sellerId == user.id) {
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
        for (var l in _listings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
        }
        for (var l in _trendingListings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
        }
      } else {
        _favoritedIds.add(listingId);
        for (var l in _listings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
        }
        for (var l in _trendingListings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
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
            .eq('user_id', user.id)
            .eq('listing_id', listingId);
      } else {
        await client.from('favorites').insert({
          'user_id': user.id,
          'listing_id': listingId,
        });
      }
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
        return;
      }
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
          for (var l in _listings) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
          for (var l in _trendingListings) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
        } else {
          _favoritedIds.remove(listingId);
          for (var l in _listings) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
          for (var l in _trendingListings) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
        }
      });
      SupabaseService.instance.notifyListingUpdated({
        'id': listingId,
        'is_favorited': isAlreadyFavorited,
      });
      if (mounted) {
        AppSnackBar.show(context, message: 'Failed to update favorite: $e', isError: true);
      }
    }
  }

  Future<void> _fetchListings({bool showSkeleton = true, int page = 0}) async {
    if (!mounted) return;

    final fetchStart = DateTime.now();
    setState(() {
      if (showSkeleton && page == 0) _isLoading = true;
      if (page == 0) {
        _currentPage = 0;
        _hasMore = true;
      }
      _errorMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;

      final queryText = _searchController.text.trim();

      final response = await client
          .rpc(
            'search_listings',
            params: {
              'search_query': queryText.isEmpty ? null : queryText,
              'filter_media_type': _selectedMediaType == 'All'
                  ? null
                  : _selectedMediaType,
              'filter_genre': _selectedGenre,
              'include_sold': _includeSold,
              'p_limit': 20,
              'p_offset': page * 20,
            },
          )
          .select(
            '*, profiles:seller_id(username, avatar_url, last_seen_at)',
          );

      await _fetchFavorites();

      final elapsed = DateTime.now().difference(fetchStart);
      if (showSkeleton && page == 0 && elapsed.inMilliseconds < 300) {
        await Future.delayed(
          Duration(milliseconds: 300 - elapsed.inMilliseconds),
        );
      }

      if (mounted) {
        setState(() {
          final newItems = List<Map<String, dynamic>>.from(response);
          if (page == 0) {
            _listings = newItems;
          } else {
            _listings.addAll(newItems);
          }
          _currentPage = page;
          if (newItems.length < 20) {
            _hasMore = false;
          }
          if (page == 0) _isLoading = false;
          _isFetchingMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load listings: ${e.toString()}';
          if (page == 0) _isLoading = false;
          _isFetchingMore = false;
        });
      }
    }
  }

  int _gridCrossAxisCount(double width) => width >= 900 ? 4 : width >= 600 ? 3 : 2;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = !kIsWeb && Platform.isIOS;
    final gridColumns = _gridCrossAxisCount(MediaQuery.sizeOf(context).width);
    final showHomepage =
        _searchController.text.isEmpty &&
        !_isBrowsingGenre;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Explore',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.heart, size: 24),
            tooltip: 'Likes',
            onPressed: () {
              Navigator.pushNamed(context, '/likes');
            },
          ),
          const NotificationBell(),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Panel (Sticky Header)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      if (_debounce?.isActive ?? false) _debounce!.cancel();
                      _debounce = Timer(const Duration(milliseconds: 500), () {
                        _fetchListings();
                      });
                    },
                    decoration: InputDecoration(
                      hintText: _selectedGenre != null
                          ? 'Search within genre...'
                          : 'Search artists, albums, genres...',
                      prefixIcon: _selectedGenre != null
                          ? Padding(
                              padding: const EdgeInsets.only(
                                left: 8.0,
                                right: 4.0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      0,
                                      2,
                                      0,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.darkPrimary.withValues(
                                              alpha: 0.15,
                                            )
                                          : AppColors.primary.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isDark
                                            ? AppColors.darkPrimary.withValues(
                                                alpha: 0.3,
                                              )
                                            : AppColors.primary.withValues(
                                                alpha: 0.2,
                                              ),
                                        width: 0.5,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          _selectedGenre!,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: isDark
                                                ? AppColors.darkPrimary
                                                : AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        Semantics(
                                          button: true,
                                          label: 'Clear genre filter',
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () {
                                              setState(() {
                                                _selectedGenre = null;
                                                _isBrowsingGenre = false;
                                              });
                                              _fetchListings();
                                            },
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                minWidth: 32,
                                                minHeight: 32,
                                              ),
                                              child: Center(
                                                child: Icon(
                                                  LucideIcons.x,
                                                  size: 12,
                                                  color: isDark
                                                      ? AppColors.darkPrimary
                                                      : AppColors.primary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const Icon(LucideIcons.search, size: 20),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                _fetchListings();
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: isDark
                          ? Colors.white10
                          : Colors.black.withValues(alpha: 0.04),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: 'Filter listings',
                  child: InteractiveCard(
                    onTap: _showFilterBottomSheet,
                    scaleDownTo: 0.9,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white10
                            : Colors.black.withValues(alpha: 0.04),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.sliders,
                        size: 20,
                        color:
                            _selectedGenre != null ||
                                _includeSold ||
                                _selectedMediaType != 'All'
                            ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                            : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable results / genres area
          Expanded(
            child: showHomepage
                ? _buildInitialFeed(isDark)
                : RefreshIndicator(
                    onRefresh: () => _fetchListings(page: 0),
                    child: CustomScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                            child: MediaTypeSelector(
                              selectedType: _selectedMediaType,
                              onChanged: (val) {
                                setState(() => _selectedMediaType = val);
                                _fetchListings();
                              },
                            ),
                          ),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 16)),
                        if (_isLoading)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverToBoxAdapter(
                              child: Shimmer.fromColors(
                                baseColor: isDark
                                    ? Colors.white10
                                    : Colors.grey[300]!,
                                highlightColor: isDark
                                    ? Colors.white24
                                    : Colors.grey[100]!,
                                child: GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: gridColumns,
                                        crossAxisSpacing: 12,
                                        mainAxisSpacing: 12,
                                        childAspectRatio: 0.68,
                                      ),
                                  itemCount: 6,
                                  itemBuilder: (context, index) =>
                                      const ListingSkeletonCard(),
                                ),
                              ),
                            ),
                          )
                        else if (_errorMessage != null)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          )
                        else if (_listings.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: EmptyStateView(
                                  title: 'No matches found',
                                  message: _searchController.text.isNotEmpty
                                      ? 'We couldn\'t find any listings for "${_searchController.text}". Try different keywords.'
                                      : _selectedGenre != null
                                      ? 'We couldn\'t find any listings in the "$_selectedGenre" genre.'
                                      : 'We couldn\'t find any listings.',
                                  icon: LucideIcons.search,
                                  buttonText: 'Clear Search',
                                  onButtonPressed: () {
                                    _searchController.clear();
                                    _fetchListings();
                                  },
                                ),
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: gridColumns,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    childAspectRatio: 0.68,
                                  ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final listing = _listings[index];
                                  final listingId = listing['id'] as String;
                                  final isFavorited = _favoritedIds.contains(
                                    listingId,
                                  );

                                  int favoriteCount = listing['favorite_count'] as int? ?? 0;

                                  return ListingCard(
                                    listing: listing,
                                    heroTag: 'explore_cover_${listing['id']}',
                                    isFavorited: isFavorited,
                                    favoriteCount: favoriteCount,
                                    onTap: () async {
                                      await Navigator.push(
                                        context,
                                        isIOS
                                            ? CupertinoPageRoute(
                                                builder: (context) =>
                                                    ItemDetailsScreen(
                                                      listing: listing,
                                                      heroTag:
                                                          'explore_cover_${listing['id']}',
                                                    ),
                                              )
                                            : MaterialPageRoute(
                                                builder: (context) =>
                                                    ItemDetailsScreen(
                                                      listing: listing,
                                                      heroTag:
                                                          'explore_cover_${listing['id']}',
                                                    ),
                                              ),
                                      );
                                      _fetchFavorites();
                                    },
                                    onFavoriteTap: () => _toggleFavorite(
                                      listingId,
                                      listing['seller_id'] as String?,
                                    ),
                                  );
                                },
                                childCount: _listings.length,
                              ),
                            ),
                          ),
                        if (_isFetchingMore)
                          const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.only(top: 24, bottom: 24),
                              child: Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                          ),
                        const SliverToBoxAdapter(child: SizedBox(height: 120)),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInitialFeed(bool isDark) {
    final user = SupabaseService.instance.client.auth.currentUser;
    return RefreshIndicator(
      onRefresh: () async {
        await _fetchSavedSearches();
        await _fetchTrending();
        await _fetchRecentlySold();
        await _fetchFavorites();
        await _fetchNewReleases();
        await _fetchRecommendedSellers();
      },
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
              : [
                  _buildNewReleasesShelf(isDark),
                  const SizedBox(height: 24),
                  _buildTrendingShelf(isDark),
                  const SizedBox(height: 24),
                  if (_isLoadingShelves)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24.0),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_savedSearches.isNotEmpty) ...[
                    _buildWatchlistShelf(isDark),
                    const SizedBox(height: 24),
                    _buildManageSavedSearchesButton(isDark),
                    const SizedBox(height: 24),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark ? Colors.white10 : Colors.black12,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.plusCircle,
                            size: 40,
                            color: isDark
                                ? AppColors.darkPrimary
                                : AppColors.primary,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No saved searches yet',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Personalize your feed by saving up to 3 custom genres or keyword searches.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _showSavedSearchesBottomSheet,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Save a Search',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  _buildRecommendedSellersShelf(isDark),
                  const SizedBox(height: 24),
                  _buildRecentlySoldShelf(isDark),
                ],
        ),
      ),
    );
  }

  Widget _buildCTABanner(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
        gradient: LinearGradient(
          colors: isDark
              ? [AppColors.darkPrimary.withValues(alpha: 0.1), Colors.transparent]
              : [AppColors.primary.withValues(alpha: 0.05), Colors.transparent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.sparkles,
                color: isDark ? AppColors.darkPrimary : AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: 8),
              const Text(
                'Personalize Your Feed',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Save up to 3 of your favorite genres or custom keyword searches to track new drops instantly.',
            style: TextStyle(
              fontSize: 13,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              AuthBottomSheet.show(
                context,
                isSignUp: true,
                onSuccess: () {
                  _initData();
                },
              );
            },
            icon: const Icon(LucideIcons.logIn, size: 16),
            label: const Text(
              'Sign In / Register',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark
                  ? AppColors.darkPrimary
                  : AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendingShelf(bool isDark) {
    if (_trendingListings.isEmpty) {
      if (_isLoadingTrending) {
        return const SizedBox(
          height: 100,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return const SizedBox.shrink();
    }
    final isIOS = !kIsWeb && Platform.isIOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                child: ListingCard(
                  listing: listing,
                  heroTag: 'trending_cover_${listing['id']}',
                  isFavorited: isFavorited,
                  favoriteCount: favoriteCount,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      isIOS
                          ? CupertinoPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'trending_cover_${listing['id']}',
                              ),
                            )
                          : MaterialPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'trending_cover_${listing['id']}',
                              ),
                            ),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(
                    listingId,
                    listing['seller_id'] as String?,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWatchlistShelf(bool isDark) {
    final listings = _watchlistListings;
    if (listings.isEmpty) return const SizedBox.shrink();
    final isIOS = !kIsWeb && Platform.isIOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
            TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.push(
                  context,
                  isIOS
                      ? CupertinoPageRoute(
                          builder: (context) => WatchlistScreen(savedSearches: _savedSearches),
                        )
                      : MaterialPageRoute(
                          builder: (context) => WatchlistScreen(savedSearches: _savedSearches),
                        ),
                ).then((_) {
                  _initData();
                });
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'See All',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 14,
                    color: isDark ? AppColors.darkPrimary : AppColors.primary,
                  ),
                ],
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
            itemCount: listings.length > 8 ? 8 : listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);

              int favoriteCount = listing['favorite_count'] as int? ?? 0;

              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
                child: ListingCard(
                  listing: listing,
                  heroTag: 'watchlist_cover_${listing['id']}',
                  isFavorited: isFavorited,
                  favoriteCount: favoriteCount,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      isIOS
                          ? CupertinoPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'watchlist_cover_${listing['id']}',
                              ),
                            )
                          : MaterialPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'watchlist_cover_${listing['id']}',
                              ),
                            ),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(
                    listingId,
                    listing['seller_id'] as String?,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRecentlySoldShelf(bool isDark) {
    if (_recentlySoldListings.isEmpty) return const SizedBox.shrink();
    final isIOS = !kIsWeb && Platform.isIOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                child: ListingCard(
                  listing: listing,
                  heroTag: 'sold_shelf_cover_${listing['id']}',
                  isFavorited: isFavorited,
                  favoriteCount: favoriteCount,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      isIOS
                          ? CupertinoPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'sold_shelf_cover_${listing['id']}',
                              ),
                            )
                          : MaterialPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'sold_shelf_cover_${listing['id']}',
                              ),
                            ),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(
                    listingId,
                    listing['seller_id'] as String?,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNewReleasesShelf(bool isDark) {
    if (_newReleases.isEmpty) {
      if (_isLoadingNewReleases) {
        return const SizedBox(
          height: 100,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return const SizedBox.shrink();
    }
    final isIOS = !kIsWeb && Platform.isIOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                child: ListingCard(
                  listing: listing,
                  heroTag: 'new_release_cover_${listing['id']}',
                  isFavorited: isFavorited,
                  favoriteCount: favoriteCount,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      isIOS
                          ? CupertinoPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'new_release_cover_${listing['id']}',
                              ),
                            )
                          : MaterialPageRoute(
                              builder: (context) => ItemDetailsScreen(
                                listing: listing,
                                heroTag: 'new_release_cover_${listing['id']}',
                              ),
                            ),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(
                    listingId,
                    listing['seller_id'] as String?,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRecommendedSellersShelf(bool isDark) {
    if (_recommendedSellers.isEmpty) {
      if (_isLoadingSellers) {
        return const SizedBox(
          height: 100,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return const SizedBox.shrink();
    }
    final isIOS = !kIsWeb && Platform.isIOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
              final sellerListings = seller['listings'] as List<Map<String, dynamic>>? ?? [];

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(right: 12),
                color: isDark ? AppColors.darkSurface : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Container(
                  width: 190,
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Profile Link (Avatar + Username + Status)
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.push(
                            context,
                            isIOS
                                ? CupertinoPageRoute(
                                    builder: (context) => ProfileScreen(userId: sellerId),
                                  )
                                : MaterialPageRoute(
                                    builder: (context) => ProfileScreen(userId: sellerId),
                                  ),
                          ).then((_) => _initData());
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          children: [
                            // Centered Avatar
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                              backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(avatarUrl)
                                  : null,
                              child: avatarUrl == null || avatarUrl.isEmpty
                                  ? Icon(LucideIcons.user, size: 24, color: isDark ? Colors.white60 : Colors.black54)
                                  : null,
                            ),
                            const SizedBox(height: 8),
                            
                            // Centered Username
                            Text(
                              username,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            
                            // Centered Active Status
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Colors.green,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Active recently',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // Horizontal Listings thumbnails row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (lIndex) {
                          if (lIndex >= sellerListings.length) {
                            // Empty placeholder thumbnail
                            return Container(
                              width: 46,
                              height: 46,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.black.withValues(alpha: 0.02),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                                ),
                              ),
                              child: Icon(
                                LucideIcons.music,
                                size: 14,
                                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.1),
                              ),
                            );
                          }
                          
                          final listing = sellerListings[lIndex];
                          final imageList = listing['image_urls'] as List?;
                          String? rawCoverUrl;
                          if (imageList != null && imageList.isNotEmpty && imageList.first.toString().trim().isNotEmpty) {
                            rawCoverUrl = imageList.first.toString();
                          } else {
                            rawCoverUrl = listing['cover_art_url'] as String?;
                          }
                          final coverUrl = (rawCoverUrl != null && rawCoverUrl.trim().isNotEmpty)
                              ? SupabaseService.instance.getImageUrl(rawCoverUrl)
                              : null;

                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.push(
                                context,
                                isIOS
                                    ? CupertinoPageRoute(
                                        builder: (context) => ItemDetailsScreen(
                                          listing: listing,
                                          heroTag: 'seller_rec_cover_${listing['id']}',
                                        ),
                                      )
                                    : MaterialPageRoute(
                                        builder: (context) => ItemDetailsScreen(
                                          listing: listing,
                                          heroTag: 'seller_rec_cover_${listing['id']}',
                                        ),
                                      ),
                              ).then((_) => _initData());
                            },
                            child: Container(
                              width: 46,
                              height: 46,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(7),
                                child: coverUrl != null
                                    ? CachedNetworkImage(
                                        imageUrl: coverUrl,
                                        httpHeaders: SupabaseService.instance.authHeaders,
                                        fit: BoxFit.cover,
                                      )
                                    : Container(
                                        color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                                        child: Icon(
                                          listing['media_type'] == 'Vinyl' ? LucideIcons.disc : LucideIcons.music,
                                          size: 16,
                                          color: isDark ? Colors.white30 : Colors.black26,
                                        ),
                                      ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 12),
                      
                      // Clean Capsule View Shop Button
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.push(
                            context,
                            isIOS
                                ? CupertinoPageRoute(
                                    builder: (context) => ProfileScreen(userId: sellerId),
                                  )
                                : MaterialPageRoute(
                                    builder: (context) => ProfileScreen(userId: sellerId),
                                  ),
                          ).then((_) => _initData());
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: isDark 
                                ? AppColors.darkPrimary.withValues(alpha: 0.1) 
                                : AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Center(
                            child: Text(
                              'View Shop',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                                ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
  Widget _buildManageSavedSearchesButton(bool isDark) {
    return Center(
      child: TextButton.icon(
        onPressed: _showSavedSearchesBottomSheet,
        icon: Icon(
          LucideIcons.settings,
          size: 16,
          color: isDark ? AppColors.darkPrimary : AppColors.primary,
        ),
        label: Text(
          'Manage Saved Searches',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: isDark ? AppColors.darkPrimary : AppColors.primary,
          ),
        ),
      ),
    );
  }

  void _showSavedSearchesBottomSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final TextEditingController searchSavedQueryController = TextEditingController();
    int activeTab = 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurface.withValues(alpha: 0.85)
                    : Colors.white.withValues(alpha: 0.85),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border(
                  top: BorderSide(
                    color: isDark
                        ? Colors.white10
                        : Colors.black.withValues(alpha: 0.05),
                    width: 1.0,
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: DevicePerformance.isLowPerformanceDevice ? 0.0 : 10.0,
                    sigmaY: DevicePerformance.isLowPerformanceDevice ? 0.0 : 10.0,
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        MediaQuery.of(context).viewInsets.bottom + 32,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white24 : Colors.black12,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'YOUR SAVED SEARCHES',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _savedSearches.length >= 3
                                      ? Colors.redAccent.withValues(alpha: 0.1)
                                      : (isDark
                                            ? Colors.white10
                                            : Colors.black.withValues(
                                                alpha: 0.05,
                                              )),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${_savedSearches.length}/3',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _savedSearches.length >= 3
                                        ? Colors.redAccent
                                        : (isDark
                                              ? Colors.white70
                                              : Colors.black54),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Customize your feed with up to 3 genres or saved keyword searches.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (_savedSearches.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 24.0,
                              ),
                              child: Center(
                                child: Text(
                                  'No saved searches yet. Add one below!',
                                  style: TextStyle(
                                    fontStyle: FontStyle.italic,
                                    fontSize: 13,
                                    color: isDark
                                        ? Colors.white54
                                        : Colors.black54,
                                  ),
                                ),
                              ),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _savedSearches.length,
                              itemBuilder: (context, index) {
                                final savedSearch = _savedSearches[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.03)
                                        : Colors.black.withValues(alpha: 0.015),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white10
                                          : Colors.black.withValues(
                                              alpha: 0.04,
                                            ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AppColors.darkPrimary
                                                    .withValues(alpha: 0.1)
                                              : AppColors.primary.withValues(
                                                  alpha: 0.08,
                                                ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          savedSearch.isGenre
                                              ? LucideIcons.disc
                                              : LucideIcons.search,
                                          size: 16,
                                          color: isDark
                                              ? AppColors.darkPrimary
                                              : AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              savedSearch.searchQuery,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              savedSearch.isGenre
                                                  ? 'Genre Search'
                                                  : 'Keyword Search',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: isDark
                                                    ? AppColors
                                                          .darkTextSecondary
                                                    : AppColors.textSecondary,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          LucideIcons.trash2,
                                          size: 16,
                                          color: Colors.redAccent,
                                        ),
                                        onPressed: () async {
                                          HapticFeedback.lightImpact();
                                          final id = savedSearch.id;
                                          if (id != null) {
                                            await _deleteSavedSearch(id);
                                            setSheetState(() {});
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),

                          const SizedBox(height: 16),

                          if (_savedSearches.length < 3) ...[
                            Text(
                              'ADD A NEW SEARCH',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                  color: isDark ? Colors.white38 : Colors.black38,
                                ),
                              ),
                            const SizedBox(height: 12),
                            SavedSearchSheetTabBar(
                              selectedIndex: activeTab,
                              tabs: const ['GENRES', 'KEYWORDS'],
                              onTap: (index) {
                                setSheetState(() {
                                  activeTab = index;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            AnimatedCrossFade(
                              duration: const Duration(milliseconds: 200),
                              crossFadeState: activeTab == 0
                                  ? CrossFadeState.showFirst
                                  : CrossFadeState.showSecond,
                              firstChild: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _parentGenres.map((genre) {
                                  final isSelected = _savedSearches.any(
                                    (c) => c.isGenre && c.searchQuery == genre,
                                  );
                                  return GestureDetector(
                                    onTap: isSelected
                                        ? null
                                        : () async {
                                            HapticFeedback.lightImpact();
                                            await _addSavedSearch('genre', genre);
                                            setSheetState(() {});
                                          },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 150,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? (isDark
                                                  ? AppColors.darkPrimary
                                                        .withValues(alpha: 0.15)
                                                  : AppColors.primary
                                                        .withValues(alpha: 0.1))
                                            : (isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.05,
                                                    )
                                                  : Colors.black.withValues(
                                                      alpha: 0.03,
                                                    )),
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                        border: Border.all(
                                          color: isSelected
                                              ? (isDark
                                                    ? AppColors.darkPrimary
                                                    : AppColors.primary)
                                              : (isDark
                                                    ? Colors.white10
                                                    : Colors.black.withValues(
                                                        alpha: 0.05,
                                                      )),
                                          width: 1,
                                        ),
                                      ),
                                      child: Text(
                                        genre,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isSelected
                                              ? (isDark
                                                    ? AppColors.darkPrimary
                                                    : AppColors.primary)
                                              : (isDark
                                                    ? Colors.white70
                                                    : Colors.black87),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              secondChild: Padding(
                                padding: const EdgeInsets.only(top: 24.0),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    TextField(
                                      controller: searchSavedQueryController,
                                      style: const TextStyle(fontSize: 14),
                                      decoration: InputDecoration(
                                        labelText: 'SEARCH KEYWORD',
                                        labelStyle: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isDark
                                              ? Colors.white70
                                              : Colors.black87,
                                          fontSize: 12,
                                        ),
                                        hintText:
                                            'e.g. Post-Hardcore, Daft Punk...',
                                        hintStyle: TextStyle(
                                          color: isDark
                                              ? Colors.white30
                                              : Colors.black26,
                                          fontSize: 13,
                                        ),
                                        prefixIcon: Icon(
                                          LucideIcons.search,
                                          size: 18,
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.black54,
                                        ),
                                        filled: true,
                                        fillColor: isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.03,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.02,
                                              ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                            color: isDark
                                                ? Colors.white30
                                                : Colors.black26,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                            color: isDark
                                                ? Colors.white24
                                                : Colors.black12,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                            color: isDark
                                                ? AppColors.darkPrimary
                                                : AppColors.primary,
                                            width: 1.5,
                                          ),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 14,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    BouncingButton(
                                      onPressed: () async {
                                        final text = searchSavedQueryController.text
                                            .trim();
                                        if (text.isNotEmpty) {
                                          await _addSavedSearch('search', text);
                                          searchSavedQueryController.clear();
                                          setSheetState(() {});
                                        }
                                      },
                                      backgroundColor: isDark
                                          ? AppColors.darkPrimary
                                          : AppColors.primary,
                                      foregroundColor: Colors.white,
                                      borderRadius: 16,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      child: const Text(
                                        'SAVE KEYWORD',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ] else ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade700.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.amber.shade700.withValues(
                                    alpha: 0.2,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.alertTriangle,
                                    size: 16,
                                    color: Colors.amber.shade700,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Maximum saved searches reached. Delete one to save a new one.',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.amber.shade700,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showFilterBottomSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurface.withValues(alpha: 0.85)
                    : Colors.white.withValues(alpha: 0.85),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border(
                  top: BorderSide(
                    color: isDark
                        ? Colors.white10
                        : Colors.black.withValues(alpha: 0.05),
                    width: 1.0,
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: DevicePerformance.isLowPerformanceDevice ? 0.0 : 10.0,
                    sigmaY: DevicePerformance.isLowPerformanceDevice ? 0.0 : 10.0,
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        MediaQuery.of(context).viewInsets.bottom + 32,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white24 : Colors.black12,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'FILTERS',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  setSheetState(() {
                                    _selectedGenre = null;
                                    _includeSold = false;
                                    _selectedMediaType = 'All';
                                  });
                                  setState(() {
                                    _isBrowsingGenre = false;
                                  });
                                  _fetchListings();
                                },
                                child: Text(
                                  'Clear All',
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.darkPrimary
                                        : AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(),
                          const SizedBox(height: 12),

                          // Media Type selector inside filters
                          const Text(
                            'FORMAT',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 12),
                          MediaTypeSelector(
                            selectedType: _selectedMediaType,
                            onChanged: (val) {
                              setSheetState(() => _selectedMediaType = val);
                              setState(() {});
                              _fetchListings();
                            },
                          ),
                          const SizedBox(height: 20),

                          // Include Sold toggle
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'INCLUDE SOLD LISTINGS',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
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
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Genre Wrap
                          const Text(
                            'GENRES',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: MediaQuery.of(context).size.height * 0.4,
                            ),
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _genres.map((genre) {
                                  final isSelected = _selectedGenre == genre;
                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      setSheetState(() {
                                        _selectedGenre = isSelected ? null : genre;
                                      });
                                      setState(() {});
                                      _fetchListings();
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 150,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? (isDark
                                                  ? AppColors.darkPrimary
                                                        .withValues(alpha: 0.15)
                                                  : AppColors.primary
                                                        .withValues(alpha: 0.1))
                                            : (isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.05,
                                                    )
                                                  : Colors.black.withValues(
                                                      alpha: 0.03,
                                                    )),
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                        border: Border.all(
                                          color: isSelected
                                              ? (isDark
                                                    ? AppColors.darkPrimary
                                                    : AppColors.primary)
                                              : (isDark
                                                    ? Colors.white10
                                                    : Colors.black.withValues(
                                                        alpha: 0.05,
                                                      )),
                                          width: 1,
                                        ),
                                      ),
                                      child: Text(
                                        genre,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isSelected
                                              ? (isDark
                                                    ? AppColors.darkPrimary
                                                    : AppColors.primary)
                                              : (isDark
                                                    ? Colors.white70
                                                    : Colors.black87),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class SavedSearchSheetTabBar extends StatelessWidget {
  final int selectedIndex;
  final List<String> tabs;
  final ValueChanged<int> onTap;

  const SavedSearchSheetTabBar({
    super.key,
    required this.selectedIndex,
    required this.tabs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05),
          width: 1.0,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / tabs.length;
          return Stack(
            children: [
              AnimatedPositioned(
                left: selectedIndex * itemWidth,
                top: 0,
                bottom: 0,
                width: itemWidth,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: Container(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(100),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: List.generate(tabs.length, (index) {
                  final isSelected = selectedIndex == index;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onTap(index);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        child: Text(
                          tabs[index],
                          style: TextStyle(
                            fontSize: 12,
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
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }
}
