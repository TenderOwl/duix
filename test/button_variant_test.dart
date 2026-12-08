import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A window that takes the theme of Blueprint.
Window _blueprintWindow(UIElement content) {
  final window = Window(content: content);
  window.theme = blueprintLightTheme;
  return window;
}

/// A window that takes the dark theme of Blueprint.
Window _blueprintDarkWindow(UIElement content) {
  final window = Window(content: content);
  window.theme = blueprintDarkTheme;
  return window;
}

void main() {
  test('the button of the default variant is solid', () {
    final button = Button(content: Label(text: 'Buy'));

    expect(button.variant, ButtonVariant.solid);
    expect(button.cssClasses, isEmpty);
  });

  test('the variant of the button takes the class of the theme', () {
    final button = Button(
      content: Label(text: 'Buy'),
      variant: ButtonVariant.outline,
    );

    expect(button.cssClasses, ['variant-outline']);

    button.variant = ButtonVariant.minimal;

    expect(button.cssClasses, ['variant-minimal']);

    button.variant = ButtonVariant.solid;

    expect(button.cssClasses, isEmpty);
  });

  test('the outline button of the theme has no fill and keeps the frame', () {
    final button = Button(
      content: Label(text: 'Buy'),
      variant: ButtonVariant.outline,
    );
    _blueprintWindow(button);

    expect(button.background.normal, const Color(0x00000000));
    expect(button.background.hovered, const Color(0x0D1C2127));
    expect(button.background.pressed, const Color(0x1A1C2127));
    expect(button.borderWidth, 1);
    expect(button.resolvedBorderColor, const Color(0x53454E5B));
    expect(button.resolvedLook.hasShadow, isFalse);
  });

  test(
    'the minimal button of the theme has neither the fill nor the frame',
    () {
      final button = Button(
        content: Label(text: 'Buy'),
        variant: ButtonVariant.minimal,
      );
      _blueprintWindow(button);

      expect(button.background.normal, const Color(0x00000000));
      expect(button.background.hovered, const Color(0x0D1C2127));
      expect(button.borderWidth, 0);
      expect(button.resolvedLook.hasShadow, isFalse);
    },
  );

  test('the outline button of the primary intent has the blue frame', () {
    final button = Button(
      content: Label(text: 'Buy'),
      variant: ButtonVariant.outline,
    )..addCssClass('intent-primary');
    _blueprintWindow(button);

    expect(button.background.normal, const Color(0x00000000));
    expect(button.resolvedBorderColor, const Color(0xFF2D72D2));
    expect(button.background.hovered, const Color(0x1A2D72D2));
    expect(button.background.pressed, const Color(0x332D72D2));
    expect((button.content! as Label).color.normal, const Color(0xFF2D72D2));
  });

  test('the minimal button of the primary intent has the blue text', () {
    final button = Button(
      content: Label(text: 'Buy'),
      variant: ButtonVariant.minimal,
    )..addCssClass('intent-primary');
    _blueprintWindow(button);

    expect(button.background.normal, const Color(0x00000000));
    expect(button.background.hovered, const Color(0x1A2D72D2));
    expect(button.borderWidth, 0);
    expect((button.content! as Label).color.normal, const Color(0xFF2D72D2));
  });

  test('the solid button of the primary intent keeps the white text', () {
    final button = Button(content: Label(text: 'Buy'))
      ..addCssClass('intent-primary');
    _blueprintWindow(button);

    expect(button.background.normal, const Color(0xFF2D72D2));
    expect((button.content! as Label).color.normal, const Color(0xFFFFFFFF));
  });

  test('the change of the variant reaches the button and its text', () {
    final label = Label(text: 'Buy');
    final button = Button(content: label)..addCssClass('intent-primary');
    _blueprintWindow(button);

    expect(label.color.normal, const Color(0xFFFFFFFF));

    button.variant = ButtonVariant.outline;

    expect(button.background.normal, const Color(0x00000000));
    expect(button.resolvedBorderColor, const Color(0xFF2D72D2));
    expect(label.color.normal, const Color(0xFF2D72D2));

    button.variant = ButtonVariant.solid;

    expect(button.background.normal, const Color(0xFF2D72D2));
    expect(label.color.normal, const Color(0xFFFFFFFF));
  });

  test(
    'the default button of the window has no fill without the solid variant',
    () {
      final button = Button(
        content: Label(text: 'Buy'),
        isDefault: true,
        variant: ButtonVariant.outline,
      );
      _blueprintWindow(button);

      expect(button.resolvedBackground, const Color(0x00000000));
      expect(button.resolvedLook.hasShadow, isFalse);
      expect(button.pulsePhase, 0);
    },
  );

  test(
    'the default button of the window keeps its fill with the solid variant',
    () {
      final button = Button(content: Label(text: 'Buy'), isDefault: true);
      _blueprintWindow(button);

      expect(button.resolvedBackground, const Color(0xFF3584E4));
    },
  );

  test(
    'the dark theme paints the outline button with the frame of the theme',
    () {
      final button = Button(
        content: Label(text: 'Buy'),
        variant: ButtonVariant.outline,
      );
      _blueprintDarkWindow(button);

      expect(button.background.normal, const Color(0x00000000));
      expect(button.background.hovered, const Color(0x0DFFFFFF));
      expect(button.resolvedBorderColor, const Color(0x1AFFFFFF));
    },
  );

  test('the dark theme paints the text of the intent in the light color', () {
    final button = Button(
      content: Label(text: 'Buy'),
      variant: ButtonVariant.outline,
    )..addCssClass('intent-primary');
    _blueprintDarkWindow(button);

    expect(button.resolvedBorderColor, const Color(0xFF8ABBFF));
    expect(button.background.hovered, const Color(0x1A8ABBFF));
    expect((button.content! as Label).color.normal, const Color(0xFF8ABBFF));
  });

  test('the class of the variant reaches only the button of its own type', () {
    final button = Button(
      content: Label(text: 'Buy'),
      variant: ButtonVariant.outline,
    );
    final progress = ProgressBar(value: 0.5)..addCssClass('variant-outline');
    _blueprintWindow(StackPanel(children: [button, progress]));

    expect(button.background.normal, const Color(0x00000000));
    expect(progress.accentColor.normal, const Color(0xCC5F6B7C));
  });
}
