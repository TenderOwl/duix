import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The toast over the content of the window.
///
/// The overlay shows the toasts over the content, one at a time. A toast that
/// comes while another one is shown waits for its turn.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    // The overlay holds the content of the window and shows the toasts over
    // it.
    final overlay = ToastOverlay();

    final status = Label(fontSize: 14);
    var count = 0;

    // The button shows a toast with a title.
    final simple = Button(content: Label(text: 'Show a toast'))
      ..addCssClass('intent-primary');
    simple.addClickHandler(() {
      count++;
      overlay.addToast(Toast(title: 'The file is saved'));
      status.text = 'Toasts: $count';
    });

    // The button shows a toast with a description and an action.
    final withAction = Button(content: Label(text: 'Show a toast with action'));
    withAction.addClickHandler(() {
      overlay.addToast(
        Toast(
          title: 'The file is saved',
          description: 'The name of the file is longer now.',
          buttonLabel: 'Undo',
          onButtonPressed: (toast) {
            status.text = 'The action of the toast was chosen.';
          },
        ),
      );
    });

    // The button shows two toasts at once: the second one waits for its turn.
    final queue = Button(content: Label(text: 'Show two toasts'));
    queue.addClickHandler(() {
      overlay.addToast(Toast(title: 'The first toast'));
      overlay.addToast(Toast(title: 'The second toast'));
    });

    // The content of the window stands under the toasts.
    overlay.child = StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(24),
      children: [
        Label(text: 'Toast', fontSize: 28),
        Label(
          text:
              'The toast stands at the bottom of the window, in the middle, '
              'and comes up from the lower edge. It holds a title, a '
              'description and a button with an action.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        simple,
        withAction,
        queue,
        status,
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Toast',
      width: 560,
      height: 420,
      content: overlay,
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The toast stands at the bottom of the content, in the middle.
      final toast = Toast(title: 'The file is saved');
      overlay.addToast(toast);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      window.updateLayout();

      if (overlay.currentToast != toast) {
        throw StateError('The overlay does not show the toast.');
      }
      if (toast.bounds.bottom !=
          overlay.bounds.bottom - ToastOverlay.defaultToastMargin.bottom) {
        throw StateError('The toast does not stand at the bottom.');
      }
      final toastCenter = toast.bounds.left + toast.bounds.width / 2;
      final areaCenter = overlay.bounds.left + overlay.bounds.width / 2;
      if ((toastCenter - areaCenter).abs() > 0.001) {
        throw StateError('The toast does not stand in the middle.');
      }

      // The theme of Blueprint paints the toast as a card.
      if (toast.background != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the toast.');
      }
      if (toast.cornerRadius != 12) {
        throw StateError('The theme did not reach the corners of the toast.');
      }
      if (toast.titleLabel.fontSize != 15) {
        throw StateError('The theme did not reach the title of the toast.');
      }

      // The toast that waits for its turn comes when the first one is gone.
      final second = Toast(title: 'The second toast');
      overlay.addToast(second);
      if (overlay.currentToast != toast) {
        throw StateError('The toast took the place of the one that is shown.');
      }
      overlay.dismissToast(toast);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      window.updateLayout();
      if (overlay.currentToast != second) {
        throw StateError('The toast that waited did not come.');
      }

      // The Escape key takes the toast away.
      overlay.dismissAll();
      await Future<void>.delayed(const Duration(milliseconds: 400));

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Toast smoke ended.',
        );
      }
      print('Native Toast smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
