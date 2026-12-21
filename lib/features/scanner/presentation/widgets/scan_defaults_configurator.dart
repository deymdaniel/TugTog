import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/features/scanner/domain/scan_defaults.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/edgy.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ScanDefaultsConfigurator extends StatefulWidget {
  final ScanDefaults? initialDefaults;

  const ScanDefaultsConfigurator({super.key, this.initialDefaults});

  @override
  State<ScanDefaultsConfigurator> createState() =>
      _ScanDefaultsConfiguratorState();
}

class _ScanDefaultsConfiguratorState extends State<ScanDefaultsConfigurator> {
  late TextEditingController _priceController;
  late TextEditingController _notesController;
  String? _conditionGrade;
  String? _gradingMethod;
  bool _takePhotoAfterScan = false;
  bool _groupDuplicates = true;
  late TextEditingController _tagsController;
  late FocusNode _tagsFocusNode;
  List<String> _tags = [];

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
    _priceController = TextEditingController(
      text: widget.initialDefaults?.price ?? '',
    );
    _notesController = TextEditingController(
      text: widget.initialDefaults?.notes ?? '',
    );
    _conditionGrade = widget.initialDefaults?.condition;
    _gradingMethod = widget.initialDefaults?.gradingMethod;
    _takePhotoAfterScan = widget.initialDefaults?.takePhotoAfterScan ?? false;
    _groupDuplicates = widget.initialDefaults?.groupDuplicates ?? true;
    _tags = widget.initialDefaults?.tags != null
        ? List.from(widget.initialDefaults!.tags!)
        : [];
    _tagsController = TextEditingController(text: '\u200B');
    _tagsFocusNode = FocusNode();
    _tagsFocusNode.addListener(() {
      if (mounted) {
        setState(() {});
      }
      if (!_tagsFocusNode.hasFocus) {
        final text = _tagsController.text.replaceAll('\u200B', '').trim();
        if (text.isNotEmpty) {
          _onTagChanged('${_tagsController.text},');
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _conditionGrade == null) return;
      _scrollToGrade(_goldmineGrades.indexOf(_conditionGrade!));
    });
  }

  @override
  void dispose() {
    _priceController.dispose();
    _notesController.dispose();
    _tagsController.dispose();
    _tagsFocusNode.dispose();
    super.dispose();
  }

