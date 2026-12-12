import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';
import 'package:duix_inspector/duix_inspector.dart';

/// A small program that shows the inspector.
///
/// The flag `--inspector` turns the inspector on: the hotkey Control+Shift+I
/// opens its window and closes it again. Without the flag the program runs
/// without the inspector, the way a release runs.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );
  try {
    final application = Application(host: host);
    final window = _buildWindow();
    final isSmoke = args.contains('--smoke');
    final inspector = (args.contains('--inspector') || isSmoke)
        ? Inspector(target: window, application: application)
        : null;
    if (isSmoke) {
      await _runSmoke(host, window, inspector!);
    } else {
      await application.run(window);
    }
  } finally {
    host.dispose();
  }
}

Window _buildWindow() {
  final name = TextBox(text: 'A field of the program');
  final notes = TextArea(
    text: 'The inspector shows every element of this tree.',
  );
  final agree = CheckBox(text: 'The inspector is on', isChecked: true);
  final press = Button(content: Label(text: 'Press me'));
  return Window(
    title: 'DUI — Inspector',
    width: 520,
    height: 420,
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(24),
      children: [
        Label(text: 'Inspector', fontSize: 24),
        Label(
          text:
              'Control+Shift+I opens the inspector. The button of the pick '
              'mode chooses an element with the pointer, and the tree shows '
              'where the element lives.',
          fontSize: 14,
        ),
        name,
        notes,
        agree,
        press,
      ],
    ),
  )..theme = blueprintTheme(isDark: false);
}

/// Shows the window, opens the inspector through its hotkey and picks an
/// element with the pointer, so a build without a person sees that the
/// inspector works.
Future<void> _runSmoke(
  SdlSkiaHost host,
  Window window,
  Inspector inspector,
) async {
  await host.showWindow(window);
  window.updateLayout();

  // The hotkey opens the window of the inspector.
  window.dispatchKeyDown('i', controlPressed: true, shiftPressed: true);
  await Future<void>.delayed(const Duration(milliseconds: 50));
  if (!inspector.isOpen) {
    throw StateError('The hotkey did not open the inspector.');
  }

  // The pick mode chooses the element under the pointer.
  final button = window.content!.logicalChildren.whereType<Button>().first;
  inspector.startPicking();
  final point = Point(
    button.bounds.left + button.bounds.width / 2,
    button.bounds.top + button.bounds.height / 2,
  );
  window.dispatchPointerMove(point);
  window.dispatchPointerDown(point);
  window.dispatchPointerUp(point);
  if (inspector.selectedElement == null) {
    throw StateError('The pick mode did not choose an element.');
  }
  if (inspector.tree!.nodes.isEmpty) {
    throw StateError('The tree of the inspector is empty.');
  }

  await inspector.close();
  window.close();
  print('Inspector smoke passed: the tree, the pick mode and the hotkey work.');
}
