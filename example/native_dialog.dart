import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The dialog over the content of the window and the status bar under it.
///
/// The dialog is modal: it stands in the middle of the window over the dimmed
/// content, the content does not react to the clicks under it, and the Escape
/// key closes it. The answer of the dialog comes to the status bar at the
/// bottom of the window.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    // The status bar stands at the bottom of the window and tells the state of
    // the program.
    final status = StatusBar(text: 'Ready');

    // The button asks a question and waits for the answer.
    final ask = Button(content: Label(text: 'Ask a question'));
    ask.addClickHandler(() async {
      final answer = await window!.showDialog(
        MessageBox(
          title: 'Save the file?',
          message: 'The file is not saved yet.',
          buttons: const [DialogResult.yes, DialogResult.no],
        ),
      );
      status.text = 'The answer is ${answer.name}.';
    });

    // The content of the window stands under the dialog.
    final content = DockPanel(
      children: [
        status,
        StackPanel(
          spacing: 12,
          padding: const EdgeInsets.all(24),
          children: [
            Label(text: 'Dialog', fontSize: 28),
            Label(
              text:
                  'The dialog stands in the middle of the window over the '
                  'dimmed content. The content does not react to the clicks '
                  'under the dialog, and the Escape key closes it.',
              fontSize: 14,
              color: const Color(0xFF555555),
            ),
            ask,
          ],
        ),
      ],
    );
    DockPanel.setDock(status, Dock.bottom);

    application = Application(host: host);
    window = Window(
      title: 'DUI — Dialog',
      width: 520,
      height: 380,
      content: content,
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The status bar stands at the bottom of the window.
      if (status.bounds.bottom != window.logicalSize.height) {
        throw StateError('The status bar does not stand at the bottom.');
      }

      // The dialog stands in the middle of the window.
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
        buttons: const [DialogResult.yes, DialogResult.no],
      );
      final answer = window.showDialog(dialog);
      window.updateLayout();
      if (!dialog.isOpen) {
        throw StateError('The dialog did not come.');
      }
      final middle = dialog.bounds.left + dialog.bounds.width / 2;
      if ((middle - window.logicalSize.width / 2).abs() > 0.001) {
        throw StateError('The dialog does not stand in the middle.');
      }

      // The Escape key closes the dialog without an answer.
      window.dispatchKeyDown('escape');
      final result = await answer;
      if (result != DialogResult.close) {
        throw StateError('The Escape key did not close the dialog.');
      }
      if (dialog.isOpen) {
        throw StateError('The dialog stayed on the screen.');
      }

      // The button of the answer closes the dialog with its own result.
      final second = MessageBox(
        title: 'Save the file?',
        buttons: const [DialogResult.yes, DialogResult.no],
      );
      final secondAnswer = window.showDialog(second);
      window.updateLayout();
      final button = second.buttons.last;
      final point = Point(
        button.bounds.left + button.bounds.width / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);
      final chosen = await secondAnswer;
      if (chosen != DialogResult.no) {
        throw StateError('The button of the answer did not work.');
      }
      status.text = 'The answer is ${chosen.name}.';

      // The theme paints the dialog: the white body and the shadow under it.
      if (second.resolvedBackground != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the dialog.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Dialog smoke ended.',
        );
      }
      print('Native Dialog smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
