import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:test/test.dart';

void main() {
  group('The set of the icons of Phosphor', () {
    test('the set holds the icons of Phosphor', () {
      expect(phosphorIcons.length, greaterThan(1000));
      expect(phosphorIcons.containsKey('plus'), isTrue);
      expect(phosphorIcons.containsKey('heart'), isTrue);
      expect(phosphorIcons.containsKey('magnifying-glass'), isTrue);
      expect(phosphorIcons.containsKey('gear'), isTrue);
    });

    test('the names of the icons have no weight in them', () {
      for (final name in phosphorIcons.keys) {
        expect(name, isNot(contains('-regular')));
      }
    });

    test('the markup of an icon is the markup of a picture', () {
      final markup = phosphorIcons['plus'];
      expect(markup, isNotNull);
      expect(markup, startsWith('<svg'));
      expect(markup, contains('viewBox="0 0 256 256"'));
    });

    test('the toolkit parses the icons of the set', () {
      const names = [
        'plus',
        'heart',
        'gear',
        'trash',
        'magnifying-glass',
        'check',
        'arrow-right',
      ];

      for (final name in names) {
        final picture = parseSvg(phosphorIcons[name]!);
        expect(picture.shapes, isNotEmpty, reason: name);
        expect(picture.size, const Size(256, 256), reason: name);
      }
    });

    test('the icon of the theme shows the picture of the set', () {
      final icon = Icon(iconName: 'plus', size: 24);
      final window = Window(width: 100, height: 100, content: icon);
      window.iconTheme.addAll(phosphorIcons);
      window.updateLayout();

      expect(icon.picture, isNotNull);
      expect(icon.desiredSize, const Size(24, 24));
    });

    test('the icon of the set takes the color of the control', () {
      final icon = Icon(
        iconName: 'plus',
        color: StateValue.constant(Color(0xFF3584E4)),
      );
      final window = Window(width: 100, height: 100, content: icon);
      window.iconTheme.addAll(phosphorIcons);
      window.updateLayout();

      final picture = icon.picture as SvgPicture;
      expect(picture.shapes.single.fill?.color.value, 0xFF3584E4);
    });

    test('the icon of the set is drawn with its shapes', () async {
      final icon = Icon(iconName: 'plus');
      final window = Window(width: 100, height: 100, content: icon);
      window.iconTheme.addAll(phosphorIcons);

      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final paths = renderer.commands.whereType<DrawPathCommand>().toList();
      expect(paths, isNotEmpty);
      expect(paths.single.paint.color.value, 0xFF000000);
    });
  });
}
