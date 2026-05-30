import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/models/scan_defaults.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:lucide_icons/lucide_icons.dart';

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

  final List<String> _goldmineGrades = [
    'Mint (M)',
    'Near Mint (NM)',
    'Very Good Plus (VG+)',
    'Very Good (VG)',
    'Good (G)',
    'Fair (F)',
    'Poor (P)'
  ];

  @override
  void initState() {
    super.initState();
    _priceController =
        TextEditingController(text: widget.initialDefaults?.price ?? '');
    _notesController =
        TextEditingController(text: widget.initialDefaults?.notes ?? '');
    _conditionGrade = widget.initialDefaults?.condition;
    _gradingMethod = widget.initialDefaults?.gradingMethod;
    _takePhotoAfterScan = widget.initialDefaults?.takePhotoAfterScan ?? false;
  }

  @override
  void dispose() {
    _priceController.dispose();
    _notesController.dispose();
    super.dispose();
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
      ),
    );
  }

  void _clear() {
    HapticFeedback.lightImpact();
    setState(() {
      _priceController.clear();
      _notesController.clear();
      _conditionGrade = null;
      _gradingMethod = null;
      _takePhotoAfterScan = false;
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
                ? const Color(0xFF18181B).withOpacity(0.8)
                : Colors.white.withOpacity(0.85),
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white10 : Colors.black12,
                width: 1,
              ),
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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
                    'Values set here will automatically be applied to every item you scan in this session.',
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.black54,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Price Input
                  TextFormField(
                    controller: _priceController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      labelText: 'DEFAULT PRICE (PHP)',
                      prefixText: '₱ ',
                      filled: true,
                      fillColor: isDark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.black.withOpacity(0.03),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Condition
                  const Text(
                    'DEFAULT CONDITION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _goldmineGrades.map((grade) {
                      final isSelected = _conditionGrade == grade;
                      return InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _conditionGrade = isSelected ? null : grade;
                          });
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
                                    ? Colors.white.withOpacity(0.05)
                                    : Colors.black.withOpacity(0.03)),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : Colors.transparent,
                            ),
                          ),
                          child: Text(
                            grade,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : Colors.black87),
                              fontWeight:
                                  isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // Grading Method
                  const Text(
                    'GRADING METHOD',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: ['Play-Tested', 'Visual Grade Only']
                        .map((method) {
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
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.accent
                                    : (isDark
                                        ? Colors.white.withOpacity(0.05)
                                        : Colors.black.withOpacity(0.03)),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.accent
                                      : Colors.transparent,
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
                  const SizedBox(height: 24),

                  // Take Photo After Scan
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.black.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(LucideIcons.camera, size: 20, color: AppColors.primary),
                            const SizedBox(width: 12),
                            const Text(
                              'Picture After Scan',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Switch(
                          value: _takePhotoAfterScan,
                          activeColor: AppColors.primary,
                          onChanged: (val) {
                            HapticFeedback.selectionClick();
                            setState(() => _takePhotoAfterScan = val);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Notes
                  TextFormField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'DEFAULT NOTES',
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor: isDark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.black.withOpacity(0.03),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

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
          ),
        ),
      ),
    );
  }
}
