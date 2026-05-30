import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/in_app_camera_screen.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/widgets/interactive_card.dart';

class ListingFormScreen extends StatefulWidget {
  final String barcode;
  final Map<dynamic, dynamic> discogsData;

  final String? initialPrice;
  final String? initialCondition;
  final String? initialGradingMethod;
  final bool? initialDoesSkip;
  final String? initialNotes;
  final List<String>? initialGenres;
  final String? initialCustomImage;

  const ListingFormScreen({
    super.key,
    required this.barcode,
    required this.discogsData,
    this.initialPrice,
    this.initialCondition,
    this.initialGradingMethod,
    this.initialDoesSkip,
    this.initialNotes,
    this.initialGenres,
    this.initialCustomImage,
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
  late TextEditingController _notesController;
  late TextEditingController _tagController;
  late FocusNode _tagFocusNode;

  List<dynamic> _images = []; // Strings (URLs) or XFiles
  final ImagePicker _picker = ImagePicker();

  final List<String> _goldmineGrades = [
    'Mint (M)', 'Near Mint (NM)', 'Very Good Plus (VG+)',
    'Very Good (VG)', 'Good (G)', 'Fair (F)', 'Poor (P)'
  ];
  String _conditionGrade = 'Very Good Plus (VG+)';
  String _gradingMethod = 'Visual Grade Only';
  bool? _doesSkip;

  List<String> _genres = [];
  int? _discogsId;

  bool _isSubmitting = false;
  String? _successMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tagController = TextEditingController(text: '\u200B');
    _tagFocusNode = FocusNode();
    _tagFocusNode.addListener(() {
      if (!_tagFocusNode.hasFocus) {
        final text = _tagController.text.replaceAll('\u200B', '').trim();
        if (text.isNotEmpty) {
          _onTagChanged('${_tagController.text} ');
        }
      }
    });
    _parseDiscogsData();
  }

  @override
  void dispose() {
    _tagController.dispose();
    _tagFocusNode.dispose();
    _titleController.dispose();
    _artistController.dispose();
    _yearController.dispose();
    _priceController.dispose();
    _notesController.dispose();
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
    _priceController = TextEditingController(text: widget.initialPrice ?? '');
    _notesController = TextEditingController(text: widget.initialNotes ?? '');
    
    if (widget.initialCondition != null) {
      _conditionGrade = widget.initialCondition!;
    }
    if (widget.initialGradingMethod != null) {
      _gradingMethod = widget.initialGradingMethod!;
    }
    _doesSkip = widget.initialDoesSkip;

    if (widget.initialGenres != null && widget.initialGenres!.isNotEmpty) {
      _genres = List<String>.from(widget.initialGenres!);
    } else {
      _genres = List<String>.from(result['genre'] ?? []);
    }
    _discogsId = result['id'] as int?;

    if (widget.initialCustomImage != null) {
      _images.add(XFile(widget.initialCustomImage!));
    } else {
      final coverArtUrl = result['cover_image'] as String?;
      if (coverArtUrl != null && coverArtUrl.isNotEmpty) {
        _images.add(coverArtUrl);
      }
    }
  }

  Future<void> _pickImage() async {
    final int remaining = 5 - _images.length;
    if (remaining <= 0) return;
    
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photos (Continuous)'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
          ],
        ),
      ),
    );

    if (action == null) return;

    if (action == 'camera') {
      final List<XFile>? cameraPhotos = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => InAppCameraScreen(maxPhotos: remaining),
        ),
      );
      if (cameraPhotos != null && cameraPhotos.isNotEmpty) {
        setState(() {
          _images.addAll(cameraPhotos);
        });
      }
      return;
    }

    // Gallery flow
    final files = await _picker.pickMultiImage();
    if (files.isEmpty) return;
    
    List<XFile> pickedFiles = files.take(remaining).toList();

    List<XFile> croppedFiles = [];
    for (var file in pickedFiles) {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: file.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        compressQuality: 70,
        maxWidth: 1080,
        maxHeight: 1080,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Photo',
            toolbarColor: AppColors.primary,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
          ),
          IOSUiSettings(
            title: 'Crop Photo',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
          ),
        ],
      );

      if (croppedFile != null) {
        croppedFiles.add(XFile(croppedFile.path));
      }
    }

    if (croppedFiles.isNotEmpty) {
      setState(() {
        _images.addAll(croppedFiles);
      });
    }
  }

  void _showExpandedImage(dynamic img, Map<String, String> headers) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(color: Colors.black87),
            ),
            InteractiveViewer(
              child: img is String
                  ? Image.network(img, headers: headers, fit: BoxFit.contain)
                  : Image.file(File((img as XFile).path), fit: BoxFit.contain),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 32),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _removeImage(int index) {
    setState(() {
      _images.removeAt(index);
    });
  }

  void _onTagChanged(String val) {
    if (val.isEmpty) {
      if (_genres.isNotEmpty) {
        final lastTag = _genres.last;
        setState(() {
          _genres.removeLast();
        });
        _tagController.text = '\u200B$lastTag';
        _tagController.selection = TextSelection.fromPosition(TextPosition(offset: _tagController.text.length));
      } else {
        _tagController.text = '\u200B';
        _tagController.selection = TextSelection.fromPosition(const TextPosition(offset: 1));
      }
      return;
    }

    if (val.endsWith(' ')) {
      final tag = val.replaceAll('\u200B', '').trim();
      if (tag.isNotEmpty && !_genres.contains(tag)) {
        setState(() {
          _genres.add(tag);
        });
      }
      _tagController.text = '\u200B';
      _tagController.selection = TextSelection.fromPosition(const TextPosition(offset: 1));
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _genres.remove(tag);
    });
  }

  Future<void> _publishListing() async {
    if (!_formKey.currentState!.validate()) return;
    
    // Validate doesSkip if play-tested
    if (_gradingMethod == 'Play-Tested' && _doesSkip == null) {
      setState(() => _errorMessage = 'Please indicate if the CD skips.');
      return;
    }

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
          _errorMessage = 'Authentication error: User must be logged in to publish.';
        });
        return;
      }

      final sellerId = client.auth.currentUser!.id;
      final priceCents = (double.parse(_priceController.text) * 100).toInt();
      final releaseYear = int.tryParse(_yearController.text);

      List<String> imageUrls = [];
      
      for (int i = 0; i < _images.length; i++) {
        final img = _images[i];
        if (img is String) {
          imageUrls.add(img);
        } else if (img is XFile) {
          final fileExt = img.path.split('.').last.toLowerCase();
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final filePath = '$sellerId/${timestamp}_$i.$fileExt';
          
          await client.storage.from('listing_images').upload(
            filePath,
            File(img.path),
          );
          
          final publicUrl = client.storage.from('listing_images').getPublicUrl(filePath);
          imageUrls.add(publicUrl);
        }
      }

      String? primaryCoverArt = imageUrls.isNotEmpty ? imageUrls.first : null;

      // 2. Perform insert query
      await client.from('listings').insert({
        'seller_id': sellerId,
        'title': _titleController.text.trim(),
        'artist': _artistController.text.trim(),
        'media_type': 'CD',
        'release_year': releaseYear,
        'genre': _genres,
        'barcode': widget.barcode,
        'condition_grade': _conditionGrade,
        'grading_method': _gradingMethod,
        'price_cents': priceCents,
        'quantity': 1,
        'cover_art_url': primaryCoverArt,
        'discogs_id': _discogsId,
        'is_sold': false,
        'image_urls': imageUrls,
        'does_skip': _doesSkip,
        'notes': _notesController.text.trim(),
      });

      setState(() {
        _isSubmitting = false;
        _successMessage = 'Listing published successfully!';
      });
      HapticFeedback.mediumImpact();

      // Navigate back to scanner after short delay
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          Navigator.pop(context, {'published': true});
        }
      });
    } catch (e) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Failed to publish: ${e.toString()}';
      });
    }
  }

  Widget _buildImageSlot(int slotIndex, bool isLarge, Map<String, String> imageHeaders) {
    final bool hasImage = slotIndex < _images.length;

    Widget slotContent;
    if (hasImage) {
      final img = _images[slotIndex];
      slotContent = GestureDetector(
        onTap: () => _showExpandedImage(img, imageHeaders),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primary, 
              width: 2,
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              img is String
                  ? Image.network(img, fit: BoxFit.cover, headers: imageHeaders,
                      errorBuilder: (context, error, stackTrace) => Icon(Icons.album, size: isLarge ? 48 : 24, color: AppColors.foreground))
                  : Image.file(File((img as XFile).path), fit: BoxFit.cover),
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24, width: 1),
                  ),
                  child: Text(
                    '${slotIndex + 1}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: InteractiveCard(
                  scaleDownTo: 0.8,
                  onTap: () => _removeImage(slotIndex),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, size: 16, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      slotContent = LongPressDraggable<int>(
        data: slotIndex,
        feedback: Material(
          color: Colors.transparent,
          child: Opacity(
            opacity: 0.8,
            child: SizedBox(
              width: isLarge ? 180 : 80,
              height: isLarge ? 180 : 80,
              child: slotContent,
            ),
          ),
        ),
        childWhenDragging: Opacity(
          opacity: 0.3,
          child: slotContent,
        ),
        child: slotContent,
      );
    } else {
      slotContent = GestureDetector(
        onTap: _pickImage,
        behavior: HitTestBehavior.opaque,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DottedBorder(
            options: RoundedRectDottedBorderOptions(
              radius: const Radius.circular(12),
              color: AppColors.primary,
              strokeWidth: 2.5,
              dashPattern: const [8, 6],
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo_outlined, size: isLarge ? 32 : 24, color: AppColors.primary),
                  if (slotIndex == 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 8.0),
                      child: Text('Add Photo', style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold)),
                    )
                ],
              ),
            ),
          ),
        ),
      );
    }

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != slotIndex,
      onAcceptWithDetails: (details) {
        final fromIndex = details.data;
        setState(() {
          final item = _images.removeAt(fromIndex);
          if (slotIndex >= _images.length) {
            _images.add(item);
          } else {
            _images.insert(slotIndex, item);
          }
        });
      },
      builder: (context, candidateData, rejectedData) {
        return Container(
          decoration: candidateData.isNotEmpty
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accent, width: 3),
                )
              : null,
          child: slotContent,
        );
      },
    );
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, {
          'title': _titleController.text,
          'artist': _artistController.text,
          'year': _yearController.text,
          'price': _priceController.text.isNotEmpty ? _priceController.text : null,
          'condition': _conditionGrade,
          'grading_method': _gradingMethod,
          'does_skip': _doesSkip,
          'notes': _notesController.text,
          'genres': _genres,
        });
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('LISTING DETAILS'),
        ),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 5-Slot Image Grid (1 Large, 4 Small)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left Side: 1 Large Square
                    Expanded(
                      flex: 1,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: _buildImageSlot(0, true, imageHeaders),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Right Side: 4 Small Squares (2x2)
                    Expanded(
                      flex: 1,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Column(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Expanded(child: _buildImageSlot(1, false, imageHeaders)),
                                  const SizedBox(width: 12),
                                  Expanded(child: _buildImageSlot(2, false, imageHeaders)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: Row(
                                children: [
                                  Expanded(child: _buildImageSlot(3, false, imageHeaders)),
                                  const SizedBox(width: 12),
                                  Expanded(child: _buildImageSlot(4, false, imageHeaders)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Basic Info Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.barcode.isNotEmpty) ...[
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
                        ],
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

                // Tags Input
                GestureDetector(
                  onTap: () => FocusScope.of(context).requestFocus(_tagFocusNode),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'GENRES & TAGS',
                      contentPadding: EdgeInsets.all(12),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ..._genres.map((tag) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.primary, width: 1.5),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () => _removeTag(tag),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tag,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        SizedBox(
                          width: 150,
                          child: TextField(
                            controller: _tagController,
                            focusNode: _tagFocusNode,
                            onChanged: _onTagChanged,
                            onSubmitted: (val) => _onTagChanged('$val '),
                            decoration: const InputDecoration(
                              hintText: 'Type tag...',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
                const SizedBox(height: 24),

                // Condition Grade Title
                Text(
                  'GOLDMINE CONDITION GRADE',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                // Condition Grade Selection (Wrap)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _goldmineGrades.map((grade) {
                    final isSelected = _conditionGrade == grade;
                    return InkWell(
                      onTap: () => setState(() => _conditionGrade = grade),
                      borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.primary : AppColors.surface,
                          borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                          border: Border.all(color: AppColors.border, width: 2),
                          boxShadow: isSelected
                              ? [const BoxShadow(color: AppColors.border, offset: Offset(2, 2))]
                              : null,
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            color: isSelected ? Colors.white : AppColors.foreground,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Grading Method Title
                Text(
                  'GRADING METHOD',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                // Play-Tested vs Visual Selection (Row)
                Row(
                  children: ['Play-Tested', 'Visual Grade Only'].map((method) {
                    final isSelected = _gradingMethod == method;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: InkWell(
                          onTap: () => setState(() {
                            _gradingMethod = method;
                            if (method == 'Visual Grade Only') {
                              _doesSkip = null;
                            }
                          }),
                          borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                          child: Container(
                            height: 50,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.accent : AppColors.surface,
                              borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                              border: Border.all(color: AppColors.border, width: 2),
                              boxShadow: isSelected
                                  ? [const BoxShadow(color: AppColors.border, offset: Offset(2, 2))]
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
                
                // Conditional Skipping Option
                if (_gradingMethod == 'Play-Tested') ...[
                  const SizedBox(height: 24),
                  Text(
                    'DOES THE CD SKIP?',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [true, false].map((val) {
                      final isSelected = _doesSkip == val;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: InkWell(
                            onTap: () => setState(() => _doesSkip = val),
                            borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                            child: Container(
                              height: 50,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.primary : AppColors.surface,
                                borderRadius: BorderRadius.circular(AppTheme.borderRadius),
                                border: Border.all(color: AppColors.border, width: 2),
                                boxShadow: isSelected
                                    ? [const BoxShadow(color: AppColors.border, offset: Offset(2, 2))]
                                    : null,
                              ),
                              child: Text(
                                val ? 'Yes' : 'No',
                                style: TextStyle(
                                  color: isSelected ? Colors.white : AppColors.foreground,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 24),
                
                // Notes Input
                TextFormField(
                  controller: _notesController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'ADDITIONAL NOTES',
                    alignLabelWithHint: true,
                    hintText: 'Any other details about the condition, sleeve, or inclusions...',
                  ),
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
                BouncingButton(
                  onPressed: _isSubmitting ? null : _publishListing,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'PUBLISH LISTING',
                          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
