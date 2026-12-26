import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('the default button', () {
    test('a button that is not the default one keeps its color', () async {
      final button = Button(content: Label(text: 'OK'));
      final window = Window(width: 200, height: 80, content: button);
      await window.show();

      expect(button.isDefault, isFalse);
      expect(button.pulsePhase, 0);
      expect(button.resolvedBackground.value, 0xFFE0E0E0);
    });

    test(
      'the default button takes the background of the default button',
      () async {
        final button = Button(content: Label(text: 'OK'), isDefault: true);
        final window = Window(width: 200, height: 80, content: button);
        await window.show();

        expect(button.isDefault, isTrue);
        expect(button.resolvedBackground.value, 0xFF3584E4);
      },
    );

    test('the default button paints the color of its own', () async {
      final button = Button(content: Label(text: 'OK'), isDefault: true);
      final window = Window(width: 200, height: 80, content: button);
      await window.show();

      // The gradient of a theme would hide the color of the default button.
      expect(button.resolvedLook.gradientBottom, button.resolvedBackground);
      expect(button.resolvedLook.gradientTop, isNot(button.resolvedBackground));
    });

    test(
      'a button that is not the default one keeps the look of the theme',
      () async {
        final button = Button(content: Label(text: 'OK'));
        final window = Window(width: 200, height: 80, content: button)
          ..theme = aquaLightTheme;
        await window.show();

        expect(button.resolvedLook.hasGradient, isTrue);
      },
    );

    test('the default button pulses', () async {
      final button = Button(
        content: Label(text: 'OK'),
        isDefault: true,
        pulseDuration: const Duration(milliseconds: 120),
      );
      final window = Window(width: 200, height: 80, content: button);
      await window.show();

      expect(button.pulsePhase, 0);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(button.pulsePhase, greaterThan(0));
      // The pulse lightens the button.
      expect(button.resolvedBackground.value, isNot(0xFF3584E4));
      expect(
        _lightness(button.resolvedBackground),
        greaterThan(_lightness(const Color(0xFF3584E4))),
      );

      button.isDefault = false;
      expect(button.pulsePhase, 0);
      expect(button.resolvedBackground.value, 0xFFE0E0E0);
    });

    test('a disabled default button is not pulsing', () async {
      final button = Button(
        content: Label(text: 'OK'),
        isDefault: true,
        pulseDuration: const Duration(milliseconds: 120),
      )..isEnabled = false;
      final window = Window(width: 200, height: 80, content: button);
      await window.show();

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(button.resolvedBackground.value, 0xFFECECEC);
    });

    test('the default button holds the class of CSS of its own', () {
      final button = Button(content: Label(text: 'OK'), isDefault: true);
      final other = Button(content: Label(text: 'Cancel'));

      expect(button.hasCssClass(Button.defaultButtonCssClass), isTrue);
      expect(other.hasCssClass(Button.defaultButtonCssClass), isFalse);

      button.isDefault = false;
      expect(button.hasCssClass(Button.defaultButtonCssClass), isFalse);
    });

    test('a default button that cannot be used holds no class', () {
      final button = Button(content: Label(text: 'OK'), isDefault: true)
        ..isEnabled = false;

      expect(button.hasCssClass(Button.defaultButtonCssClass), isFalse);

      button.isEnabled = true;
      expect(button.hasCssClass(Button.defaultButtonCssClass), isTrue);
    });

    test('the default button of another variant holds no class', () {
      final button = Button(
        content: Label(text: 'OK'),
        isDefault: true,
        variant: ButtonVariant.outline,
      );

      expect(button.hasCssClass(Button.defaultButtonCssClass), isFalse);
      expect(button.hasCssClass('variant-outline'), isTrue);
    });

    test('the window finds the default button', () async {
      final button = Button(content: Label(text: 'OK'), isDefault: true);
      final other = Button(content: Label(text: 'Cancel'));
      final window = Window(
        width: 240,
        height: 120,
        content: StackPanel(children: [other, button]),
      );
      await window.show();

      expect(window.defaultButton, same(button));
    });

    test('the Return key takes the default button of the window', () async {
      var clicks = 0;
      final button = Button(
        content: Label(text: 'OK'),
        isDefault: true,
        onClick: () => clicks++,
      );
      final field = TextBox(text: 'Name');
      final window = Window(
        width: 240,
        height: 120,
        content: StackPanel(children: [field, button]),
      );
      await window.show();
      field.focus();

      window.dispatchKeyDown('enter');

      expect(clicks, 1);
    });

    test(
      'the Return key takes the focused button and not the default one',
      () async {
        var defaultClicks = 0;
        var clicks = 0;
        final button = Button(
          content: Label(text: 'OK'),
          isDefault: true,
          onClick: () => defaultClicks++,
        );
        final other = Button(
          content: Label(text: 'Cancel'),
          onClick: () => clicks++,
        );
        final window = Window(
          width: 240,
          height: 120,
          content: StackPanel(children: [button, other]),
        );
        await window.show();
        other.focus();

        window.dispatchKeyDown('enter');

        expect(clicks, 1);
        expect(defaultClicks, 0);
      },
    );
  });
}

/// The sum of the channels of a color.
int _lightness(Color color) =>
    ((color.value >> 16) & 0xFF) +
    ((color.value >> 8) & 0xFF) +
    (color.value & 0xFF);
