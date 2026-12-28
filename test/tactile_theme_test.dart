import 'dart:async';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A host that does nothing at all.
final class _SilentHost implements NativeHost {
  @override
  Future<void> showWindow(Window window) async => window.show();

  @override
  Future<void> closeWindow(Window window) async => window.close();

  @override
  Future<void> runWindow(Window window) async => showWindow(window);
}

/// Expects that every side of a spacing is a step of the grid of four pixels.
void _expectOnGrid(String name, Object value) {
  final sides = switch (value) {
    final double number => <double>[number],
    final EdgeInsets insets => <double>[
      insets.left,
      insets.top,
      insets.right,
      insets.bottom,
    ],
    _ => throw StateError('$name holds $value, which is no spacing.'),
  };
  for (final side in sides) {
    expect(Spacing.contains(side), isTrue, reason: '$name is $side');
  }
}

void main() {
  group('the Tactile theme', () {
    test('gives the large shapes soft corners', () {
      final window = Window(content: Label(text: 'Themed'))
        ..theme = tactileLightTheme;
      final card = Surface(content: Label(text: 'Card'))
        ..theme = tactileLightTheme;
      final dialog = MessageBox(title: 'Save?')..theme = tactileLightTheme;
      final menu = Menu(items: [MenuItem(text: 'Open')])
        ..theme = tactileLightTheme;
      final toast = Toast(title: 'Saved')..theme = tactileLightTheme;

      // The corners of the large shapes are curves of their own.
      expect(window.cornerRadius, Radii.r12);
      expect(window.cornerSmoothing, CornerSmoothing.squircle);
      expect(card.cornerSmoothing, CornerSmoothing.squircle);
      expect(dialog.cornerSmoothing, CornerSmoothing.squircle);
      expect(menu.cornerSmoothing, CornerSmoothing.squircle);
      expect(toast.cornerSmoothing, CornerSmoothing.squircle);
    });

    test('leaves the small controls with plain round corners', () async {
      final button = Button(content: Label(text: 'Go'))
        ..theme = tactileLightTheme;
      final window = Window(width: 200, height: 120, content: button);
      await window.show();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // A corner of a few pixels is the same with and without the smoothing,
      // so the small controls keep the plain round corner.
      expect(renderer.commands.whereType<DrawSquircleRectCommand>(), isEmpty);
      expect(renderer.commands.whereType<DrawRoundedRectCommand>(), isNotEmpty);
    });

    test('holds the grid of four pixels as its scale', () {
      expect(tactileLightTheme.allScale, isNotNull);
      expect(tactileDarkTheme.allScale, isNotNull);
      expect(tactileLightTheme.allScale!.allowsSpacing(12), isTrue);
      expect(tactileLightTheme.allScale!.allowsSpacing(0), isTrue);
      expect(tactileLightTheme.allScale!.allowsSpacing(6), isFalse);
    });

    test('gives the program its three surfaces as tokens', () {
      expect(
        tactileLightTheme.token(tactileSurfaceBaseToken),
        const Color(0xFFF1F4F8),
      );
      expect(
        tactileLightTheme.token(tactileSurfaceElevatedToken),
        const Color(0xFFFFFFFF),
      );
      expect(
        tactileLightTheme.token(tactileSurfaceInteractiveToken),
        const Color(0xFFFFFFFF),
      );
      expect(
        tactileDarkTheme.token(tactileSurfaceBaseToken),
        const Color(0xFF0E1217),
      );
      expect(
        tactileDarkTheme.token(tactileSurfaceElevatedToken),
        const Color(0xFF161A1F),
      );
      expect(
        tactileDarkTheme.token(tactileSurfaceInteractiveToken),
        const Color(0xFF1E2329),
      );
      expect(
        tactileLightTheme.token(tactileAccentToken),
        const Color(0xFF3484E4),
      );
    });

    test('is the theme of an application that names none', () {
      final application = Application(host: _SilentHost());

      expect(application.theme, same(tactileLightTheme));
    });

    test('keeps the theme a program names itself', () {
      final application = Application(
        host: _SilentHost(),
        theme: aquaDarkTheme,
      );

      expect(application.theme, same(aquaDarkTheme));
    });

    test('reaches the window, the card and the controls', () {
      final button = Button(content: Label(text: 'Buy'));
      final field = TextBox(text: 'A field');
      final box = CheckBox(text: 'Notifications', isChecked: true);
      final card = Surface(content: StackPanel(children: [button, field, box]));
      final window = Window(content: card)..theme = tactileLightTheme;

      expect(window.resolvedBackground, const Color(0xFFF1F4F8));
      expect(card.resolvedBackground, const Color(0xFFFFFFFF));
      expect(button.resolvedBackground, const Color(0xFFFFFFFF));
      expect(field.resolvedBackground, const Color(0xFFFFFFFF));
      expect(box.resolvedBoxCheckedFillColor, const Color(0xFF3484E4));
    });

    test('takes the dark surfaces in the dark theme', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button);
      final window = Window(content: card)..theme = tactileDarkTheme;

      expect(window.resolvedBackground, const Color(0xFF0E1217));
      expect(card.resolvedBackground, const Color(0xFF161A1F));
      expect(button.resolvedBackground, const Color(0xFF1E2329));
    });

    test('keeps every spacing of the theme on the grid', () {
      final badge = Badge(text: '12');
      final chip = Chip(text: 'A chip');
      final border = Border(content: Label(text: 'Framed'));
      final button = Button(content: Label(text: 'Buy'));
      final combo = ComboBox<String>(
        model: ListModel<String>(['One']),
        itemTemplate: (item) => Label(text: item),
      );
      final grid = DataGrid<String>();
      final dialog = Dialog(title: 'A dialog');
      final group = GroupBox(
        header: 'A group',
        content: Label(text: 'Inside'),
      );
      final picker = ColorPicker();
      final surface = Surface(content: Label(text: 'A card'));
      final tabButton = TabButton(page: TabPage(title: 'A page'));
      final textBox = TextBox(text: 'A field');
      final textArea = TextArea(text: 'An area');
      final toast = Toast(title: 'Saved');
      final hint = TooltipCard(text: 'A hint');
      Window(
        content: StackPanel(
          children: [
            badge,
            chip,
            border,
            button,
            combo,
            grid,
            dialog,
            group,
            picker,
            surface,
            tabButton,
            textBox,
            textArea,
            toast,
            hint,
          ],
        ),
      ).theme = tactileLightTheme;

      _expectOnGrid('Badge.padding', badge.getValue(Badge.paddingProperty));
      _expectOnGrid('Chip.padding', chip.getValue(Chip.paddingProperty));
      _expectOnGrid('Border.padding', border.getValue(Border.paddingProperty));
      _expectOnGrid('Button.padding', button.getValue(Button.paddingProperty));
      _expectOnGrid(
        'ComboBox.padding',
        combo.getValue(ComboBox.paddingProperty),
      );
      _expectOnGrid(
        'DataGrid.cellPadding',
        grid.getValue(DataGrid.cellPaddingProperty),
      );
      _expectOnGrid('Dialog.padding', dialog.getValue(Dialog.paddingProperty));
      _expectOnGrid(
        'Dialog.titleGap',
        dialog.getValue(Dialog.titleGapProperty),
      );
      _expectOnGrid(
        'Dialog.actionsGap',
        dialog.getValue(Dialog.actionsGapProperty),
      );
      _expectOnGrid(
        'Dialog.groupGap',
        dialog.getValue(Dialog.groupGapProperty),
      );
      _expectOnGrid(
        'GroupBox.padding',
        group.getValue(GroupBox.paddingProperty),
      );
      _expectOnGrid(
        'PickerField.padding',
        picker.getValue(PickerField.paddingProperty),
      );
      _expectOnGrid(
        'Surface.padding',
        surface.getValue(Surface.paddingProperty),
      );
      _expectOnGrid(
        'TabButton.padding',
        tabButton.getValue(TabButton.paddingProperty),
      );
      _expectOnGrid('TabButton.gap', tabButton.getValue(TabButton.gapProperty));
      _expectOnGrid(
        'TextBox.padding',
        textBox.getValue(TextBox.paddingProperty),
      );
      _expectOnGrid(
        'TextArea.padding',
        textArea.getValue(TextArea.paddingProperty),
      );
      _expectOnGrid('Toast.padding', toast.getValue(Toast.paddingProperty));
      _expectOnGrid(
        'TooltipCard.padding',
        hint.getValue(TooltipCard.paddingProperty),
      );
    });

    test('stops a program that breaks the grid while it is developed', () {
      final button = Button(
        content: Label(text: 'Buy'),
        padding: const EdgeInsets.all(6),
      );
      Window(content: button).theme = tactileLightTheme;

      expect(() => button.padding, throwsA(isA<AssertionError>()));
    });

    test('makes the corners of a control concentric with the card', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button)
        ..padding = const EdgeInsets.all(Spacing.s4);
      Window(content: card).theme = tactileLightTheme;

      expect(card.resolvedCornerRadius, 12);
      expect(button.resolvedCornerRadius, 8);
    });

    test('gives a control a soft shadow that is not cut', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button);
      Window(content: card).theme = tactileLightTheme;

      expect(button.paintReach, greaterThan(0));
      expect(card.paintReach, greaterThan(0));
      expect(card.subtreePaintMargin, greaterThanOrEqualTo(button.paintMargin));
    });

    test('draws the ring of the focus as a crisp line around the control', () {
      final button = Button(content: Label(text: 'Buy'));
      Window(content: button).theme = tactileLightTheme;

      // The ring is a solid line and not a halo: it stands 2.5 pixels away
      // from the edge of the control and it comes only with the keyboard.
      expect(button.focusRingGlow, 0);
      expect(button.focusRingWidth, 3);
      expect(button.focusRingOffset, 2.5);
      expect(button.focusRingKeyboardOnly, isTrue);
      expect(button.resolvedFocusRingColor, const Color(0x473484E4));
      expect(button.paintReach, greaterThanOrEqualTo(4));
    });

    test('keeps the frame of a card almost invisible', () {
      final card = Surface(content: Label(text: 'A card'));
      Window(content: card).theme = tactileLightTheme;

      expect(card.resolvedBorderColor, const Color(0x0F000000));
      expect(card.borderWidth, 1);
    });

    test('paints the default button with the accent at full strength', () {
      final button = Button(content: Label(text: 'OK'), isDefault: true);
      Window(content: button).theme = tactileLightTheme;

      final look = button.resolvedLook;
      // The top is Oklch(0.62, 0.21, 250) and the bottom is
      // Oklch(0.55, 0.21, 250).
      expect(look.gradientTop, const Color(0xFF1186FE));
      expect(look.gradientBottom, const Color(0xFF0071E4));
      expect(look.highlightWidth, 1);
      expect(look.highlightColor, const Color(0x59FFFFFF));
      expect(button.resolvedBorderColor, const Color(0xFF005ABE));
      // The default button rests: the theme takes the pulse away.
      expect(button.resolvedPulseStrength, 0);
      expect(button.pulsePhase, 0);
    });

    test('gives the text of the default button the color on the accent', () {
      final label = Label(text: 'OK');
      final button = Button(content: label, isDefault: true);
      final plainLabel = Label(text: 'Buy');
      final plain = Button(content: plainLabel);
      Window(content: StackPanel(children: [button, plain])).theme =
          tactileLightTheme;

      expect(button.hasCssClass(Button.defaultButtonCssClass), isTrue);
      expect(plain.hasCssClass(Button.defaultButtonCssClass), isFalse);
      expect(label.resolvedColor, const Color(0xFFFFFFFF));
      expect(plainLabel.resolvedColor, const Color(0xFF1C1E21));
    });

    test('keeps the text of the default button white in the dark theme', () {
      final label = Label(text: 'OK');
      final button = Button(content: label, isDefault: true);
      Window(content: button).theme = tactileDarkTheme;

      expect(label.resolvedColor, const Color(0xFFFFFFFF));
    });

    test('the text of the default button stands out on its fill', () {
      // The white text of the theme is weak on a bright fill, so the fill of
      // the default button of the dark theme stands a step deeper than the
      // accent of the theme, and the white stands out on it for every hue.
      for (var hue = 0.0; hue < 360.0; hue += 15.0) {
        final palette = TactilePalette.darkForHue(hue);
        expect(
          contrastRatio(palette.defaultButtonTop, palette.onAccent),
          greaterThanOrEqualTo(3.0),
          reason: 'the text on the top of the button at the hue $hue',
        );
        expect(
          contrastRatio(palette.defaultButtonBottom, palette.onAccent),
          greaterThanOrEqualTo(3.0),
          reason: 'the text on the bottom of the button at the hue $hue',
        );
      }
    });

    test('the text of the default button takes the color that stands out', () {
      // The white of the theme is weak on the bright accent of a turquoise
      // hue, so the text of the button takes the near black of the theme.
      final palette = TactilePalette.lightForHue(180);

      expect(palette.onAccent, isNot(const Color(0xFFFFFFFF)));
      expect(
        contrastRatio(palette.defaultButtonTop, palette.onAccent),
        greaterThan(
          contrastRatio(palette.defaultButtonTop, const Color(0xFFFFFFFF)),
        ),
      );
    });

    test(
      'a button that keeps no plate takes a soft fill under the pointer',
      () {
        final button = Button(icon: 'sun', variant: ButtonVariant.minimal);
        final window = Window(width: 200, height: 100, content: button)
          ..theme = tactileDarkTheme;
        window.updateLayout();

        expect(button.hasCssClass(ButtonVariant.minimal.cssClass!), isTrue);
        expect(button.resolvedBackground.value, 0x00000000);
        expect(button.borderWidth, 0);
      },
    );

    test('keeps the text of the theme on a default button out of use', () {
      final label = Label(text: 'OK');
      final button = Button(content: label, isDefault: true)..isEnabled = false;
      Window(content: button).theme = tactileLightTheme;

      expect(button.hasCssClass(Button.defaultButtonCssClass), isFalse);
      expect(label.resolvedColor, const Color(0xFF9FA5AD));
    });

    test('gives the text of a control out of use the muted color', () {
      final label = Label(text: 'Buy');
      final button = Button(content: label)..isEnabled = false;
      final enabled = Label(text: 'Sell');
      final other = Button(content: enabled);
      Window(content: StackPanel(children: [button, other])).theme =
          tactileLightTheme;

      expect(button.hasCssClass(UIElement.disabledCssClass), isTrue);
      expect(label.resolvedColor, const Color(0xFF9FA5AD));
      expect(enabled.resolvedColor, const Color(0xFF1C1E21));
    });

    test('keeps the muted text of a control out of use in the dark theme', () {
      final label = Label(text: 'Buy');
      final button = Button(content: label)..isEnabled = false;
      Window(content: button).theme = tactileDarkTheme;

      expect(label.resolvedColor, const Color(0xFF6B717A));
    });

    test('gives the controls the radius of a control and the card its own', () {
      final button = Button(content: Label(text: 'Buy'));
      final field = TextBox(text: 'A field');
      final chip = Chip(text: 'A chip');
      final card = Surface(content: Label(text: 'A card'));
      Window(content: StackPanel(children: [button, field, chip, card])).theme =
          tactileLightTheme;

      expect(button.resolvedCornerRadius, 8);
      expect(field.resolvedCornerRadius, 8);
      expect(chip.resolvedCornerRadius, 8);
      expect(card.resolvedCornerRadius, 12);
    });

    test('gives a button the room of the grid of the theme', () {
      final button = Button(content: Label(text: 'Buy'));
      Window(content: button).theme = tactileLightTheme;

      expect(
        button.padding,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      );
      // A button of a desktop is 28 pixels high whatever the height of its
      // text is.
      expect(button.minHeight, 28);
    });

    test(
      'keeps the height the program allows over the height of the theme',
      () {
        final button = Button(content: Label(text: 'Buy'))
          ..minHeight = 26
          ..maxHeight = 26;
        Window(content: button).theme = tactileLightTheme;

        expect(button.themeMinHeight, 28);
        expect(button.minHeight, 26);
        expect(button.measure(const Size(200, 100)).height, 26);
      },
    );

    test('gives the text of a button the size of a desktop button', () {
      final label = Label(text: 'Buy');
      final button = Button(content: label);
      final outside = Label(text: 'Outside');
      Window(content: StackPanel(children: [button, outside])).theme =
          tactileLightTheme;

      expect(label.fontSize, 13);
      expect(label.fontWeight, 500);
      expect(outside.fontSize, 14);
      expect(outside.fontWeight, 400);
    });

    test('gives a button that rests a light gradient and a contact shadow', () {
      final button = Button(content: Label(text: 'Buy'));
      Window(content: button).theme = tactileLightTheme;

      final look = button.resolvedLook;
      // The fill of a white button on a white card runs from the white itself
      // to a step away from it, and the shadow under the button is small and
      // close.
      expect(look.gradientTop, const Color(0xFFFFFFFF));
      expect(look.gradientBottom, const Color(0xFFF5F8FC));
      expect(look.shadowColor, const Color(0x1F000000));
      expect(look.shadowBlur, 1.5);
      expect(look.shadowOffsetY, 1);
    });

    test('makes the lower edge of a button darker than the upper one', () {
      final button = Button(content: Label(text: 'Buy'));
      final accent = Button(content: Label(text: 'OK'), isDefault: true);
      Window(content: StackPanel(children: [button, accent])).theme =
          tactileLightTheme;

      // The lower edge of a white button is the black of the theme at 14
      // percent, and the lower edge of the default button is a darker blue.
      expect(button.resolvedBorderColor, const Color(0xFFDFE2E7));
      expect(button.resolvedBorderBottomColor, const Color(0x24000000));
      expect(accent.resolvedBorderColor, const Color(0xFF005ABE));
      expect(accent.resolvedBorderBottomColor, const Color(0xFF00499B));
    });

    test('gives the thumb of a slider a line and a close shadow', () {
      final slider = Slider(value: 40);
      Window(content: slider).theme = tactileLightTheme;

      // The thumb is white on a white card, so the line around it is the black
      // of the theme at 18 percent and its shadow at 14 percent.
      expect(slider.resolvedThumbBorderColor, const Color(0x2E000000));
      expect(slider.thumbBorderWidth, 1.0);
      final look = slider.resolvedLook;
      expect(look.shadowColor, const Color(0x24000000));
      expect(look.shadowBlur, 3);
      expect(look.shadowOffsetY, 1);
    });

    test('takes the volume away from a button out of use', () {
      final button = Button(content: Label(text: 'Buy'))..isEnabled = false;
      Window(content: button).theme = tactileLightTheme;

      final look = button.resolvedLook;
      // A button that cannot be used has no gradient and no shadow, so its
      // translucent fill shows the surface under it.
      expect(look.hasGradient, isFalse);
      expect(look.hasShadow, isFalse);
      expect(button.resolvedBackground, const Color(0x08000000));
      expect(button.resolvedBorderColor, const Color(0x0F000000));
      expect(button.resolvedBorderBottomColor, const Color(0x0F000000));
    });

    test('gives the scroll bar of a canvas the look of a capsule', () {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50);
      Window(content: bar).theme = tactileLightTheme;

      // The track of the bar is invisible, and the thumb is a thin capsule of
      // the color of the text of the theme.
      expect(bar.resolvedTrackColor.alpha, 0);
      expect(bar.resolvedThumbColor, const Color(0x381C1E21));
      expect(bar.thumbRadius, 999);
      expect(bar.resolvedThumbThickness, 6);
    });
  });

  group('the chrome of an application', () {
    test('names the tokens of the strips of a window', () {
      expect(
        tactileLightTheme.token(tactileCanvasBaseToken),
        const Color(0xFFF1F4F8),
      );
      expect(
        tactileLightTheme.token(tactileHairlineDividerToken),
        const Color(0x1F000000),
      );
      expect(
        tactileLightTheme.token(tactileControlHoverToken),
        const Color(0x0A111418),
      );
      expect(
        tactileLightTheme.token(tactileTextSecondaryToken),
        const Color(0xFF5B6169),
      );
      expect(tactileLightTheme.token(tactileCaptionSizeToken), 11.5);
      expect(tactileLightTheme.token(tactileTabBarHeightToken), 30);
      expect(tactileLightTheme.token(tactileToolbarButtonSizeToken), 26);
      expect(tactileLightTheme.token(tactileStatusBarHeightToken), 24);
      expect(
        tactileLightTheme.token(tactilePopoverShadowColorToken),
        const Color(0x1F000000),
      );
      expect(tactileLightTheme.token(tactilePopoverShadowBlurToken), 24);
      expect(tactileLightTheme.token(tactilePopoverShadowOffsetYToken), 8);
      expect(
        tactileDarkTheme.token(tactileHairlineDividerToken),
        const Color(0x1FFFFFFF),
      );
      expect(
        tactileDarkTheme.token(tactilePopoverShadowColorToken),
        const Color(0x40000000),
      );
    });

    test('attaches the chosen tab to the canvas', () {
      final view = TabView(pages: [TabPage(title: 'A page')]);
      final bar = TabBar(view: view);
      Window(content: StackPanel(children: [bar, view])).theme =
          tactileLightTheme;

      expect(bar.background, const Color(0xFFF1F4F8));
      expect(bar.dividerColor, const Color(0x1F000000));
      expect(bar.themeMinHeight, 30);

      final button = bar.buttons.single;
      expect(button.cornerRadius, 8);
      expect(button.bottomCornerRadius, 0);
      expect(button.selectedFill.normal, const Color(0xFFFFFFFF));
      expect(button.borderColor.normal, const Color(0x1F000000));
      expect(button.borderWidth, 1);
      // A tab that is attached to the canvas needs no line of the accent.
      expect(button.underlineWidth, 0);
      // The cross of a tab is small and thin, and it stands 10 pixels after
      // the title.
      expect(button.closeSize, 9);
      expect(button.closeStrokeWidth, 1.2);
      expect(button.closeGap, 10);
      expect(button.closeHoverSize, 16);
      expect(button.padding.left, 12);
      expect(button.padding.right, 8);
      // A tab of the theme has a width of its own: a long title is cut with an
      // ellipsis, and a short one still stands in a tab that can be chosen.
      expect(button.maxTabWidth, 200);
      expect(button.minTabWidth, 60);
      expect(button.selectedMinTabWidth, 96);
      expect(button.ellipsisGap, 8);
    });

    test('cuts the name of a file that is too long for a tab', () {
      final view = TabView(
        pages: [
          TabPage(
            title: '15.09.2026-14.59_Бюджет_transcript-17081057.txt',
            isClosable: true,
          ),
        ],
      );
      final bar = TabBar(view: view);
      Window(
        width: 600,
        height: 200,
        content: StackPanel(children: [bar, view]),
      ).theme = tactileLightTheme;

      final button = bar.buttons.single;
      final size = button.measure(const Size(1000, 34));

      expect(size.width, 200);
      expect(button.isTruncated, isTrue);
    });

    test('keeps the text of a menu on one line', () {
      final item = MenuItem(text: 'Next document');
      final menu = Menu(items: [item]);
      Window(content: menu).theme = tactileLightTheme;

      expect(item.checkWidth, 20);
      expect(item.checkGap, 8);
      expect(item.highlightRadius, 8);
      expect(item.highlightInset, 4);
      // A menu without a mark keeps no column, so the text stands 10 pixels
      // from the edge of the row and the line of a separator starts where the
      // text starts.
      expect(item.itemPadding, 10);
      expect(item.separatorInset, 10);
      expect(item.hotkeyGap, 24);
      expect(menu.borderWidth, 1);
      expect(menu.resolvedBorderColor, const Color(0x1F000000));
      // The shadow of a popover is wide and light, so it does not dirty the
      // white canvas under it.
      final look = menu.resolvedLook;
      expect(look.shadowColor, const Color(0x1F000000));
      expect(look.shadowBlur, 24);
      expect(look.shadowOffsetY, 8);
    });

    test('keeps the bar of the state low and quiet', () {
      final bar = StatusBar(text: 'Ln 1, Col 1');
      Window(content: bar).theme = tactileLightTheme;

      expect(bar.background, const Color(0xFFF1F4F8));
      expect(bar.themeMinHeight, 24);
      expect(bar.fontSize, 11.5);
      expect(bar.borderColor, const Color(0x1F000000));
      expect(bar.borderWidth, 1);
      // The message and the part at the end of the bar keep 12 pixels from
      // the edges of the window.
      expect(bar.padding.left, 12);
      expect(bar.padding.right, 12);
    });

    test('paints the dividers of the chrome with the hairline', () {
      final separator = Separator();
      Window(content: separator).theme = tactileLightTheme;

      expect(separator.color.normal, const Color(0x1F000000));
    });
  });

  group('the theme of a hue of the accent', () {
    test('paints the accent and the layers of gray with the hue', () {
      final blue = TactilePalette.darkForHue(255);
      final gold = TactilePalette.darkForHue(90);

      // The accent takes the hue, and the layers of gray carry the tint of
      // it: the canvas of the content is a gray of a step away from the
      // white, and it takes the hue of the accent with it.
      expect(gold.accent, isNot(blue.accent));
      expect(gold.surfaceBase, isNot(blue.surfaceBase));
      // The gold of the hue of 90 stands closer to the red than the blue of
      // the hue of 255 does.
      expect(gold.surfaceBase.red, greaterThan(blue.surfaceBase.red));
      expect(gold.surfaceBase.blue, lessThan(blue.surfaceBase.blue));
    });

    test('keeps the steps of the lightness of the dark theme', () {
      final palette = TactilePalette.darkForHue(90);

      // The sidebar is the deepest layer, the canvas comes above it, the card
      // above the canvas and the control above the card.
      final layers = <Color>[
        palette.sidebar,
        palette.surfaceBase,
        palette.surfaceElevated,
        palette.surfaceInteractive,
      ];
      for (var index = 1; index < layers.length; index++) {
        expect(
          layers[index].red,
          greaterThan(layers[index - 1].red),
          reason: 'the layer $index stands above the layer ${index - 1}',
        );
      }
    });

    test('repaints the controls that are already there', () {
      final button = Button(content: Label(text: 'Buy'));
      final window = Window(content: button)..theme = tactileDarkTheme;
      final before = button.resolvedBackground;

      window.theme = tactileThemeWithHue(isDark: true, hue: 90);

      // The tree of the controls stands the same, but the theme paints it
      // with the new hue.
      expect(button.resolvedBackground, isNot(before));
      expect(
        window.theme!.token(tactileAccentToken),
        TactilePalette.darkForHue(90).accent,
      );
    });

    test('names the color of the sidebar of a window', () {
      expect(
        tactileDarkTheme.token(tactileSidebarToken),
        const Color(0xFF080C11),
      );
      expect(
        tactileLightTheme.token(tactileSidebarToken),
        const Color(0xFFE8EBEF),
      );
    });
  });
}
