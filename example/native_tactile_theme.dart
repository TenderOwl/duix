import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The width of the column of content.
///
/// A window of a desktop is wide, and a field that stretches across the whole
/// window looks like a prototype. The content keeps a column that the eye
/// reads in one sweep and stands in the middle of the window.
const double _columnWidth = 680;

/// A column of content that never grows past [_columnWidth] and stands in the
/// middle of the room it gets.
StackPanel _column(
  Iterable<UIElement> children, {
  double spacing = Spacing.s16,
  EdgeInsets padding = EdgeInsets.zero,
}) {
  final column = StackPanel(
    spacing: spacing,
    padding: padding,
    children: children,
  );
  column.maxWidth = _columnWidth;
  column.minWidth = _columnWidth;
  column.horizontalAlignment = HorizontalAlignment.center;
  return column;
}

/// A button that takes the width of its text.
///
/// A panel stretches its children across its own width, so a button that
/// stands in a column says that it keeps the size of its content.
Button _button(
  String text, {
  bool isDefault = false,
  void Function()? onClick,
}) {
  final button = Button(
    content: Label(text: text),
    isDefault: isDefault,
    onClick: onClick,
  );
  button.horizontalAlignment = HorizontalAlignment.start;
  return button;
}

/// A card with a title and the controls under it.
///
/// The title stands 12 pixels away from the controls, and the controls keep 8
/// pixels between themselves.
Surface _card(String title, Iterable<UIElement> controls) => Surface(
  content: StackPanel(
    spacing: Spacing.s12,
    children: [
      Label(text: title, fontSize: 16),
      StackPanel(spacing: Spacing.s8, children: controls),
    ],
  ),
);

