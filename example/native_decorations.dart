import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The decorations of the controls: the hint, the card, the badge and the chip.
///
/// The hint comes when the pointer rests on a control and stays there for a
/// while. The card is a surface that stands above the content and casts a
/// shadow on it. The badge is a small mark with a count, and the chip is a
/// small tag that the program can take away.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    // The hint belongs to a control: the control takes it, and the hint shows
    // itself when the pointer rests on the control.
    final save = Button(content: Label(text: 'Save'))
      ..addCssClass('intent-primary');
    final hint = Tooltip(
      text: 'Saves the file',
      delay: const Duration(milliseconds: 300),
    )..attachTo(save);

    // The badge stands over the corner of the control it belongs to.
    final inbox = StackPanel(
      spacing: 4,
      children: [
        Label(text: 'Inbox'),
        Badge(text: '12'),
      ],
    );

    // The chip is a tag that the program can take away.
    final status = Label(fontSize: 14);
    final tags = StackPanel(
      spacing: 8,
      children: [
        Chip(
          text: 'work',
          removable: true,
          onClose: (chip) => status.text = 'The chip was pressed.',
        ),
        Chip(text: 'home'),
      ],
    );

    // The card holds the content that stands above the page.
    final card = Card(
      content: StackPanel(
        spacing: 8,
        children: [
          Label(text: 'The card', fontSize: 18),
          Label(
            text:
                'The card is a surface that stands above the content and casts '
                'a shadow on it.',
            fontSize: 14,
            color: const Color(0xFF555555),
          ),
        ],
      ),
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Decorations',
      width: 520,
      height: 420,
      content: StackPanel(
        spacing: 16,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Decorations', fontSize: 28),
          Label(
            text:
                'The hint comes when the pointer rests on a control, the card '
                'stands above the content, the badge tells how much there is, '
                'and the chip is a small tag.',
            fontSize: 14,
            color: const Color(0xFF555555),
          ),
          save,
          inbox,
          tags,
          card,
          status,
        ],
      ),
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The hint waits for its time, so it is not there at once.
      window.dispatchPointerMove(
        Point(save.bounds.left + 4, save.bounds.top + 4),
      );
      if (hint.isVisible) {
        throw StateError('The hint came before its time.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
      window.updateLayout();
      if (!hint.isVisible) {
        throw StateError('The hint did not come.');
      }
      final area = window.tooltipLayer.contentRect;
      if (area.top < save.bounds.bottom) {
        throw StateError('The hint does not stand under the control.');
      }

      // The pointer that leaves takes the hint away.
      window.dispatchPointerMove(const Point(500, 400));
      if (hint.isVisible) {
        throw StateError('The hint stayed without the pointer.');
      }

      // The badge keeps the least size and shows its count.
      final badge = inbox.logicalChildren.whereType<Badge>().first;
      if (badge.desiredSize.width < Badge.defaultMinSize) {
        throw StateError('The badge is too small.');
      }

      // The sign of the chip takes the chip away.
      final chip = tags.logicalChildren.whereType<Chip>().first;
      final sign = chip.closeBounds;
      if (sign.width <= 0) {
        throw StateError('The chip has no sign.');
      }
      window.dispatchPointerDown(
        Point(sign.left + sign.width / 2, sign.top + sign.height / 2),
      );
      if (status.text != 'The chip was pressed.') {
        throw StateError('The sign of the chip did not work.');
      }

      // The theme paints the card: the white body and the shadow under it.
      if (card.resolvedBackground != const Color(0xFFFFFFFF)) {
        throw StateError('The theme did not reach the card.');
      }
      if (!card.resolvedLook.hasShadow) {
        throw StateError('The card does not cast a shadow.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Decorations smoke ended.',
        );
      }
      print('Native Decorations smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
