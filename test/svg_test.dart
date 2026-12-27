import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:test/test.dart';

void main() {
  group('SVG', () {
    test('the size of the picture comes from the viewBox', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 24 24"><rect width="24" height="24"/></svg>',
      );

      expect(picture.size, const Size(24, 24));
    });

    test('the size of the picture comes from the width and the height', () {
      final picture = parseSvg(
        '<svg width="32" height="16" viewBox="0 0 24 24"></svg>',
      );

      expect(picture.size, const Size(32, 16));
    });

    test('a rectangle becomes a shape with a fill', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 24 24">'
        '<rect x="2" y="4" width="20" height="16" fill="#3584e4"/>'
        '</svg>',
      );

      expect(picture.shapes, hasLength(1));
      final shape = picture.shapes.single;
      expect(shape.fill?.color, const Color(0xFF3584E4));
      expect(shape.stroke, isNull);
      final bounds = shape.path.bounds;
      expect(bounds?.left, 2);
      expect(bounds?.top, 4);
      expect(bounds?.width, 20);
      expect(bounds?.height, 16);
    });

    test('a circle becomes a closed contour', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10"/></svg>',
      );

      final shape = picture.shapes.single;
      expect(shape.path.commands.last.type, PathCommandType.close);
      final bounds = shape.path.bounds;
      expect(bounds?.left, closeTo(2, 0.001));
      expect(bounds?.top, closeTo(2, 0.001));
      expect(bounds?.width, closeTo(20, 0.001));
      expect(bounds?.height, closeTo(20, 0.001));
    });

    test('the commands of a path are read', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<path d="M1 1 L5 1 H7 V3 C7 4 8 5 9 5 Z" fill="none" stroke="black"/>'
        '</svg>',
      );

      final shape = picture.shapes.single;
      expect(shape.fill, isNull);
      expect(shape.stroke?.color, const Color(0xFF000000));
      final types = shape.path.commands.map((command) => command.type).toList();
      expect(
        types,
        containsAll(<PathCommandType>[
          PathCommandType.move,
          PathCommandType.line,
          PathCommandType.cubic,
          PathCommandType.close,
        ]),
      );
    });

    test('the relative commands of a path are read', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10"><path d="m1 1 l4 0 l0 4 z"/></svg>',
      );

      final bounds = picture.shapes.single.path.bounds;
      expect(bounds?.left, closeTo(1, 0.001));
      expect(bounds?.top, closeTo(1, 0.001));
      expect(bounds?.width, closeTo(4, 0.001));
      expect(bounds?.height, closeTo(4, 0.001));
    });

    test('an arc becomes a curve', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<path d="M1 5 A4 4 0 0 1 9 5" fill="none" stroke="black"/>'
        '</svg>',
      );

      final shape = picture.shapes.single;
      expect(
        shape.path.commands.map((command) => command.type),
        contains(PathCommandType.cubic),
      );
      final bounds = shape.path.bounds;
      expect(bounds?.left, closeTo(1, 0.001));
      expect(bounds?.right, closeTo(9, 0.001));
    });

    test('an arc with radii that are too small stays a path', () {
      // The radii of the arc are smaller than the distance between its ends,
      // so they have to grow until they reach them. The rounding of the
      // numbers can leave the arc without a single point, and then the icon
      // of it stays empty.
      final picture = parseSvg(
        '<svg viewBox="0 0 256 256">'
        '<path d="M58.34,69.66A8,8,0,0,0,69.66,58.34"/>'
        '</svg>',
      );

      final path = picture.shapes.single.path;
      final curves = path.commands.where(
        (command) => command.type == PathCommandType.cubic,
      );
      expect(curves, isNotEmpty);
      for (final command in path.commands) {
        for (final value in [
          command.x1,
          command.y1,
          command.x2,
          command.y2,
          command.x3,
          command.y3,
        ]) {
          expect(value.isFinite, isTrue, reason: 'a point of the path');
        }
      }
    });

    test('every icon of the set is a path of numbers', () {
      // An icon whose path holds a value that is not a number cannot be drawn,
      // and the button that shows it shows an empty plate.
      for (final name in phosphorIcons.keys) {
        final picture = parseSvg(
          phosphorIcons[name]!,
          color: const Color(0xFFFFFFFF),
        );
        for (final shape in picture.shapes) {
          for (final command in shape.path.commands) {
            for (final value in [
              command.x1,
              command.y1,
              command.x2,
              command.y2,
              command.x3,
              command.y3,
            ]) {
              expect(value.isFinite, isTrue, reason: 'the icon $name');
            }
          }
        }
      }
    });

    test('the transform of a group moves its shapes', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 20 20">'
        '<g transform="translate(5, 5)">'
        '<rect x="0" y="0" width="4" height="4"/>'
        '</g>'
        '</svg>',
      );

      final bounds = picture.shapes.single.path.bounds;
      expect(bounds?.left, closeTo(5, 0.001));
      expect(bounds?.top, closeTo(5, 0.001));
    });

    test('the transform of a group scales its shapes', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 20 20">'
        '<g transform="scale(2)"><rect width="4" height="4"/></g>'
        '</svg>',
      );

      final bounds = picture.shapes.single.path.bounds;
      expect(bounds?.width, closeTo(8, 0.001));
      expect(bounds?.height, closeTo(8, 0.001));
    });

    test('the colors of the specification are read', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<rect width="1" height="1" fill="red"/>'
        '<rect x="2" width="1" height="1" fill="#0f0"/>'
        '<rect x="4" width="1" height="1" fill="rgb(1, 2, 3)"/>'
        '<rect x="6" width="1" height="1" fill="none"/>'
        '</svg>',
      );

      expect(picture.shapes, hasLength(3));
      expect(picture.shapes[0].fill?.color, const Color(0xFFFF0000));
      expect(picture.shapes[1].fill?.color, const Color(0xFF00FF00));
      expect(picture.shapes[2].fill?.color, const Color(0xFF010203));
    });

    test('the style of an element wins over its attributes', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<rect width="1" height="1" fill="red" style="fill: #00ff00"/>'
        '</svg>',
      );

      expect(picture.shapes.single.fill?.color, const Color(0xFF00FF00));
    });

    test('the stroke of a shape has its width', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<rect width="4" height="4" fill="none" stroke="black" stroke-width="3"/>'
        '</svg>',
      );

      expect(picture.shapes.single.stroke?.strokeWidth, 3);
    });

    test('the opacity of a group dims its shapes', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<g opacity="0.5"><rect width="4" height="4" fill="red"/></g>'
        '</svg>',
      );

      expect(picture.shapes.single.fill?.opacity, 0.5);
    });

    test('the fill of a shape is inherited by its children', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<g fill="#123456"><rect width="4" height="4"/></g>'
        '</svg>',
      );

      expect(picture.shapes.single.fill?.color, const Color(0xFF123456));
    });

    test('the use element draws the shape it points to', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<defs><rect id="mark" width="4" height="4"/></defs>'
        '<use href="#mark" x="2" y="3"/>'
        '</svg>',
      );

      expect(picture.shapes, hasLength(1));
      final bounds = picture.shapes.single.path.bounds;
      expect(bounds?.left, closeTo(2, 0.001));
      expect(bounds?.top, closeTo(3, 0.001));
    });

    test('the picture is drawn into a rectangle', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 24 24">'
        '<rect x="0" y="0" width="12" height="24" fill="black"/>'
        '</svg>',
      );
      final renderer = RecordingDrawingContext();

      picture.draw(
        renderer,
        const Rect.fromLTWH(10, 20, 48, 48),
        const Paint(Color(0xFF000000)),
      );

      final commands = renderer.commands.whereType<DrawPathCommand>().toList();
      expect(commands, hasLength(1));
      final bounds = commands.single.path.bounds;
      expect(bounds?.left, closeTo(10, 0.001));
      expect(bounds?.top, closeTo(20, 0.001));
      expect(bounds?.width, closeTo(24, 0.001));
      expect(bounds?.height, closeTo(48, 0.001));
    });

    test('markup without a picture is rejected', () {
      expect(
        () => parseSvg('<html><body>text</body></html>'),
        throwsFormatException,
      );
    });

    test('a broken shape is skipped', () {
      final picture = parseSvg(
        '<svg viewBox="0 0 10 10">'
        '<rect width="0" height="0"/>'
        '<rect width="4" height="4"/>'
        '</svg>',
      );

      expect(picture.shapes, hasLength(1));
    });
  });

  group('Image with an SVG picture', () {
    test('the control shows the picture of the markup', () {
      final image = Image(
        source: SvgImageSource(
          '<svg viewBox="0 0 24 24">'
          '<rect x="0" y="0" width="24" height="24" fill="#3584e4"/>'
          '</svg>',
        ),
      );
      final window = Window(width: 200, height: 100, content: image);

      window.updateLayout();

      expect(image.picture, isA<SvgPicture>());
      expect(image.desiredSize, const Size(24, 24));
      expect(image.pictureSize, const Size(24, 24));
      expect(image.error, isNull);
    });

    test('the control draws the shapes of the picture', () async {
      final image = Image(
        source: SvgImageSource(
          '<svg viewBox="0 0 24 24">'
          '<rect x="0" y="0" width="24" height="24" fill="#3584e4"/>'
          '</svg>',
        ),
      );
      final window = Window(width: 200, height: 100, content: image);
      final renderer = RecordingDrawingContext();

      await window.show();
      window.updateLayout();
      window.renderFrame(renderer);

      final commands = renderer.commands.whereType<DrawPathCommand>().toList();
      expect(commands, hasLength(1));
      expect(commands.single.paint.color, const Color(0xFF3584E4));
    });

    test('markup that cannot be parsed is reported', () {
      final image = Image(source: SvgImageSource('<html><body>text</body>'));
      final window = Window(width: 200, height: 100, content: image);

      window.updateLayout();

      expect(image.picture, isNull);
      expect(image.error, isNotNull);
    });
  });
}
