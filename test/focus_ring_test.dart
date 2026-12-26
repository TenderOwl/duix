import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The commands of a frame that stroke a shape: the ring of the focus is the
/// only line a button without a frame draws.
List<DrawRoundedRectCommand> _lines(RecordingDrawingContext recorder) =>
    recorder.commands
        .whereType<DrawRoundedRectCommand>()
        .where((command) => command.strokeWidth > 0)
        .toList();

RecordingDrawingContext _render(Window window) {
  window.updateLayout();
  final recorder = RecordingDrawingContext();
  window.renderFrame(recorder);
  return recorder;
}

void main() {
  group('the ring of the focus', () {
    test('stands outside of the bounds and has no blur', () async {
      final button = Button(content: Label(text: 'Go'), cornerRadius: 8)
        ..focusRingOffset = 2.5
        ..focusRingWidth = 3
        ..focusRingGlow = 0;
      final window = Window(width: 240, height: 120, content: button);
      await window.show();
      window.dispatchKeyDown('tab');

      final ring = _lines(_render(window)).single;

      expect(ring.paint.glow, isNull);
      expect(ring.strokeWidth, 3);
      expect(ring.rect.left, closeTo(button.bounds.left - 2.5, 0.01));
      expect(ring.rect.top, closeTo(button.bounds.top - 2.5, 0.01));
      expect(ring.rect.width, closeTo(button.bounds.width + 5, 0.01));
      expect(ring.rect.height, closeTo(button.bounds.height + 5, 0.01));
      // The corners of the ring follow the corners of the control.
      expect(ring.radiusX, closeTo(8 + 2.5, 0.01));
    });

    test('reaches as far as it stands from the edge of the control', () {
      final button = Button(content: Label(text: 'Go'))
        ..focusRingOffset = 2.5
        ..focusRingWidth = 3;

      expect(button.paintReach, closeTo(4, 0.01));
    });

    test('stands inside the bounds when it has no offset', () async {
      final button = Button(content: Label(text: 'Go'), cornerRadius: 8);
      final window = Window(width: 240, height: 120, content: button);
      await window.show();
      window.dispatchKeyDown('tab');

      final ring = _lines(_render(window)).single;

      expect(ring.rect.left, closeTo(button.bounds.left + 1, 0.01));
      expect(ring.rect.width, closeTo(button.bounds.width - 2, 0.01));
      expect(button.paintReach, 0);
    });

    test('comes only with the keyboard when the theme asks for it', () async {
      final button = Button(content: Label(text: 'Go'))
        ..focusRingKeyboardOnly = true;
      final window = Window(width: 240, height: 120, content: button);
      await window.show();
      window.updateLayout();

      // The pointer takes the focus: the control is focused and keeps its own
      // frame, and no ring stands around it.
      final center = Point(
        button.bounds.left + button.bounds.width / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(center);
      window.dispatchPointerUp(center);

      expect(button.isFocused, isTrue);
      expect(button.showsFocusRing, isFalse);
      expect(_lines(_render(window)), isEmpty);

      // A key press makes the focus come from the keyboard, so the ring
      // appears around the control that already holds the focus.
      window.dispatchKeyDown('a');

      expect(button.showsFocusRing, isTrue);
      expect(_lines(_render(window)), hasLength(1));
    });

    test('comes with the pointer when the theme does not ask for it', () async {
      final button = Button(content: Label(text: 'Go'));
      final window = Window(width: 240, height: 120, content: button);
      await window.show();
      window.updateLayout();

      final center = Point(
        button.bounds.left + button.bounds.width / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(center);
      window.dispatchPointerUp(center);

      expect(button.showsFocusRing, isTrue);
      expect(_lines(_render(window)), hasLength(1));
    });
  });
}
