import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );
    final group = GroupBox(
      header: 'Appearance',
      content: StackPanel(
        spacing: 8,
        children: [
          CheckBox(text: 'Show the toolbar', isChecked: true),
          CheckBox(text: 'Show the status bar'),
          RadioButton<String>(value: 'light', text: 'Light', isChecked: true),
          RadioButton<String>(value: 'dark', text: 'Dark'),
        ],
      ),
    );
    final plain = GroupBox(
      content: Label(text: 'A group without a title keeps the frame closed.'),
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — GroupBox',
      width: 520,
      height: 400,
      content: StackPanel(
        spacing: 18,
        padding: const EdgeInsets.all(28),
        children: [
          Label(text: 'GroupBox', fontSize: 28),
          Label(
            text:
                'A container with a title around its content. The title '
                'stands on the top edge of the frame, and the edge is broken '
                'under it.',
            fontSize: 15,
            color: const Color(0xFF555555),
          ),
          group,
          plain,
        ],
      ),
    );

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The frame of the group is drawn and the title stands on its edge.
      if (group.bounds.width <= 0 || group.bounds.height <= 0) {
        throw StateError('The group did not take its place in the layout.');
      }
      if (group.semanticsRole != SemanticsRole.group) {
        throw StateError('The group does not carry the role of a group.');
      }
      if (group.semanticsName != 'Appearance') {
        throw StateError('The group does not carry its title.');
      }

      // The content of the group stands inside the frame.
      final label = group.content as StackPanel;
      if (label.bounds.top <= group.bounds.top) {
        throw StateError('The content of the group is not inside the frame.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the GroupBox smoke ended.',
        );
      }
      print('Native GroupBox smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
