import re

with open('lib/screens/marketplace_feed_screen.dart', 'r') as f:
    content = f.read()

new_method = """  Widget _buildListingCard(Map<String, dynamic> l, bool isDark, bool isIOS) {
    final double price = (l['price_cents'] as int) / 100;
    final coverUrl = l['cover_art_url'] as String?;
    final title = l['title'] as String? ?? '';
    final artist = l['artist'] as String? ?? '';
    final mediaType = l['media_type'] as String? ?? 'CD';
    final grade = l['condition_grade'] as String? ?? 'VG+';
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

    const discogsToken = String.fromEnvironment('DISCOGS_TOKEN');
    final Map<String, String> imageHeaders = {
      if (discogsToken.isNotEmpty) 'Authorization': 'Discogs token=$discogsToken',
      'User-Agent': 'TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)',
    };

    return Card(
      elevation: 0,
      color: isDark ? AppColors.surface : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
      ),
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
            Expanded(
              flex: 5,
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
            
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                    
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        _buildMicroBadge(mediaType, isDark, primary: false),
                        _buildMicroBadge(grade, isDark, primary: true),
                        if (gradingMethod != null)
                          _buildMicroBadge(gradingMethod == 'Play-Tested' ? 'Play-Tested' : 'Visual', isDark, primary: false),
                        if (doesSkip != null)
                          _buildMicroBadge(doesSkip ? 'Skips' : 'No Skips', isDark, color: doesSkip ? Colors.redAccent : Colors.green),
                      ],
                    ),
                    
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
}
"""

match = re.search(r'  Widget _buildListingCard.*?^\}', content, re.DOTALL | re.MULTILINE)
if match:
    new_content = content[:match.start()] + new_method
    with open('lib/screens/marketplace_feed_screen.dart', 'w') as f:
        f.write(new_content)
    print("Successfully replaced _buildListingCard")
else:
    print("Could not find _buildListingCard")
