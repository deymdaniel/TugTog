import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/item_details_screen.dart';
import 'package:tugtog/widgets/empty_state_view.dart';
import 'package:tugtog/widgets/listing_card.dart';
import 'package:tugtog/widgets/app_snackbar.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _favoriteListings = [];
  Set<String> _favoritedIds = {};

  @override
  void initState() {
    super.initState();
    _fetchFavorites();
  }

  Future<void> _fetchFavorites() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Not logged in';
        });
      }
      return;
    }

    try {
      final client = SupabaseService.instance.client;
      // Fetch favorites joined with listings and seller profiles
      final response = await client
          .from('favorites')
          .select('listing_id, listings(*, profiles:seller_id(username, avatar_url))')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _favoriteListings = [];
          _favoritedIds = {};
          
          for (final item in response) {
            final listing = item['listings'] as Map<String, dynamic>?;
            if (listing != null && listing['is_sold'] == false) { // Don't show sold items in likes
              _favoriteListings.add(listing);
              _favoritedIds.add(listing['id'].toString());
            }
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load favorites';
        });
      }
    }
  }

  Future<void> _toggleFavorite(String listingId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    final isCurrentlyFavorited = _favoritedIds.contains(listingId);
    final client = SupabaseService.instance.client;

    // Optimistic UI Update
    setState(() {
      if (isCurrentlyFavorited) {
        _favoritedIds.remove(listingId);
        for (var l in _favoriteListings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
        }
      } else {
        _favoritedIds.add(listingId);
        for (var l in _favoriteListings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
        }
      }
    });

    try {
      if (isCurrentlyFavorited) {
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
      // Revert optimistic update on failure
      if (mounted) {
        setState(() {
          if (isCurrentlyFavorited) {
            _favoritedIds.add(listingId);
            for (var l in _favoriteListings) {
              if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
            }
          } else {
            _favoritedIds.remove(listingId);
            for (var l in _favoriteListings) {
              if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
            }
          }
        });
        AppSnackBar.show(context, message: 'Failed to update favorite', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = !kIsWeb && Platform.isIOS;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Likes',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(child: Text(_errorMessage!))
              : _favoriteListings.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24.0),
                        child: EmptyStateView(
                          title: 'No likes yet',
                          message: 'Heart items you love to save them here.',
                          icon: LucideIcons.heartOff,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetchFavorites,
                      child: GridView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.62,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemCount: _favoriteListings.length,
                        itemBuilder: (context, index) {
                          final l = _favoriteListings[index];
                          final listingId = l['id'] as String;
                          final isFavorited = _favoritedIds.contains(listingId);
                          
                          int favoriteCount = l['favorite_count'] as int? ?? 0;

                          return ListingCard(
                            listing: l,
                            heroTag: 'like_${l['id']}',
                            isFavorited: isFavorited,
                            favoriteCount: favoriteCount,
                            onTap: () async {
                              await Navigator.push(
                                context,
                                isIOS
                                    ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: 'like_${l['id']}'))
                                    : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: 'like_${l['id']}')),
                              );
                              // Refresh when coming back in case they unliked from details screen
                              _fetchFavorites();
                            },
                            onFavoriteTap: () => _toggleFavorite(listingId),
                          ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.1);
                        },
                      ),
                    ),
    );
  }
}
