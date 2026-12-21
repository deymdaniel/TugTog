import 'dart:async';
// ignore: deprecated_member_use
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/shared/widgets/empty_state_view.dart';
import 'package:tugtog/shared/widgets/listing_card.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';
import 'package:tugtog/shared/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';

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
            _fetchFavorites();
          }
        });
    _fetchFavorites();
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    super.dispose();
  }

  Future<void> _fetchFavorites() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _favoriteListings = [];
          _favoritedIds = {};
          _errorMessage = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _errorMessage = null;
        if (_favoriteListings.isEmpty) {
          _isLoading = true;
        }
      });
    }

    try {
      final client = SupabaseService.instance.client;
      // Fetch favorites joined with listings and seller profiles
      final response = await client
          .from('favorites')
          .select(
            'listing_id, listings(*, profiles:seller_id(username, avatar_url, last_seen_at))',
          )
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _favoriteListings = [];
          _favoritedIds = {};
          _errorMessage = null;

          for (final item in response) {
            final listing = item['listings'] as Map<String, dynamic>?;
            if (listing != null && listing['is_sold'] == false) {
              // Don't show sold items in likes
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
    if (user == null) {
      AuthBottomSheet.show(
        context,
        onSuccess: () {
          _fetchFavorites();
        },
      );
      return;
    }

    final isCurrentlyFavorited = _favoritedIds.contains(listingId);
    final client = SupabaseService.instance.client;

    // Optimistic UI Update
    setState(() {
      if (isCurrentlyFavorited) {
        _favoritedIds.remove(listingId);
        for (var l in _favoriteListings) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
        }
      } else {
        _favoritedIds.add(listingId);
        for (var l in _favoriteListings) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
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
              if (l['id'] == listingId) {
                l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
              }
            }
          } else {
            _favoritedIds.remove(listingId);
            for (var l in _favoriteListings) {
              if (l['id'] == listingId) {
                l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
              }
            }
          }
        });
        AppSnackBar.show(
          context,
          message: 'Failed to update favorite',
          isError: true,
        );
      }
    }
  }

  int _gridCrossAxisCount(double width) => width >= 900
      ? 4
      : width >= 600
      ? 3
      : 2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final user = SupabaseService.instance.client.auth.currentUser;
    final gridColumns = _gridCrossAxisCount(MediaQuery.sizeOf(context).width);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    Widget bodyWidget;
    if (user == null) {
      bodyWidget = Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: EmptyStateView(
            title: 'Sign In Required',
            message:
                'Create an account to save your favorite listings and start your collection.',
            icon: LucideIcons.heart,
            buttonText: 'Log In',
            onButtonPressed: () {
              AuthBottomSheet.show(
                context,
                onSuccess: () {
                  _fetchFavorites();
                },
              );
            },
          ),
        ),
      );
    } else if (_isLoading) {
      bodyWidget = const Center(child: CircularProgressIndicator());
    } else if (_errorMessage != null) {
      bodyWidget = Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: EmptyStateView(
            icon: LucideIcons.alertCircle,
            title: 'Could not load likes',
            message: _errorMessage!,
            buttonText: 'Try Again',
            onButtonPressed: _fetchFavorites,
          ),
        ),
      );
    } else if (_favoriteListings.isEmpty) {
      bodyWidget = const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: EmptyStateView(
            title: 'No likes yet',
            message: 'Heart items you love to save them here.',
            icon: LucideIcons.heartOff,
          ),
        ),
      );
    } else {
      bodyWidget = RefreshIndicator(
        onRefresh: () {
          HapticsHelper.medium();
          return _fetchFavorites();
        },
        child: GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16)
              .copyWith(bottom: BottomPadding.of(context)),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: gridColumns,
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

            final card = ListingCard(
              listing: l,
              heroTag: 'like_${l['id']}',
              isFavorited: isFavorited,
              favoriteCount: favoriteCount,
              onTap: () async {
                await Navigator.pushNamed<void>(
                  context,
                  AppRoutes.itemDetails,
                  arguments: ItemDetailsRouteArgs(
                    listing: l,
                    heroTag: 'like_${l['id']}',
                  ),
                );
                // Refresh when coming back in case they unliked from details screen
                _fetchFavorites();
              },
              onFavoriteTap: () => _toggleFavorite(listingId),
            );
            if (disableAnimations) return card;
            return card.animate().fadeIn(duration: 200.ms).slideY(begin: 0.1);
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Likes',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: bodyWidget,
    );
  }
}
