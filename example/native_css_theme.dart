import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The look of the window, written in CSS.
///
/// The stylesheet names the controls by their type, by their id and by their
/// classes, so the program holds no code of the look at all.
const _stylesheet = '''
/* The text of the window. */
label {
  color: #333333;
  font-size: 14px;
}

/* The body of a button: the gradient of the fill, the shine on it and the
   shadow under it. */
button {
  look: linear-gradient(#ffffff, #dcdcdc) gloss(0.35) shadow(#00000040, 3, 0, 1);
  border-color: #a0a0a0;
  border-width: 1px;
  border-radius: 6px;
}

/* The button under the pointer. */
button:hover {
  look: linear-gradient(#f8f8f8, #d4d4d4);
}

/* The button that buys the thing. */
#buyButton {
  look: linear-gradient(#d0e6ff, #a8ccf5) gloss(0.35) shadow(#00000040, 3, 0, 1);
  border-color: #5588cc;
}

/* The button that does something dangerous. */
.danger {
  border-color: #cc4444;
}

check-box {
  color: #333333;
}

text-box {
  background: #ffffff;
  border-color: #b0b0b0;
  border-radius: 4px;
}
''';

/// The window takes its look from a stylesheet of CSS.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    final status = Label(text: 'The look of the window comes from CSS.');

    // The id and the classes of a control name it in the stylesheet.
    final buy = Button(content: Label(text: 'Buy'))..styleId = 'buyButton';
    final remove = Button(content: Label(text: 'Delete'))
      ..addCssClass('danger');
    final notifications = CheckBox(text: 'Notifications', isChecked: true);
    final field = TextBox(text: 'A field of the stylesheet');

    final content = StackPanel(
      spacing: 10,
      padding: const EdgeInsets.all(16),
      children: [
        Label(text: 'CSS', fontSize: 24),
        status,
        buy,
        remove,
        notifications,
        field,
      ],
    );

    final window = Window(
      title: 'DUI — CSS',
      width: 520,
      height: 420,
      content: content,
    );

    window.theme = Theme(name: 'css', css: CssStyleSheet.parse(_stylesheet));

    final application = Application(host: host, theme: window.theme);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      if (buy.resolvedLook.gradientTop != const Color(0xFFD0E6FF)) {
        throw StateError('The rule of the id did not reach the button.');
      }
      if (remove.resolvedLook.gradientTop != const Color(0xFFFFFFFF)) {
        throw StateError('The rule of the type did not reach the button.');
      }
      if (remove.resolvedBorderColor != const Color(0xFFCC4444)) {
        throw StateError('The rule of the class did not reach the button.');
      }
      if (buy.resolvedBorderColor != const Color(0xFF5588CC)) {
        throw StateError('The rule of the id did not reach the frame.');
      }
      if (buy.resolvedLook.gloss != 0.35) {
        throw StateError('The rule of the look did not reach the button.');
      }
      if (notifications.resolvedColor != const Color(0xFF333333)) {
        throw StateError('The rule of the type did not reach the check box.');
      }
      if (field.resolvedBackground != const Color(0xFFFFFFFF)) {
        throw StateError('The rule of the type did not reach the field.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the CSS smoke ended.',
        );
      }
      print('Native CSS smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
