import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A window that takes the theme of Blueprint.
Window _blueprintWindow(UIElement content) {
  final window = Window(content: content);
  window.theme = blueprintLightTheme;
  return window;
}

void main() {
  test('the theme paints the page of the program in the light gray', () {
    final window = _blueprintWindow(Label(text: 'Text'));

    expect(window.resolvedBackground, const Color(0xFFF6F7F9));
  });

  test('the theme holds the accent of the primary intent', () {
    expect(
      blueprintLightTheme.token(blueprintAccentToken),
      const Color(0xFF2D72D2),
    );
  });

  test('the ring of the focus is the blue of the primary intent', () {
    final button = Button(content: Label(text: 'Buy'));
    _blueprintWindow(button);

    expect(button.focusRingWidth, 2);
    expect(button.resolvedFocusRingColor, const Color(0xFF215DB0));
  });

  test('the text of the program is the darkest gray of the palette', () {
    final label = Label(text: 'Text');
    _blueprintWindow(label);

    expect(label.color.normal, const Color(0xFF1C2127));
    expect(label.fontSize, 14);
  });

  test('the button of the default intent is flat with a thin frame', () {
    final button = Button(content: Label(text: 'Buy'));
    _blueprintWindow(button);

    expect(button.background.normal, const Color(0xFFF7F8F8));
    expect(button.background.hovered, const Color(0xFFEEEFF0));
    expect(button.background.pressed, const Color(0xFFDFE0E2));
    expect(button.background.disabled, const Color(0x338F99A8));
    expect(button.cornerRadius, 4);
    expect(button.borderWidth, 1);
    expect(button.resolvedLook.shadowColor, const Color(0x1A000000));
    expect(button.resolvedLook.hasShadow, isTrue);
  });

  test('the button of the primary intent is blue with a white text', () {
    final button = Button(content: Label(text: 'Buy'))
      ..addCssClass('intent-primary');
    _blueprintWindow(button);

    expect(button.background.normal, const Color(0xFF2D72D2));
    expect(button.background.hovered, const Color(0xFF215DB0));
    expect(button.background.pressed, const Color(0xFF184A90));
    expect(button.background.disabled, const Color(0x802D72D2));
    expect((button.content! as Label).color.normal, const Color(0xFFFFFFFF));
  });

  test('the button of the danger intent is red with a white text', () {
    final button = Button(content: Label(text: 'Buy'))
      ..addCssClass('intent-danger');
    _blueprintWindow(button);

    expect(button.background.normal, const Color(0xFFCD4246));
    expect(button.background.hovered, const Color(0xFFAC2F33));
    expect((button.content! as Label).color.normal, const Color(0xFFFFFFFF));
  });

  test('the check box is empty until it is checked', () {
    final checkBox = CheckBox(isChecked: true);
    _blueprintWindow(checkBox);

    expect(checkBox.resolvedBoxFillColor, const Color(0x00000000));
    expect(checkBox.resolvedBoxBorderColor, const Color(0xFF738091));
    expect(checkBox.resolvedBoxCheckedFillColor, const Color(0xFF2D72D2));
    expect(checkBox.resolvedCheckMarkColor, const Color(0xFFFFFFFF));
    expect(checkBox.boxRadius, 4);
  });

  test('the radio button is empty until it is checked', () {
    final button = RadioButton<String>(value: 'one', isChecked: true);
    _blueprintWindow(button);

    expect(button.resolvedCircleFillColor, const Color(0x00000000));
    expect(button.resolvedCircleColor, const Color(0xFF738091));
    expect(button.resolvedCircleCheckedFillColor, const Color(0xFF2D72D2));
    expect(button.resolvedDotColor, const Color(0xFFFFFFFF));
  });

  test('the switch shows the gray track and the blue track', () {
    final toggle = Switch(isChecked: true);
    _blueprintWindow(toggle);

    expect(toggle.resolvedTrackOffColor, const Color(0x4D8F99A8));
    expect(toggle.resolvedTrackOnColor, const Color(0xFF2D72D2));
    expect(toggle.resolvedThumbColor, const Color(0xFFFFFFFF));
  });

  test('the theme does not move the thumb of the switch', () {
    final toggle = Switch(isChecked: true);
    final window = Window(content: toggle);
    window.theme = blueprintDarkTheme;

    expect(toggle.progress, 1.0);

    final other = Switch(isChecked: true);
    _blueprintWindow(other);

    expect(other.progress, 1.0);
  });

  test('the field of the text is white with a thin frame', () {
    final field = TextBox(text: 'A field');
    _blueprintWindow(field);

    expect(field.resolvedBackground, const Color(0xFFFFFFFF));
    expect(field.resolvedBorderColor, const Color(0x33111418));
    expect(field.cornerRadius, 4);
    expect(field.fontSize, 14);
  });

  test('the frame of the field turns blue under the focus', () {
    final field = TextBox(text: 'A field');
    _blueprintWindow(field);

    expect(field.borderColor.focused, const Color(0xFF215DB0));
  });

  test('the card is white with a thin frame and a shadow under it', () {
    final card = Border(content: Label(text: 'A card'));
    _blueprintWindow(card);

    expect(card.resolvedColor, const Color(0xFFFFFFFF));
    expect(card.resolvedBorderColor, const Color(0x1A000000));
    expect(card.cornerRadius, 4);
    expect(card.resolvedLook.shadowColor, const Color(0x1A000000));
    expect(card.padding, const EdgeInsets.all(20));
  });

  test('the line between the parts of the program is thin and gray', () {
    final separator = Separator();
    _blueprintWindow(separator);

    expect(separator.resolvedColor, const Color(0x26111418));
  });

  test('the link is blue and has no line under it', () {
    final link = Hyperlink(text: 'A link');
    _blueprintWindow(link);

    expect(link.color.normal, const Color(0xFF215DB0));
    expect(link.isUnderlined, isFalse);
  });

  test('the expander has a gray title and a gray arrow', () {
    final expander = Expander(title: 'Details');
    _blueprintWindow(expander);

    expect(expander.resolvedTitleColor, const Color(0xFF5F6B7C));
    expect(expander.resolvedArrowColor, const Color(0xFF5F6B7C));
    expect(expander.headerFontSize, 14);
  });

  test('the menu is white with a shadow under it', () {
    final menu = Menu();
    _blueprintWindow(menu);

    expect(menu.resolvedBackground, const Color(0xFFFFFFFF));
    expect(menu.cornerRadius, 4);
    expect(menu.resolvedLook.shadowColor, const Color(0x1A000000));
  });

  test('the class of an intent reaches only the control of its own type', () {
    final button = Button(content: Label(text: 'Save'))
      ..addCssClass('intent-primary');
    final progress = ProgressBar(value: 0.5)..addCssClass('intent-primary');
    _blueprintWindow(StackPanel(children: [button, progress]));

    expect(button.background.normal, const Color(0xFF2D72D2));
    expect(progress.accentColor.normal, const Color(0xFF2D72D2));
    expect(progress.trackColor.normal, const Color(0x335F6B7C));
  });

  test('the dark theme paints the page in the black of the palette', () {
    final window = Window(content: Label(text: 'Text'));
    window.theme = blueprintDarkTheme;

    expect(window.resolvedBackground, const Color(0xFF111418));
  });

  test('the change of the theme reaches the controls of the window', () {
    final label = Label(text: 'Text');
    final window = _blueprintWindow(label);

    expect(label.color.normal, const Color(0xFF1C2127));

    window.theme = blueprintDarkTheme;

    expect(label.color.normal, const Color(0xFFF6F7F9));
    expect(window.resolvedBackground, const Color(0xFF111418));
  });

  test('the dark theme paints the button in the dark gray of the palette', () {
    final button = Button(content: Label(text: 'Buy'));
    final window = Window(content: button);
    window.theme = blueprintDarkTheme;

    expect(button.background.normal, const Color(0xFF303740));
    expect(button.background.hovered, const Color(0xFF252A31));
    expect(button.background.pressed, const Color(0xFF1D2126));
    expect(button.resolvedLook.shadowColor, const Color(0x33111418));
  });

  test('the dark theme paints the text in the lightest gray', () {
    final label = Label(text: 'Text');
    final window = Window(content: label);
    window.theme = blueprintDarkTheme;

    expect(label.color.normal, const Color(0xFFF6F7F9));
  });

  test('the popups of the window fade in and out', () {
    final window = _blueprintWindow(Label(text: 'Text'));

    expect(window.overlay.animationDuration, const Duration(milliseconds: 150));
  });

  test('the popups of the window grow to their full size', () {
    final window = _blueprintWindow(Label(text: 'Text'));

    expect(window.overlay.animationScale, 0.85);
  });

  test('the dark theme holds the light accent of the primary intent', () {
    expect(
      blueprintDarkTheme.token(blueprintAccentToken),
      const Color(0xFF8ABBFF),
    );
  });

  test('the function of the theme picks the light or the dark theme', () {
    expect(blueprintTheme().name, 'blueprint-light');
    expect(blueprintTheme(isDark: true).name, 'blueprint-dark');
  });

  test('the row under the pointer stands out in the list and the tree', () {
    final list = ListView<String>(model: ListModel<String>(['one']));
    _blueprintWindow(list);
    final tree = TreeView<String>(nodes: [TreeNode<String>('one')]);
    _blueprintWindow(tree);

    expect(list.resolvedHoverColor, const Color(0x0F111418));
    expect(tree.resolvedHoverColor, const Color(0x0F111418));
  });

  test('the dark theme holds the row under the pointer in white', () {
    final list = ListView<String>(model: ListModel<String>(['one']));
    final window = Window(content: list);
    window.theme = blueprintDarkTheme;

    expect(list.resolvedHoverColor, const Color(0x0FFFFFFF));
  });
}
