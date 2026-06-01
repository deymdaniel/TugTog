import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/interactive_card.dart';
import 'package:tugtog/widgets/empty_state_view.dart';
import 'item_details_screen.dart';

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
          // Search & Filter Panel
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    if (_debounce?.isActive ?? false) _debounce!.cancel();
                    _debounce = Timer(const Duration(milliseconds: 500), () {
                      _fetchListings();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search artists, albums, genres, tags...',
                    prefixIcon: const Icon(LucideIcons.search, size: 20),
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
                const SizedBox(height: 12),
                
                // Adaptive Filter Layout
                isIOS 
                    ? SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl<String>(
                          groupValue: _selectedMediaType,
                          children: const {
                            'All': Text('All', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            'CD': Text('CDs', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            'Vinyl': Text('Vinyl', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          },
                          onValueChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedMediaType = val);
                              _fetchListings(showSkeleton: false);
                            }
                          },
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: ['All', 'CD', 'Vinyl'].map((type) {
                          final isSelected = _selectedMediaType == type;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: ChoiceChip(
                              label: Text(type == 'All' ? 'All' : '${type}s'),
                              selected: isSelected,
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() => _selectedMediaType = type);
                                  _fetchListings(showSkeleton: false);
                                }
                              },
                            ),
                          );
                        }).toList(),
                      ),
                if (_selectedGenre != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      InputChip(
                        label: Text('Genre: $_selectedGenre'),
                        onDeleted: () {
                          setState(() {
                            _selectedGenre = null;
                          });
                          _fetchListings(showSkeleton: false);
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Main Feed Grid / Loading / Error
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchListings,
              child: _isLoading && !showHomepage
                  ? Shimmer.fromColors(
                      baseColor: isDark ? Colors.white10 : Colors.grey[300]!,
                      highlightColor: isDark ? Colors.white24 : Colors.grey[100]!,
                      child: GridView.builder(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.68,
                        ),
                        itemCount: 6,
                        itemBuilder: (context, index) => _buildSkeletonCard(isDark),
                      ),
                    )
                  : _errorMessage != null
                      ? ListView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24.0),
                          children: [
                            SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                            Text(_errorMessage!, textAlign: TextAlign.center),
                          ],
                        )
                      : showHomepage 
                          ? _buildEmptyState(isDark)
                          : _listings.isEmpty
                              ? ListView(
                                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  children: [
                                    SizedBox(height: MediaQuery.of(context).size.height * 0.15),
                                    EmptyStateView(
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
                                  ],
                                )
                              : GridView.builder(
                                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    childAspectRatio: 0.68,
                                  ),
                                  itemCount: _listings.length,
                                  itemBuilder: (context, index) {
                                    final listing = _listings[index];
                                    return _buildListingCard(listing, isDark, isIOS);
                                  },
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
                backgroundColor: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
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

  Widget _buildListingCard(Map<String, dynamic> l, bool isDark, bool isIOS, {String? heroTagPrefix}) {
    final double price = (l['price_cents'] as int) / 100;
    final imageList = l['image_urls'] as List?;
    String? rawCoverUrl;
    if (imageList != null && imageList.isNotEmpty && imageList.first.toString().trim().isNotEmpty) {
      rawCoverUrl = imageList.first.toString();
    } else {
      rawCoverUrl = l['cover_art_url'] as String?;
    }
    final coverUrl = (rawCoverUrl != null && rawCoverUrl.trim().isNotEmpty) ? SupabaseService.instance.getImageUrl(rawCoverUrl) : null;
    final title = l['title'] as String? ?? '';
    final artist = l['artist'] as String? ?? '';
    final mediaType = l['media_type'] as String? ?? 'CD';
    String grade = l['condition_grade'] as String? ?? 'VG+';
    if (grade.contains('(') && grade.contains(')')) {
      grade = grade.split('(').last.replaceAll(')', '').trim();
    }
    final gradingMethod = l['grading_method'] as String?;
    final doesSkip = l['does_skip'] as bool?;
    
    final profiles = l['profiles'] as Map?;
    final sellerName = profiles != null ? (profiles['username'] as String? ?? 'seller') : 'seller';
    
    final listingId = l['id'] as String;
    final isFavorited = _favoritedIds.contains(listingId);
    
    int favoriteCount = 0;
    final favoritesData = l['favorites'];
    if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
      favoriteCount = favoritesData[0]['count'] as int? ?? 0;
    }
    if (isFavorited && favoriteCount == 0) favoriteCount = 1;

    final Map<String, String> imageHeaders = SupabaseService.instance.authHeaders;

    final String heroTag = heroTagPrefix != null ? '${heroTagPrefix}_${l['id']}' : 'explore_cover_${l['id']}';

    return InteractiveCard(
      onTap: () async {
        await Navigator.push(
          context,
          isIOS
              ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: heroTag))
              : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: heroTag)),
        );
        _fetchFavorites();
      },
      child: Card(
        elevation: 0,
        color: isDark ? AppColors.darkSurface : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  coverUrl != null
                      ? Hero(
                          tag: heroTag,
                          child: Image.network(
                            coverUrl,
                            headers: imageHeaders,
                            fit: BoxFit.cover,
                            errorBuilder: (context, err, stack) => Container(
                              color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                              child: const Icon(LucideIcons.disc, size: 48),
                            ),
                          ),
                        )
                      : Container(
                          color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                          child: const Icon(LucideIcons.disc, size: 48),
                        ),
                  
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: () => _toggleFavorite(listingId),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.65),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24, width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isFavorited ? Icons.favorite : Icons.favorite_border,
                              color: isFavorited ? Colors.redAccent : Colors.white,
                              size: 14,
                            ),
                            if (favoriteCount > 0) ...[
                              const SizedBox(width: 4),
                              Text(
                                '$favoriteCount',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ]
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        Text(
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        _buildMicroBadge(mediaType, isDark, primary: false),
                        _buildMicroBadge(grade, isDark, primary: true),
                        if (gradingMethod == 'Visual Grade Only' || (gradingMethod == 'Play-Tested' && doesSkip == null))
                          _buildMicroBadge(gradingMethod == 'Play-Tested' ? 'Play-Tested' : 'Visual Grade', isDark, primary: false),
                        if (doesSkip != null)
                          _buildMicroBadge(doesSkip ? 'Skips' : 'No Skips', isDark, color: doesSkip ? Colors.redAccent : Colors.green),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '₱${price.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '@$sellerName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 9, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMicroBadge(String text, bool isDark, {bool primary = false, Color? color}) {
    final bgColor = primary 
      ? (isDark ? AppColors.darkPrimary.withOpacity(0.15) : AppColors.primary.withOpacity(0.1))
      : (isDark ? Colors.white10 : Colors.black.withOpacity(0.05));
    final textColor = color ?? (primary 
      ? (isDark ? AppColors.darkPrimary : AppColors.primary)
      : (isDark ? Colors.grey.shade300 : Colors.grey.shade800));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
        border: primary ? Border.all(color: textColor.withOpacity(0.5), width: 0.5) : null,
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: textColor),
      ),
    );
  }

  Widget _buildSkeletonCard(bool isDark) {
    return Card(
      elevation: 0,
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              color: Colors.white,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 16, width: 120, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8))),
                const SizedBox(height: 6),
                Container(height: 12, width: 80, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
