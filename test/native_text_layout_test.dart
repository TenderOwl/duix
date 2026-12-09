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
}
