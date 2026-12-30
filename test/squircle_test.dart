import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The window with a surface that holds a label.
Future<(Window, Surface)> _windowWithSurface({
  void Function(Surface surface)? tune,
}) async {
  final surface = Surface(content: Label(text: 'Hello'));
  tune?.call(surface);
  final window = Window(width: 240, height: 160, content: surface);
  await window.show();
  window.updateLayout();
  return (window, surface);
}

void main() {
  group('The squircle', () {
    test('a surface with a smooth corner paints a squircle', () async {
      final (window, surface) = await _windowWithSurface(
        tune: (surface) {
          surface.cornerRadius = 12;
          surface.cornerSmoothing = 0.6;
        },
      );
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final squircle = renderer.commands
          .whereType<DrawSquircleRectCommand>()
          .toList();
      expect(squircle, isNotEmpty);
      expect(squircle.first.radiusX, 12);
      expect(squircle.first.smoothing, 0.6);
      // The body of a smooth surface is a squircle and not a round rectangle.
      expect(
        renderer.commands.whereType<DrawRoundedRectCommand>().where(
          (command) => command.strokeWidth == 0,
        ),
        isEmpty,
      );
      expect(surface.resolvedCornerSmoothing, 0.6);
    });

    test('a surface without smoothing keeps the round corner', () async {
      final (window, surface) = await _windowWithSurface(
        tune: (surface) => surface.cornerRadius = 12,
      );
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(renderer.commands.whereType<DrawSquircleRectCommand>(), isEmpty);
      expect(
        renderer.commands.whereType<DrawRoundedRectCommand>().where(
          (command) => command.strokeWidth == 0,
        ),
        isNotEmpty,
      );
      expect(surface.resolvedCornerSmoothing, 0);
    });

    test('the smoothing of a shape without a radius is nothing', () async {
      final (window, surface) = await _windowWithSurface(
        tune: (surface) {
          surface.cornerRadius = 0;
          surface.cornerSmoothing = 0.6;
        },
      );
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(surface.resolvedCornerSmoothing, 0);
      expect(renderer.commands.whereType<DrawSquircleRectCommand>(), isEmpty);
    });

    test('the smoothing never leaves the range of a number', () async {
      final (window, surface) = await _windowWithSurface(
        tune: (surface) {
          surface.cornerRadius = 12;
          surface.cornerSmoothing = 4;
        },
      );

      expect(surface.resolvedCornerSmoothing, 1);
      expect(window.resolvedCornerSmoothing, 0);
    });

    test('the dialog paints a squircle', () async {
      final dialog = MessageBox(title: 'Save the file?');
      dialog.cornerRadius = 12;
      dialog.cornerSmoothing = 0.6;
      // The window has room for the card of the dialog, so the dialog stands
      // in the middle of it.
      final window = Window(width: 800, height: 600, content: Label(text: 'T'));
      await window.show();
      window.showDialog(dialog);
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      expect(dialog.resolvedPresentation, DialogPresentation.dialog);
      final squircle = renderer.commands
          .whereType<DrawSquircleRectCommand>()
          .toList();
      expect(squircle, isNotEmpty);
      expect(squircle.first.smoothing, 0.6);
    });

    test('the sheet of a narrow window paints a path of its own', () async {
      final dialog = MessageBox(title: 'Save the file?');
      dialog.cornerRadius = 12;
      dialog.cornerSmoothing = 0.6;
      // The window is too narrow for the card, so the dialog becomes a sheet
      // at the bottom of it.
      final window = Window(width: 300, height: 200, content: Label(text: 'T'));
      await window.show();
      window.showDialog(dialog);
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      expect(dialog.resolvedPresentation, DialogPresentation.bottomSheet);
      // The body of a sheet is a path with round upper corners, so the
      // squircle of the card is not painted.
      expect(renderer.commands.whereType<DrawPathCommand>(), isNotEmpty);
      expect(renderer.commands.whereType<DrawSquircleRectCommand>(), isEmpty);
    });

    test('the menu paints a squircle', () async {
      final menu = Menu(items: [MenuItem(text: 'Open')]);
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      menu.cornerRadius = 12;
      menu.cornerSmoothing = 0.6;

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final squircle = renderer.commands
          .whereType<DrawSquircleRectCommand>()
          .toList();
      expect(squircle, isNotEmpty);
      expect(squircle.first.smoothing, 0.6);
    });

    test('the toast paints a squircle', () async {
      final toast = Toast(title: 'Saved');
      toast.cornerRadius = 12;
      toast.cornerSmoothing = 0.6;
      final window = Window(width: 240, height: 200, content: toast);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final squircle = renderer.commands
          .whereType<DrawSquircleRectCommand>()
          .toList();
      expect(squircle, isNotEmpty);
      expect(squircle.first.smoothing, 0.6);
    });

    test('the hint paints a squircle', () async {
      final card = TooltipCard(text: 'A hint');
      card.cornerRadius = 12;
      card.cornerSmoothing = 0.6;
      final window = Window(width: 240, height: 200, content: Label(text: 'T'));
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      card.render(renderer);

      final squircle = renderer.commands
          .whereType<DrawSquircleRectCommand>()
          .toList();
      expect(squircle, isNotEmpty);
      expect(squircle.first.smoothing, 0.6);
    });
  });
}
