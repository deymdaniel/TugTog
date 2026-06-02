import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/widgets/interactive_card.dart';
import 'package:tugtog/widgets/listing_card.dart';
import 'package:tugtog/widgets/empty_state_view.dart';
import 'package:tugtog/screens/settings_screen.dart';
import 'package:tugtog/screens/reviews_screen.dart';
import 'package:tugtog/screens/order_status_screen.dart';
import 'package:tugtog/screens/item_details_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

class ProfileScreen extends StatefulWidget {
  final String? userId;
  const ProfileScreen({super.key, this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();

  bool _isSignUp = false;
  bool _isLoadingAuth = false;
  String? _errorMessage;

  Map<String, dynamic> _stats = {
    'avg_rating': 0.0,
    'transactions': 0,
    'likes': 0,
    'followers': 0,
    'following': 0,
  };
  
  int _reviewsCount = 0;
  List<dynamic> _activeListings = [];
  List<dynamic> _soldListings = [];
  List<dynamic> _orderHistory = [];
  Set<String> _favoritedIds = {};
  bool _isLoadingTabs = true;
  bool _hasFetched = false;

  // View states
  String? _targetUsername;
  String? _targetAvatarUrl;
  String? _targetBio;
  bool _isFollowing = false;
  
  late TabController _tabController;

  bool get _isSelf {
    final currentUser = SupabaseService.instance.client.auth.currentUser;
    return widget.userId == null || widget.userId == currentUser?.id;
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _isSelf ? 3 : 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
      }
    });
    _fetchProfileData();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchFavorites() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final response = await SupabaseService.instance.client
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
    } catch (_) {}
  }

  Future<void> _toggleFavorite(String listingId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;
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
      _fetchProfileData();
    } catch (e) {
      if (!isAlreadyFavorited && (e.toString().contains('23505') || e.toString().contains('unique constraint'))) {
        if (mounted) {
          setState(() {
            _favoritedIds.add(listingId);
          });
        }
        _fetchProfileData();
        return;
      }
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
        } else {
          _favoritedIds.remove(listingId);
        }
      });
    }
  }

  Future<void> _fetchProfileData() async {
    final client = SupabaseService.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    final targetUserId = widget.userId ?? user.id;

    if (mounted && !_hasFetched) {
      setState(() {
        _isLoadingTabs = true;
      });
    }

    // Fetch target user profile details
    try {
      final profileRes = await client
          .from('profiles')
          .select('username, avatar_url, bio')
          .eq('id', targetUserId)
          .single();
      if (mounted) {
        setState(() {
          _targetUsername = profileRes['username'] as String?;
          _targetAvatarUrl = profileRes['avatar_url'] as String?;
          _targetBio = profileRes['bio'] as String?;
        });
      }
    } catch (_) {}

    // Check if following target user
    if (!_isSelf) {
      try {
        final followCheck = await client
            .from('follows')
            .select()
            .eq('follower_id', user.id)
            .eq('following_id', targetUserId)
            .maybeSingle();
        if (mounted) {
          setState(() {
            _isFollowing = followCheck != null;
          });
        }
      } catch (_) {}
    }

    int reviewsCount = 0;
    try {
      final reviewsRes = await client
          .from('reviews')
          .select('id')
          .eq('reviewee_id', targetUserId);
      reviewsCount = (reviewsRes as List).length;
    } catch (_) {}

    if (mounted) {
      setState(() {
        _reviewsCount = reviewsCount;
      });
    }

    try {
      // Fetch stats
      final statsResponse = await client.rpc('get_profile_stats', params: {'target_user_id': targetUserId});
      if (mounted && statsResponse != null) {
        setState(() {
          _stats = statsResponse as Map<String, dynamic>;
        });
      }
    } catch (e) {
      // Ignored for stats
    }

    try {
      await _fetchFavorites();

      // Fetch Active Listings
      final activeRes = await client.from('listings')
          .select('*, profiles:seller_id(username, avatar_url), favorites(count)')
          .eq('seller_id', targetUserId)
          .eq('is_sold', false)
          .order('created_at', ascending: false);
          
      // Fetch Sold Listings
      final soldRes = await client.from('listings')
          .select('*, profiles:seller_id(username, avatar_url), favorites(count)')
          .eq('seller_id', targetUserId)
          .eq('is_sold', true)
          .order('created_at', ascending: false);

      // Fetch Order History (where target user is buyer)
      final orderRes = await client.from('orders')
          .select('*, listings(*)')
          .eq('buyer_id', targetUserId)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _activeListings = activeRes as List<dynamic>;
          _soldListings = soldRes as List<dynamic>;
          _orderHistory = orderRes as List<dynamic>;
          _isLoadingTabs = false;
          _hasFetched = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingTabs = false;
          _hasFetched = true;
        });
      }
    }
  }

  Future<void> _toggleFollow() async {
    final client = SupabaseService.instance.client;
    final user = client.auth.currentUser;
    if (user == null || _isSelf) return;

    final targetUserId = widget.userId!;
    final wasFollowing = _isFollowing;

    // Optimistic UI update
    setState(() {
      _isFollowing = !wasFollowing;
      if (wasFollowing) {
        _stats['followers'] = (_stats['followers'] as int? ?? 1) - 1;
      } else {
        _stats['followers'] = (_stats['followers'] as int? ?? 0) + 1;
      }
    });

    try {
      if (wasFollowing) {
        await client
            .from('follows')
            .delete()
            .eq('follower_id', user.id)
            .eq('following_id', targetUserId);
      } else {
        await client.from('follows').insert({
          'follower_id': user.id,
          'following_id': targetUserId,
        });
      }
    } catch (e) {
      // Revert optimistic update on failure
      if (mounted) {
        setState(() {
          _isFollowing = wasFollowing;
          if (wasFollowing) {
            _stats['followers'] = (_stats['followers'] as int? ?? 0) + 1;
          } else {
            _stats['followers'] = (_stats['followers'] as int? ?? 1) - 1;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update follow: $e')),
        );
      }
    }
  }

  Future<void> _handleAuth() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoadingAuth = true;
      _errorMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;
      if (_isSignUp) {
        await client.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
          data: {'username': _usernameController.text.trim()},
        );
      } else {
        await client.auth.signInWithPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      }
      
      if (mounted) {
        setState(() => _isLoadingAuth = false);
        _fetchProfileData();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoadingAuth = false;
        });
      }
    }
  }

  Widget _buildVinylAvatar(String? avatarUrl, String username, bool isDark) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF111111),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          ...List.generate(4, (index) {
            final double size = 84.0 - (index * 12);
            return Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.05 + (index * 0.02)),
                  width: 0.5,
                ),
              ),
            );
          }),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.darkPrimary : AppColors.primary,
              border: Border.all(color: Colors.black, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: ClipOval(
              child: avatarUrl != null && avatarUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: avatarUrl,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => const CircularProgressIndicator(),
                      errorWidget: (context, url, err) => _buildInitialsLabel(username),
                    )
                  : _buildInitialsLabel(username),
            ),
          ),
          Container(
            width: 4,
            height: 4,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInitialsLabel(String username) {
    return Center(
      child: Text(
        username.isNotEmpty ? username.substring(0, 1).toUpperCase() : 'C',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }



  Widget _buildStatusBadge(String status, bool isDark) {
    Color color;
    String label;
    switch (status) {
      case 'pending_payment':
        color = Colors.amber;
        label = 'Pending';
        break;
      case 'paid_escrow':
        color = Colors.teal;
        label = 'Escrow';
        break;
      case 'shipped':
        color = Colors.blue;
        label = 'Shipped';
        break;
      case 'delivered':
        color = Colors.indigo;
        label = 'Delivered';
        break;
      case 'completed':
        color = Colors.green;
        label = 'Completed';
        break;
      case 'disputed':
        color = Colors.red;
        label = 'Disputed';
        break;
      case 'refunded':
        color = Colors.orange;
        label = 'Refunded';
        break;
      default:
        color = Colors.grey;
        label = status.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildFollowButton(bool isDark) {
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    return BouncingButton(
      onPressed: _toggleFollow,
      padding: EdgeInsets.zero,
      borderRadius: 100,
      backgroundColor: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _isFollowing ? (isDark ? Colors.white10 : Colors.black12) : activeColor,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: _isFollowing 
                ? (isDark ? Colors.white24 : Colors.black26) 
                : Colors.transparent,
            width: 1,
          ),
        ),
        child: Text(
          _isFollowing ? 'Following' : 'Follow',
          style: TextStyle(
            color: _isFollowing 
                ? (isDark ? Colors.white70 : Colors.black87) 
                : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final user = SupabaseService.instance.client.auth.currentUser;

    if (user != null) {
      final targetUserId = widget.userId ?? user.id;
      final String username = _targetUsername ?? 'Collector';
      final String bio = _targetBio ?? 'Avid music collector and TugTog member.';
      final String? avatarUrl = _targetAvatarUrl;
      
      final rating = (_stats['avg_rating'] as num?)?.toDouble() ?? 0.0;
      final likes = _stats['likes'] as int? ?? 0;
      final followers = _stats['followers'] as int? ?? 0;
      final following = _stats['following'] as int? ?? 0;

      return Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        appBar: AppBar(
          backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: !_isSelf ? IconButton(
            icon: const Icon(LucideIcons.arrowLeft, size: 24),
            onPressed: () => Navigator.of(context).pop(),
          ) : null,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.user, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 8),
              Text(
                _isSelf ? 'Profile' : '${username.toUpperCase()}\'S PROFILE', 
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
              ),
            ],
          ),
          actions: _isSelf ? [
            IconButton(
              icon: const Icon(LucideIcons.settings, size: 24),
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
              },
            ),
            const SizedBox(width: 8),
          ] : null,
        ),
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _fetchProfileData,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildVinylAvatar(avatarUrl, username, isDark)
                              .animate()
                              .scale(delay: 100.ms, duration: 300.ms, curve: Curves.easeOutBack),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            username,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleLarge?.copyWith(
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: -0.5,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          GestureDetector(
                                            onTap: () {
                                              Navigator.of(context).push(MaterialPageRoute(
                                                builder: (_) => ReviewsScreen(userId: targetUserId, username: username),
                                              ));
                                            },
                                            behavior: HitTestBehavior.opaque,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                _buildStarRating(rating),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '($_reviewsCount reviews)',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: isDark ? AppColors.darkPrimary : AppColors.primary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!_isSelf) ...[
                                      const SizedBox(width: 12),
                                      _buildFollowButton(isDark),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      '$followers',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'followers',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      '$following',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'following',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                      ),
                                    ),
                                    const Spacer(),
                                    Icon(LucideIcons.heart, size: 14, color: Colors.redAccent),
                                    const SizedBox(width: 4),
                                    Text(
                                      '$likes',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'likes',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        bio,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverAppBarDelegate(
                  ProfileTabBar(
                    controller: _tabController,
                    tabs: _isSelf ? const ['Listings', 'Sold', 'Orders'] : const ['Listings', 'Sold'],
                  ),
                ),
              ),
              _buildActiveTabSliver(),
            ],
          ),
        ),
      );
    }

    // Auth screen fallback
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          _isSignUp ? 'CREATE ACCOUNT' : 'WELCOME BACK',
          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
              ),
              color: isDark ? AppColors.darkSurface : Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.disc, 
                        size: 48, 
                        color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      ),
                    ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
                    const SizedBox(height: 24),
                    Text(
                      _isSignUp ? 'Join TugTog community' : 'Sign in to buy and sell media',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (_isSignUp) ...[
                      TextFormField(
                        controller: _usernameController,
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'USERNAME',
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white70 : Colors.black87,
                            fontSize: 13,
                          ),
                          prefixIcon: const Icon(LucideIcons.user, size: 18),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: isDark ? Colors.white30 : Colors.black26),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: isDark ? AppColors.darkPrimary : AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                        validator: (val) => val == null || val.trim().length < 3 ? 'Username must be at least 3 characters' : null,
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'EMAIL ADDRESS',
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white70 : Colors.black87,
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(LucideIcons.mail, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: isDark ? Colors.white30 : Colors.black26),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      validator: (val) => val == null || !val.contains('@') ? 'Enter a valid email address' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'PASSWORD',
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white70 : Colors.black87,
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(LucideIcons.lock, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: isDark ? Colors.white30 : Colors.black26),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      validator: (val) => val == null || val.length < 6 ? 'Password must be at least 6 characters' : null,
                    ),
                    const SizedBox(height: 24),
                    if (_errorMessage != null) ...[
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                    ],
                    BouncingButton(
                      onPressed: _isLoadingAuth ? null : _handleAuth,
                      child: _isLoadingAuth
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text(_isSignUp ? 'SIGN UP' : 'SIGN IN', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _isSignUp = !_isSignUp;
                          _errorMessage = null;
                        });
                      },
                      child: Text(_isSignUp ? 'Already have an account? Sign In' : "Don't have an account? Sign Up"),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ).animate().fadeIn(duration: 200.ms),
    );
  }

  Widget _buildStarRating(double rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        if (index < rating.floor()) {
          return const Icon(Icons.star, color: Colors.amber, size: 10);
        } else if (index < rating && (rating - index) >= 0.5) {
          return const Icon(Icons.star_half, color: Colors.amber, size: 10);
        } else {
          return const Icon(Icons.star_border, color: Colors.amber, size: 10);
        }
      }),
    );
  }

  Widget _buildActiveTabSliver() {
    if (_isLoadingTabs) {
      return const SliverFillRemaining(
        child: Center(child: CircularProgressIndicator()),
      );
    }
    
    final index = _tabController.index;
    if (_isSelf) {
      if (index == 0) return _buildListingsSliver(_activeListings);
      if (index == 1) return _buildListingsSliver(_soldListings);
      return _buildOrdersSliver(_orderHistory);
    } else {
      if (index == 0) return _buildListingsSliver(_activeListings);
      return _buildListingsSliver(_soldListings);
    }
  }

  Widget _buildListingsSliver(List<dynamic> listings) {
    if (listings.isEmpty) {
      return SliverToBoxAdapter(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.45,
          child: const EmptyStateView(
            icon: LucideIcons.disc,
            title: 'No listings here yet',
            message: 'Physical CDs or Vinyl drops will appear in this space.',
          ),
        ),
      );
    }
    
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 100),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.62,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = listings[index];
            final listingId = item['id'] as String;
            final isFavorited = _favoritedIds.contains(listingId);
            
            int favoriteCount = 0;
            final favoritesData = item['favorites'];
            if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
              favoriteCount = favoritesData[0]['count'] as int? ?? 0;
            }
            if (isFavorited && favoriteCount == 0) favoriteCount = 1;

            return ListingCard(
              listing: item,
              heroTag: 'profile_listing_${item['id']}',
              isFavorited: isFavorited,
              favoriteCount: favoriteCount,
              onTap: () async {
                await Navigator.push(
                  context,
                  Theme.of(context).platform == TargetPlatform.iOS
                      ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: item, heroTag: 'profile_listing_${item['id']}'))
                      : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: item, heroTag: 'profile_listing_${item['id']}')),
                );
                _fetchProfileData();
              },
              onFavoriteTap: () => _toggleFavorite(listingId),
            );
          },
          childCount: listings.length,
        ),
      ),
    );
  }

  Widget _buildOrdersSliver(List<dynamic> orders) {
    if (orders.isEmpty) {
      return SliverToBoxAdapter(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.45,
          child: const EmptyStateView(
            icon: LucideIcons.package,
            title: 'No order history',
            message: 'Your ongoing and completed purchases will appear here.',
          ),
        ),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return SliverPadding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 100),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final order = orders[index];
            final total = (order['total_price_cents'] as int) / 100;
            final listingsList = order['listings'] as List?;
            final listing = (listingsList != null && listingsList.isNotEmpty) ? listingsList.first : null;
            
            final String title = listing?['title'] as String? ?? 'Physical Media';
            final String artist = listing?['artist'] as String? ?? 'Various Artists';
            final String? coverUrl = listing?['cover_art_url'] as String?;
            final String mediaType = listing?['media_type'] as String? ?? 'CD';
            final String status = order['status'] as String? ?? 'pending_payment';
            
            final resolvedCover = coverUrl != null ? SupabaseService.instance.getImageUrl(coverUrl) : null;
            final imageHeaders = SupabaseService.instance.authHeaders;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: InteractiveCard(
                onTap: () {
                  Navigator.push(
                    context,
                    Theme.of(context).platform == TargetPlatform.iOS
                        ? CupertinoPageRoute(builder: (_) => OrderStatusScreen(orderId: order['id']))
                        : MaterialPageRoute(builder: (_) => OrderStatusScreen(orderId: order['id'])),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 60,
                          height: 60,
                          color: isDark ? Colors.white10 : Colors.black12,
                          child: resolvedCover != null
                              ? CachedNetworkImage(
                                  imageUrl: resolvedCover,
                                  httpHeaders: imageHeaders,
                                  fit: BoxFit.cover,
                                  errorWidget: (context, url, err) => const Icon(LucideIcons.disc, size: 30),
                                )
                              : const Icon(LucideIcons.disc, size: 30),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            Text(
                              artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                _buildStatusBadge(status, isDark),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    mediaType,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '₱${total.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: isDark ? AppColors.darkPrimary : AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '#${order['id'].toString().substring(0, 6).toUpperCase()}',
                            style: TextStyle(
                              fontSize: 9,
                              color: isDark ? Colors.white30 : Colors.black38,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
          childCount: orders.length,
        ),
      ),
    );
  }
}

class ProfileTabBar extends StatefulWidget {
  final TabController controller;
  final List<String> tabs;

  const ProfileTabBar({super.key, required this.controller, required this.tabs});

  @override
  State<ProfileTabBar> createState() => _ProfileTabBarState();
}

class _ProfileTabBarState extends State<ProfileTabBar> {
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.animation?.addListener(_handleTabChange);
  }

  @override
  void didUpdateWidget(ProfileTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.animation?.removeListener(_handleTabChange);
      widget.controller.animation?.addListener(_handleTabChange);
    }
  }

  @override
  void dispose() {
    widget.controller.animation?.removeListener(_handleTabChange);
    super.dispose();
  }

  void _handleTabChange() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05),
          width: 1.0,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / widget.tabs.length;
          final selectedIndex = widget.controller.index;
          final animationValue = widget.controller.animation?.value ?? selectedIndex.toDouble();

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (_) => setState(() => _isPressed = true),
            onHorizontalDragStart: (_) => setState(() => _isPressed = true),
            onHorizontalDragUpdate: (details) {
              final index = (details.localPosition.dx / itemWidth).floor().clamp(0, widget.tabs.length - 1);
              if (widget.controller.index != index) {
                HapticFeedback.selectionClick();
                widget.controller.animateTo(index);
              }
            },
            onHorizontalDragEnd: (_) => setState(() => _isPressed = false),
            onHorizontalDragCancel: () => setState(() => _isPressed = false),
            child: Stack(
              children: [
                Positioned(
                  left: animationValue * itemWidth,
                  top: 0,
                  bottom: 0,
                  width: itemWidth,
                  child: AnimatedScale(
                    scale: _isPressed ? 0.90 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: Container(
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(100),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(widget.tabs.length, (index) {
                    final isSelected = selectedIndex == index;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => setState(() => _isPressed = true),
                        onTapUp: (_) => setState(() => _isPressed = false),
                        onTapCancel: () => setState(() => _isPressed = false),
                        onTap: () {
                          if (!isSelected) {
                            HapticFeedback.selectionClick();
                            widget.controller.animateTo(index);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.tabs[index],
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                color: isSelected ? Colors.white : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  _SliverAppBarDelegate(this.child);

  @override
  double get minExtent => 48.0 + 16.0;
  @override
  double get maxExtent => 48.0 + 16.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark ? AppColors.darkBackground : AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return true;
  }
}
