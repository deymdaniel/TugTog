import 'package:flutter/material.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';

class ListingFormScreen extends StatefulWidget {
  final String barcode;
  final Map<dynamic, dynamic> discogsData;

  const ListingFormScreen({
    super.key,
    required this.barcode,
    required this.discogsData,
  });

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _artistController;
  late TextEditingController _yearController;
  late TextEditingController _priceController;

  String _conditionGrade = 'VG+'; // Default to Very Good Plus
  String _gradingMethod = 'Visual Grade Only'; // Default
  List<String> _genres = [];
  String? _coverArtUrl;
  int? _discogsId;

  bool _isSubmitting = false;
  String? _successMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _parseDiscogsData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _yearController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _parseDiscogsData() {
    final results = widget.discogsData['results'] as List?;
    final result = (results != null && results.isNotEmpty) ? results.first as Map : {};

    final String fullTitle = result['title'] as String? ?? 'Unknown Release';
    final parts = fullTitle.split(' - ');
    final artist = parts.isNotEmpty ? parts[0].trim() : 'Unknown Artist';
    final title = parts.length > 1 ? parts[1].trim() : fullTitle.trim();
    final yearStr = result['year'] as String? ?? '';

    _titleController = TextEditingController(text: title);
    _artistController = TextEditingController(text: artist);
    _yearController = TextEditingController(text: yearStr);
    _priceController = TextEditingController();

    _genres = List<String>.from(result['genre'] ?? []);
    _coverArtUrl = result['cover_image'] as String?;
    _discogsId = result['id'] as int?;
  }

  Future<void> _publishListing() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;

      // 1. Ensure user is authenticated locally for RLS compliance
      if (client.auth.currentUser == null) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Signing in to local development profile...';
        });

        // Quick sign-up/login of a local test account for development
        try {
          await client.auth.signUp(
            email: 'dev_test@tugtog.com',
            password: 'password123',
            data: {'username': 'dev_seller'},
          );
        } catch (_) {
          // If already registered, sign in
          await client.auth.signInWithPassword(
            email: 'dev_test@tugtog.com',
            password: 'password123',
          );
        }

        setState(() {
          _isSubmitting = true;
        });
      }

      final sellerId = client.auth.currentUser!.id;
      final priceCents = (double.parse(_priceController.text) * 100).toInt();
      final releaseYear = int.tryParse(_yearController.text);

      // 2. Perform insert query
      await client.from('listings').insert({
        'seller_id': sellerId,
        'title': _titleController.text.trim(),
        'artist': _artistController.text.trim(),
        'media_type': 'CD', // Defaults to CD for barcode scan standard
        'release_year': releaseYear,
        'genre': _genres,
        'barcode': widget.barcode,
        'condition_grade': _conditionGrade,
        'grading_method': _gradingMethod,
        'price_cents': priceCents,
        'quantity': 1,
        'cover_art_url': _coverArtUrl,
        'discogs_id': _discogsId,
        'is_sold': false,
      });

      setState(() {
        _isSubmitting = false;
        _successMessage = 'Listing published successfully!';
      });

      // Navigate back to scanner after short delay
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          Navigator.pop(context);
        }
      });
    } catch (e) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Failed to publish: ${e.toString()}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Discogs token/headers setup for authenticated network images
    const discogsToken = String.fromEnvironment('DISCOGS_TOKEN');
    final Map<String, String> imageHeaders = {
      if (discogsToken.isNotEmpty) 'Authorization': 'Discogs token=$discogsToken',
      'User-Agent': 'TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('CREATE LISTING'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cover Art and Basic Info Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Authenticated Cover Image
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: AppColors.muted.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border, width: 1.5),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _coverArtUrl != null
                            ? Image.network(
                                _coverArtUrl!,
                                headers: imageHeaders,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => const Icon(
                                  Icons.album,
                                  size: 48,
                                  color: AppColors.foreground,
                                ),
                              )
                            : const Icon(
                                Icons.album,
                                size: 48,
                                color: AppColors.foreground,
                              ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'BARCODE IDENTIFIED',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                              widget.barcode,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Courier',
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_genres.isNotEmpty)
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: _genres
                                    .take(2)
                                    .map(
                                      (g) => Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: AppColors.border, width: 1),
                                        ),
                                        child: Text(
                                          g.toUpperCase(),
                                          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Title Input
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'ALBUM TITLE'),
                validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
              ),
              const SizedBox(height: 16),

              // Artist Input
              TextFormField(
                controller: _artistController,
                decoration: const InputDecoration(labelText: 'ARTIST'),
                validator: (val) => val == null || val.trim().isEmpty ? 'Artist is required' : null,
              ),
              const SizedBox(height: 16),

              // Year Input
              TextFormField(
                controller: _yearController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'RELEASE YEAR'),
              ),
              const SizedBox(height: 16),

              // Price Input
              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'PRICE (PHP)',
                  prefixText: '₱ ',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Price is required';
                  final price = double.tryParse(val);
                  if (price == null || price <= 0) return 'Enter a valid price';
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Condition Grade Title
              Text(
                'GOLDMINE CONDITION GRADE',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),

              // Condition Grade Selection Grid (Block-based)
              Row(
                children: ['Mint', 'VG+', 'Good'].map((grade) {
                  final isSelected = _conditionGrade == grade;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: InkWell(
                        onTap: () => setState(() => _conditionGrade = grade),
                        child: Container(
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primary : AppColors.surface,
                            borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                            border: Border.all(color: AppColors.border, width: 2),
                            boxShadow: isSelected
                                ? [
                                    const BoxShadow(
                                      color: AppColors.border,
                                      offset: Offset(2, 2),
                                    )
                                  ]
                                : null,
                          ),
                          child: Text(
                            grade,
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.foreground,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Grading Method Title
              Text(
                'GRADING METHOD',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),

              // Play-Tested vs Visual Selection (2 items bold selection Row)
              Row(
                children: ['Play-Tested', 'Visual Grade Only'].map((method) {
                  final isSelected = _gradingMethod == method;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: InkWell(
                        onTap: () => setState(() => _gradingMethod = method),
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.accent : AppColors.surface,
                            borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                            border: Border.all(color: AppColors.border, width: 2),
                            boxShadow: isSelected
                                ? [
                                    const BoxShadow(
                                      color: AppColors.border,
                                      offset: Offset(2, 2),
                                    )
                                  ]
                                : null,
                          ),
                          child: Text(
                            method,
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.foreground,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),

              // Success Banner
              if (_successMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade600,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border, width: 2),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline, color: Colors.white),
                      const SizedBox(width: 12),
                      Text(
                        _successMessage!,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

              // Error Banner
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border, width: 2),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),

              // Submit Button
              ElevatedButton(
                onPressed: _isSubmitting ? null : _publishListing,
                child: _isSubmitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'PUBLISH LISTING',
                        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
