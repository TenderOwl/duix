import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The window with a surface that holds a label.
Future<(Window, Surface, Label)> _windowWithSurface({
  void Function(Surface surface)? tune,
}) async {
  final label = Label(text: 'Hello');
  final surface = Surface(content: label);
  tune?.call(surface);
  final window = Window(width: 240, height: 160, content: surface);
  await window.show();
  window.updateLayout();
  return (window, surface, label);
}

void main() {
  group('Surface', () {
    test('the surface keeps the room around its content', () async {
      final (_, surface, _) = await _windowWithSurface(
        tune: (surface) => surface.padding = const EdgeInsets.all(10),
      );

      expect(surface.desiredSize.width, greaterThan(20));
      expect(surface.desiredSize.height, greaterThan(20));
    });

    test('the surface paints a round body', () async {
      final (window, surface, _) = await _windowWithSurface(
        tune: (surface) => surface.cornerRadius = 8,
      );
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, isNotEmpty);
      expect(rounded.first.radiusX, 8);
      expect(surface.resolvedBackground, const Color(0xFFFFFFFF));
    });

    test('the surface puts its content inside its room', () async {
      final (window, surface, label) = await _windowWithSurface(
        tune: (surface) => surface.padding = const EdgeInsets.all(10),
      );

      window.updateLayout();

      expect(label.bounds.left, greaterThanOrEqualTo(surface.bounds.left));
      expect(
        label.bounds.left,
        greaterThanOrEqualTo(surface.bounds.left + 10 - 0.001),
      );
    });

    test('the card stands above the content and casts a shadow', () async {
      final card = Card(content: Label(text: 'Hello'));

      expect(card.resolvedLook.hasShadow, isTrue);

      final flat = Surface(content: Label(text: 'Hello'));
      expect(flat.resolvedLook.hasShadow, isFalse);
    });

    test('the card paints the shadow under its body', () async {
      final card = Card(content: Label(text: 'Hello'));
      final window = Window(width: 240, height: 160, content: card);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final filled = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.strokeWidth == 0)
          .toList();
      expect(filled, isNotEmpty);
      expect(filled.first.paint.shadow, isNotNull);
    });

    test('the theme paints the surface and the card', () async {
      final card = Card(content: Label(text: 'Hello'));
      final window = Window(width: 240, height: 160, content: card)
        ..theme = blueprintTheme(isDark: false);
      await window.show();
      window.updateLayout();

      expect(card.resolvedBackground, const Color(0xFFFFFFFF));
      expect(card.resolvedLook.hasShadow, isTrue);
    });
  });
}
