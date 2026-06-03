import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/empty_state_view.dart';
import 'item_details_screen.dart';
import 'package:tugtog/widgets/listing_card.dart';
import 'package:tugtog/widgets/media_type_selector.dart';
import 'package:tugtog/widgets/interactive_card.dart';
import 'package:tugtog/models/explore_crate.dart';
import 'package:tugtog/widgets/auth_bottom_sheet.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _selectedMediaType = 'All'; // 'All', 'CD', 'Vinyl'
  List<Map<String, dynamic>> _listings = [];
  Set<String> _favoritedIds = {};
  String? _selectedGenre;
  
  final List<String> _parentGenres = const [
    'Rock', 'Pop', 'Hip Hop', 'Electronic', 'Jazz', 'Metal', 'Punk', 'Alternative', 
    'R&B / Soul', 'Reggae', 'Country', 'Folk'
  ];
  
  final List<String> _genres = const [
    'Rock', 'Pop', 'Hip Hop', 'Electronic', 'Jazz', 'R&B / Soul', 'Classical', 'Blues', 
    'Reggae', 'Funk', 'Country', 'Folk', 'Metal', 'Punk', 'Alternative', 'Indie', 
    'Post-Hardcore', 'Latin', 'World', 'Soundtrack', 'Experimental', 'Ambient', 'Ska', 'Disco', 
    'Gospel', 'Vocal', 'K-Pop', 'J-Pop', 'New Age'
  ];
  bool _isLoading = true;
  String? _errorMessage;

  bool _includeSold = false;
  List<ExploreCrate> _crates = [];
  Map<String, List<Map<String, dynamic>>> _crateListings = {};
  List<Map<String, dynamic>> _recentlySoldListings = [];
  List<Map<String, dynamic>> _trendingListings = [];
  bool _isLoadingShelves = false;
  bool _isLoadingTrending = false;
  StreamSubscription? _authSubscription;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initData();
    _fetchListings(showSkeleton: false);
    _authSubscription = SupabaseService.instance.client.auth.onAuthStateChange.listen((data) {
      if (mounted) {
        _initData();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    if (mounted) {
      _fetchCrates();
      _fetchTrending();
      _fetchRecentlySold();
    }
  }

  String _getCrateKey(ExploreCrate crate) => '${crate.crateType}:${crate.crateValue}';

  List<Map<String, dynamic>> get _justForYouListings {
    final List<Map<String, dynamic>> allListings = [];
    final Set<String> seenIds = {};
    
    // We want to pull up to 2 items from each of their active crates
    const int maxItemsPerCrate = 2;
    for (var crate in _crates) {
      final key = _getCrateKey(crate);
      final listings = _crateListings[key] ?? [];
      int added = 0;
      for (var item in listings) {
        if (added >= maxItemsPerCrate) break;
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

  Future<void> _fetchCrates() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _crates = [];
          _crateListings = {};
        });
      }
      return;
    }

    try {
      final response = await SupabaseService.instance.client
          .from('favorite_crates')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: true);
          
      if (mounted) {
        setState(() {
          _crates = List<Map<String, dynamic>>.from(response)
              .map((json) => ExploreCrate.fromJson(json))
              .toList();
        });
        _fetchCrateListings();
      }
    } catch (e) {
      debugPrint('Error fetching crates: $e');
    }
  }

  Future<void> _fetchCrateListings() async {
    if (_crates.isEmpty) {
      if (mounted) setState(() => _crateListings = {});
      return;
    }
    
    if (mounted) setState(() => _isLoadingShelves = true);
    
    final client = SupabaseService.instance.client;
    final Map<String, List<Map<String, dynamic>>> tempCrateListings = {};
    
    try {
      for (var crate in _crates) {
        final key = _getCrateKey(crate);
        if (crate.isGenre) {
          final response = await client
              .from('listings')
              .select('*, profiles:seller_id(username, avatar_url), favorites(count)')
              .eq('is_sold', false)
              .contains('genre', [crate.crateValue])
              .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}')
              .order('created_at', ascending: false)
              .limit(6);
          tempCrateListings[key] = List<Map<String, dynamic>>.from(response);
        } else {
          final response = await client.rpc(
            'search_listings',
            params: {
              'search_query': crate.crateValue,
              'include_sold': false,
            },
          )
          .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}')
          .select('*, profiles:seller_id(username, avatar_url), favorites(count)')
          .limit(6);
          tempCrateListings[key] = List<Map<String, dynamic>>.from(response);
        }
      }
      
      if (mounted) {
        setState(() {
          _crateListings = tempCrateListings;
          _isLoadingShelves = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingShelves = false);
      }
    }
  }

  Future<void> _addCrate(String type, String value) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to personalize your feed.')),
      );
      return;
    }

    if (_crates.length >= 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can only have up to 3 crates. Delete one to add another.')),
      );
      return;
    }

    final isDuplicate = _crates.any((c) => c.crateType == type && c.crateValue.toLowerCase() == value.toLowerCase());
    if (isDuplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This crate already exists.')),
      );
      return;
    }

    try {
      await SupabaseService.instance.client.from('favorite_crates').insert({
        'user_id': user.id,
        'crate_type': type,
        'crate_value': value,
      });
      await _fetchCrates();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add crate: $e')),
      );
    }
  }

  Future<void> _deleteCrate(String crateId) async {
    try {
      await SupabaseService.instance.client
          .from('favorite_crates')
          .delete()
          .eq('id', crateId);
      await _fetchCrates();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete crate: $e')),
      );
    }
  }

  Future<void> _fetchTrending() async {
    if (mounted) setState(() => _isLoadingTrending = true);
    try {
      final response = await SupabaseService.instance.client
          .rpc('get_trending_listings')
          .select('*, profiles:seller_id(username, avatar_url), favorites(count)');
          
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
          .select('*, profiles:seller_id(username, avatar_url), favorites(count)')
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
          _favoritedIds = List<Map<String, dynamic>>.from(response)
              .map((item) => item['listing_id'] as String)
              .toSet();
        });
      }
    } catch (_) {
      // Fail silently
    }
  }

  Future<void> _toggleFavorite(String listingId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to favorite listings.')),
      );
      return;
    }

    final isAlreadyFavorited = _favoritedIds.contains(listingId);
    final client = SupabaseService.instance.client;

    setState(() {
      if (isAlreadyFavorited) {
        _favoritedIds.remove(listingId);
      } else {
        _favoritedIds.add(listingId);
      }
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
      if (!isAlreadyFavorited && (e.toString().contains('23505') || e.toString().contains('unique constraint'))) {
        if (mounted) {
          setState(() {
            _favoritedIds.add(listingId);
          });
        }
        return;
      }
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
        } else {
          _favoritedIds.remove(listingId);
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update favorite: $e')),
        );
      }
    }
  }

  Future<void> _fetchListings({bool showSkeleton = true}) async {
    if (!mounted) return;
    
    final fetchStart = DateTime.now();
    setState(() {
      if (showSkeleton) _isLoading = true;
      _errorMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;
      
      final queryText = _searchController.text.trim();
      
      final response = await client.rpc(
        'search_listings',
        params: {
          'search_query': queryText.isEmpty ? null : queryText,
          'filter_media_type': _selectedMediaType == 'All' ? null : _selectedMediaType,
          'filter_genre': _selectedGenre,
          'include_sold': _includeSold,
        },
      )
      .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}')
      .select('*, profiles:seller_id(username, avatar_url), favorites(count)');
      
      await _fetchFavorites();

      final elapsed = DateTime.now().difference(fetchStart);
      if (showSkeleton && elapsed.inMilliseconds < 300) {
        await Future.delayed(Duration(milliseconds: 300 - elapsed.inMilliseconds));
      }

      if (mounted) {
        setState(() {
          _listings = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load listings: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }



  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = !kIsWeb && Platform.isIOS;
    final showHomepage = _searchController.text.isEmpty && _selectedGenre == null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkPrimary : AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.zap, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
            const Text('Explore', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.heart, size: 24),
            onPressed: () {
              Navigator.pushNamed(context, '/likes');
            },
          ),
          IconButton(
            icon: const Icon(LucideIcons.bell, size: 24),
            onPressed: () {
              Navigator.pushNamed(context, '/notifications');
            },
          ),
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
                      hintText: _selectedGenre != null ? 'Search within genre...' : 'Search artists, albums, genres...',
                      prefixIcon: _selectedGenre != null
                          ? Padding(
                              padding: const EdgeInsets.only(left: 8.0, right: 4.0),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
                                    decoration: BoxDecoration(
                                      color: isDark ? AppColors.darkPrimary.withOpacity(0.15) : AppColors.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isDark ? AppColors.darkPrimary.withOpacity(0.3) : AppColors.primary.withOpacity(0.2),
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
                                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              _selectedGenre = null;
                                            });
                                            _fetchListings();
                                          },
                                          child: Icon(
                                            LucideIcons.x,
                                            size: 12,
                                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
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
                      fillColor: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InteractiveCard(
                  onTap: _showFilterBottomSheet,
                  scaleDownTo: 0.9,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.sliders,
                      size: 20,
                      color: _selectedGenre != null || _includeSold || _selectedMediaType != 'All'
                          ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                          : (isDark ? Colors.white70 : Colors.black87),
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
                    onRefresh: _fetchListings,
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MediaTypeSelector(
                            selectedType: _selectedMediaType,
                            onChanged: (val) {
                              setState(() => _selectedMediaType = val);
                              _fetchListings();
                            },
                          ),
                          const SizedBox(height: 16),
                          _isLoading
                              ? Shimmer.fromColors(
                                  baseColor: isDark ? Colors.white10 : Colors.grey[300]!,
                                  highlightColor: isDark ? Colors.white24 : Colors.grey[100]!,
                                  child: GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: 0.68,
                                    ),
                                    itemCount: 6,
                                    itemBuilder: (context, index) => const ListingSkeletonCard(),
                                  ),
                                )
                              : _errorMessage != null
                                  ? Padding(
                                      padding: const EdgeInsets.only(top: 48.0),
                                      child: Center(
                                        child: Text(_errorMessage!, textAlign: TextAlign.center),
                                      ),
                                    )
                                  : _listings.isEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.only(top: 48.0),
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
                                        )
                                      : GridView.builder(
                                          shrinkWrap: true,
                                          physics: const NeverScrollableScrollPhysics(),
                                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 2,
                                            crossAxisSpacing: 12,
                                            mainAxisSpacing: 12,
                                            childAspectRatio: 0.68,
                                          ),
                                          itemCount: _listings.length,
                                          itemBuilder: (context, index) {
                                            final listing = _listings[index];
                                            final listingId = listing['id'] as String;
                                            final isFavorited = _favoritedIds.contains(listingId);
                                            
                                            int favoriteCount = 0;
                                            final favoritesData = listing['favorites'];
                                            if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
                                              favoriteCount = favoritesData[0]['count'] as int? ?? 0;
                                            }
                                            if (isFavorited && favoriteCount == 0) favoriteCount = 1;

                                            return ListingCard(
                                              listing: listing,
                                              heroTag: 'explore_cover_${listing['id']}',
                                              isFavorited: isFavorited,
                                              favoriteCount: favoriteCount,
                                              onTap: () async {
                                                await Navigator.push(
                                                  context,
                                                  isIOS
                                                      ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'explore_cover_${listing['id']}'))
                                                      : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'explore_cover_${listing['id']}')),
                                                );
                                                _fetchFavorites();
                                              },
                                              onFavoriteTap: () => _toggleFavorite(listingId),
                                            );
                                          },
                                        ),
                        ],
                      ),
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
        await _fetchCrates();
        await _fetchTrending();
        await _fetchRecentlySold();
        await _fetchFavorites();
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
                  _buildTrendingShelf(isDark),
                  const SizedBox(height: 24),
                  _buildFormatBrowseShelf(isDark),
                  const SizedBox(height: 24),
                  _buildGenreBrowseShelf(isDark),
                  const SizedBox(height: 24),
                  _buildRecentlySoldShelf(isDark),
                ]
              : [
                  _buildTrendingShelf(isDark),
                  const SizedBox(height: 24),
                  _buildJustForYouShelf(isDark),
                  const SizedBox(height: 24),
                  if (_isLoadingShelves)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24.0),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_crates.isNotEmpty) ...[
                    ..._crates.map((crate) => Column(
                          children: [
                            _buildCrateShelf(crate, isDark),
                            const SizedBox(height: 24),
                          ],
                        )),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                      ),
                      child: Column(
                        children: [
                          Icon(LucideIcons.plusCircle, size: 40, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                          const SizedBox(height: 12),
                          const Text(
                            'No crates added yet',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Personalize your feed by creating up to 3 custom genre or keyword search crates.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _showCrateManagementBottomSheet,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Create a Crate', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  _buildManageCratesButton(isDark),
                  const SizedBox(height: 24),
                  _buildFormatBrowseShelf(isDark),
                  const SizedBox(height: 24),
                  _buildGenreBrowseShelf(isDark),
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
              ? [AppColors.darkPrimary.withOpacity(0.1), Colors.transparent]
              : [AppColors.primary.withOpacity(0.05), Colors.transparent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.sparkles, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 24),
              const SizedBox(width: 8),
              const Text(
                'Personalize Your Feed',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Create up to 3 custom crates for your favorite genres or saved keyword searches to track new drops instantly.',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              AuthBottomSheet.show(context, onSuccess: () {
                _initData();
              });
            },
            icon: const Icon(LucideIcons.logIn, size: 16),
            label: const Text('Sign In / Register', style: TextStyle(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
            Icon(LucideIcons.trendingUp, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
            const SizedBox(width: 8),
            const Text(
              'TRENDING ITEMS',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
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
              
              int favoriteCount = 0;
              final favoritesData = listing['favorites'];
              if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
                favoriteCount = favoritesData[0]['count'] as int? ?? 0;
              }
              if (isFavorited && favoriteCount == 0) favoriteCount = 1;
              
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
                          ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'trending_cover_${listing['id']}'))
                          : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'trending_cover_${listing['id']}')),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(listingId),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildJustForYouShelf(bool isDark) {
    final listings = _justForYouListings;
    if (listings.isEmpty) return const SizedBox.shrink();
    final isIOS = !kIsWeb && Platform.isIOS;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.sparkles, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
            const SizedBox(width: 8),
            const Text(
              'JUST FOR YOU',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 250,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);
              
              int favoriteCount = 0;
              final favoritesData = listing['favorites'];
              if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
                favoriteCount = favoritesData[0]['count'] as int? ?? 0;
              }
              if (isFavorited && favoriteCount == 0) favoriteCount = 1;
              
              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
                child: ListingCard(
                  listing: listing,
                  heroTag: 'jfy_cover_${listing['id']}',
                  isFavorited: isFavorited,
                  favoriteCount: favoriteCount,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      isIOS
                          ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'jfy_cover_${listing['id']}'))
                          : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'jfy_cover_${listing['id']}')),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(listingId),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCrateShelf(ExploreCrate crate, bool isDark) {
    final key = _getCrateKey(crate);
    final listings = _crateListings[key] ?? [];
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
                Icon(crate.isGenre ? LucideIcons.disc : LucideIcons.search, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  crate.isGenre ? '${crate.crateValue.toUpperCase()} CRATE' : '${crate.crateValue.toUpperCase()} WATCHLIST',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                ),
              ],
            ),
            GestureDetector(
              onTap: () {
                if (crate.isGenre) {
                  setState(() {
                    _selectedGenre = crate.crateValue;
                  });
                  _fetchListings(showSkeleton: true);
                } else {
                  setState(() {
                    _searchController.text = crate.crateValue;
                  });
                  _fetchListings(showSkeleton: true);
                }
              },
              child: Text(
                'See All',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                ),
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
            itemCount: listings.length,
            itemBuilder: (context, index) {
              final listing = listings[index];
              final listingId = listing['id'] as String;
              final isFavorited = _favoritedIds.contains(listingId);
              
              int favoriteCount = 0;
              final favoritesData = listing['favorites'];
              if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
                favoriteCount = favoritesData[0]['count'] as int? ?? 0;
              }
              if (isFavorited && favoriteCount == 0) favoriteCount = 1;
              
              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
                child: ListingCard(
                  listing: listing,
                  heroTag: 'crate_${key}_cover_${listing['id']}',
                  isFavorited: isFavorited,
                  favoriteCount: favoriteCount,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      isIOS
                          ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'crate_${key}_cover_${listing['id']}'))
                          : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'crate_${key}_cover_${listing['id']}')),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(listingId),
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
            Icon(LucideIcons.history, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
            const SizedBox(width: 8),
            const Text(
              'RECENTLY SOLD',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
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
              
              int favoriteCount = 0;
              final favoritesData = listing['favorites'];
              if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
                favoriteCount = favoritesData[0]['count'] as int? ?? 0;
              }
              if (isFavorited && favoriteCount == 0) favoriteCount = 1;
              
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
                          ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'sold_shelf_cover_${listing['id']}'))
                          : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'sold_shelf_cover_${listing['id']}')),
                    );
                    _fetchFavorites();
                    _initData();
                  },
                  onFavoriteTap: () => _toggleFavorite(listingId),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFormatBrowseShelf(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.disc, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
            const SizedBox(width: 8),
            const Text(
              'BROWSE BY FORMAT',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildFormatCard('Vinyl', '🎚️', isDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildFormatCard('CD', '💿', isDark),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFormatCard(String format, String emoji, bool isDark) {
    return InteractiveCard(
      onTap: () {
        setState(() {
          _selectedMediaType = format;
        });
        _fetchListings(showSkeleton: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 32)),
            const SizedBox(height: 8),
            Text(
              format.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGenreBrowseShelf(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.music, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
            const SizedBox(width: 8),
            const Text(
              'BROWSE BY GENRE',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _parentGenres.length,
            itemBuilder: (context, index) {
              final genre = _parentGenres[index];
              return Padding(
                padding: const EdgeInsets.only(right: 10.0),
                child: InteractiveCard(
                  onTap: () {
                    setState(() {
                      _selectedGenre = genre;
                    });
                    _fetchListings(showSkeleton: true);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                    ),
                    child: Center(
                      child: Text(
                        genre,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildManageCratesButton(bool isDark) {
    return Center(
      child: TextButton.icon(
        onPressed: _showCrateManagementBottomSheet,
        icon: Icon(LucideIcons.settings, size: 16, color: isDark ? AppColors.darkPrimary : AppColors.primary),
        label: Text(
          'Manage Personalized Crates',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: isDark ? AppColors.darkPrimary : AppColors.primary,
          ),
        ),
      ),
    );
  }

  void _showCrateManagementBottomSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final TextEditingController searchCrateController = TextEditingController();
    
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).viewInsets.bottom + 32),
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
                          'YOUR PERSONALIZED CRATES',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                        ),
                        Text(
                          '${_crates.length}/3',
                          style: TextStyle(
                            fontSize: 14, 
                            fontWeight: FontWeight.bold, 
                            color: _crates.length >= 3 ? Colors.redAccent : Colors.grey
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Customize your feed with up to 3 genres or saved keyword searches.',
                      style: TextStyle(fontSize: 13, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                    ),
                    const Divider(height: 24),
                    
                    if (_crates.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16.0),
                        child: Center(
                          child: Text(
                            'No crates added yet. Add one below!',
                            style: TextStyle(fontStyle: FontStyle.italic, color: isDark ? Colors.white54 : Colors.black54),
                          ),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _crates.length,
                        itemBuilder: (context, index) {
                          final crate = _crates[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.02),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  crate.isGenre ? LucideIcons.disc : LucideIcons.search,
                                  size: 18,
                                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        crate.crateValue,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                      ),
                                      Text(
                                        crate.isGenre ? 'Genre Crate' : 'Search Watchlist',
                                        style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(LucideIcons.trash2, size: 18, color: Colors.redAccent),
                                  onPressed: () async {
                                    final id = crate.id;
                                    if (id != null) {
                                      await _deleteCrate(id);
                                      setSheetState(() {});
                                    }
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      
                    const Divider(height: 24),
                    
                    if (_crates.length < 3) ...[
                      const Text(
                        'ADD A CRATE',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                      const SizedBox(height: 12),
                      DefaultTabController(
                        length: 2,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TabBar(
                              labelColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                              unselectedLabelColor: isDark ? Colors.white54 : Colors.black54,
                              indicatorColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                              indicatorSize: TabBarIndicatorSize.tab,
                              dividerColor: Colors.transparent,
                              tabs: const [
                                Tab(text: 'Major Genres'),
                                Tab(text: 'Saved Search'),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 160,
                              child: TabBarView(
                                children: [
                                  SingleChildScrollView(
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: _parentGenres.map((genre) {
                                        final isSelected = _crates.any((c) => c.isGenre && c.crateValue == genre);
                                        return ChoiceChip(
                                          label: Text(genre, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          selected: isSelected,
                                          onSelected: isSelected ? null : (selected) async {
                                            await _addCrate('genre', genre);
                                            setSheetState(() {});
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      TextField(
                                        controller: searchCrateController,
                                        decoration: InputDecoration(
                                          hintText: 'e.g. Post-Hardcore, Daft Punk...',
                                          prefixIcon: const Icon(LucideIcons.search, size: 18),
                                          filled: true,
                                          fillColor: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: BorderSide.none,
                                          ),
                                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      ElevatedButton(
                                        onPressed: () async {
                                          final text = searchCrateController.text.trim();
                                          if (text.isNotEmpty) {
                                            await _addCrate('search', text);
                                            searchCrateController.clear();
                                            setSheetState(() {});
                                          }
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        ),
                                        child: const Text('Add Keyword Crate', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: Center(
                          child: Text(
                            'Maximum crates reached. Delete a crate to add a new one.',
                            style: TextStyle(fontSize: 12, color: Colors.amber.shade700, fontWeight: FontWeight.w600),
                          ),
                        ),
                      )
                    ],
                  ],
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
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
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
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                      ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            _selectedGenre = null;
                            _includeSold = false;
                            _selectedMediaType = 'All';
                          });
                          setState(() {});
                          _fetchListings();
                        },
                        child: Text(
                          'Clear All',
                          style: TextStyle(
                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  
                  // Media Type selector inside filters
                  const Text(
                    'FORMAT',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: ['All', 'CD', 'Vinyl'].map((type) {
                      final isSelected = _selectedMediaType == type;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          label: Text(type == 'Vinyl' ? 'Vinyl' : type, style: const TextStyle(fontWeight: FontWeight.bold)),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              setSheetState(() => _selectedMediaType = type);
                              setState(() {});
                              _fetchListings();
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  
                  // Include Sold toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'INCLUDE SOLD LISTINGS',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      Switch(
                        value: _includeSold,
                        activeColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                        onChanged: (val) {
                          setSheetState(() => _includeSold = val);
                          setState(() {});
                          _fetchListings();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Genre Wrap
                  const Text(
                    'GENRES',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.4,
                    ),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _genres.map((genre) {
                          final isSelected = _selectedGenre == genre;
                          return ChoiceChip(
                            label: Text(genre, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            selected: isSelected,
                            onSelected: (selected) {
                              setSheetState(() {
                                _selectedGenre = selected ? genre : null;
                              });
                              setState(() {});
                              _fetchListings();
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

}
