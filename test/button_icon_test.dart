import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:test/test.dart';

void main() {
  group('The icon of a button', () {
    test('the button shows the icon instead of its content', () {
      final label = Label(text: 'Add');
      final button = Button(content: label, icon: 'plus');
      final window = Window(width: 200, height: 100, content: button);
      window.iconTheme.addAll(phosphorIcons);
      window.updateLayout();

      final icon = button.content;
      expect(icon, isA<Icon>());
      expect((icon! as Icon).iconName, 'plus');
      expect(button.programContent, same(label));
    });

    test('the content of the program comes back when the icon goes away', () {
      final label = Label(text: 'Add');
      final button = Button(content: label, icon: 'plus');
      final window = Window(width: 200, height: 100, content: button);
      window.iconTheme.addAll(phosphorIcons);
      window.updateLayout();

      button.icon = null;

      expect(button.content, same(label));
      expect(button.programContent, same(label));
    });

    test('the button without an icon shows its content', () {
      final label = Label(text: 'Add');
      final button = Button(content: label);
      final window = Window(width: 200, height: 100, content: button);
      window.updateLayout();

      expect(button.content, same(label));
      expect(button.programContent, same(label));
    });

    test('the icon of the button is drawn', () async {
      final button = Button(icon: 'plus');
      final window = Window(width: 200, height: 100, content: button);
      window.iconTheme.addAll(phosphorIcons);

      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final paths = renderer.commands.whereType<DrawPathCommand>().toList();
      expect(paths, isNotEmpty);
    });

    test(
      'the size and the color of the icon are the properties of the button',
      () {
        final button = Button(
          icon: 'plus',
          iconSize: 24,
          iconColor: StateValue.constant(Color(0xFF3584E4)),
        );
        final window = Window(width: 200, height: 100, content: button);
        window.iconTheme.addAll(phosphorIcons);
        window.updateLayout();

        final icon = button.content! as Icon;
        expect(icon.size, 24);
        expect(icon.resolvedColor.value, 0xFF3584E4);
      },
    );

    test('the icon of the button takes the picture of the theme', () {
      final button = Button(icon: 'plus');
      final window = Window(width: 200, height: 100, content: button);
      window.iconTheme.addAll(phosphorIcons);
      window.updateLayout();

      final icon = button.content! as Icon;
      expect(icon.picture, isNotNull);
    });
  });
}
