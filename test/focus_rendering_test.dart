import 'package:duix/dui.dart';
import 'package:test/test.dart';

const _focusRingColor = 0xFF356AC3;

void main() {
  group('focus rendering', () {
    test('Button draws a focus ring only while focused', () async {
      final button = Button(content: Label(text: 'Action'));
      final window = Window(width: 120, height: 50, content: button);
      await window.show();

      var renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_focusRing(renderer), isEmpty);

      button.focus();
      renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final ring = _focusRing(renderer);
      expect(ring, hasLength(1));
      _expectRect(ring.single.rect, 1, 1, 118, 48);
      expect(ring.single.radiusX, 0);
      expect(ring.single.radiusY, 0);
      expect(ring.single.strokeWidth, 2);

      final other = Button();
      window.content = other;
      renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_focusRing(renderer), isEmpty);
    });

    test('Button template selects a capsule focus ring', () async {
      final button = Button(content: Label(text: 'Aqua'))
        ..template = ControlTemplate<Button>(
          (control) => ContentPresenter(control),
          focusRingShape: FocusRingShape.capsule,
        );
      final window = Window(width: 120, height: 50, content: button);
      await window.show();
      button.focus();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final ring = _focusRing(renderer).single;
      _expectRect(ring.rect, 1, 1, 118, 48);
      expect(ring.radiusX, 24);
      expect(ring.radiusY, 24);
      expect(ring.strokeWidth, 2);
    });

    test(
      'the ring of a button follows the rounded corners of the button',
      () async {
        final button = Button(content: Label(text: 'Aqua'), cornerRadius: 8);
        final window = Window(width: 120, height: 50, content: button);
        await window.show();
        button.focus();
        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);

        final ring = _focusRing(renderer).single;
        expect(ring.radiusX, 8);
        expect(ring.radiusY, 8);
      },
    );

    test('TextBox draws a focus ring together with its caret', () async {
      final box = TextBox(text: 'Text');
      final window = Window(width: 120, height: 30, content: box);
      await window.show();

      var renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_focusRing(renderer), isEmpty);

      box.focus();
      renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_focusRing(renderer), hasLength(1));
      expect(
        renderer.commands.whereType<DrawRectCommand>().where(
          (command) => command.paint.color.value == 0xFF202020,
        ),
        hasLength(1),
      );

      box.isEnabled = false;
      renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_focusRing(renderer), isEmpty);
    });

    test('a control with a glow draws the halo of the focus', () async {
      final button = Button(content: Label(text: 'Action'));
      final window = Window(width: 120, height: 50, content: button);
      await window.show();
      button.focusRingGlow = 4;
      button.focus();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final halo = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.glow != null)
          .single;
      expect(halo.paint.glow?.blurRadius, 4);
      expect(halo.paint.glow?.color.value, _focusRingColor);
      // The halo stands outside of the bounds of the control.
      _expectRect(halo.rect, -1, -1, 122, 52);
      expect(halo.strokeWidth, 2);
      // The solid ring gives way to the halo.
      expect(_focusRing(renderer), isEmpty);
    });
  });
}

List<DrawRoundedRectCommand> _focusRing(RecordingDrawingContext renderer) =>
    renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .where((command) => command.paint.color.value == _focusRingColor)
        .toList();

void _expectRect(
  Rect rect,
  double left,
  double top,
  double width,
  double height,
) {
  expect(rect.left, closeTo(left, 0.0001));
  expect(rect.top, closeTo(top, 0.0001));
  expect(rect.width, closeTo(width, 0.0001));
  expect(rect.height, closeTo(height, 0.0001));
}
