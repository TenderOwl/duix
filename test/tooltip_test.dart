import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A control that counts the presses of the pointer.
final class _Counter extends Control {
  _Counter(this.size);

  final Size size;
  int clicks = 0;

  @override
  bool get isFocusable => false;

  @override
  Size measureCore(Size availableSize) => size;

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, const Paint(Color(0xFF808080)));
  }

  @override
  void onMounted() {
    addHandler(UIElement.pointerDown, (sender, args) => clicks++);
  }
}

/// The window with a button and a hint that belongs to it.
Future<(Window, Button, Tooltip)> _windowWithTooltip({
  Duration delay = Duration.zero,
}) async {
  final button = Button(content: Label(text: 'Save'))
    ..horizontalAlignment = HorizontalAlignment.start
    ..verticalAlignment = VerticalAlignment.top;
  final tooltip = Tooltip(text: 'Saves the file', delay: delay)
    ..attachTo(button);
  final window = Window(width: 320, height: 240, content: button);
  await window.show();
  window.updateLayout();
  return (window, button, tooltip);
}

void main() {
  group('Tooltip', () {
    test('the hint comes when the pointer rests on the element', () async {
      final (window, _, tooltip) = await _windowWithTooltip();

      window.dispatchPointerMove(const Point(5, 5));

      expect(tooltip.isVisible, isTrue);
      expect(window.tooltipLayer.hasContent, isTrue);
      expect(window.tooltipLayer.content, isA<TooltipCard>());
    });

    test('the hint waits for its time', () async {
      final (window, _, tooltip) = await _windowWithTooltip(
        delay: const Duration(milliseconds: 40),
      );

      window.dispatchPointerMove(const Point(5, 5));
      expect(tooltip.isVisible, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(tooltip.isVisible, isTrue);
    });

    test('the hint stands under the element', () async {
      final (window, button, tooltip) = await _windowWithTooltip();

      window.dispatchPointerMove(const Point(5, 5));
      window.updateLayout();

      final area = window.tooltipLayer.contentRect;
      expect(area.top, greaterThanOrEqualTo(button.bounds.bottom));
      expect(area.left, button.bounds.left);
      expect(tooltip.isVisible, isTrue);
    });

    test('the pointer that leaves takes the hint away', () async {
      final (window, _, tooltip) = await _windowWithTooltip();

      window.dispatchPointerMove(const Point(5, 5));
      expect(tooltip.isVisible, isTrue);

      window.dispatchPointerMove(const Point(300, 200));

      expect(tooltip.isVisible, isFalse);
      expect(window.tooltipLayer.hasContent, isFalse);
    });

    test('the hint takes no clicks of the content', () async {
      final counter = _Counter(const Size(320, 240));
      final tooltip = Tooltip(text: 'The hint', delay: Duration.zero)
        ..attachTo(counter);
      final window = Window(width: 320, height: 240, content: counter);
      await window.show();
      window.updateLayout();

      window.dispatchPointerMove(const Point(5, 5));
      expect(tooltip.isVisible, isTrue);

      window.dispatchPointerDown(const Point(100, 100));

      expect(counter.clicks, 1);
    });

    test('the hint that is given back goes away', () async {
      final (window, _, tooltip) = await _windowWithTooltip();

      window.dispatchPointerMove(const Point(5, 5));
      expect(tooltip.isVisible, isTrue);

      tooltip.detach();

      expect(tooltip.isVisible, isFalse);
      expect(tooltip.owner, isNull);
    });

    test('the text of the hint comes at once when there is no delay', () async {
      final (window, _, tooltip) = await _windowWithTooltip();

      window.dispatchPointerMove(const Point(5, 5));
      tooltip.text = 'Another text';

      final card = window.tooltipLayer.content as TooltipCard;
      expect(card.text, 'Another text');
    });

    test('the hint is drawn over the content of the window', () async {
      final (window, _, tooltip) = await _windowWithTooltip();

      window.dispatchPointerMove(const Point(5, 5));
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, isNotEmpty);
      expect(tooltip.isVisible, isTrue);
    });
  });
}
