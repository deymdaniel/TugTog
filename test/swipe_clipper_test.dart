import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/widgets/queue_item_card.dart';

void main() {
  test('SwipeBackgroundClipper should return empty path when not swiped', () {
    final clipper = SwipeBackgroundClipper(cardRight: 300.0, borderRadius: 16.0);
    final path = clipper.getClip(const Size(300.0, 80.0));
    
    expect(path.getBounds().isEmpty, isTrue);
  });

  test('SwipeBackgroundClipper should return non-empty path when swiped', () {
    final clipper = SwipeBackgroundClipper(cardRight: 200.0, borderRadius: 16.0);
    final path = clipper.getClip(const Size(300.0, 80.0));
    
    expect(path.getBounds().isEmpty, isFalse);
    
    // Bounds should start exactly at cardRight - borderRadius (200 - 16 = 184)
    // and extend to size.width (300)
    final bounds = path.getBounds();
    expect(bounds.left, equals(184.0));
    expect(bounds.right, equals(300.0));
    expect(bounds.top, equals(0.0));
    expect(bounds.bottom, equals(80.0));
  });
}
