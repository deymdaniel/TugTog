import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'checkout_screen.dart';

class ListingDetailScreen extends StatefulWidget {
  final Map<String, dynamic> listing;

  const ListingDetailScreen({super.key, required this.listing});

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  bool _isFavorited = false;
  bool _isLoadingFav = false;

  @override
  void initState() {
    super.initState();
    _checkIfFavorited();
  }

  Future<void> _checkIfFavorited() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() => _isLoadingFav = true);
    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('favorites')
          .select('id')
          .eq('user_id', user.id)
          .eq('listing_id', widget.listing['id'])
          .maybeSingle();

      if (mounted) {
        setState(() {
          _isFavorited = response != null;
          _isLoadingFav = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingFav = false);
    }
  }

  Future<void> _toggleFavorite() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to favorite listings.')),
      );
      return;
    }

    final client = SupabaseService.instance.client;
    final nextState = !_isFavorited;

    setState(() => _isFavorited = nextState);

    try {
      if (nextState) {
        await client.from('favorites').insert({
          'user_id': user.id,
          'listing_id': widget.listing['id'],
        });
      } else {
        await client
            .from('favorites')
            .delete()
            .eq('user_id', user.id)
            .eq('listing_id', widget.listing['id']);
      }
    } catch (e) {
      setState(() => _isFavorited = !nextState);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update favorite: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    final double price = (widget.listing['price_cents'] as int) / 100;
    final coverUrl = widget.listing['cover_art_url'] as String?;
    final title = widget.listing['title'] as String? ?? 'Unknown Title';
    final artist = widget.listing['artist'] as String? ?? 'Unknown Artist';
    final mediaType = widget.listing['media_type'] as String? ?? 'CD';
    final grade = widget.listing['condition_grade'] as String? ?? 'VG+';
    final method = widget.listing['grading_method'] as String? ?? 'Visual Grade Only';
    final genres = List<String>.from(widget.listing['genre'] ?? []);
    final year = widget.listing['release_year'] as int?;

    // Discogs token/headers setup for authenticated network images
    const discogsToken = String.fromEnvironment('DISCOGS_TOKEN');
    final Map<String, String> imageHeaders = {
      if (discogsToken.isNotEmpty) 'Authorization': 'Discogs token=$discogsToken',
      'User-Agent': 'TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('ALBUM DETAILS'),
        actions: [
          _isLoadingFav
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : IconButton(
                  icon: Icon(
                    _isFavorited ? Icons.favorite : Icons.favorite_border,
                    color: _isFavorited ? Colors.redAccent : null,
                  ),
                  onPressed: _toggleFavorite,
                ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Image Card
            Hero(
              tag: 'cover_${widget.listing['id']}',
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Container(
                  height: 320,
                  color: isDark ? Colors.black26 : Colors.grey.shade100,
                  child: coverUrl != null
                      ? Image.network(
                          coverUrl,
                          headers: imageHeaders,
                          fit: BoxFit.cover,
                          errorBuilder: (context, err, stack) => const Icon(LucideIcons.disc, size: 90),
                        )
                      : const Icon(LucideIcons.disc, size: 90),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Title & Artist
            Text(
              title,
              style: theme.textTheme.headlineMedium,
            ),
            Text(
              artist,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkSecondary : AppColors.secondary,
              ),
            ),
            const SizedBox(height: 12),

            // Metadata Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildMetadataChip(mediaType, isDark),
                if (year != null) _buildMetadataChip('Year: $year', isDark),
                ...genres.map((g) => _buildMetadataChip(g, isDark)),
              ],
            ),
            const SizedBox(height: 20),

            // Condition Grading Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GOLDMINE CONDITION & GRADING',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(LucideIcons.checkCircle, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Grade: $grade',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            Text(
                              'Method: $method',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Price & Buy Button
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('PRICE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                    Text(
                      '₱${price.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      final user = SupabaseService.instance.client.auth.currentUser;
                      if (user == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please sign in or create an account in the Profile tab to purchase.')),
                        );
                        return;
                      }
                      
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CheckoutScreen(listing: widget.listing),
                        ),
                      );
                    },
                    child: const Text('BUY NOW'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetadataChip(String text, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (isDark ? AppColors.darkBorder : AppColors.border).withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}
