import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The colors of one intent of a theme.
///
/// The frame and the text of the outline and the minimal button are the color
/// of the intent, and the text of the solid button is white, except the text
/// of the warning, because the fill of the warning is light.
typedef _IntentColors = ({
  Color solid,
  Color solidText,
  Color border,
  Color text,
  Color hover,
  Color pressed,
  Color disabled,
});

/// The intents of the light theme and the colors of their variants.
const _lightIntents = <String, _IntentColors>{
  'intent-primary': (
    solid: Color(0xFF2D72D2),
    solidText: Color(0xFFFFFFFF),
    border: Color(0xFF2D72D2),
    text: Color(0xFF2D72D2),
    hover: Color(0x1A2D72D2),
    pressed: Color(0x332D72D2),
    disabled: Color(0x802D72D2),
  ),
  'intent-success': (
    solid: Color(0xFF238551),
    solidText: Color(0xFFFFFFFF),
    border: Color(0xFF238551),
    text: Color(0xFF238551),
    hover: Color(0x1A238551),
    pressed: Color(0x33238551),
    disabled: Color(0x80238551),
  ),
  'intent-warning': (
    solid: Color(0xFFFBB360),
    solidText: Color(0xFF111418),
    border: Color(0xFF935610),
    text: Color(0xFF935610),
    hover: Color(0x1A935610),
    pressed: Color(0x33935610),
    disabled: Color(0x80935610),
  ),
  'intent-danger': (
    solid: Color(0xFFCD4246),
    solidText: Color(0xFFFFFFFF),
    border: Color(0xFFCD4246),
    text: Color(0xFFCD4246),
    hover: Color(0x1ACD4246),
    pressed: Color(0x33CD4246),
    disabled: Color(0x80CD4246),
  ),
};

