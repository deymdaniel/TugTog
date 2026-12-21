// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoSheetTransition;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';

/// Shows a modal sheet anchored to the bottom edge of the screen.
///
/// A spring-driven replacement for showModalBottomSheet. The sheet enters
/// and exits on smooth springs, and dragging it drives the route animation
/// directly, so the velocity of a released fling is carried into the open
/// or close spring.
///
/// The sheet surface comes from [SheetContainer] when [useSheetContainer] is
/// true; the widget returned by [builder] brings only its content and padding.
/// Pass `useSheetContainer: false` only for sheets that render their own
/// translucent [BackdropFilter] surface.
///
/// Returns a [Future] that resolves to the value passed to [Navigator.pop]
/// when the sheet is closed.
Future<T?> showSpringBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useSheetContainer = true,
}) {
  return Navigator.of(context).push(
    SpringSheetRoute<T>(
      builder: builder,
      useSheetContainer: useSheetContainer,
    ),
  );
}

/// A route that shows a spring-driven modal sheet at the bottom of the
/// screen.
class SpringSheetRoute<T> extends PopupRoute<T> {
  SpringSheetRoute({
    required this.builder,
    this.useSheetContainer = true,
    super.settings,
  });

  /// Builds the content of the sheet.
  final WidgetBuilder builder;

  /// Whether to wrap the content in [SheetContainer].
  final bool useSheetContainer;

  // SwiftUI's .smooth spring from AppMotion: critically damped, at 300ms in and 200ms out.
  static const SpringDescription _enterSpring = AppMotion.sheetEnterSpring;
  static const SpringDescription _exitSpring = AppMotion.sheetExitSpring;

  // Resistance applied when dragging past fully open (iOS-style rubber-band).
  static const double _overdragResistance = 14;

  // Thresholds past which a released drag closes the sheet: fling speed in
  // sheet heights per second, or resting position as a fraction of height.
  static const double _closeVelocity = 0.65;
  static const double _closePosition = 0.35;

  // Release velocity in sheet heights per second (positive is downward),
  // carried from the drag into the close simulation.
  double? _releaseVelocity;

  bool _popped = false;

  @override
  Color? get barrierColor => const Color(0x8A000000);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => AppMotion.sheetEnter;

  @override
  Duration get reverseTransitionDuration => AppMotion.sheetExit;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        bool allowSnapshotting,
        Widget? child,
      ) {
        if (MediaQuery.disableAnimationsOf(context)) {
          return child;
        }
        return CupertinoSheetTransition.delegateTransition(
          context,
          animation,
          secondaryAnimation,
          allowSnapshotting,
          child,
        );
      };

  // The scrim fades with the clamped animation so that dragging past fully
  // open does not push the barrier curve out of range. The slide reads the
  // raw controller.
  @override
  Animation<double>? get animation {
    final Animation<double>? raw = super.animation;
    if (raw == null) return null;

    return _ClampedAnimation(raw);
  }

  @override
  AnimationController createAnimationController() {
    return AnimationController.unbounded(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      vsync: navigator!,
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) {
    final double velocity = _releaseVelocity ?? 0;
    _releaseVelocity = null;

    return SpringSimulation(
      forward ? _enterSpring : _exitSpring,
      controller?.value ?? 0,
      forward ? 1 : 0,
      -velocity,
      snapToEnd: true,
    );
  }

  @override
  bool didPop(T? result) {
    _popped = true;

    return super.didPop(result);
  }

  void _startDrag() {
    if (_popped) return;
    controller?.stop();
  }

  void _dragBy(double relativeDelta) {
    if (_popped) return;

    final AnimationController controller = this.controller!;

    double delta = relativeDelta;
    if (controller.value > 1) {
      final double overshoot = controller.value - 1;
      delta *= 1 / (1 + overshoot * _overdragResistance);
    }
    controller.value -= delta;
  }

  void _endDrag(double relativeVelocity) {
    if (_popped) return;
    final AnimationController controller = this.controller!;
    final double value = controller.value;

    if (value > 1) {
      // Dragged past fully open. Settle back, damping the velocity by the
      // same resistance that was applied while dragging.
      final double overshoot = value - 1;
      final double damped =
          relativeVelocity / (1 + overshoot * _overdragResistance);
      controller.animateWith(
        SpringSimulation(_enterSpring, value, 1, -damped, snapToEnd: true),
      );

      return;
    }

    final bool close = switch (relativeVelocity) {
      > _closeVelocity => true,
      < -_closeVelocity => false,
      _ => value < _closePosition,
    };

    if (close) {
      _releaseVelocity = relativeVelocity;
      navigator?.pop();
    } else {
      controller.animateWith(
        SpringSimulation(
          _enterSpring,
          value,
          1,
          -relativeVelocity,
          snapToEnd: true,
        ),
      );
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Widget sheetChild = Builder(
      builder: (context) {
        // Drag deltas are normalized by the sheet's own height, so the
        // gesture and the route animation share one coordinate space.
        double height() => context.size?.height ?? 1;

        final Widget content = useSheetContainer
            ? SheetContainer(child: builder(context))
            : Material(
                type: MaterialType.transparency,
                child: builder(context),
              );

        return GestureDetector(
          excludeFromSemantics: true,
          onVerticalDragDown: (_) => _startDrag(),
          onVerticalDragUpdate: (details) {
            _dragBy(details.primaryDelta! / height());
          },
          onVerticalDragEnd: (details) {
            _endDrag(details.velocity.pixelsPerSecond.dy / height());
          },
          onVerticalDragCancel: () {
            _endDrag(0);
          },
          child: SizedBox(
            width: double.infinity,
            child: content,
          ),
        );
      },
    );

    if (disableAnimations) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: FadeTransition(
          opacity: _ClampedAnimation(controller!),
          child: sheetChild,
        ),
      );
    }

    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: controller!,
        builder: (context, child) {
          return FractionalTranslation(
            translation: Offset(0, 1 - controller!.value),
            child: child,
          );
        },
        child: sheetChild,
      ),
    );
  }
}

/// The surface for sheets shown with [showSpringBottomSheet]: theme surface
/// color with rounded top corners matching [AppTheme.borderRadius] (20.0).
class SheetContainer extends StatelessWidget {
  const SheetContainer({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      type: MaterialType.transparency,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(20),
        ),
        child: ColoredBox(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          child: child,
        ),
      ),
    );
  }
}

/// An animation that forwards [parent] with its value clamped to the range
/// 0.0 to 1.0, for consumers such as the modal barrier that should not see
/// values past fully open.
class _ClampedAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _ClampedAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value => parent.value.clamp(0.0, 1.0);
}
