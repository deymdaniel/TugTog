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
  bool _isLoading = true;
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

  Future<void> _fetchListings() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;
      
      // Fetch only unsold listings and perform inner join on profiles table
      var query = client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url)')
          .eq('is_sold', false);

      if (_selectedMediaType != 'All') {
        query = query.eq('media_type', _selectedMediaType);
      }

      final response = await query.order('created_at', ascending: false);
      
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
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _listings;

    return _listings.where((l) {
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
              ],
            ),
          ),

          // Main Feed Grid / Loading / Error
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text(_errorMessage!, textAlign: TextAlign.center),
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

    // Discogs token/headers setup for authenticated network images
    const discogsToken = String.fromEnvironment('DISCOGS_TOKEN');
    final Map<String, String> imageHeaders = {
      if (discogsToken.isNotEmpty) 'Authorization': 'Discogs token=$discogsToken',
      'User-Agent': 'TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)',
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            isIOS
                ? CupertinoPageRoute(builder: (context) => ListingDetailScreen(listing: l))
                : MaterialPageRoute(builder: (context) => ListingDetailScreen(listing: l)),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cover Image
            Expanded(
              child: Container(
                color: isDark ? Colors.black26 : Colors.grey.shade100,
                child: coverUrl != null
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
