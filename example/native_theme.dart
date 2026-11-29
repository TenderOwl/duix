import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The accent color of a theme.
const accentToken = ThemeToken<Color>('accent');

/// The color of the button of the light theme.
const lightButtonColor = Color(0xFFE8E8E8);

/// The color of the button of the dark theme.
const darkButtonColor = Color(0xFF3A3A3A);

/// The theme of the program in the light.
const lightTheme = Theme(
  name: 'light',
  tokens: {
    accentToken: Color(0xFF3584E4),
  },
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFFFAFAFA)),
        ),
      ],
    ),
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: lightButtonColor,
            hovered: Color(0xFFDADADA),
            pressed: Color(0xFFB8B8B8),
            disabled: Color(0xFFF0F0F0),
          ),
        ),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue.constant(Color(0xFF202020)),
        ),
      ],
    ),
    Style<TextBox>(
      setters: [
        DuiSetter(
          TextBox.colorProperty,
          StateValue.constant(Color(0xFF202020)),
        ),
        DuiSetter(
          TextBox.backgroundProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextBox.selectionColorProperty,
          StateValue.constant(Color(0x553584E4)),
        ),
        DuiSetter(
          TextBox.caretColorProperty,
          StateValue.constant(Color(0xFF3584E4)),
        ),
      ],
    ),
    Style<TextArea>(
      setters: [
        DuiSetter(
          TextArea.colorProperty,
          StateValue.constant(Color(0xFF202020)),
        ),
        DuiSetter(
          TextArea.backgroundProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextArea.selectionColorProperty,
          StateValue.constant(Color(0x553584E4)),
        ),
        DuiSetter(
          TextArea.caretColorProperty,
          StateValue.constant(Color(0xFF3584E4)),
        ),
      ],
    ),
  ],
);

