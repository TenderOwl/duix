import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The toast over the content of the window.
///
/// The overlay shows the toasts over the content in a stack: the newest toast
/// stands at the bottom and the older ones stand above it. A toast that comes
/// while the stack is full waits for its turn, and a toast with a high
/// priority comes at once and takes the place of the oldest toast.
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

    // The button shows two toasts at once: they stand in a stack.
    final stack = Button(content: Label(text: 'Show two toasts'));
    stack.addClickHandler(() {
      overlay.addToast(Toast(title: 'The first toast'));
      overlay.addToast(Toast(title: 'The second toast'));
    });

    // The button shows a toast with a high priority: it comes at once and
    // takes the place of the oldest toast of the stack.
    final urgent = Button(content: Label(text: 'Show an important toast'));
    urgent.addClickHandler(() {
      overlay.addToast(
        Toast(title: 'The important toast', priority: ToastPriority.high),
      );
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
        stack,
        urgent,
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

      // The second toast stands in the stack below the first one.
      final second = Toast(title: 'The second toast');
      overlay.addToast(second);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      window.updateLayout();
      if (overlay.visibleToasts.length != 2) {
        throw StateError('The second toast did not come into the stack.');
      }
      if (second.bounds.bottom <= toast.bounds.bottom) {
        throw StateError(
          'The second toast does not stand below the first one.',
        );
      }
      final gap = second.bounds.top - toast.bounds.bottom;
      if ((gap - ToastOverlay.defaultStackGap).abs() > 0.001) {
        throw StateError('The room between the toasts of the stack is wrong.');
      }

      // The stack is full now, so the toast with the high priority takes the
      // place of the oldest toast of the stack.
      final third = Toast(title: 'The third toast');
      overlay.addToast(third);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      window.updateLayout();
      if (overlay.visibleToasts.length != 3) {
        throw StateError('The third toast did not come into the stack.');
      }
      final important = Toast(
        title: 'The important toast',
        priority: ToastPriority.high,
      );
      overlay.addToast(important);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      window.updateLayout();
      if (overlay.currentToast != important) {
        throw StateError('The toast with the high priority did not come.');
      }
      if (overlay.queuedToasts.length != 1 ||
          overlay.queuedToasts.first != toast) {
        throw StateError(
          'The oldest toast of the stack did not wait in the queue.',
        );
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
