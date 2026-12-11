import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A child window of the main window.
///
/// A child window is a window of the system that belongs to another window:
/// it stands above its parent and goes away with it. The program opens it
/// with [Application.show] and the name of the parent, and the native part
/// tells the system that the window belongs to the parent.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );
    application = Application(host: host);

    // The status bar tells how many windows of the program stand open.
    final status = StatusBar(text: 'Ready');

    // The child window gets its own content and a button that closes it.
    Window makeChild({required bool modal}) {
      late final Window child;
      final close = Button(content: Label(text: 'Close the window'));
      final description = modal
          ? 'The child stands above its parent and goes away with it. '
                'A modal child takes the input of the parent for itself.'
          : 'The child stands above its parent and goes away with it.';
      child = Window(
        title: modal ? 'DUI — Modal child' : 'DUI — Child',
        width: 320,
        height: 210,
        content: StackPanel(
          spacing: 10,
          padding: const EdgeInsets.all(16),
          children: [
            Label(text: modal ? 'Modal child' : 'Child window', fontSize: 20),
            Label(
              text: description,
              fontSize: 13,
              color: const Color(0xFF555555),
            ),
            close,
          ],
        ),
      )..theme = blueprintTheme(isDark: false);
      close.addClickHandler(() async {
        await host!.closeWindow(child);
        status.text = 'The child window is closed.';
      });
      return child;
    }

    final open = Button(content: Label(text: 'Open a child window'));
    open.addClickHandler(() async {
      final child = makeChild(modal: false);
      await application!.show(child, parent: window);
      status.text = 'The child window is open.';
    });

    final openModal = Button(content: Label(text: 'Open a modal child'));
    openModal.addClickHandler(() async {
      final child = makeChild(modal: true)..isModal = true;
      await application!.show(child, parent: window);
      status.text = 'The modal child window is open.';
    });

    final content = DockPanel(
      children: [
        status,
        StackPanel(
          spacing: 12,
          padding: const EdgeInsets.all(24),
          children: [
            Label(text: 'Child windows', fontSize: 28),
            Label(
              text:
                  'A child window is a window of the system that belongs to '
                  'another one. It stands above its parent and goes away with '
                  'it.',
              fontSize: 14,
              color: const Color(0xFF555555),
            ),
            open,
            openModal,
          ],
        ),
      ],
    );
    DockPanel.setDock(status, Dock.bottom);

    window = Window(
      title: 'DUI — Child windows',
      width: 520,
      height: 380,
      content: content,
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await application.show(window);
      window.updateLayout();

      // The child window belongs to the main window.
      final child = makeChild(modal: false);
      await application.show(child, parent: window);
      child.updateLayout();

      if (!child.isOpen) {
        throw StateError('The child window did not come.');
      }
      if (!child.isChild) {
        throw StateError('The child window did not take its parent.');
      }
      if (application.windows.length != 2) {
        throw StateError('The application does not see both windows.');
      }
      if (!host.isOnScreen(child)) {
        throw StateError('The child window did not reach the screen.');
      }

      // The child window draws its own frames.
      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        host.presentWindow(child);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(child)) {
        throw StateError(
          'The native child window closed before the smoke ended.',
        );
      }

      // The child window goes away with its parent.
      await host.closeWindow(window);
      if (child.isOpen) {
        throw StateError('The child window stayed after its parent.');
      }
      if (application.windows.isNotEmpty) {
        throw StateError('The application keeps a closed window.');
      }
      print('Native Child Window smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
