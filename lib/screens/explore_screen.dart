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

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _fetchListings(showSkeleton: false);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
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
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                if (_debounce?.isActive ?? false) _debounce!.cancel();
                _debounce = Timer(const Duration(milliseconds: 500), () {
                  _fetchListings();
                });
              },
              decoration: InputDecoration(
                hintText: _selectedGenre != null ? 'Search within genre...' : 'Search artists, albums, genres, tags...',
                prefixIcon: _selectedGenre != null
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8.0, right: 4.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkPrimary.withValues(alpha: 0.15) : AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark ? AppColors.darkPrimary.withValues(alpha: 0.3) : AppColors.primary.withValues(alpha: 0.2),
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
                fillColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),

          // Scrollable results / genres area
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchListings,
              child: showHomepage
                  ? _buildEmptyState(isDark)
                  : SingleChildScrollView(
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

  Widget _buildEmptyState(bool isDark) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.tag, size: 20, color: isDark ? AppColors.darkPrimary : AppColors.primary),
              const SizedBox(width: 8),
              const Text(
                'BROWSE BY GENRE',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 12,
            children: _genres.map((genre) {
              return ActionChip(
                label: Text(genre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                onPressed: () {
                  setState(() {
                    _selectedGenre = genre;
                  });
                  _fetchListings(showSkeleton: true);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

}
