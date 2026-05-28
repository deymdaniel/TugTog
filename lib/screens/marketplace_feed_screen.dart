import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'listing_detail_screen.dart';

class MarketplaceFeedScreen extends StatefulWidget {
  const MarketplaceFeedScreen({super.key});

  @override
  State<MarketplaceFeedScreen> createState() => _MarketplaceFeedScreenState();
}

class _MarketplaceFeedScreenState extends State<MarketplaceFeedScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedMediaType = 'All'; // 'All', 'CD', 'Vinyl'
  List<Map<String, dynamic>> _listings = [];
  List<Map<String, dynamic>> _staffPicks = [];
  Set<String> _favoritedIds = {};
  String? _selectedGenre;
  final List<String> _genres = const [
    'Rock', 'Electronic', 'Pop', 'Jazz', 'Funk / Soul', 'Hip Hop', 'Classical', 'Reggae', 'Blues'
  ];
  bool _isLoading = true;
  bool _isFeedsLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchListings();
  }

  @override
  void dispose() {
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

  Future<void> _fetchFeeds() async {
    if (!mounted) return;
    setState(() => _isFeedsLoading = true);
    try {
      final client = SupabaseService.instance.client;
      final staffResponse = await client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url)')
          .eq('is_sold', false)
          .eq('is_staff_pick', true)
          .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}')
          .order('created_at', ascending: false)
          .limit(10);
      
      if (mounted) {
        setState(() {
          _staffPicks = List<Map<String, dynamic>>.from(staffResponse);
          _isFeedsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isFeedsLoading = false);
      }
    }
  }

  Future<void> _fetchListings() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;
      
      // Fetch only unsold and unlocked listings (using UTC timestamp checking)
      var query = client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url)')
          .eq('is_sold', false)
          .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}');

      if (_selectedMediaType != 'All') {
        query = query.eq('media_type', _selectedMediaType);
      }

      final response = await query.order('created_at', ascending: false);
      
      await _fetchFavorites();
      await _fetchFeeds();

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

  List<Map<String, dynamic>> get _filteredListings {
    var list = _listings;
    if (_selectedGenre != null) {
      list = list.where((l) {
        final genres = List<String>.from(l['genre'] ?? []);
        return genres.contains(_selectedGenre);
      }).toList();
    }

    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return list;

    return list.where((l) {
      final title = (l['title'] as String? ?? '').toLowerCase();
      final artist = (l['artist'] as String? ?? '').toLowerCase();
      return title.contains(query) || artist.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = !kIsWeb && Platform.isIOS;
    final showHomepage = _searchController.text.isEmpty && _selectedGenre == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DISCOVER MEDIA'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.refreshCw, size: 20),
            onPressed: _fetchListings,
          ),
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
                  onChanged: (val) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search title or artist...',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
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
                              _fetchListings();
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
                                  _fetchListings();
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
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Main Feed Grid / Loading / Error / Homepage
          Expanded(
            child: _isLoading || _isFeedsLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text(_errorMessage!, textAlign: TextAlign.center),
                        ),
                      )
                    : showHomepage
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(0, 8, 0, 110),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Browse by Genre (horizontal scrolling chips/cards)
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(
                                    children: [
                                      Icon(LucideIcons.tag, size: 20, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'BROWSE BY GENRE',
                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 48,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    itemCount: _genres.length,
                                    itemBuilder: (context, index) {
                                      final genre = _genres[index];
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4),
                                        child: ActionChip(
                                          label: Text(genre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                          backgroundColor: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                                          onPressed: () {
                                            setState(() {
                                              _selectedGenre = genre;
                                            });
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // Staff Picks (horizontal feed)
                                if (_staffPicks.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Row(
                                      children: [
                                        const Icon(LucideIcons.star, size: 20, color: Colors.amber),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'STAFF PICKS',
                                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    height: 250,
                                    child: ListView.builder(
                                      scrollDirection: Axis.horizontal,
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      itemCount: _staffPicks.length,
                                      itemBuilder: (context, index) {
                                        final l = _staffPicks[index];
                                        return Container(
                                          width: 170,
                                          margin: const EdgeInsets.symmetric(horizontal: 4),
                                          child: _buildListingCard(l, isDark, isIOS),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                ],

                                // Just Dropped (horizontal feed)
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(
                                    children: [
                                      Icon(LucideIcons.disc, size: 20, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'JUST DROPPED',
                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _listings.isEmpty
                                    ? const Padding(
                                        padding: EdgeInsets.all(16.0),
                                        child: Text('No new drops yet.'),
                                      )
                                    : SizedBox(
                                        height: 250,
                                        child: ListView.builder(
                                          scrollDirection: Axis.horizontal,
                                          padding: const EdgeInsets.symmetric(horizontal: 12),
                                          itemCount: _listings.length > 10 ? 10 : _listings.length,
                                          itemBuilder: (context, index) {
                                            final l = _listings[index];
                                            return Container(
                                              width: 170,
                                              margin: const EdgeInsets.symmetric(horizontal: 4),
                                              child: _buildListingCard(l, isDark, isIOS),
                                            );
                                          },
                                        ),
                                      ),
                              ],
                            ),
                          )
                        : _filteredListings.isEmpty
                            ? const Center(child: Text('No albums matching filters.'))
                            : GridView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 110), // Padding to clear floating nav bar
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 0.68,
                                ),
                                itemCount: _filteredListings.length,
                                itemBuilder: (context, index) {
                                  final listing = _filteredListings[index];
                                  return _buildListingCard(listing, isDark, isIOS);
                                },
                              ),
          ),
        ],
      ),
    );
  }

  Widget _buildListingCard(Map<String, dynamic> l, bool isDark, bool isIOS) {
    final double price = (l['price_cents'] as int) / 100;
    final coverUrl = l['cover_art_url'] as String?;
    final title = l['title'] as String? ?? '';
    final artist = l['artist'] as String? ?? '';
    final mediaType = l['media_type'] as String? ?? 'CD';
    final grade = l['condition_grade'] as String? ?? 'VG+';
    final profiles = l['profiles'] as Map?;
    final sellerName = profiles != null ? (profiles['username'] as String? ?? 'seller') : 'seller';
    final listingId = l['id'] as String;
    final isFavorited = _favoritedIds.contains(listingId);

    // Discogs token/headers setup for authenticated network images
    const discogsToken = String.fromEnvironment('DISCOGS_TOKEN');
    final Map<String, String> imageHeaders = {
      if (discogsToken.isNotEmpty) 'Authorization': 'Discogs token=$discogsToken',
      'User-Agent': 'TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)',
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.push(
            context,
            isIOS
                ? CupertinoPageRoute(builder: (context) => ListingDetailScreen(listing: l))
                : MaterialPageRoute(builder: (context) => ListingDetailScreen(listing: l)),
          );
          _fetchFavorites();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cover Image with Favorite Button
            Expanded(
              child: Container(
                color: isDark ? Colors.black26 : Colors.grey.shade100,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    coverUrl != null
                        ? Hero(
                            tag: 'cover_${l['id']}',
                            child: Image.network(
                              coverUrl,
                              headers: imageHeaders,
                              fit: BoxFit.cover,
                              errorBuilder: (context, err, stack) => const Icon(LucideIcons.disc, size: 48),
                            ),
                          )
                        : const Icon(LucideIcons.disc, size: 48),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            isFavorited ? Icons.favorite : Icons.favorite_border,
                            color: isFavorited ? Colors.redAccent : Colors.white,
                            size: 18,
                          ),
                          onPressed: () => _toggleFavorite(listingId),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Text Details
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  
                  // Media Type + Condition Badges
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          mediaType,
                          style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            fontSize: 8, 
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  
                  // Price and Seller details
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '₱${price.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: isDark ? AppColors.darkPrimary : AppColors.primary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '@$sellerName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(fontSize: 8, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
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
}
