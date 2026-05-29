import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'checkout_screen.dart';

class ItemDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> listing;
  final String? heroTag;

  const ItemDetailsScreen({super.key, required this.listing, this.heroTag});

  @override
  State<ItemDetailsScreen> createState() => _ItemDetailsScreenState();
}

class _ItemDetailsScreenState extends State<ItemDetailsScreen> {
  bool _isFavorited = false;
  bool _isLoadingFav = false;
  
  double _averageRating = 0.0;
  int _totalReviews = 0;
  bool _isLoadingSeller = true;
  int _currentImageIndex = 0;
  List<String> _carouselImages = [];

  @override
  void initState() {
    super.initState();
    _checkIfFavorited();
    
    final coverUrl = widget.listing['cover_art_url'] as String?;
    final extraImages = List<String>.from(widget.listing['image_urls'] ?? []);
    if (coverUrl != null && coverUrl.isNotEmpty) _carouselImages.add(coverUrl);
    _carouselImages.addAll(extraImages.where((url) => url.isNotEmpty));
    
    _fetchSellerRating();
  }

  Future<void> _fetchSellerRating() async {
    final sellerId = widget.listing['seller_id'];
    if (sellerId == null) {
      if (mounted) setState(() => _isLoadingSeller = false);
      return;
    }
    
    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('reviews')
          .select('rating')
          .eq('reviewee_id', sellerId);
          
      if (response != null && (response as List).isNotEmpty) {
        final reviews = response as List;
        double sum = 0;
        for (var r in reviews) {
          sum += (r['rating'] as num).toDouble();
        }
        if (mounted) {
          setState(() {
            _totalReviews = reviews.length;
            _averageRating = sum / reviews.length;
            _isLoadingSeller = false;
          });
        }
      } else {
         if (mounted) setState(() => _isLoadingSeller = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingSeller = false);
    }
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
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
            // Hero Image Carousel
            Hero(
              tag: widget.heroTag ?? 'cover_${widget.listing['id']}',
              child: AspectRatio(
                aspectRatio: 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _carouselImages.isEmpty 
                      ? const Icon(LucideIcons.disc, size: 90)
                      : Stack(
                          children: [
                            PageView.builder(
                              itemCount: _carouselImages.length,
                              onPageChanged: (idx) {
                                setState(() => _currentImageIndex = idx);
                              },
                              itemBuilder: (context, index) {
                                return Image.network(
                                  _carouselImages[index],
                                  headers: imageHeaders,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, err, stack) => const Icon(LucideIcons.disc, size: 90),
                                );
                              },
                            ),
                            if (_carouselImages.length > 1)
                              Positioned(
                                bottom: 12,
                                left: 0,
                                right: 0,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(
                                    _carouselImages.length,
                                    (index) => Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 4),
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _currentImageIndex == index
                                            ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                                            : Colors.white.withOpacity(0.5),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.2),
                                            blurRadius: 2,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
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

            // Seller Notes
            if (widget.listing['notes'] != null && widget.listing['notes'].toString().isNotEmpty) ...[
              Text(
                'SELLER NOTES',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.02),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                ),
                child: Text(
                  widget.listing['notes'].toString(),
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Seller Profile Card
            Text(
              'MEET THE SELLER',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: isDark ? Colors.white12 : Colors.black12,
                      backgroundImage: widget.listing['profiles']?['avatar_url'] != null
                          ? NetworkImage(widget.listing['profiles']['avatar_url'])
                          : null,
                      child: widget.listing['profiles']?['avatar_url'] == null
                          ? const Icon(LucideIcons.user, size: 28)
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '@${widget.listing['profiles']?['username'] ?? 'unknown'}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          _isLoadingSeller
                              ? const SizedBox(
                                  height: 14, 
                                  width: 14, 
                                  child: CircularProgressIndicator(strokeWidth: 2)
                                )
                              : Row(
                                  children: [
                                    ...List.generate(5, (index) {
                                      if (index < _averageRating.floor()) {
                                        return const Icon(Icons.star, color: Colors.amber, size: 16);
                                      } else if (index < _averageRating.ceil() && _averageRating % 1 != 0) {
                                        return const Icon(Icons.star_half, color: Colors.amber, size: 16);
                                      } else {
                                        return Icon(Icons.star_border, color: Colors.grey.shade400, size: 16);
                                      }
                                    }),
                                    const SizedBox(width: 8),
                                    Text(
                                      '($_totalReviews)',
                                      style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Follow feature coming soon!')));
                      },
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Follow', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            
            // Discogs Attribution
            Center(
              child: GestureDetector(
                onTap: () async {
                  final url = Uri.parse('https://www.discogs.com');
                  if (await canLaunchUrl(url)) {
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  }
                },
                child: RichText(
                  text: TextSpan(
                    text: 'Data provided by ',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                    children: [
                      TextSpan(
                        text: 'Discogs',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),

          ],
        ),
      ),
    ),
    // Sticky Bottom Bar
    Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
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
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('BUY NOW', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Messaging feature coming soon!')),
                  );
                },
                padding: const EdgeInsets.all(16),
                icon: const Icon(LucideIcons.messageCircle),
              ),
            ),
          ],
        ),
      ),
    ),
  ],
),
    );
  }

  Widget _buildMetadataChip(String text, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.white12 : Colors.black.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}
