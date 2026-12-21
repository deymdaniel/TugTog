import 'dart:io';
import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/features/listings/presentation/screens/in_app_camera_screen.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/edgy.dart';
import 'package:tugtog/shared/widgets/interactive_card.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';

class ListingFormScreen extends StatefulWidget {
  final String barcode;
  final Map<dynamic, dynamic> discogsData;

  final String? initialPrice;
  final String? initialCondition;
  final String? initialGradingMethod;
  final bool? initialDoesSkip;
  final String? initialNotes;
  final List<String>? initialGenres;
  final String? initialMediaType;
  final List<String>? initialCustomImages;
  final String? initialTitle;
  final String? initialArtist;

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
    this.initialMediaType,
    this.initialCustomImages,
    this.initialTitle,
    this.initialArtist,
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

  final List<dynamic> _images = []; // Strings (URLs) or XFiles
  final ImagePicker _picker = ImagePicker();

  final List<String> _goldmineGrades = [
    'Mint (M)',
    'Near Mint (NM)',
    'Very Good Plus (VG+)',
    'Very Good (VG)',
    'Good (G)',
    'Fair (F)',
    'Poor (P)',
  ];
  late final List<GlobalKey> _gradeKeys = List.generate(
    _goldmineGrades.length,
    (_) => GlobalKey(),
  );
  String _conditionGrade = 'Very Good Plus (VG+)';
  String _gradingMethod = 'Visual Grade Only';
  String _mediaType = 'Vinyl';
  bool? _doesSkip;

  List<String> _genres = [];

  String? _successMessage;
  String? _errorMessage;

