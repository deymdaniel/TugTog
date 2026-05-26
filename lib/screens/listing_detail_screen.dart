import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/theme/app_theme.dart';

class ListingDetailScreen extends StatelessWidget {
  final Map<String, dynamic> listing;

  const ListingDetailScreen({super.key, required this.listing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    final double price = (listing['price_cents'] as int) / 100;
    final coverUrl = listing['cover_art_url'] as String?;
    final title = listing['title'] as String? ?? 'Unknown Title';
    final artist = listing['artist'] as String? ?? 'Unknown Artist';
    final mediaType = listing['media_type'] as String? ?? 'CD';
    final grade = listing['condition_grade'] as String? ?? 'VG+';
    final method = listing['grading_method'] as String? ?? 'Visual Grade Only';
    final genres = List<String>.from(listing['genre'] ?? []);
    final year = listing['release_year'] as int?;

    // Discogs token/headers setup for authenticated network images
    const discogsToken = String.fromEnvironment('DISCOGS_TOKEN');
    final Map<String, String> imageHeaders = {
      if (discogsToken.isNotEmpty) 'Authorization': 'Discogs token=$discogsToken',
      'User-Agent': 'TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('ALBUM DETAILS'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Image Card
            Hero(
              tag: 'cover_${listing['id']}',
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
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Checkout is currently locked. Buy flow coming soon!')),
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
