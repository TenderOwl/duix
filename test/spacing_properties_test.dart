import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A theme that holds the scale of the grid and nothing else.
const _scaledTheme = Theme(name: 'scaled', scale: ThemeScale());

void main() {
  group('the padding of a button', () {
    test('is taken from the constructor', () {
      final button = Button(
        content: Label(text: 'Buy'),
        padding: const EdgeInsets.all(8),
      );

      expect(button.padding, const EdgeInsets.all(8));
    });

    test('takes the room of the content', () {
      final button = Button(content: Label(text: 'x', fontSize: 10));

      final before = button.measure(const Size(200, 100));
      button.padding = const EdgeInsets.all(8);
      final after = button.measure(const Size(200, 100));

      // The padding of a button that rests is 12 by 6, the new one is 8 on
      // every side.
      expect(after.width - before.width, 16 - 24);
      expect(after.height - before.height, 16 - 12);
    });

    test('keeps the room around the content', () {
      final button = Button(
        content: Label(text: 'Buy'),
        padding: const EdgeInsets.all(8),
      );

      button.measure(const Size(200, 100));
      button.arrange(const Rect.fromLTWH(0, 0, 100, 40));

      expect(button.content!.bounds, const Rect.fromLTWH(8, 8, 84, 24));
    });

    test('follows the scale of the theme', () {
      final button = Button(content: Label(text: 'Buy'));
      Window(content: button).theme = _scaledTheme;

      button.padding = const EdgeInsets.all(8);
      expect(button.padding, const EdgeInsets.all(8));

      button.padding = const EdgeInsets.all(6);
      expect(() => button.padding, throwsA(isA<AssertionError>()));
    });

    test('comes from the style of a theme', () {
      final button = Button(content: Label(text: 'Buy'));
      Window(content: button).theme = const Theme(
        name: 'grid',
        scale: ThemeScale(),
        styles: [
          Style<Button>(
            setters: [
              DuiSetter(
                Button.paddingProperty,
                EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
            ],
          ),
        ],
      );

      expect(
        button.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      );
    });
  });

  group('the padding of a field', () {
    test('takes the room of the text of a text box', () {
      final box = TextBox(text: 'x', fontSize: 20);

      final before = box.measure(const Size(200, 100));
      box.padding = const EdgeInsets.all(8);
      final after = box.measure(const Size(200, 100));

      // The padding of a field that rests is 4 pixels high, the new one is 8.
      expect(after.height - before.height, 16 - 8);
    });

    test('takes the room of the text of a text area', () {
      // The area is at least 60 pixels high, so the text has to be tall enough
      // for the padding to show.
      final area = TextArea(text: 'x', fontSize: 50);

      final before = area.measure(const Size(200, 200));
      area.padding = const EdgeInsets.all(8);
      final after = area.measure(const Size(200, 200));

      expect(after.height - before.height, 16 - 8);
    });

    test('takes the room of the text of a combo box', () {
      final combo = ComboBox<String>(placeholder: 'x');

      final before = combo.measure(const Size(200, 100));
      combo.padding = const EdgeInsets.all(8);
      final after = combo.measure(const Size(200, 100));

      // The padding of a field that rests is 6 pixels, the new one is 8.
      expect(after.width - before.width, closeTo(16 - 12, 0.001));
      expect(after.height - before.height, closeTo(16 - 12, 0.001));
    });

    test('is taken from the constructor of a text box', () {
      final box = TextBox(padding: const EdgeInsets.all(8));

      expect(box.padding, const EdgeInsets.all(8));
    });

    test('follows the scale of the theme', () {
      final box = TextBox();
      final area = TextArea();
      final combo = ComboBox<String>();
      Window(content: StackPanel(children: [box, area, combo])).theme =
          _scaledTheme;

      box.padding = const EdgeInsets.all(8);
      area.padding = const EdgeInsets.all(8);
      combo.padding = const EdgeInsets.all(8);

      expect(box.padding, const EdgeInsets.all(8));
      expect(area.padding, const EdgeInsets.all(8));
      expect(combo.padding, const EdgeInsets.all(8));

      box.padding = const EdgeInsets.all(6);
      area.padding = const EdgeInsets.all(6);
      combo.padding = const EdgeInsets.all(6);

      expect(() => box.padding, throwsA(isA<AssertionError>()));
      expect(() => area.padding, throwsA(isA<AssertionError>()));
      expect(() => combo.padding, throwsA(isA<AssertionError>()));
    });

    test('is the room a control keeps around its content', () {
      final button = Button(
        content: Label(text: 'Buy'),
        padding: const EdgeInsets.all(8),
      );
      final box = TextBox(padding: const EdgeInsets.all(4));
      final combo = ComboBox<String>()..padding = const EdgeInsets.all(12);

      expect(button.contentInsets, button.padding);
      expect(box.contentInsets, box.padding);
      expect(combo.contentInsets, combo.padding);
    });
  });

  group('the spacing of a container', () {
    test('is kept by a theme that holds no scale', () {
      final stack = StackPanel(spacing: 6, padding: const EdgeInsets.all(10));
      Window(content: stack);

      expect(stack.spacing, 6);
      expect(stack.padding, const EdgeInsets.all(10));
    });

    test('follows the scale of the theme', () {
      final stack = StackPanel(children: [Label(text: 'a')]);
      Window(content: stack).theme = _scaledTheme;

      stack.spacing = 8;
      stack.padding = const EdgeInsets.all(16);
      expect(stack.spacing, 8);
      expect(stack.padding, const EdgeInsets.all(16));

      stack.spacing = 6;
      stack.padding = const EdgeInsets.all(10);
      expect(() => stack.spacing, throwsA(isA<AssertionError>()));
      expect(() => stack.padding, throwsA(isA<AssertionError>()));
    });

    test('follows the scale of the theme in a box', () {
      final box = Box(children: [Label(text: 'a')]);
      Window(content: box).theme = _scaledTheme;

      box.spacing = 8;
      expect(box.spacing, 8);

      box.spacing = 6;
      expect(() => box.spacing, throwsA(isA<AssertionError>()));
    });

    test('follows the scale of the theme in a list of items', () {
      final items = ItemsControl<String>(itemsSource: const ['a', 'b']);
      Window(content: items).theme = _scaledTheme;

      items.spacing = 8;
      items.padding = const EdgeInsets.all(8);
      expect(items.spacing, 8);
      expect(items.padding, const EdgeInsets.all(8));
      expect(items.effectivePadding, const EdgeInsets.all(8));

      items.spacing = 6;
      items.padding = const EdgeInsets.all(6);
      expect(() => items.spacing, throwsA(isA<AssertionError>()));
      expect(() => items.padding, throwsA(isA<AssertionError>()));
    });

    test('follows the scale of the theme in a panel that wraps', () {
      final wrap = WrapPanel(children: [Label(text: 'a')]);
      Window(content: wrap).theme = _scaledTheme;

      wrap.spacing = 8;
      wrap.lineSpacing = 4;
      expect(wrap.spacing, 8);
      expect(wrap.lineSpacing, 4);

      wrap.spacing = 6;
      wrap.lineSpacing = 6;
      expect(() => wrap.spacing, throwsA(isA<AssertionError>()));
      expect(() => wrap.lineSpacing, throwsA(isA<AssertionError>()));
    });

    test('follows the scale of the theme in a grid of equal cells', () {
      final grid = UniformGrid(children: [Label(text: 'a')]);
      Window(content: grid).theme = _scaledTheme;

      grid.spacing = 8;
      expect(grid.spacing, 8);

      grid.spacing = 6;
      expect(() => grid.spacing, throwsA(isA<AssertionError>()));
    });
  });

  group('the spacing that a control keeps for itself', () {
    test('stands on the grid', () {
      for (final step in <double>[
        Chip.closeGap,
        Expander.headerGap,
        GroupBox.headerMargin,
        GroupBox.headerGap,
        StatusBar.iconGap,
        TabControl.headerGap,
      ]) {
        expect(Spacing.contains(step), isTrue, reason: 'step $step');
      }
    });
  });

  group('the padding of a rule of CSS', () {
    test('reaches the control of the rule', () {
      final button = Button(content: Label(text: 'Buy'));
      final box = TextBox();
      final area = TextArea();
      final combo = ComboBox<String>();
      final window = Window(
        content: StackPanel(children: [button, box, area, combo]),
      );
      window.theme = Theme(
        name: 'css',
        css: CssStyleSheet.parse(
          'button { padding: 16px 8px; } '
          'text-box { padding: 8px; } '
          'text-area { padding: 12px 4px; } '
          'combo-box { padding: 4px; }',
        ),
      );

      expect(
        button.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      );
      expect(box.padding, const EdgeInsets.all(8));
      expect(
        area.padding,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      );
      expect(combo.padding, const EdgeInsets.all(4));
    });
  });
}
