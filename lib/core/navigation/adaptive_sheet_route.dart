import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

extension WidgetX on Widget {
  Route<T> asAdaptiveSheetRoute<T>() {
    final bool isIos = defaultTargetPlatform == .iOS;

    if (isIos) {
      return StupidSimpleCupertinoSheetRoute(
        child: this,
      );
    } else {
      return StupidSimpleSheetRoute(
        child: this,
      );
    }
  }
}