  void _onTagChanged(String val) {
    if (val.isEmpty) {
      if (_tags.isNotEmpty) {
        final lastTag = _tags.last;
        setState(() {
          _tags.removeLast();
        });
        _tagsController.text = '\u200B$lastTag';
        _tagsController.selection = TextSelection.fromPosition(
          TextPosition(offset: _tagsController.text.length),
        );
      } else {
        _tagsController.text = '\u200B';
        _tagsController.selection = TextSelection.fromPosition(
          const TextPosition(offset: 1),
        );
      }
      return;
    }

    if (val.endsWith(',')) {
      final tag = val.replaceAll('\u200B', '').replaceAll(',', '').trim();
      if (tag.isNotEmpty && !_tags.contains(tag)) {
        if (_tags.length < 8) {
          setState(() {
            _tags.add(tag);
          });
        }
      }
      _tagsController.text = '\u200B';
      _tagsController.selection = TextSelection.fromPosition(
        const TextPosition(offset: 1),
      );
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
    });
  }

  void _save() {
    HapticFeedback.lightImpact();

    Navigator.pop(
      context,
      ScanDefaults(
        price: _priceController.text.isNotEmpty ? _priceController.text : null,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
        condition: _conditionGrade,
        gradingMethod: _gradingMethod,
        takePhotoAfterScan: _takePhotoAfterScan,
        tags: _tags.isNotEmpty ? _tags : null,
        groupDuplicates: _groupDuplicates,
      ),
    );
  }

  void _clear() {
    HapticFeedback.lightImpact();
    setState(() {
      _priceController.clear();
      _notesController.clear();
      _tags.clear();
      _tagsController.text = '\u200B';
      _conditionGrade = null;
      _gradingMethod = null;
      _takePhotoAfterScan = false;
      _groupDuplicates = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF18181B).withValues(alpha: 0.8)
                : Colors.white.withValues(alpha: 0.85),
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white10 : Colors.black12,
                width: 1,
              ),
            ),
          ),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(vertical: 20).copyWith(
              bottom: BottomPadding.of(context, minimum: 20),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                  // Drag Handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white30 : Colors.black26,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pre-Scan Defaults',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton(
                        onPressed: _clear,
                        child: const Text(
                          'Clear All',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'These defaults will be applied to all newly scanned items until changed.',
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.black54,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Price and Picture After Scan Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: InputDecoration(
                            labelText: 'PRICE (PHP)',
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white70 : Colors.black87,
                              fontSize: 13,
                            ),
                            prefixText: '₱ ',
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
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        children: [
                          Text(
                            'GROUP',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(
                                () => _groupDuplicates = !_groupDuplicates,
                              );
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              height: 48,
                              width: 56,
                              decoration: BoxDecoration(
                                color: _groupDuplicates
                                    ? AppColors.primary
                                    : (isDark
                                          ? Colors.white.withValues(alpha: 0.05)
                                          : Colors.black.withValues(
                                              alpha: 0.03,
                                            )),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _groupDuplicates
                                      ? AppColors.primary
                                      : (isDark
                                            ? Colors.white10
                                            : Colors.black12),
                                ),
                              ),
                              child: Icon(
                                LucideIcons.copy,
                                color: _groupDuplicates
                                    ? Colors.white
                                    : (isDark
                                          ? Colors.white54
                                          : Colors.black54),
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Column(
                        children: [
                          Text(
                            'PIC AFTER',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(
                                () =>
                                    _takePhotoAfterScan = !_takePhotoAfterScan,
                              );
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              height: 48,
                              width: 56,
                              decoration: BoxDecoration(
                                color: _takePhotoAfterScan
                                    ? AppColors.primary
                                    : (isDark
                                          ? Colors.white.withValues(alpha: 0.05)
                                          : Colors.black.withValues(
                                              alpha: 0.03,
                                            )),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _takePhotoAfterScan
                                      ? AppColors.primary
                                      : (isDark
                                            ? Colors.white10
                                            : Colors.black12),
                                ),
                              ),
                              child: Icon(
                                LucideIcons.camera,
                                color: _takePhotoAfterScan
                                    ? Colors.white
                                    : (isDark
                                          ? Colors.white54
                                          : Colors.black54),
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Condition
                  const Text(
                    'DEFAULT CONDITION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  Edgy(
                    axis: Axis.horizontal,
                    fadeStart: false,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 24),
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
                                setState(() {
                                  _conditionGrade = isSelected ? null : grade;
                                });
                                if (!isSelected) {
                                  _scrollToGrade(index);
                                }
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
                                            ? Colors.white.withValues(alpha: 0.05)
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
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                  const SizedBox(height: 12),

                  // Grading Method
                  const Text(
                    'GRADING METHOD',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: ['Play-Tested', 'Visual Grade Only'].map((
                      method,
                    ) {
                      final isSelected = _gradingMethod == method;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _gradingMethod = isSelected ? null : method;
                              });
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.accent
                                    : (isDark
                                          ? Colors.white.withValues(alpha: 0.05)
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
                  const SizedBox(height: 12),

                  // Tags
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        FocusScope.of(context).requestFocus(_tagsFocusNode),
                    child: InputDecorator(
                      isFocused: _tagsFocusNode.hasFocus,
                      isEmpty:
                          _tags.isEmpty &&
                          _tagsController.text.replaceAll('\u200B', '').isEmpty,
                      decoration: InputDecoration(
                        labelText: 'TAGS',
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
                          ..._tags.map((tag) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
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
                                  GestureDetector(
                                    onTap: () => _removeTag(tag),
                                    child: const Icon(
                                      Icons.close,
                                      size: 14,
                                      color: Colors.white,
                                    ),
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
                          if (_tags.length < 8)
                            SizedBox(
                              width: 220,
                              child: ValueListenableBuilder<TextEditingValue>(
                                valueListenable: _tagsController,
                                builder: (context, value, child) {
                                  return Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      if (value.text
                                              .replaceAll('\u200B', '')
                                              .isEmpty &&
                                          (_tagsFocusNode.hasFocus ||
                                              _tags.isNotEmpty))
                                        const Text(
                                          'Type tag (comma to add)...',
                                          style: TextStyle(
                                            color: Colors.grey,
                                            fontSize: 14,
                                          ),
                                        ),
                                      TextField(
                                        controller: _tagsController,
                                        focusNode: _tagsFocusNode,
                                        textInputAction: TextInputAction.done,
                                        onChanged: _onTagChanged,
                                        onSubmitted: (val) =>
                                            _onTagChanged('$val,'),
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
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          if (_tags.length >= 8)
                            const Padding(
                              padding: EdgeInsets.only(left: 8.0),
                              child: Text(
                                'Tag limit reached (8/8)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Notes
                  TextFormField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'NOTES',
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white70 : Colors.black87,
                        fontSize: 13,
                      ),
                      alignLabelWithHint: true,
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
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  BouncingButton(
                    onPressed: _save,
                    child: const Text(
                      'SAVE DEFAULTS',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                      ],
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
