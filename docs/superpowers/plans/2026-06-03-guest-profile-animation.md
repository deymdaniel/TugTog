# Guest Profile Animation Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign the guest profile scanning animation to follow a structured loop where the barcode scans, fades out, pops up album art, holds, and fades back in for the next item.

**Architecture:** We will replace manual `controller.value` math with pre-defined declarative `TweenSequence` and `Interval` animations mapped to a single `AnimationController` (4200ms duration). The album mockup UI will be updated for visual polish to align with `DESIGN.md`.

**Tech Stack:** Flutter, Dart, `flutter_svg`

---

### Task 1: Create Widget Test for GuestProfileView

**Files:**
- Create: `test/guest_profile_view_test.dart`

- [ ] **Step 1: Write the widget test**

Create the file `test/guest_profile_view_test.dart` with the following contents:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/widgets/guest_profile_view.dart';
import 'package:tugtog/widgets/bouncing_button.dart';

void main() {
  testWidgets('GuestProfileView displays initial state components', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const MaterialApp(
        home: GuestProfileView(),
      ),
    );

    // Verify key guest profile static texts are present.
    expect(find.text('PROFILE'), findsOneWidget);
    expect(find.text('Unlock the full TugTog experience'), findsOneWidget);
    expect(find.byType(BouncingButton), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it passes**

Run the following command:
```bash
flutter test test/guest_profile_view_test.dart
```
Expected: PASS

- [ ] **Step 3: Commit the test**

```bash
git add test/guest_profile_view_test.dart
git commit -m "test: add initial widget test for GuestProfileView"
```

---

### Task 2: Implement Animation Timeline using TweenSequences

**Files:**
- Modify: `lib/widgets/guest_profile_view.dart`

- [ ] **Step 1: Declare the TweenSequence animations**

Open `lib/widgets/guest_profile_view.dart`. Add the animation variables to `_GuestProfileViewState` class:
```dart
  late Animation<double> _barcodeOpacity;
  late Animation<double> _laserPosition;
  late Animation<double> _laserOpacity;
  late Animation<double> _albumScale;
  late Animation<double> _albumOpacity;
```

- [ ] **Step 2: Initialize animations in `initState`**

Modify the `initState` method in `lib/widgets/guest_profile_view.dart` to initialize the animations with the exact intervals from the spec:
```dart
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );

    _barcodeOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 30), // 0.0 -> 0.30
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeOut)), weight: 10), // 0.30 -> 0.40
      TweenSequenceItem(tween: ConstantTween<double>(0.0), weight: 45), // 0.40 -> 0.85
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 15), // 0.85 -> 1.00
    ]).animate(_controller);

    _laserPosition = Tween<double>(begin: 24.0, end: 132.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.30, curve: Curves.easeInOutSine),
      ),
    );

    _laserOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 30), // 0.0 -> 0.30
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 5), // 0.30 -> 0.35
      TweenSequenceItem(tween: ConstantTween<double>(0.0), weight: 65), // 0.35 -> 1.00
    ]).animate(_controller);

    _albumScale = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(0.0), weight: 40), // 0.0 -> 0.40
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack)), weight: 15), // 0.40 -> 0.55
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 30), // 0.55 -> 0.85
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.9).chain(CurveTween(curve: Curves.easeInOut)), weight: 15), // 0.85 -> 1.00
    ]).animate(_controller);

    _albumOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(0.0), weight: 40), // 0.0 -> 0.40
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0), weight: 10), // 0.40 -> 0.50
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 35), // 0.50 -> 0.85
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 15), // 0.85 -> 1.00
    ]).animate(_controller);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            _sequenceIndex = (_sequenceIndex + 1) % _albumCovers.length;
          });
        }
        _controller.forward(from: 0.0);
      }
    });

    _controller.forward();
  }
```

- [ ] **Step 3: Update build method to render Tween values and style elements**

Replace the `AnimatedBuilder` section in `lib/widgets/guest_profile_view.dart` (lines 88 to 211) to bind to the new Tween sequence variables and apply the updated visual styles (size `120x120`, border radius `16`, and glow effects):
```dart
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // Custom Barcode SVG replica
                          Opacity(
                            opacity: _barcodeOpacity.value,
                            child: SvgPicture.asset(
                              'Barcode.svg',
                              width: 160,
                              height: 160,
                              colorFilter: ColorFilter.mode(
                                isDark ? Colors.white24 : Colors.black26,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                          
                          // Animated Scanning Red Line
                          Positioned(
                            top: _laserPosition.value,
                            left: 10,
                            right: 10,
                            child: Opacity(
                              opacity: _laserOpacity.value,
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.redAccent,
                                  borderRadius: BorderRadius.circular(2),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.redAccent.withValues(alpha: 0.6),
                                      blurRadius: 12,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          
                          // Album Art Popup
                          if (_albumOpacity.value > 0.0)
                            Positioned.fill(
                              child: Center(
                                child: Transform.scale(
                                  scale: _albumScale.value,
                                  child: Opacity(
                                    opacity: _albumOpacity.value,
                                    child: Container(
                                      width: 120,
                                      height: 120,
                                      decoration: BoxDecoration(
                                        color: isDark ? Colors.white10 : Colors.black12,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isDark ? Colors.white12 : Colors.black12,
                                          width: 1.0,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.15),
                                            blurRadius: 16,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Image.asset(
                                        _albumCovers[_sequenceIndex],
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
```

- [ ] **Step 4: Run unit tests to verify no regressions**

Run command:
```bash
flutter test test/guest_profile_view_test.dart
```
Expected: PASS

- [ ] **Step 5: Commit changes**

```bash
git add lib/widgets/guest_profile_view.dart
git commit -m "feat: redesign guest profile scan animation using TweenSequences"
```
