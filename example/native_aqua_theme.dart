import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The ready themes of the Aqua style.
///
/// The package holds a light theme and a dark theme, so a program takes the
/// look of Mac OS X Jaguar without writing a theme of its own.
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
    final notifications = CheckBox(text: 'Notifications', isChecked: true);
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
      content: Label(text: 'A framed block'),
    );
    final field = TextBox(text: 'A themed field');
    final notes = TextArea(text: 'A themed area\nwith two lines of text.');

    // The default button of the window pulses the way the default button of
    // Mac OS X pulses, and the Return key takes it.
    final defaultButton = Button(
      content: Label(text: 'OK'),
      isDefault: true,
      onClick: () => status.text = 'The default button was taken.',
    );

    // The scroll bar of the viewer shows the arrows of Mac OS X.
    final scrollViewer = ScrollViewer(
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(16),
        children: [
          toggle,
          notifications,
          bluetooth,
          quality,
          volume,
          progress,
          divider,
          frame,
          field,
          notes,
        ],
      ),
    );

    final header = StackPanel(
      spacing: 6,
      padding: const EdgeInsets.only(left: 16, top: 16, right: 16, bottom: 8),
      children: [
        Label(text: 'Aqua', fontSize: 24),
        Label(
          text:
              'The package holds two ready themes in the style of Mac OS X '
              'Jaguar: a light one and a dark one. The button below switches '
              'between them, and the whole window takes the new look at once.',
          fontSize: 14,
        ),
      ],
    );
    DockPanel.setDock(header, Dock.top);

    final footer = StackPanel(
      spacing: 8,
      padding: const EdgeInsets.only(left: 16, top: 8, right: 16, bottom: 16),
      children: [defaultButton, status],
    );
    DockPanel.setDock(footer, Dock.bottom);

    // The window keeps its size in logical points, so it is twice as big on a
    // screen with a scale of two. The size below fits the screen of a laptop
    // with such a scale.
    final window = Window(
      title: 'DUI — Aqua',
      width: 640,
      height: 560,
      content: DockPanel(children: [header, footer, scrollViewer]),
    );

    void applyTheme() {
      final theme = aquaTheme(isDark: isDark);
      window.theme = theme;
      status.text = 'The theme of the window is "${theme.name}".';
      status.color = StateValue.constant(
        theme.token(aquaAccentToken) ?? const Color(0xFF3B7DD8),
      );
    }

    toggle.addClickHandler(() {
      isDark = !isDark;
      applyTheme();
    });

    applyTheme();

    // The theme of the application is the theme of every window that has no
    // theme of its own.
    final application = Application(host: host, theme: aquaLightTheme);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      if (window.resolvedBackground != const Color(0xFF1E1E1E)) {
        throw StateError('The theme did not reach the window.');
      }
      if (toggle.resolvedBackground != const Color(0xFF3E3E42)) {
        throw StateError('The theme did not reach the button.');
      }
      if (notifications.resolvedCheckMarkColor != const Color(0xFF8E8E93)) {
        throw StateError('The theme did not reach the check box.');
      }
      if (field.resolvedBackground != const Color(0xFF2C2C2E)) {
        throw StateError('The theme did not reach the text box.');
      }
      if (!scrollViewer.verticalScrollBar.showsArrows) {
        throw StateError('The theme did not reach the scroll bar.');
      }
      if (!defaultButton.isDefault) {
        throw StateError('The window did not keep the default button.');
      }

      final position = Point(
        toggle.bounds.left + toggle.bounds.width / 2,
        toggle.bounds.top + toggle.bounds.height / 2,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      if (window.resolvedBackground != const Color(0xFFECECEC)) {
        throw StateError('The new theme did not reach the window.');
      }
      if (toggle.resolvedBackground != const Color(0xFFE5E5E5)) {
        throw StateError('The new theme did not reach the button.');
      }
      if (notifications.resolvedCheckMarkColor != const Color(0xFF3B7DD8)) {
        throw StateError('The new theme did not reach the check box.');
      }
      if (field.resolvedBackground != const Color(0xFFFFFFFF)) {
        throw StateError('The new theme did not reach the text box.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Aqua smoke ended.',
        );
      }
      print('Native Aqua smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
