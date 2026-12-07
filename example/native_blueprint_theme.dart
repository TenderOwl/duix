import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The look of Blueprint, written in CSS.
///
/// The package holds the theme of Blueprint, so the window takes the look of
/// the toolkit of Blueprint without writing a theme of its own. The class of a
/// control names its intent, and the table of styles of the theme paints the
/// control by that intent.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    final status = Label(text: 'The look of the window comes from a theme.');

    // The class of a button names its intent, and the table of styles paints
    // the button by that intent.
    final save = Button(content: Label(text: 'Save'))
      ..addCssClass('intent-primary');
    final publish = Button(content: Label(text: 'Publish'))
      ..addCssClass('intent-success');
    final archive = Button(content: Label(text: 'Archive'))
      ..addCssClass('intent-warning');
    final remove = Button(content: Label(text: 'Delete'))
      ..addCssClass('intent-danger');
    final cancel = Button(content: Label(text: 'Cancel'));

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
    final field = TextBox(text: 'A field of the theme');
    final link = Hyperlink(text: 'The documentation of Blueprint');

    // The card is the white body of the theme with the shadow under it.
    final card = Border(
      content: StackPanel(
        spacing: 12,
        children: [
          Label(text: 'A card'),
          Label(text: 'The card is a frame of the theme.'),
          Box(
            orientation: Orientation.horizontal,
            spacing: 8,
            children: [save, publish, archive, remove, cancel],
          ),
        ],
      ),
    );

    final scrollViewer = ScrollViewer(
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Blueprint', fontSize: 24),
          Label(text: 'The theme of Blueprint is a table of styles of CSS.'),
          card,
          divider,
          notifications,
          bluetooth,
          quality,
          volume,
          progress,
          field,
          link,
          status,
        ],
      ),
    );

    final window = Window(
      title: 'DUI — Blueprint',
      width: 780,
      height: 760,
      content: scrollViewer,
    );

    // The theme of the application is the theme of every window that has no
    // theme of its own.
    final application = Application(host: host, theme: blueprintLightTheme);
    window.theme = blueprintLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      if (window.resolvedBackground != const Color(0xFFF6F7F9)) {
        throw StateError('The theme did not reach the window.');
      }
      if (save.resolvedBackground != const Color(0xFF2D72D2)) {
        throw StateError('The theme did not reach the button.');
      }
      if ((save.content! as Label).resolvedColor != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the text of the button.');
      }
      if (notifications.resolvedBoxCheckedFillColor !=
          const Color(0xFF2D72D2)) {
        throw StateError('The theme did not reach the check box.');
      }
      if (field.resolvedBackground != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the text box.');
      }
      if (card.resolvedColor != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the card.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Blueprint smoke ended.',
        );
      }
      print('Native Blueprint smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