/// The ready themes of the Tactile style.
///
/// The theme keeps the interface whole without a designer: every spacing is a
/// step of the grid of four pixels, the whole toolkit is painted with three
/// surfaces, and everything that stands above the content carries a soft
/// shadow and a hairline that is almost invisible.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    var isDark = false;
    final status = Label(fontSize: 14);

    // The three surfaces: the window is the base surface, the cards below are
    // the elevated one, and the buttons and the fields are the interactive one.
    final surfaces = _card('Three surfaces', [
      Label(
        text:
            'The window is the base surface, this card is the elevated '
            'one, and the button and the field below are the interactive '
            'one. The card is told apart from the window by its shadow, and '
            'its line is almost invisible.',
        fontSize: 13,
      ),
      _button('An interactive surface'),
      TextBox(text: 'A field'),
    ]);

    // A card of the radius 12 that holds a button 4 pixels away from its edge:
    // the button keeps the radius 8 of the theme, so the two curves share a
    // center. The card keeps the size of its content, so the room of 4 pixels
    // is the same on every side of the button.
    final concentric = Surface(content: _button('Radius 12 − 4 = 8'))
      ..padding = const EdgeInsets.all(Spacing.s4)
      ..horizontalAlignment = HorizontalAlignment.start;

    // The shadow of a card and the shadow of the button inside it both reach
    // outside of the bounds of their own control, and neither of them is cut.
    final shadows = _card('Shadows that are not cut', [
      StackPanel(
        orientation: Orientation.horizontal,
        spacing: Spacing.s12,
        children: [
          _button('Resting'),
          _button('Default', isDefault: true),
          _button('Disabled')..isEnabled = false,
        ],
      ),
      Slider(value: 40),
      ProgressBar(value: 0.6),
    ]);

    final choices = _card('Choices', [
      CheckBox(text: 'Notifications', isChecked: true),
      Switch(text: 'Bluetooth', isChecked: true),
      RadioGroup<String>(
        selectedValue: 'high',
        content: StackPanel(
          spacing: Spacing.s4,
          children: [
            RadioButton<String>(value: 'high', text: 'High'),
            RadioButton<String>(value: 'low', text: 'Low'),
          ],
        ),
      ),
      Separator(),
      StackPanel(
        orientation: Orientation.horizontal,
        spacing: Spacing.s8,
        children: [
          Badge(text: '12'),
          Chip(text: 'A chip'),
          Chip(text: 'Removable', removable: true),
        ],
      ),
    ]);

    final fields = _card('Fields', [
      TextBox(text: 'A themed field'),
      TextArea(text: 'A themed area\nwith two lines of text.'),
      ComboBox<String>(
        model: ListModel<String>(['Widgets', 'Windows', 'Themes']),
        placeholder: 'Choose a part',
        itemTemplate: (item) => Label(text: item, fontSize: 15),
      ),
    ]);

    final body = ScrollViewer(
      content: _column([
        surfaces,
        concentric,
        shadows,
        choices,
        fields,
      ], padding: const EdgeInsets.all(Spacing.s16)),
    );

    final toggle = _button('Switch the theme');
    final header = _column(
      [
        Label(text: 'Tactile', fontSize: 24),
        Label(
          text:
              'The package holds two ready themes: a light one and a dark one. '
              'The button below switches between them, and the whole window '
              'takes the new look at once.',
          fontSize: 14,
        ),
        toggle,
      ],
      spacing: Spacing.s8,
      padding: const EdgeInsets.only(
        left: Spacing.s16,
        top: Spacing.s16,
        right: Spacing.s16,
        bottom: Spacing.s8,
      ),
    );
    DockPanel.setDock(header, Dock.top);

    final defaultButton = _button(
      'OK',
      isDefault: true,
      onClick: () => status.text = 'The default button was taken.',
    );
    final footer = _column(
      [defaultButton, status],
      spacing: Spacing.s8,
      padding: const EdgeInsets.only(
        left: Spacing.s16,
        top: Spacing.s8,
        right: Spacing.s16,
        bottom: Spacing.s16,
      ),
    );
    DockPanel.setDock(footer, Dock.bottom);

    final window = Window(
      title: 'DUI — Tactile',
      width: 1040,
      height: 720,
      content: DockPanel(children: [header, footer, body]),
    );

    void applyTheme() {
      final theme = tactileTheme(isDark: isDark);
      window.theme = theme;
      status.text = 'The theme of the window is "${theme.name}".';
      status.color = StateValue.constant(
        theme.token(tactileAccentToken) ?? const Color(0xFF3584E4),
      );
    }

    toggle.addClickHandler(() {
      isDark = !isDark;
      applyTheme();
    });

    applyTheme();

    final application = Application(host: host, theme: tactileLightTheme);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The theme reached the window, the card and the controls.
      if (window.resolvedBackground != const Color(0xFFF3F4F6)) {
        throw StateError('The theme did not reach the window.');
      }
      if (surfaces.resolvedBackground != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the card.');
      }
      if (fields.resolvedBackground != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the second card.');
      }

      // The card keeps the radius of the theme and the button keeps its own,
      // so the two curves share a center: 12 - 4 = 8.
      if (concentric.resolvedCornerRadius != 12) {
        throw StateError('The card did not keep the radius of the theme.');
      }
      final inner = concentric.content! as Button;
      if (inner.resolvedCornerRadius != 8) {
        throw StateError(
          'The corners are not concentric: ${inner.resolvedCornerRadius}.',
        );
      }

      // The card keeps the size of its content, so the room of 4 pixels is the
      // same on every side of the button.
      final room = <String, double>{
        'left': inner.bounds.left - concentric.bounds.left,
        'top': inner.bounds.top - concentric.bounds.top,
        'right': concentric.bounds.right - inner.bounds.right,
        'bottom': concentric.bounds.bottom - inner.bounds.bottom,
      };
      for (final entry in room.entries) {
        if ((entry.value - 4).abs() > 0.5) {
          throw StateError(
            'The room at the ${entry.key} of the button is ${entry.value}.',
          );
        }
      }

      // The buttons take the width of their text.
      if (toggle.bounds.width > 240) {
        throw StateError('The button was stretched: ${toggle.bounds.width}.');
      }
      if (defaultButton.bounds.width > 120) {
        throw StateError(
          'The default button was stretched: ${defaultButton.bounds.width}.',
        );
      }

      // The column of content stands in the middle of the window and never
      // grows past the width a desktop reads well.
      if (body.content!.bounds.width > _columnWidth + 0.5) {
        throw StateError(
          'The column is wider than it may be: ${body.content!.bounds.width}.',
        );
      }

      // The shadow of a button reaches outside of its bounds, and the frame of
      // the window knows about it.
      if (inner.paintReach <= 0) {
        throw StateError('The shadow of the button reaches nowhere.');
      }

      final position = Point(
        toggle.bounds.left + toggle.bounds.width / 2,
        toggle.bounds.top + toggle.bounds.height / 2,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      if (window.resolvedBackground != const Color(0xFF1B1C1F)) {
        throw StateError('The new theme did not reach the window.');
      }
      if (surfaces.resolvedBackground != const Color(0xFF24262A)) {
        throw StateError('The new theme did not reach the card.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Tactile smoke ended.',
        );
      }
      print('Native Tactile smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
