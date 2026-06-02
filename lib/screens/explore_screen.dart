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
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tugtog/widgets/interactive_card.dart';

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
  final List<String> _genres = const [
    'Rock', 'Pop', 'Hip Hop', 'Electronic', 'Jazz', 'R&B / Soul', 'Classical', 'Blues', 
    'Reggae', 'Funk', 'Country', 'Folk', 'Metal', 'Punk', 'Alternative', 'Indie', 
    'Post-Hardcore', 'Latin', 'World', 'Soundtrack', 'Experimental', 'Ambient', 'Ska', 'Disco', 
    'Gospel', 'Vocal', 'K-Pop', 'J-Pop', 'New Age'
  ];
  bool _isLoading = true;
  String? _errorMessage;

  bool _includeSold = false;
  List<String> _favoriteGenres = [];
  Box? _preferencesBox;
  Map<String, List<Map<String, dynamic>>> _genreListings = {};
  List<Map<String, dynamic>> _recentlySoldListings = [];
  bool _isLoadingShelves = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initPreferences();
    _fetchListings(showSkeleton: false);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initPreferences() async {
    _preferencesBox = await Hive.openBox('user_preferences');
    if (mounted) {
      setState(() {
        _favoriteGenres = List<String>.from(_preferencesBox?.get('favorite_genres') ?? []);
      });
      _fetchGenreShelvesListings();
      _fetchRecentlySold();
    }
  }

  Future<void> _fetchGenreShelvesListings() async {
    if (_favoriteGenres.isEmpty) {
      if (mounted) setState(() => _genreListings = {});
      return;
    }
    
    if (mounted) setState(() => _isLoadingShelves = true);
    
    final client = SupabaseService.instance.client;
    final Map<String, List<Map<String, dynamic>>> tempGenreListings = {};
    
    try {
      for (var genre in _favoriteGenres) {
        final response = await client
            .from('listings')
            .select('*, profiles:seller_id(username, avatar_url)')
            .eq('is_sold', false)
            .contains('genre', [genre])
            .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}')
            .order('created_at', ascending: false)
            .limit(6);
            
        tempGenreListings[genre] = List<Map<String, dynamic>>.from(response);
      }
      
      if (mounted) {
        setState(() {
          _genreListings = tempGenreListings;
          _isLoadingShelves = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingShelves = false);
      }
    }
  }

  Future<void> _fetchRecentlySold() async {
    final client = SupabaseService.instance.client;
    try {
      final response = await client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url)')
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
      .select('*, profiles:seller_id(username, avatar_url)');
      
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
    return RefreshIndicator(
      onRefresh: () async {
        await _fetchGenreShelvesListings();
        await _fetchRecentlySold();
        await _fetchFavorites();
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Trending Searches
            _buildTrendingSearches(isDark),
            const SizedBox(height: 24),
            
            // 2. Favorite Genres Selector Banner / Manage Button
            if (_favoriteGenres.isEmpty) ...[
              _buildGenreSelectorBanner(isDark),
              const SizedBox(height: 24),
            ],
            
            // 3. Favorite Genre Crates
            if (_favoriteGenres.isNotEmpty) ...[
              if (_isLoadingShelves)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                ..._favoriteGenres.map((genre) => Column(
                      children: [
                        _buildGenreShelf(genre, isDark),
                        const SizedBox(height: 24),
                      ],
                    )),
            ],
            
            // 4. Recently Sold Price Guide Shelf
            _buildRecentlySoldShelf(isDark),
            const SizedBox(height: 24),
            
            // 5. Manage Button (if not empty)
            if (_favoriteGenres.isNotEmpty) ...[
              _buildManageGenresButton(isDark),
              const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrendingSearches(bool isDark) {
    final trending = ['Colored Vinyl', 'Rock', 'Jazz', 'CD', 'Alternative'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.trendingUp, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
            const SizedBox(width: 8),
            const Text(
              'TRENDING SEARCHES',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: trending.map((term) {
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ActionChip(
                  label: Text(term, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  backgroundColor: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  onPressed: () {
                    setState(() {
                      _searchController.text = term;
                    });
                    _fetchListings(showSkeleton: true);
                  },
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildGenreSelectorBanner(bool isDark) {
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
              Icon(LucideIcons.music, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 24),
              const SizedBox(width: 8),
              const Text(
                'Personalize Your Feed',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Select your favorite genres to build custom crates and find exactly what you love.',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _genres.take(12).map((genre) {
              final isSelected = _favoriteGenres.contains(genre);
              return ChoiceChip(
                label: Text(genre, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                selected: isSelected,
                onSelected: (selected) async {
                  setState(() {
                    if (selected) {
                      _favoriteGenres.add(genre);
                    } else {
                      _favoriteGenres.remove(genre);
                    }
                  });
                  await _preferencesBox?.put('favorite_genres', _favoriteGenres);
                  _fetchGenreShelvesListings();
                },
              );
            }).toList(),
          ),
          if (_genres.length > 12) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _showAllGenresSelectorDialog,
              child: Text(
                'Show all genres...',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGenreShelf(String genre, bool isDark) {
    final listings = _genreListings[genre] ?? [];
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
                Icon(LucideIcons.disc, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  '${genre.toUpperCase()} CRATE',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                ),
              ],
            ),
            GestureDetector(
              onTap: () {
                setState(() {
                  _selectedGenre = genre;
                });
                _fetchListings(showSkeleton: true);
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
          height: 250, // Height of card layout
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
                width: 170, // Fixed width for horizontal items
                margin: const EdgeInsets.only(right: 12),
                child: ListingCard(
                  listing: listing,
                  heroTag: 'shelf_${genre}_cover_${listing['id']}',
                  isFavorited: isFavorited,
                  favoriteCount: favoriteCount,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      isIOS
                          ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'shelf_${genre}_cover_${listing['id']}'))
                          : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: listing, heroTag: 'shelf_${genre}_cover_${listing['id']}')),
                    );
                    _fetchFavorites();
                    _fetchGenreShelvesListings();
                    _fetchRecentlySold();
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
              'RECENTLY SOLD PRICE GUIDE',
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
                    _fetchGenreShelvesListings();
                    _fetchRecentlySold();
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

  Widget _buildManageGenresButton(bool isDark) {
    return Center(
      child: TextButton.icon(
        onPressed: _showAllGenresSelectorDialog,
        icon: Icon(LucideIcons.settings, size: 16, color: isDark ? AppColors.darkPrimary : AppColors.primary),
        label: Text(
          'Manage Favorite Genres',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: isDark ? AppColors.darkPrimary : AppColors.primary,
          ),
        ),
      ),
    );
  }

  void _showAllGenresSelectorDialog() {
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
                  const Text(
                    'FAVORITE GENRES',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Select the genres you want to see shelves for on your Explore page.',
                    style: TextStyle(fontSize: 13, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.5,
                    ),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _genres.map((genre) {
                          final isSelected = _favoriteGenres.contains(genre);
                          return ChoiceChip(
                            label: Text(genre, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            selected: isSelected,
                            onSelected: (selected) async {
                              setSheetState(() {
                                if (selected) {
                                  _favoriteGenres.add(genre);
                                } else {
                                  _favoriteGenres.remove(genre);
                                }
                              });
                              setState(() {});
                              await _preferencesBox?.put('favorite_genres', _favoriteGenres);
                              _fetchGenreShelvesListings();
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