/// The theme of the program in the dark.
///
/// The dark theme continues the light one, so it takes the styles it does not
/// have itself.
const darkTheme = Theme(
  name: 'dark',
  parent: lightTheme,
  tokens: {
    accentToken: Color(0xFF7AB7F0),
  },
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFF1E1E1E)),
        ),
      ],
    ),
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: darkButtonColor,
            hovered: Color(0xFF484848),
            pressed: Color(0xFF2C2C2C),
            disabled: Color(0xFF333333),
          ),
        ),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
      ],
    ),
    Style<CheckBox>(
      setters: [
        DuiSetter(
          CheckBox.checkMarkColorProperty,
          StateValue(
            normal: Color(0xFF7AB7F0),
            disabled: Color(0xFF6A6A6A),
          ),
        ),
        DuiSetter(
          CheckBox.boxBorderColorProperty,
          StateValue(
            normal: Color(0xFF9A9A9A),
            disabled: Color(0xFF6A6A6A),
          ),
        ),
        DuiSetter(
          CheckBox.boxFillColorProperty,
          StateValue.constant(Color(0xFF2B2B2B)),
        ),
        DuiSetter(
          CheckBox.colorProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
      ],
    ),
    Style<RadioButton<dynamic>>(
      setters: [
        DuiSetter(
          RadioButton.dotColorProperty,
          StateValue(
            normal: Color(0xFF7AB7F0),
            disabled: Color(0xFF6A6A6A),
          ),
        ),
        DuiSetter(
          RadioButton.circleColorProperty,
          StateValue(
            normal: Color(0xFF9A9A9A),
            disabled: Color(0xFF6A6A6A),
          ),
        ),
        DuiSetter(
          RadioButton.colorProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
      ],
    ),
    Style<Switch>(
      setters: [
        DuiSetter(
          Switch.trackOnColorProperty,
          StateValue(
            normal: Color(0xFF7AB7F0),
            disabled: Color(0xFF3A3A3A),
          ),
        ),
        DuiSetter(
          Switch.thumbColorProperty,
          StateValue(
            normal: Color(0xFFF2F2F2),
            disabled: Color(0xFF8A8A8A),
          ),
        ),
        DuiSetter(
          Switch.colorProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
      ],
    ),
    Style<Slider>(
      setters: [
        DuiSetter(
          Slider.accentColorProperty,
          StateValue(
            normal: Color(0xFF7AB7F0),
            disabled: Color(0xFF4A4A4A),
          ),
        ),
        DuiSetter(
          Slider.trackColorProperty,
          StateValue(
            normal: Color(0xFF4A4A4A),
            disabled: Color(0xFF3A3A3A),
          ),
        ),
        DuiSetter(
          Slider.thumbColorProperty,
          StateValue(
            normal: Color(0xFFF2F2F2),
            disabled: Color(0xFF8A8A8A),
          ),
        ),
      ],
    ),
    Style<ProgressBar>(
      setters: [
        DuiSetter(
          ProgressBar.accentColorProperty,
          StateValue(
            normal: Color(0xFF7AB7F0),
            disabled: Color(0xFF4A4A4A),
          ),
        ),
        DuiSetter(
          ProgressBar.trackColorProperty,
          StateValue(
            normal: Color(0xFF3A3A3A),
            disabled: Color(0xFF2E2E2E),
          ),
        ),
      ],
    ),
    Style<ScrollBar>(
      setters: [
        DuiSetter(
          ScrollBar.trackColorProperty,
          StateValue.constant(Color(0xFF2E2E2E)),
        ),
        DuiSetter(
          ScrollBar.thumbColorProperty,
          StateValue(
            normal: Color(0xFF6A6A6A),
            hovered: Color(0xFF8A8A8A),
          ),
        ),
      ],
    ),
    Style<Separator>(
      setters: [
        DuiSetter(
          Separator.colorProperty,
          StateValue.constant(Color(0xFF3A3A3A)),
        ),
      ],
    ),
    Style<Border>(
      setters: [
        DuiSetter(
          Border.colorProperty,
          StateValue.constant(Color(0xFF2A2A2A)),
        ),
      ],
    ),
    Style<TextBox>(
      setters: [
        DuiSetter(
          TextBox.colorProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
        DuiSetter(
          TextBox.backgroundProperty,
          StateValue.constant(Color(0xFF2B2B2B)),
        ),
        DuiSetter(
          TextBox.selectionColorProperty,
          StateValue.constant(Color(0x553584E4)),
        ),
        DuiSetter(
          TextBox.caretColorProperty,
          StateValue.constant(Color(0xFF7AB7F0)),
        ),
        DuiSetter(
          TextBox.compositionColorProperty,
          StateValue.constant(Color(0x557AB7F0)),
        ),
        DuiSetter(
          TextBox.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF7AB7F0)),
        ),
      ],
    ),
    Style<TextArea>(
      setters: [
        DuiSetter(
          TextArea.colorProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
        DuiSetter(
          TextArea.backgroundProperty,
          StateValue.constant(Color(0xFF2B2B2B)),
        ),
        DuiSetter(
          TextArea.selectionColorProperty,
          StateValue.constant(Color(0x553584E4)),
        ),
        DuiSetter(
          TextArea.caretColorProperty,
          StateValue.constant(Color(0xFF7AB7F0)),
        ),
        DuiSetter(
          TextArea.compositionColorProperty,
          StateValue.constant(Color(0x557AB7F0)),
        ),
        DuiSetter(
          TextArea.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF7AB7F0)),
        ),
      ],
    ),
  ],
);

Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    // The window starts in the dark theme and covers the theme of the
    // application, which is the theme of every window without a theme of its
    // own.
    var isDark = true;
    final status = Label(fontSize: 14);
    final toggle = Button(content: Label(text: 'Switch the theme'));
    final notifications = CheckBox(text: 'Notifications');
    final bluetooth = Switch(text: 'Bluetooth', isChecked: true);
    final quality = RadioGroup<String>(
      selectedValue: 'high',
      content: StackPanel(
        children: [
          RadioButton<String>(value: 'high', text: 'High'),
          RadioButton<String>(value: 'low', text: 'Low'),
        ],
      ),
    );
    final volume = Slider(value: 40);
    final progress = ProgressBar(value: 0.6);
    final divider = Separator();
    final frame = Border(
      padding: const EdgeInsets.all(10),
      content: Label(text: 'A themed frame'),
    );
    final scrollBar = ScrollBar(
      minimum: 0,
      maximum: 100,
      value: 30,
      viewportSize: 40,
    )
      ..minHeight = 90
      ..maxHeight = 90;
    final field = TextBox(text: 'A themed field');
    final notes = TextArea(text: 'A themed area\nwith two lines of text.');

    final window = Window(
      title: 'DUI — Theme',
      width: 640,
      height: 900,
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Theme', fontSize: 28),
          Label(
            text: 'A theme describes the controls of a program in every state '
                'they can be in. The button below switches the theme of the '
                'window, and the whole tree takes the new look at once.',
            fontSize: 16,
          ),
          toggle,
          notifications,
          bluetooth,
          quality,
          volume,
          progress,
          divider,
          frame,
          scrollBar,
          field,
          notes,
          status,
        ],
      ),
    );

    void applyTheme() {
      final theme = isDark ? darkTheme : lightTheme;
      window.theme = theme;
      status.text = 'The theme of the window is "${theme.name}".';
      status.color = StateValue.constant(
          theme.token(accentToken) ?? const Color(0xFF3584E4));
    }

    toggle.addClickHandler(() {
      isDark = !isDark;
      applyTheme();
    });

    applyTheme();

    // The theme of the application is the theme of every window that has no
    // theme of its own.
    final application = Application(host: host, theme: lightTheme);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      if (toggle.resolvedBackground != darkButtonColor) {
        throw StateError('The theme of the window did not reach the button.');
      }
      if (bluetooth.getValueSource(Switch.trackOnColorProperty) !=
          DuiValueSource.implicit) {
        throw StateError('The theme did not reach the switch.');
      }
      if (bluetooth.resolvedTrackOnColor != const Color(0xFF7AB7F0)) {
        throw StateError('The theme did not reach the switch.');
      }
      if (field.getValueSource(TextBox.colorProperty) !=
          DuiValueSource.implicit) {
        throw StateError('The theme did not reach the text box.');
      }
      if (field.resolvedColor != const Color(0xFFECECEC)) {
        throw StateError('The theme did not reach the text box.');
      }
      if (notes.resolvedBackground != const Color(0xFF2B2B2B)) {
        throw StateError('The theme did not reach the text area.');
      }
      if (window.getValueSource(Window.backgroundProperty) !=
          DuiValueSource.implicit) {
        throw StateError('The theme did not reach the background.');
      }
      if (window.resolvedBackground != const Color(0xFF1E1E1E)) {
        throw StateError('The theme did not reach the background.');
      }

      final position = Point(
        toggle.bounds.left + toggle.bounds.width / 2,
        toggle.bounds.top + toggle.bounds.height / 2,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      if (toggle.resolvedBackground != lightButtonColor) {
        throw StateError('The new theme did not reach the button.');
      }
      if (window.theme != lightTheme) {
        throw StateError('The window did not take the new theme.');
      }
      if (window.resolvedBackground != const Color(0xFFFAFAFA)) {
        throw StateError('The new theme did not reach the background.');
      }
      // The light theme has no style for the switch, so the switch keeps the
      // colors of its own.
      if (bluetooth.getValueSource(Switch.trackOnColorProperty) !=
          DuiValueSource.defaultValue) {
        throw StateError('The old theme stayed on the switch.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Theme smoke ended.',
        );
      }
      print('Native Theme smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
