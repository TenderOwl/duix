import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('The frame of a window', () {
    test(
      'a window without the frame of the system rounds its corners',
      () async {
        final window =
            Window(width: 300, height: 200, content: Label(text: 'Text'))
              ..hasSystemFrame = false
              ..cornerRadius = 9;
        await window.show();

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);

        // The drawing of the window is cut to the rounded shape, so the fill of
        // the button that closes the window follows the rounding of the corner.
        final clip = renderer.commands.whereType<PushClipRRectCommand>().single;
        expect(clip.rect.width, 300);
        expect(clip.rect.height, 200);
        expect(clip.radiusX, 9);
        expect(clip.radiusY, 9);
      },
    );

    test(
      'a window with a smooth corner cuts the drawing to a squircle',
      () async {
        final window =
            Window(width: 300, height: 200, content: Label(text: 'Text'))
              ..hasSystemFrame = false
              ..cornerRadius = 12
              ..cornerSmoothing = 0.6;
        await window.show();

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);

        // The cut of the corners follows the smooth shape, so the fill of the
        // button that closes the window follows it as well.
        final clip = renderer.commands
            .whereType<PushClipSquircleCommand>()
            .single;
        expect(clip.rect.width, 300);
        expect(clip.rect.height, 200);
        expect(clip.radiusX, 12);
        expect(clip.smoothing, 0.6);
        expect(renderer.commands.whereType<PushClipRRectCommand>(), isEmpty);
      },
    );

    test('the line of a smooth window is a squircle too', () async {
      final window =
          Window(width: 300, height: 200, content: Label(text: 'Text'))
            ..hasSystemFrame = false
            ..cornerRadius = 12
            ..cornerSmoothing = 0.6
            ..borderColor = const Color(0x26000000);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final border = renderer.commands
          .whereType<DrawSquircleRectCommand>()
          .single;
      expect(border.paint.color.value, 0x26000000);
      expect(border.paint.strokeWidth, 1);
      expect(border.smoothing, 0.6);
      expect(renderer.commands.whereType<DrawRoundedRectCommand>(), isEmpty);
    });

    test('the host hears about the smoothing of the corners', () async {
      final host = _FrameHost();
      final window = Window(
        width: 300,
        height: 200,
        content: Label(text: 'Text'),
      )..frameHandler = host;
      await window.show();

      window.hasSystemFrame = false;
      window.cornerRadius = 12;
      window.cornerSmoothing = 0.6;

      expect(host.smoothings.last, 0.6);
      expect(window.resolvedCornerSmoothing, 0.6);
    });

    test(
      'a window with the frame of the system keeps the corners of it',
      () async {
        final window = Window(
          width: 300,
          height: 200,
          content: Label(text: 'Text'),
        )..cornerRadius = 9;
        await window.show();

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);

        expect(renderer.commands.whereType<PushClipRRectCommand>(), isEmpty);
      },
    );

    test('the line around the window stands over everything', () async {
      final window =
          Window(width: 300, height: 200, content: Label(text: 'Text'))
            ..hasSystemFrame = false
            ..cornerRadius = 9
            ..borderColor = const Color(0x26000000);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final commands = renderer.commands;
      final border = commands.whereType<DrawRoundedRectCommand>().single;
      expect(border.paint.color.value, 0x26000000);
      expect(border.paint.strokeWidth, 1);
      expect(border.radiusX, closeTo(8.5, 0.001));
      // The line is drawn after the content of the window, so it stands over
      // the button that closes the window as well.
      final text = commands.whereType<DrawTextCommand>().single;
      expect(commands.indexOf(border), greaterThan(commands.indexOf(text)));
    });

    test(
      'a window without the frame of the system keeps the alpha of its pixels',
      () async {
        final window = Window(
          width: 300,
          height: 200,
          content: Label(text: 'Text'),
        );
        await window.show();

        // A window with the frame of the system is opaque, and a window that
        // draws the frame of its own keeps the alpha of every pixel of it, so
        // the corners of the window can be round and smooth.
        expect(window.wantsTransparentFrame, isFalse);

        window.hasSystemFrame = false;
        expect(window.wantsTransparentFrame, isTrue);
      },
    );

    test('the host hears about the corners of the window', () async {
      final host = _FrameHost();
      final window = Window(
        width: 300,
        height: 200,
        content: Label(text: 'Text'),
      )..frameHandler = host;
      await window.show();

      window.hasSystemFrame = false;
      window.cornerRadius = 12;

      expect(host.radii, [0, 12]);
      expect(window.resolvedCornerRadius, 12);

      // A window with the frame of the system has the corners of the system.
      window.hasSystemFrame = true;
      expect(window.resolvedCornerRadius, 0);
      expect(host.radii.last, 0);
    });
  });
}

/// A host that keeps the radius of the corners the window names.
final class _FrameHost implements WindowFrameHandler {
  final radii = <double>[];
  final smoothings = <double>[];

  @override
  void setWindowBordered(Window window, bool bordered) {}

  @override
  void setWindowDragRegions(Window window, List<Rect> regions) {}

  @override
  void setWindowResizeBorder(Window window, double thickness) {}

  @override
  void setWindowCornerRadius(Window window, double radius) {
    radii.add(radius);
  }

  @override
  void setWindowCornerSmoothing(Window window, double smoothing) {
    smoothings.add(smoothing);
  }

  @override
  void minimizeWindow(Window window) {}

  @override
  void maximizeWindow(Window window) {}

  @override
  void restoreWindow(Window window) {}

  @override
  bool isWindowMaximized(Window window) => false;
}
