@Tags(['native'])
library;

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/native_text_layout.dart';
import 'package:test/test.dart';

/// The text layout of the native backend.
void main() {
  test('a text without a room gets an empty layout', () {
    final bindings = NativeBindings.open();
    final factory = NativeTextLayoutFactory(bindings);

    final layout = factory.create(
      const TextLayoutOptions(
        text: 'Text',
        fontSize: 14,
        maxWidth: 0,
        scale: 1,
      ),
    );

    expect(layout.width, 0);
    expect(layout.height, 0);
    expect(layout.baseline, 0);
  });

  test('the object of a text takes a box of its own size', () {
    final bindings = NativeBindings.open();
    final factory = NativeTextLayoutFactory(bindings);

    final layout = factory.create(
      const TextLayoutOptions(
        text: 'a\u{FFFC}b',
        fontSize: 14,
        maxWidth: 400,
        scale: 1,
        placeholders: [
          TextLayoutPlaceholder(start: 1, end: 2, width: 120, height: 80),
        ],
      ),
    );

    final rects = layout.placeholderRects();

    expect(rects, hasLength(1));
    // The backend measures in the floats of a single precision, so the size
    // of the box is close to the size that was asked for.
    expect(rects.first.width, closeTo(120, 0.5));
    expect(rects.first.height, closeTo(80, 0.5));
    expect(rects.first.left, greaterThan(0));
  });

  test('the text without an object has no boxes', () {
    final bindings = NativeBindings.open();
    final factory = NativeTextLayoutFactory(bindings);

    final layout = factory.create(
      const TextLayoutOptions(
        text: 'Text',
        fontSize: 14,
        maxWidth: 400,
        scale: 1,
      ),
    );

    expect(layout.placeholderRects(), isEmpty);
  });
}
