import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The number of the pixels of the screen in one unit of the layout.
const _scale = 2;

/// The color that a choice takes when the theme gives it no color.
const _choiceColor = 0x5580CFFF;

/// Whether the place falls on a pixel of the screen.
bool _fallsOnPixel(double value) =>
    (value * _scale - (value * _scale).roundToDouble()).abs() < 1e-9;

void main() {
  group('the choice of TextView', () {
    test('draws its rectangles on the whole pixels of the screen', () {
      final document = Document(
        buffer: TextBuffer(
          text: List.generate(
            20,
            (index) => 'Line $index of a text with a few words in it',
          ).join('\n'),
        ),
      );
      final view = TextView(document: document, fontSize: 13);
      final window = Window(width: 240, height: 120, content: view);
      view.mountTo(window);
      window.updateDevicePixelRatio(_scale.toDouble());
      window.updateLayout();

      final buffer = document.buffer;
      buffer.moveCaret(0);
      buffer.moveCaret(document.text.length, extendSelection: true);
      window.updateLayout();

      final context = RecordingDrawingContext();
      view.render(context);

      final rects = context.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.color.value == _choiceColor)
          .toList();
      expect(rects, isNotEmpty);
      for (final command in rects) {
        final rect = command.rect;
        for (final edge in <double>[
          rect.left,
          rect.top,
          rect.right,
          rect.bottom,
        ]) {
          expect(
            _fallsOnPixel(edge),
            isTrue,
            reason: 'the edge $edge must fall on a pixel of the screen',
          );
        }
      }
    });
  });
}
