# Fix: Tapped condition grade chips stay half off-screen

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if" happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/tab-visibility
- **Needs new dependency**: none

## Why

In TugTog's listing form and scanner defaults sheet, the seven Goldmine condition grades (`Mint (M)` through `Poor (P)`) live in a horizontal scrollable row. When a user taps a grade chip that is partially clipped at either edge—or opens the form with a preselected grade like `Very Good Plus (VG+)` or `Good (G)`—nothing scrolls that chip into view, so the selected state can remain cut off. Scrolling the selected chip smoothly to the center of the strip gives immediate confirmation that the right grade is active.

## Where

Every custom horizontal selectable chip/tab bar in `lib/` that lacks `Scrollable.ensureVisible`:

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:1223-1280 — current
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _goldmineGrades.map((grade) {
                          final isSelected = _conditionGrade == grade;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _conditionGrade = grade);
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
                        }).toList(),
                      ),
                    ),
```

```dart
// lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:401-458 — current
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: _goldmineGrades.map((grade) {
                        final isSelected = _conditionGrade == grade;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: InkWell(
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
                      }).toList(),
                    ),
                  ),
```

## The fix

Use Flutter's built-in `Scrollable.ensureVisible` (from the rule article), assigning one `GlobalKey` per grade chip in both widgets. Call `_scrollToGrade(index)` after the first frame (when a grade is initially selected) and whenever the user taps a grade to select it. Because `Scrollable.ensureVisible` scrolls the nearest enclosing `Scrollable` (the horizontal `SingleChildScrollView`), it centers the chip horizontally without scrolling the outer vertical form.

```dart
// target helper & state pattern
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
```

## Steps

1. In `lib/features/listings/presentation/screens/listing_form_screen.dart`, add `_gradeKeys`, schedule the initial post-frame scroll in `initState`, and add `_scrollToGrade`.

   Replace:
   ```dart
   String _conditionGrade = 'Very Good Plus (VG+)';
   String _gradingMethod = 'Visual Grade Only';
   String _mediaType = 'Vinyl';
   bool? _doesSkip;

   List<String> _genres = [];

   String? _successMessage;
   String? _errorMessage;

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
   }
   ```

   With:
   ```dart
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
   ```

2. In `lib/features/listings/presentation/screens/listing_form_screen.dart`, attach `_gradeKeys[index]` to each condition grade chip and call `_scrollToGrade(index)` on tap.

   Replace:
   ```dart
                     SingleChildScrollView(
                       scrollDirection: Axis.horizontal,
                       physics: const BouncingScrollPhysics(),
                       child: Row(
                         children: _goldmineGrades.map((grade) {
                           final isSelected = _conditionGrade == grade;
                           return Padding(
                             padding: const EdgeInsets.only(right: 8.0),
                             child: InkWell(
                               onTap: () {
                                 HapticFeedback.selectionClick();
                                 setState(() => _conditionGrade = grade);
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
                         }).toList(),
                       ),
                     ),
   ```

   With:
   ```dart
                     SingleChildScrollView(
                       scrollDirection: Axis.horizontal,
                       physics: const BouncingScrollPhysics(),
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
   ```

3. In `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart`, add `_gradeKeys`, add `_scrollToGrade`, and schedule the initial post-frame scroll in `initState` when `_conditionGrade` is non-null.

   Replace:
   ```dart
   final List<String> _goldmineGrades = [
     'Mint (M)',
     'Near Mint (NM)',
     'Very Good Plus (VG+)',
     'Very Good (VG)',
     'Good (G)',
     'Fair (F)',
     'Poor (P)',
   ];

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
   }
   ```

   With:
   ```dart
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
   ```

4. In `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart`, attach `_gradeKeys[index]` to each condition chip and call `_scrollToGrade(index)` when selecting a grade (skipping when toggling back to `null`).

   Replace:
   ```dart
                   SingleChildScrollView(
                     scrollDirection: Axis.horizontal,
                     physics: const BouncingScrollPhysics(),
                     child: Row(
                       children: _goldmineGrades.map((grade) {
                         final isSelected = _conditionGrade == grade;
                         return Padding(
                           padding: const EdgeInsets.only(right: 8.0),
                           child: InkWell(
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
                       }).toList(),
                     ),
                   ),
   ```

   With:
   ```dart
                   SingleChildScrollView(
                     scrollDirection: Axis.horizontal,
                     physics: const BouncingScrollPhysics(),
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
   ```

## Check it

- `dart analyze` exits clean.
- `grep -c "Scrollable.ensureVisible" lib/features/listings/presentation/screens/listing_form_screen.dart` → `1`
- `grep -c "key: _gradeKeys\[index\]" lib/features/listings/presentation/screens/listing_form_screen.dart` → `1`
- `grep -c "_goldmineGrades.map(" lib/features/listings/presentation/screens/listing_form_screen.dart` → `0`
- `grep -c "Scrollable.ensureVisible" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `1`
- `grep -c "key: _gradeKeys\[index\]" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `1`
- `grep -c "_goldmineGrades.map(" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `0`

## Don't touch

- `lib/features/profile/presentation/screens/profile_screen.dart` (`ProfileTabBar` uses a non-scrollable fixed-width `Row` with `Expanded` tabs; every tab is always fully visible).
- `lib/features/explore/presentation/widgets/saved_searches_sheet.dart` (`SavedSearchSheetTabBar` uses a non-scrollable fixed-width `Row` with `Expanded` tabs; every tab is always fully visible).
- `lib/features/listings/presentation/screens/item_details_screen.dart` (metadata chips are read-only, not selectable tabs).
- `lib/features/orders/presentation/widgets/status_stepper.dart` (status pills are read-only, not tappable tabs).
- `lib/features/explore/presentation/screens/explore_screen.dart` and `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart` (horizontal carousels of listing/seller cards, not selectable tab bars).
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Condition grade strips in the listing form and scanner defaults sheet now smoothly scroll the selected grade to the center of the row when the view opens or when a user taps a partially visible chip. Open the listing creation/edit form and tap a condition grade near the right edge of the Goldmine strip (like `Poor (P)` or `Fair (F)`) to see it slide fully into view.
