import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The markup of an icon that is drawn with the color of its control.
const String _markup =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" '
    'fill="currentColor"><path d="M2 2h12v12H2z"/></svg>';

/// The markup of the bold weight of the same icon.
const String _boldMarkup =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" '
    'fill="currentColor"><path d="M1 1h14v14H1z"/></svg>';

/// A host that only answers what the application asks of it.
final class _SilentHost implements NativeHost {
  @override
  Future<void> showWindow(Window window) async => window.show();

  @override
  Future<void> closeWindow(Window window) async => window.close();

  @override
  Future<void> runWindow(Window window) async {}
}

void main() {
  group('The theme of the icons', () {
    test('the theme holds the icons by their names', () {
      final theme = IconTheme();
      theme.addMarkup('plus', _markup);

      expect(theme.length, 1);
      expect(theme.contains('plus'), isTrue);
      expect(theme.markupFor('plus'), _markup);
      expect(theme.names, ['plus']);
    });

    test('the theme has no icon of an unknown name', () {
      final theme = IconTheme();

      expect(theme.markupFor('plus'), isNull);
      expect(theme.lookup('plus'), isNull);
      expect(theme.contains('plus'), isFalse);
    });

    test('the theme gives the usual weight when it has no icon of it', () {
      final theme = IconTheme();
      theme.addMarkup('plus', _markup);
      theme.addMarkup('plus', _boldMarkup, weight: IconWeight.bold);

      expect(theme.markupFor('plus', weight: IconWeight.bold), _boldMarkup);
      expect(theme.markupFor('plus', weight: IconWeight.regular), _markup);
      expect(theme.markupFor('plus', weight: IconWeight.fill), _markup);
    });

    test('the theme tells about its changes', () {
      final theme = IconTheme();
      var changes = 0;
      theme.addListener(() => changes++);

      theme.addMarkup('plus', _markup);
      expect(changes, 1);

      theme.addAll({'minus': _markup, 'x': _markup});
      expect(changes, 2);
      expect(theme.length, 3);

      theme.remove('plus');
      expect(changes, 3);
      expect(theme.contains('plus'), isFalse);

      theme.clear();
      expect(changes, 4);
      expect(theme.length, 0);
    });

    test('the icon of the name replaces the icon that was there', () {
      final theme = IconTheme();
      theme.addMarkup('plus', _markup);
      theme.addMarkup('plus', _boldMarkup);

      expect(theme.length, 1);
      expect(theme.markupFor('plus'), _boldMarkup);
    });

    test('the data of the icon holds every weight of it', () {
      final theme = IconTheme();
      theme.addDataAll({
        'plus': IconData({
          IconWeight.regular: _markup,
          IconWeight.bold: _boldMarkup,
        }),
      });

      final data = theme.lookup('plus');
      expect(data, isNotNull);
      expect(data!.markups.length, 2);
      expect(data.markupFor(IconWeight.bold), _boldMarkup);
      expect(data.markupFor(IconWeight.duotone), _markup);
    });
  });

  group('The icon of a control', () {
    test('the icon takes the picture of the theme of the window', () {
      final icon = Icon(iconName: 'plus');
      final window = Window(width: 100, height: 100, content: icon);
      window.iconTheme.addMarkup('plus', _markup);
      window.updateLayout();

      expect(icon.picture, isNotNull);
      expect(icon.desiredSize, const Size(16, 16));
    });

    test('the icon without a name shows nothing', () {
      final icon = Icon();
      final window = Window(width: 100, height: 100, content: icon);
      window.updateLayout();

      expect(icon.picture, isNull);
    });

    test('the icon of the window wins over the icon of the program', () {
      final icon = Icon(iconName: 'plus');
      final window = Window(width: 100, height: 100, content: icon);
      window.applicationIconTheme = IconTheme()..addMarkup('plus', _boldMarkup);
      window.iconTheme.addMarkup('plus', _markup);
      window.updateLayout();

      final picture = icon.picture as SvgPicture;
      expect(picture.shapes.single.path.bounds!.left, 2);
    });

    test('the icon takes the icon of the program when the window has none', () {
      final icon = Icon(iconName: 'plus');
      final window = Window(width: 100, height: 100, content: icon);
      window.applicationIconTheme = IconTheme()..addMarkup('plus', _boldMarkup);
      window.updateLayout();

      final picture = icon.picture as SvgPicture;
      expect(picture.shapes.single.path.bounds!.left, 1);
    });

    test('the theme of the program reaches the window of the application', () {
      final application = Application(host: _SilentHost());
      final icon = Icon(iconName: 'plus');
      final window = Window(width: 100, height: 100, content: icon);
      application.iconTheme.addMarkup('plus', _markup);
      application.attach(window);
      window.updateLayout();

      expect(icon.picture, isNotNull);
    });

    test('the icon takes the color of the control', () {
      final icon = Icon(
        iconName: 'plus',
        color: StateValue.constant(Color(0xFF123456)),
      );
      final window = Window(width: 100, height: 100, content: icon);
      window.iconTheme.addMarkup('plus', _markup);
      window.updateLayout();

      final picture = icon.picture as SvgPicture;
      expect(picture.shapes.single.fill?.color.value, 0xFF123456);
    });

    test('the icon is drawn with its shapes', () async {
      final icon = Icon(iconName: 'plus');
      final window = Window(width: 100, height: 100, content: icon);
      window.iconTheme.addMarkup('plus', _markup);

      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final paths = renderer.commands.whereType<DrawPathCommand>().toList();
      expect(paths, isNotEmpty);
      expect(paths.single.paint.color.value, 0xFF000000);
    });

    test('the icon of the theme does not break the picture of the source', () {
      final icon = Icon(iconName: 'unknown');
      final window = Window(width: 100, height: 100, content: icon);
      window.iconTheme.addMarkup('plus', _markup);
      window.updateLayout();

      expect(icon.picture, isNull);
    });
  });
}
