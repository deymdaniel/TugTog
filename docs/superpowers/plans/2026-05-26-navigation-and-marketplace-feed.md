# Marketplace Feed & Navigation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Create a unified platform-adaptive floating frosted-glass navigation layout housing a Browse feed, Scan/List flow, and Profile login/signup interface.

**Architecture:** We use a floating container overlayed on an `IndexedStack` to preserve tab states. Views adapt to Platform.isIOS (using CupertinoSegmentedControl and slide page transitions) and Platform.isAndroid (using Material chips and standard route zoom/fade). All icon components will use unified Lucide stroke icon sets.

**Tech Stack:** Flutter, Supabase, Lucide Icons, BackdropFilter, Path/Platform check.

---

## User Review Required

> [!IMPORTANT]
> - We will add `lucide_icons` as a project dependency to provide high-quality stroke icons across both OS layouts.
> - `MainNavigationScreen` uses `IndexedStack` to ensure `ScanListingScreen` remains loaded in memory. Tapping between tabs will not trigger scanner camera re-initialization lag.

---

## Proposed Changes

### TugTog App

#### [MODIFY] [pubspec.yaml](file:///Users/danielbiacan/Desktop/TugTog/pubspec.yaml)
Add `lucide_icons` dependency.

#### [MODIFY] [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart)
Set initial home screen to `MainNavigationScreen`.

#### [NEW] [main_navigation_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/main_navigation_screen.dart)
Floating frosted glass bottom navigation bar housing feed, scanner, and profile.

#### [NEW] [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart)
Marketplace grid displaying listed CDs/Vinyls with search and media type segment filters.

#### [NEW] [listing_detail_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_detail_screen.dart)
Detail viewer for listings with condition info and purchase triggers.

#### [NEW] [profile_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/profile_screen.dart)
Tab for user profiles, featuring a premium authentication form (for logged-out users) and profile details with order lists (for logged-in users).

---

