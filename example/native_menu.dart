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

    final chosen = ObservableValue<String>('nothing');

    // The menu of the button: the items, a line between them and an item with
    // a state.
    final menu = Menu(
      items: [
        MenuItem(
          text: 'Open',
          hotkey: 'Ctrl+O',
          onClick: (item) => chosen.value = item.text,
        ),
        MenuItem(
          text: 'Save',
          hotkey: 'Ctrl+S',
          onClick: (item) => chosen.value = item.text,
        ),
        MenuItem(isSeparator: true),
        MenuItem(text: 'Bold', hotkey: 'Ctrl+B', isCheckable: true),
        MenuItem(text: 'Exit', onClick: (item) => chosen.value = item.text),
      ],
    );

    final popup = PopupMenu(menu: menu);
    late final Button button;
    button = Button(
      content: Label(text: 'Menu', fontSize: 16),
      onClick: () => popup.showUnder(button),
    );

    // The menu that the secondary button of the pointer opens.
    final context = ContextMenu(
      menu: Menu(
        items: [
          MenuItem(text: 'Copy', onClick: (item) => chosen.value = item.text),
          MenuItem(text: 'Paste', onClick: (item) => chosen.value = item.text),
        ],
      ),
    );
    final target = Label(text: 'Right click here', fontSize: 16);
    context.attachTo(target);

    application = Application(host: host);
    window = Window(
      title: 'DUI — Menu',
      width: 420,
      height: 300,
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Menu', fontSize: 28),
          Label(
            text: 'The menu of the button opens in the popup layer of the '
                'window. The arrows walk through the items, Enter chooses the '
                'item that stands out, and Escape closes the menu.',
            fontSize: 14,
            color: const Color(0xFF555555),
          ),
          button,
          Label(text: 'Context menu', fontSize: 16),
          target,
          Label(fontSize: 14)
            ..bind(
              Label.textProperty,
              chosen.map((value) => 'Chosen: $value').asBinding(),
            ),
        ],
      ),
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The button opens the menu in the popup layer of the window.
      popup.showUnder(button);
      window.updateLayout();
      if (!popup.isOpen || !window.overlay.isOpen) {
        throw StateError('The menu did not open in the popup layer.');
      }
      if (menu.items.length != 5) {
        throw StateError('The menu does not hold every item.');
      }

      // The arrows walk through the items of the menu.
      window.dispatchKeyDown('down');
      if (menu.highlightedItem?.text != 'Open') {
        throw StateError('The arrow did not walk to the first item.');
      }
      window.dispatchKeyDown('down');
      window.dispatchKeyDown('down');
      if (menu.highlightedItem?.text != 'Bold') {
        throw StateError('The arrow did not skip the line between the items.');
      }

      // A click on an item chooses it and closes the menu.
      final item = menu.items[1];
      final point = Point(item.bounds.left + 4, item.bounds.top + 4);
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);
      if (chosen.value != 'Save') {
        throw StateError('The click did not choose the item under it.');
      }
      if (popup.isOpen) {
        throw StateError('The menu stayed open after the choice.');
      }

      // The secondary button opens the menu of the label.
      window.dispatchPointerDown(
        Point(target.bounds.left + 4, target.bounds.top + 4),
        button: PointerButton.secondary,
      );
      window.updateLayout();
      if (!context.isOpen) {
        throw StateError('The secondary button did not open the menu.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Menu smoke ended.',
        );
      }
      print('Native Menu smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