/// The intents of the dark theme and the colors of their variants.
///
/// The dark theme keeps the fill of the solid button, and the frame and the
/// text of the outline and the minimal button are the light step of the
/// palette.
const _darkIntents = <String, _IntentColors>{
  'intent-primary': (
    solid: Color(0xFF2D72D2),
    solidText: Color(0xFFFFFFFF),
    border: Color(0xFF8ABBFF),
    text: Color(0xFF8ABBFF),
    hover: Color(0x1A8ABBFF),
    pressed: Color(0x338ABBFF),
    disabled: Color(0x808ABBFF),
  ),
  'intent-success': (
    solid: Color(0xFF238551),
    solidText: Color(0xFFFFFFFF),
    border: Color(0xFF32A467),
    text: Color(0xFF32A467),
    hover: Color(0x1A32A467),
    pressed: Color(0x3332A467),
    disabled: Color(0x8032A467),
  ),
  'intent-warning': (
    solid: Color(0xFFFBB360),
    solidText: Color(0xFF111418),
    border: Color(0xFFEC9A3C),
    text: Color(0xFFEC9A3C),
    hover: Color(0x1AEC9A3C),
    pressed: Color(0x33EC9A3C),
    disabled: Color(0x80EC9A3C),
  ),
  'intent-danger': (
    solid: Color(0xFFCD4246),
    solidText: Color(0xFFFFFFFF),
    border: Color(0xFFE76A6E),
    text: Color(0xFFE76A6E),
    hover: Color(0x1AE76A6E),
    pressed: Color(0x33E76A6E),
    disabled: Color(0x80E76A6E),
  ),
};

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

  test('every intent of the light theme paints the solid button', () {
    for (final entry in _lightIntents.entries) {
      final button = Button(content: Label(text: 'Buy'))
        ..addCssClass(entry.key);
      _blueprintWindow(button);
      final colors = entry.value;

      expect(button.background.normal, colors.solid, reason: entry.key);
      expect(
        (button.content! as Label).color.normal,
        colors.solidText,
        reason: entry.key,
      );
    }
  });

  test('every intent of the light theme paints the outline button', () {
    for (final entry in _lightIntents.entries) {
      final button = Button(
        content: Label(text: 'Buy'),
        variant: ButtonVariant.outline,
      )..addCssClass(entry.key);
      _blueprintWindow(button);
      final colors = entry.value;

      expect(
        button.background.normal,
        const Color(0x00000000),
        reason: entry.key,
      );
      expect(button.background.hovered, colors.hover, reason: entry.key);
      expect(button.background.pressed, colors.pressed, reason: entry.key);
      expect(button.borderWidth, 1, reason: entry.key);
      expect(button.resolvedBorderColor, colors.border, reason: entry.key);
      expect(button.borderColor.disabled, colors.disabled, reason: entry.key);
      expect(button.resolvedLook.hasShadow, isFalse, reason: entry.key);
      expect(
        (button.content! as Label).color.normal,
        colors.text,
        reason: entry.key,
      );
    }
  });

  test('every intent of the light theme paints the minimal button', () {
    for (final entry in _lightIntents.entries) {
      final button = Button(
        content: Label(text: 'Buy'),
        variant: ButtonVariant.minimal,
      )..addCssClass(entry.key);
      _blueprintWindow(button);
      final colors = entry.value;

      expect(
        button.background.normal,
        const Color(0x00000000),
        reason: entry.key,
      );
      expect(button.background.hovered, colors.hover, reason: entry.key);
      expect(button.background.pressed, colors.pressed, reason: entry.key);
      expect(button.borderWidth, 0, reason: entry.key);
      expect(button.resolvedLook.hasShadow, isFalse, reason: entry.key);
      expect(
        (button.content! as Label).color.normal,
        colors.text,
        reason: entry.key,
      );
    }
  });

  test('every intent of the dark theme paints the outline button', () {
    for (final entry in _darkIntents.entries) {
      final button = Button(
        content: Label(text: 'Buy'),
        variant: ButtonVariant.outline,
      )..addCssClass(entry.key);
      _blueprintDarkWindow(button);
      final colors = entry.value;

      expect(
        button.background.normal,
        const Color(0x00000000),
        reason: entry.key,
      );
      expect(button.background.hovered, colors.hover, reason: entry.key);
      expect(button.background.pressed, colors.pressed, reason: entry.key);
      expect(button.borderWidth, 1, reason: entry.key);
      expect(button.resolvedBorderColor, colors.border, reason: entry.key);
      expect(button.borderColor.disabled, colors.disabled, reason: entry.key);
      expect(button.resolvedLook.hasShadow, isFalse, reason: entry.key);
      expect(
        (button.content! as Label).color.normal,
        colors.text,
        reason: entry.key,
      );
    }
  });

  test('every intent of the dark theme paints the minimal button', () {
    for (final entry in _darkIntents.entries) {
      final button = Button(
        content: Label(text: 'Buy'),
        variant: ButtonVariant.minimal,
      )..addCssClass(entry.key);
      _blueprintDarkWindow(button);
      final colors = entry.value;

      expect(
        button.background.normal,
        const Color(0x00000000),
        reason: entry.key,
      );
      expect(button.background.hovered, colors.hover, reason: entry.key);
      expect(button.background.pressed, colors.pressed, reason: entry.key);
      expect(button.borderWidth, 0, reason: entry.key);
      expect(button.resolvedLook.hasShadow, isFalse, reason: entry.key);
      expect(
        (button.content! as Label).color.normal,
        colors.text,
        reason: entry.key,
      );
    }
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

  test('the order of the rules of the sheet does not change the button', () {
    // The rules of the intent come before the rules of the variant here, and
    // the rule of the pair names the whole body of the button, so the button
    // looks the same as it looks in the theme of Blueprint.
    const sheet = '''
button.intent-primary {
  background: #2d72d2;
}

button.variant-outline {
  background: transparent;
  border-color: rgba(69, 78, 91, 0.326);
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-primary.variant-outline {
  background: transparent;
  border-color: #2d72d2;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-primary.variant-outline label {
  color: #2d72d2;
}
''';
    final theme = Theme(name: 'reversed', css: CssStyleSheet.parse(sheet));
    final button = Button(
      content: Label(text: 'Buy'),
      variant: ButtonVariant.outline,
    )..addCssClass('intent-primary');
    final window = Window(content: button)..theme = theme;
    expect(window.theme, theme);

    expect(button.background.normal, const Color(0x00000000));
    expect(button.resolvedBorderColor, const Color(0xFF2D72D2));
    expect(button.resolvedLook.hasShadow, isFalse);
    expect((button.content! as Label).color.normal, const Color(0xFF2D72D2));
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