### Task 1: Add Lucide Icons Dependency
**Files:**
- Modify: [pubspec.yaml](file:///Users/danielbiacan/Desktop/TugTog/pubspec.yaml)

- [ ] **Step 1.1: Add `lucide_icons` under dependencies**
Add `lucide_icons: ^0.320.0` inside `pubspec.yaml` around line 43.
```yaml
  lucide_icons: ^0.320.0
```

- [ ] **Step 1.2: Run pub get to download dependency**
Run: `flutter pub get`

- [ ] **Step 1.3: Commit task**
`git commit -am "feat: add lucide_icons dependency"`

---

### Task 2: Build Floating Frosted-Glass Navigation Shell
**Files:**
- Create: [main_navigation_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/main_navigation_screen.dart)

- [ ] **Step 2.1: Write `MainNavigationScreen` with Page/Tab state**
Implement `MainNavigationScreen` using `IndexedStack` to keep `ScanListingScreen`, `MarketplaceFeedScreen`, and `ProfileScreen` resident. Implement the floating glass navigation bar bar at the bottom using `BackdropFilter` and `ClipRRect`.
Use Lucide icons: `LucideIcons.music` (Browse), `LucideIcons.scanLine` (Scan), and `LucideIcons.user` (Profile).
Code:
```dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'marketplace_feed_screen.dart';
import 'scan_listing_screen.dart';
import 'profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    MarketplaceFeedScreen(),
    ScanListingScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // IndexedStack preserves state of tabs (especially scanner camera)
          IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),
          
          // Floating Frosted Glass Bottom Navigation Bar
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  height: 72,
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withOpacity(0.65),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: (isDark ? AppColors.darkBorder : AppColors.border).withOpacity(0.4),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildNavItem(0, LucideIcons.music, 'Browse', isDark),
                      _buildNavItem(1, LucideIcons.scanLine, 'Scan/List', isDark),
                      _buildNavItem(2, LucideIcons.user, 'Profile', isDark),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, bool isDark) {
    final isSelected = _currentIndex == index;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final inactiveColor = isDark ? AppColors.darkTextSecondary.withOpacity(0.6) : AppColors.textSecondary.withOpacity(0.6);

    return InkWell(
      onTap: () => setState(() => _currentIndex = index),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected 
              ? (isDark ? AppColors.darkPrimary : AppColors.primary).withOpacity(0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? activeColor : inactiveColor,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 2.2: Commit task**
`git commit -am "feat: create MainNavigationScreen with frosted floating nav bar"`

---

### Task 3: Build Marketplace Feed & Details Screens
**Files:**
- Create: [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart)
- Create: [listing_detail_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_detail_screen.dart)

- [ ] **Step 3.1: Implement `MarketplaceFeedScreen` with search/filtering**
Create `MarketplaceFeedScreen` displaying listings fetched from Supabase. Join `seller_id` on the `profiles` table to render the username.
Add the sliding segmented control for iOS and standard chips for Android.
Code to use:
```dart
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
```

- [ ] **Step 3.2: Implement `ListingDetailScreen` layout and buttons**
Implement `ListingDetailScreen` to show a large hero image, detail metadata, and Unified Condition Grading info.
Code to use:
```dart
import 'package:flutter/cupertino.dart';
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
```

- [ ] **Step 3.3: Commit task**
`git commit -am "feat: implement MarketplaceFeedScreen and ListingDetailScreen"`

---

### Task 4: Build Profile & Authentication Tab Screen
**Files:**
- Create: [profile_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/profile_screen.dart)

- [ ] **Step 4.1: Implement Profile tab with login and registration forms**
Implement `ProfileScreen`. Detect if a Supabase user is logged in.
If not, show a clean, modern form (Email, Password, Username fields) that handles signup/login via Supabase Auth.
Code:
```dart
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();

  bool _isSignUp = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _handleAuth() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;
      if (_isSignUp) {
        // Sign Up
        await client.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
          data: {
            'username': _usernameController.text.trim(),
          },
        );
      } else {
        // Login
        await client.auth.signInWithPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      }
      
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _signOut() async {
    try {
      await SupabaseService.instance.client.auth.signOut();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final client = SupabaseService.instance.client;
    final user = client.auth.currentUser;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (user != null) {
      final String email = user.email ?? '';
      final metadata = user.userMetadata ?? {};
      final String username = metadata['username'] as String? ?? 'Collector';

      return Scaffold(
        appBar: AppBar(
          title: const Text('MY PROFILE'),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // User info card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                        child: Text(
                          username.substring(0, 1).toUpperCase(),
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              username,
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(
                              email,
                              style: TextStyle(fontSize: 12, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              
              // Placeholder active orders
              Text(
                'ACTIVE ORDERS',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Text(
                    'No active orders found.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const Spacer(),
              
              OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(LucideIcons.logOut),
                label: const Text('LOG OUT'),
              ),
              const SizedBox(height: 100), // Clears the floating navigation bar
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isSignUp ? 'CREATE ACCOUNT' : 'WELCOME BACK'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isSignUp ? 'Join TugTog community' : 'Sign in to buy and sell media',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  
                  // Username Field (Only on Sign Up)
                  if (_isSignUp) ...[
                    TextFormField(
                      controller: _usernameController,
                      decoration: const InputDecoration(
                        labelText: 'USERNAME',
                        prefixIcon: Icon(LucideIcons.user, size: 18),
                      ),
                      validator: (val) => val == null || val.trim().length < 3 
                          ? 'Username must be at least 3 characters' 
                          : null,
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Email Field
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'EMAIL ADDRESS',
                      prefixIcon: Icon(LucideIcons.mail, size: 18),
                    ),
                    validator: (val) => val == null || !val.contains('@') 
                        ? 'Enter a valid email address' 
                        : null,
                  ),
                  const SizedBox(height: 16),

                  // Password Field
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'PASSWORD',
                      prefixIcon: Icon(LucideIcons.lock, size: 18),
                    ),
                    validator: (val) => val == null || val.length < 6 
                        ? 'Password must be at least 6 characters' 
                        : null,
                  ),
                  const SizedBox(height: 20),

                  // Error Message
                  if (_errorMessage != null) ...[
                    Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Actions
                  ElevatedButton(
                    onPressed: _isLoading ? null : _handleAuth,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(_isSignUp ? 'SIGN UP' : 'SIGN IN'),
                  ),
                  const SizedBox(height: 16),

                  // Switch between Login and Sign Up
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isSignUp = !_isSignUp;
                        _errorMessage = null;
                      });
                    },
                    child: Text(
                      _isSignUp 
                          ? 'Already have an account? Sign In' 
                          : "Don't have an account? Sign Up",
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4.2: Commit task**
`git commit -am "feat: implement ProfileScreen authentication flow"`

---

### Task 5: Integrate Navigation Shell into App Entry
**Files:**
- Modify: [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart)

- [ ] **Step 5.1: Replace starting home screen with `MainNavigationScreen`**
Update `main.dart` to import `package:tugtog/screens/main_navigation_screen.dart` and set `home: const MainNavigationScreen()`.
```dart
import 'package:tugtog/screens/main_navigation_screen.dart';
...
      themeMode: ThemeMode.system, // Adapt to OS configuration
      home: const MainNavigationScreen(),
```

- [ ] **Step 5.2: Verify compiling and run unit/widget tests**
Ensure existing and widget tests pass.
Run: `flutter test`

- [ ] **Step 5.3: Commit task**
`git commit -am "feat: switch initial route to MainNavigationScreen"`

---

## Verification Plan

### Automated Tests
- Run `flutter test` to ensure no widget test or service test is broken by routing updates.

### Manual Verification
1. Run `flutter run` on target simulator/device.
2. Confirm the bottom navigation bar is **floating** above the screen content, displaying a frosted glass effect with the items (`Browse`, `Scan/List`, `Profile`).
3. Tap on `Scan/List` tab and trigger a mock barcode lookup. Verify that navigation switching preserves the scanning state.
4. Tap `Profile`, try registering a new account. Verify registration is successful, RLS triggers update profiles correctly, and Profile tab updates to show the logged-in username.
5. In `Browse` tab, confirm that the CD listed from step 3.4 appears on the Discover Feed. Tap listing card, verify transition to `ListingDetailScreen`.
