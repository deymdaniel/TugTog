import 'package:flutter/animation.dart';

/// Shared motion tokens for TugTog (curves, durations, and sheet springs).
abstract final class AppMotion {
  /// Strong ease-out for UI entrances, exits, and tactile press feedback.
  static const Curve easeOut = Cubic(0.23, 1.0, 0.32, 1.0);

  /// Strong ease-in-out for on-screen element movement / morphing.
  static const Curve easeInOut = Cubic(0.77, 0.0, 0.175, 1.0);

  /// iOS-like drawer / sheet curve.
  static const Curve easeDrawer = Cubic(0.32, 0.72, 0.0, 1.0);

  /// Gentle curve for color and opacity state transitions.
  static const Curve easeColor = Curves.ease;

  /// Tactile button / pill press feedback (100–160ms budget).
  static const Duration press = Duration(milliseconds: 120);

  /// Fast state transitions (chips, hover/color, quick exits).
  static const Duration fast = Duration(milliseconds: 150);

  /// Standard UI transitions (selects, crossfades, step height).
  static const Duration normal = Duration(milliseconds: 200);

  /// Modal / bottom sheet entrance duration (iOS-weighted critically damped).
  static const Duration sheetEnter = Duration(milliseconds: 400);

  /// Modal / bottom sheet exit duration.
  static const Duration sheetExit = Duration(milliseconds: 260);

  /// SwiftUI .smooth critically damped springs for bottom sheets (400ms in, 260ms out).
  static const SpringDescription sheetEnterSpring = SpringDescription(
    mass: 1,
    stiffness: 246.7,
    damping: 31.4,
  );

  static const SpringDescription sheetExitSpring = SpringDescription(
    mass: 1,
    stiffness: 584.0,
    damping: 48.3,
  );
}