  void _scrollToGrade(int index) {
    if (index < 0 || index >= _gradeKeys.length) return;
    final BuildContext? gradeContext = _gradeKeys[index].currentContext;
    if (gradeContext == null) return;

    Scrollable.ensureVisible(
      gradeContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  void initState() {
    super.initState();
    _tagController = TextEditingController(text: '\u200B');
    _tagFocusNode = FocusNode();
    _tagFocusNode.addListener(() {
      if (mounted) {
        setState(() {});
      }
      if (!_tagFocusNode.hasFocus) {
        final text = _tagController.text.replaceAll('\u200B', '').trim();
        if (text.isNotEmpty) {
          _onTagChanged('${_tagController.text},');
        }
      }
    });
    _parseDiscogsData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToGrade(_goldmineGrades.indexOf(_conditionGrade));
    });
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
    if (widget.discogsData.isEmpty) {
      _titleController = TextEditingController(text: widget.initialTitle ?? '');
      _artistController = TextEditingController(
        text: widget.initialArtist ?? '',
      );
      _yearController = TextEditingController(text: '');
      _priceController = TextEditingController(text: widget.initialPrice ?? '');
      _notesController = TextEditingController(text: widget.initialNotes ?? '');
      if (widget.initialCondition != null) {
        _conditionGrade = widget.initialCondition!;
      }
      if (widget.initialGradingMethod != null) {
        _gradingMethod = widget.initialGradingMethod!;
      }
      _doesSkip = widget.initialDoesSkip;
      if (widget.initialGenres != null) {
        var rawGenres = SupabaseService.instance.normalizeGenres(
          widget.initialGenres!,
        );
        if (rawGenres.length > 8) {
          rawGenres = rawGenres.sublist(0, 8);
        }
        _genres = rawGenres;
      }
      if (widget.initialMediaType != null) {
        _mediaType = widget.initialMediaType!;
      }
      return;
    }

    final results = widget.discogsData['results'] as List?;
    final result = (results != null && results.isNotEmpty)
        ? results.first as Map<dynamic, dynamic>
        : <dynamic, dynamic>{};

    final String apiTitle = result['title'] as String? ?? 'Unknown Release';
    final String apiArtist = result['artist'] as String? ?? 'Unknown Artist';

    final artist = widget.initialArtist ?? apiArtist;
    final title = widget.initialTitle ?? apiTitle;
    final yearStr = result['year'] as String? ?? '';

    _titleController = TextEditingController(
      text: title == 'Unknown Release' ? '' : title,
    );
    _artistController = TextEditingController(
      text: (artist == 'Unknown Artist' || artist == 'Unknown Release')
          ? ''
          : artist,
    );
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
    if (widget.initialMediaType != null) {
      _mediaType = widget.initialMediaType!;
    }

    if (widget.initialGenres != null && widget.initialGenres!.isNotEmpty) {
      var rawGenres = SupabaseService.instance.normalizeGenres(
        widget.initialGenres!,
      );
      if (rawGenres.length > 8) {
        rawGenres = rawGenres.sublist(0, 8);
      }
      _genres = rawGenres;
    } else {
      final List<dynamic> rawTags = [];
      if (result['genre'] != null) {
        rawTags.addAll(result['genre'] as List);
      }
      if (result['style'] != null) {
        rawTags.addAll(result['style'] as List);
      }
      var rawGenres = SupabaseService.instance.normalizeGenres(rawTags);
      if (rawGenres.length > 8) {
        rawGenres = rawGenres.sublist(0, 8);
      }
      _genres = rawGenres;
    }

    if (widget.initialCustomImages != null &&
        widget.initialCustomImages!.isNotEmpty) {
      for (final img in widget.initialCustomImages!) {
        // If it looks like a url, add it as string. Otherwise XFile.
        if (img.startsWith('http')) {
          _images.add(img);
        } else {
          _images.add(XFile(img));
        }
      }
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

    FocusManager.instance.primaryFocus?.unfocus();
    final action = await showSpringBottomSheet<String>(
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

    if (action == null || !mounted) return;

    if (action == 'camera') {
      final List<XFile>? cameraPhotos = await Navigator.push<List<XFile>>(
        context,
        MaterialPageRoute<List<XFile>>(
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
    FocusManager.instance.primaryFocus?.unfocus();
    showDialog<void>(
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
                  ? ImageFade(
                      image: NetworkImage(img, headers: headers),
                      fit: BoxFit.contain,
                      placeholder: Container(color: Colors.white10),
                      errorBuilder: (context, exception) => Container(
                        color: Colors.white10,
                        child: const Center(
                          child: Icon(
                            Icons.error_outline,
                            size: 24,
                            color: Colors.white30,
                          ),
                        ),
                      ),
                    )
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
        _tagController.selection = TextSelection.fromPosition(
          TextPosition(offset: _tagController.text.length),
        );
      } else {
        _tagController.text = '\u200B';
        _tagController.selection = TextSelection.fromPosition(
          const TextPosition(offset: 1),
        );
      }
      return;
    }

    if (val.endsWith(',')) {
      final tag = val.replaceAll('\u200B', '').replaceAll(',', '').trim();
      if (tag.isNotEmpty && !_genres.contains(tag)) {
        if (_genres.length < 8) {
          setState(() {
            _genres.add(tag);
          });
        }
      }
      _tagController.text = '\u200B';
      _tagController.selection = TextSelection.fromPosition(
        const TextPosition(offset: 1),
      );
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _genres.remove(tag);
    });
  }

  void _saveListing() {
    if (!_formKey.currentState!.validate()) return;

    // Validate doesSkip if play-tested
    if (_gradingMethod == 'Play-Tested' && _doesSkip == null) {
      setState(() => _errorMessage = 'Please indicate if the CD skips.');
      return;
    }

    HapticFeedback.mediumImpact();

    // Pass the local images (as paths) and network images (as URLs)
    List<String> customImages = [];
    for (final img in _images) {
      if (img is XFile) {
        customImages.add(img.path);
      } else if (img is String) {
        customImages.add(img);
      }
    }

    Navigator.pop(context, {
      'price': _priceController.text,
      'condition': _conditionGrade,
      'grading_method': _gradingMethod,
      'does_skip': _doesSkip,
      'notes': _notesController.text.trim(),
      'title': _titleController.text.trim(),
      'artist': _artistController.text.trim(),
      'genres': _genres,
      'media_type': _mediaType,
      'custom_images': customImages.isNotEmpty ? customImages : null,
    });
  }

  Widget _buildImageSlot(
    int slotIndex,
    bool isLarge,
    Map<String, String> imageHeaders,
  ) {
    final bool hasImage = slotIndex < _images.length;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget slotContent;
    if (hasImage) {
      final img = _images[slotIndex];
      slotContent = GestureDetector(
        behavior: HitTestBehavior.opaque,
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
                  ? ImageFade(
                      image: NetworkImage(img, headers: imageHeaders),
                      fit: BoxFit.cover,
                      placeholder: Container(
                        color: isDark ? Colors.white10 : Colors.grey.shade100,
                      ),
                      errorBuilder: (context, exception) => Container(
                        color: isDark ? Colors.white10 : Colors.grey.shade100,
                        child: Center(
                          child: Icon(
                            Icons.error_outline,
                            size: isLarge ? 24 : 20,
                            color: isDark
                                ? Colors.white30
                                : Colors.grey.shade400,
                          ),
                        ),
                      ),
                    )
                  : Image.file(File((img as XFile).path), fit: BoxFit.cover),
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24, width: 1),
                  ),
                  child: Text(
                    '${slotIndex + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: Semantics(
                  button: true,
                  label: 'Remove photo',
                  child: InteractiveCard(
                    scaleDownTo: 0.8,
                    onTap: () => _removeImage(slotIndex),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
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
        childWhenDragging: Opacity(opacity: 0.3, child: slotContent),
        child: slotContent,
      );
    } else {
      slotContent = GestureDetector(
        onTap: _pickImage,
        behavior: HitTestBehavior.opaque,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.grey.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DottedBorder(
            options: const RoundedRectDottedBorderOptions(
              radius: Radius.circular(12),
              color: AppColors.primary,
              strokeWidth: 2.5,
              dashPattern: [8, 6],
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_a_photo_outlined,
                    size: isLarge ? 32 : 24,
                    color: AppColors.primary,
                  ),
                  if (slotIndex == 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 8.0),
                      child: Text(
                        'Add Photo',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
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

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildSleekTextField({
    required TextEditingController controller,
    required bool isDark,
    required String labelText,
    String? hintText,
    String? prefixText,
    bool isNumber = false,
    int maxLines = 1,
    TextInputAction? textInputAction,
    ValueChanged<String>? onFieldSubmitted,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: labelText,
        labelStyle: TextStyle(
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white70 : Colors.black87,
          fontSize: 13,
        ),
        alignLabelWithHint: true,
        prefixText: prefixText,
        hintText: hintText,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDark ? Colors.white30 : Colors.black26,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDark ? Colors.white24 : Colors.black12,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkPrimary : AppColors.primary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);

    // Discogs token/headers setup for authenticated network images
    final Map<String, String> imageHeaders =
        SupabaseService.instance.authHeaders;

    final Widget stickyActionContent = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: highContrast
            ? (isDark ? const Color(0xFF18181B) : Colors.white)
            : (isDark
                  ? const Color(0xFF18181B).withValues(alpha: 0.82)
                  : Colors.white.withValues(alpha: 0.88)),
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white12 : Colors.black12,
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_successMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade600,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border, width: 2),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _successMessage!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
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
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                BouncingButton(
                  onPressed: _saveListing,
                  child: const Text(
                    'SAVE DETAILS',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, {
          'title': _titleController.text,
          'artist': _artistController.text,
          'year': _yearController.text,
          'price': _priceController.text.isNotEmpty
              ? _priceController.text
              : null,
          'condition': _conditionGrade,
          'grading_method': _gradingMethod,
          'does_skip': _doesSkip,
          'notes': _notesController.text,
          'genres': _genres,
          'media_type': _mediaType,
        });
      },
      child: Scaffold(
        extendBody: true,
        appBar: AppBar(title: const Text('LISTING DETAILS')),
        bottomNavigationBar: ClipRect(
          child: highContrast
              ? stickyActionContent
              : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: stickyActionContent,
                ),
        ),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            0,
            16.0,
            0,
            108.0 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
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
                                      Expanded(
                                        child: _buildImageSlot(
                                          1,
                                          false,
                                          imageHeaders,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _buildImageSlot(
                                          2,
                                          false,
                                          imageHeaders,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Expanded(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _buildImageSlot(
                                          3,
                                          false,
                                          imageHeaders,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _buildImageSlot(
                                          4,
                                          false,
                                          imageHeaders,
                                        ),
                                      ),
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

                    // Basic Info Card (Only show if barcode exists)
                    if (widget.barcode.isNotEmpty) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BARCODE IDENTIFIED',
                                style: TextStyle(
                                  fontSize: 11,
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
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Title Input
                    _buildSleekTextField(
                      controller: _titleController,
                      isDark: isDark,
                      labelText: 'ALBUM TITLE',
                      hintText: 'e.g. Hybrid Theory',
                      textInputAction: TextInputAction.next,
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Title is required'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Artist Input
                    _buildSleekTextField(
                      controller: _artistController,
                      isDark: isDark,
                      labelText: 'ARTIST',
                      hintText: 'e.g. Linkin Park',
                      textInputAction: TextInputAction.next,
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Artist is required'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Year Input
                    _buildSleekTextField(
                      controller: _yearController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'RELEASE YEAR',
                      hintText: 'e.g. 2000',
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),

                    // Tags Input
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          FocusScope.of(context).requestFocus(_tagFocusNode),
                      child: InputDecorator(
                        isFocused: _tagFocusNode.hasFocus,
                        isEmpty:
                            _genres.isEmpty &&
                            _tagController.text
                                .replaceAll('\u200B', '')
                                .isEmpty,
                        decoration: InputDecoration(
                          labelText: 'GENRES & TAGS',
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white70 : Colors.black87,
                            fontSize: 13,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: isDark ? Colors.white30 : Colors.black26,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: isDark ? Colors.white24 : Colors.black12,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ..._genres.map((tag) {
                              return Container(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  right: 10,
                                  top: 2,
                                  bottom: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.25,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.primary,
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Semantics(
                                      button: true,
                                      label: 'Remove tag $tag',
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          _removeTag(tag);
                                        },
                                        child: const SizedBox(
                                          width: 28,
                                          height: 28,
                                          child: Center(
                                            child: Icon(
                                              Icons.close,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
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
                            if (_genres.length < 8)
                              SizedBox(
                                width: 220,
                                child: ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: _tagController,
                                  builder: (context, value, child) {
                                    return Stack(
                                      alignment: Alignment.centerLeft,
                                      children: [
                                        if (value.text
                                                .replaceAll('\u200B', '')
                                                .isEmpty &&
                                            (_tagFocusNode.hasFocus ||
                                                _genres.isNotEmpty))
                                          const Text(
                                            'Type tag (comma to add)...',
                                            style: TextStyle(
                                              color: Colors.grey,
                                              fontSize: 15,
                                            ),
                                          ),
                                        TextField(
                                          controller: _tagController,
                                          focusNode: _tagFocusNode,
                                          textInputAction: TextInputAction.done,
                                          onChanged: _onTagChanged,
                                          onSubmitted: (val) =>
                                              _onTagChanged('$val,'),
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          decoration: const InputDecoration(
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            errorBorder: InputBorder.none,
                                            disabledBorder: InputBorder.none,
                                            isDense: true,
                                            contentPadding: EdgeInsets.zero,
                                            filled: false,
                                            fillColor: Colors.transparent,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            if (_genres.length >= 8)
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.0,
                                  vertical: 4.0,
                                ),
                                child: Text(
                                  'Tag limit reached (8/8)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Media Type Title
                    _buildSectionHeader('MEDIA TYPE'),
                    const SizedBox(height: 12),

                    // Media Type Selection (Row)
                    Row(
                      children: ['Vinyl', 'CD'].map((type) {
                        final isSelected = _mediaType == type;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4.0,
                            ),
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _mediaType = type);
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : (isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.05,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.03,
                                              )),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : (isDark
                                              ? Colors.white10
                                              : Colors.black12),
                                  ),
                                ),
                                child: Text(
                                  type,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : (isDark
                                              ? Colors.white70
                                              : Colors.black87),
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),

                    // Price Input
                    _buildSleekTextField(
                      controller: _priceController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'PRICE (PHP)',
                      prefixText: '₱ ',
                      textInputAction: TextInputAction.done,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Price is required';
                        }
                        final price = double.tryParse(val);
                        if (price == null || price <= 0) {
                          return 'Enter a valid price';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    // Condition Grade Title
                    _buildSectionHeader('GOLDMINE CONDITION GRADE'),
                    const SizedBox(height: 12),
                        ],
                      ),
                    ),

                    // Condition Grade Selection (horizontal scrollable row)
                    Edgy(
                      axis: Axis.horizontal,
                      fadeStart: false,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Row(
                          children: List.generate(_goldmineGrades.length, (
                            index,
                          ) {
                            final grade = _goldmineGrades[index];
                            final isSelected = _conditionGrade == grade;
                            return Padding(
                              key: _gradeKeys[index],
                              padding: const EdgeInsets.only(right: 8.0),
                              child: InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _conditionGrade = grade);
                                  _scrollToGrade(index);
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                        : (isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.05,
                                                )
                                              : Colors.black.withValues(
                                                  alpha: 0.03,
                                                )),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : (isDark
                                                ? Colors.white10
                                                : Colors.black12),
                                    ),
                                  ),
                                  child: Text(
                                    grade,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : (isDark
                                                ? Colors.white70
                                                : Colors.black87),
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                    const SizedBox(height: 24),

                    // Grading Method Title
                    _buildSectionHeader('GRADING METHOD'),
                    const SizedBox(height: 12),

                    // Play-Tested vs Visual Selection (Row)
                    Row(
                      children: ['Play-Tested', 'Visual Grade Only'].map((
                        method,
                      ) {
                        final isSelected = _gradingMethod == method;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4.0,
                            ),
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _gradingMethod = method;
                                  if (method == 'Visual Grade Only') {
                                    _doesSkip = null;
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.accent
                                      : (isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.05,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.03,
                                              )),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.accent
                                        : (isDark
                                              ? Colors.white10
                                              : Colors.black12),
                                  ),
                                ),
                                child: Text(
                                  method,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : (isDark
                                              ? Colors.white70
                                              : Colors.black87),
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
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
                      _buildSectionHeader('DOES THE CD SKIP?'),
                      const SizedBox(height: 12),
                      Row(
                        children: [true, false].map((val) {
                          final isSelected = _doesSkip == val;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4.0,
                              ),
                              child: InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _doesSkip = val);
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                        : (isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.05,
                                                )
                                              : Colors.black.withValues(
                                                  alpha: 0.03,
                                                )),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : (isDark
                                                ? Colors.white10
                                                : Colors.black12),
                                    ),
                                  ),
                                  child: Text(
                                    val ? 'Yes' : 'No',
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : (isDark
                                                ? Colors.white70
                                                : Colors.black87),
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      fontSize: 13,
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
                    _buildSleekTextField(
                      controller: _notesController,
                      isDark: isDark,
                      labelText: 'ADDITIONAL NOTES',
                      maxLines: 4,
                      hintText:
                          'Any other details about the condition, sleeve, or inclusions...',
                    ),
                    const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
