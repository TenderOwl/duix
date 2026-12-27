import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Menu', () {
    test('the menu shows the texts of its items', () async {
      final menu = Menu(
        items: [
          MenuItem(text: 'Open'),
          MenuItem(text: 'Save'),
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().map(
        (c) => c.text,
      );
      expect(texts, containsAll(['Open', 'Save']));
    });

    test('a click on an item chooses it', () async {
      final chosen = <String>[];
      final menu = Menu(
        items: [
          MenuItem(text: 'Open', onClick: (item) => chosen.add(item.text)),
          MenuItem(text: 'Save', onClick: (item) => chosen.add(item.text)),
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final item = menu.items[1];
      final point = Point(item.bounds.left + 4, item.bounds.top + 4);

      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(chosen, ['Save']);
    });

    test('a click outside of an item chooses nothing', () async {
      final chosen = <String>[];
      final menu = Menu(
        items: [
          MenuItem(text: 'Open', onClick: (item) => chosen.add(item.text)),
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final point = Point(menu.bounds.left + 4, menu.bounds.bottom - 2);

      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(chosen, isEmpty);
    });

    test('the arrows walk through the items', () async {
      final menu = Menu(
        items: [
          MenuItem(text: 'Open'),
          MenuItem(text: 'Save'),
          MenuItem(text: 'Close'),
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      menu.focus();

      window.dispatchKeyDown('down');
      expect(menu.highlightedItem?.text, 'Open');

      window.dispatchKeyDown('down');
      expect(menu.highlightedItem?.text, 'Save');

      window.dispatchKeyDown('up');
      expect(menu.highlightedItem?.text, 'Open');

      window.dispatchKeyDown('end');
      expect(menu.highlightedItem?.text, 'Close');

      window.dispatchKeyDown('home');
      expect(menu.highlightedItem?.text, 'Open');
    });

    test(
      'the walk skips the separators and the items that cannot be used',
      () async {
        final menu = Menu(
          items: [
            MenuItem(text: 'Open'),
            MenuItem(isSeparator: true),
            MenuItem(text: 'Save')..isEnabled = false,
            MenuItem(text: 'Close'),
          ],
        );
        final window = Window(width: 240, height: 200, content: menu);
        await window.show();
        window.updateLayout();
        menu.focus();

        window.dispatchKeyDown('down');
        expect(menu.highlightedItem?.text, 'Open');

        window.dispatchKeyDown('down');
        expect(menu.highlightedItem?.text, 'Close');
      },
    );

    test('the enter key chooses the item that stands out', () async {
      final chosen = <String>[];
      final menu = Menu(
        items: [
          MenuItem(text: 'Open', onClick: (item) => chosen.add(item.text)),
          MenuItem(text: 'Save', onClick: (item) => chosen.add(item.text)),
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      menu.focus();

      window.dispatchKeyDown('down');
      window.dispatchKeyDown('down');
      window.dispatchKeyDown('enter');

      expect(chosen, ['Save']);
    });

    test('an item with a state changes it when it is chosen', () async {
      final item = MenuItem(text: 'Bold', isCheckable: true);
      final menu = Menu(items: [item]);
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      menu.focus();

      window.dispatchKeyDown('down');
      window.dispatchKeyDown('enter');

      expect(item.isChecked, isTrue);
    });

    test('the menu tells that it is closed', () async {
      var closed = false;
      final menu = Menu(items: [MenuItem(text: 'Open')])
        ..addClosedHandler(() => closed = true);
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      menu.focus();

      window.dispatchKeyDown('down');
      window.dispatchKeyDown('enter');

      expect(closed, isTrue);
    });

    test('the menu draws its frame and the mark of the item', () async {
      final menu = Menu(items: [MenuItem(text: 'Open')]);
      final window = Window(width: 240, height: 200, content: menu)
        ..theme = aquaLightTheme;
      await window.show();
      window.updateLayout();
      menu.highlight(menu.items.first);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The corners of the menu of the theme are curves of their own, so the
      // body of it and the line around it are squircle.
      final squircle = renderer.commands
          .whereType<DrawSquircleRectCommand>()
          .toList();
      expect(squircle.first.paint.color.value, 0xFFFFFFFF);
      expect(squircle.last.paint.strokeWidth, 1.0);
      expect(squircle.first.smoothing, CornerSmoothing.squircle);
      final rects = renderer.commands.whereType<DrawRectCommand>().toList();
      expect(
        rects.any((command) => command.paint.color.value == 0x4D3B7DD8),
        isTrue,
        reason: 'The item that stands out is marked.',
      );
    });

    test('the tree of the semantics knows the menu and its items', () {
      final item = MenuItem(text: 'Open');
      final menu = Menu(items: [item]);

      final tree = SemanticsTree.fromElement(menu);

      expect(tree.nodeFor(menu)!.role, SemanticsRole.menu);
      expect(tree.nodeFor(item)!.role, SemanticsRole.menuItem);
      expect(tree.nodeFor(item)!.name, 'Open');
    });
  });

  group('The row of a menu', () {
    test('the text of every row stands on one line', () async {
      final menu = Menu(
        items: [
          MenuItem(text: 'Status bar', isCheckable: true, isChecked: true),
          MenuItem(text: 'Next document'),
        ],
      );
      for (final item in menu.items) {
        item
          ..checkWidth = 20
          ..checkGap = 8;
      }
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands
          .whereType<DrawTextCommand>()
          .where(
            (command) =>
                command.text == 'Status bar' || command.text == 'Next document',
          )
          .toList();
      expect(texts, hasLength(2));
      expect(texts.map((command) => command.position.x).toSet(), hasLength(1));
      expect(
        texts.first.position.x,
        menu.items.first.bounds.left + menu.items.first.itemPadding + 20,
      );
    });

    test('the mark of the state stands in its column', () async {
      final item = MenuItem(text: 'Status bar', isCheckable: true)
        ..isChecked = true
        ..checkWidth = 20
        ..checkGap = 8;
      final menu = Menu(items: [item]);
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();

      // The column keeps the room of the gap, so the mark ends 8 pixels
      // before the text of the row.
      expect(item.checkRect.width, lessThanOrEqualTo(12));
      expect(
        item.checkRect.right,
        lessThanOrEqualTo(item.bounds.left + item.itemPadding + 20 - 8),
      );
      expect(item.checkRect.left, greaterThanOrEqualTo(item.bounds.left));
    });

    test('the plate under the pointer stands inside the row', () async {
      final item = MenuItem(text: 'Next document')
        ..highlightRadius = 8
        ..highlightInset = 4;
      final menu = Menu(items: [item]);
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      menu.highlight(item);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final plate = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.strokeWidth == 0)
          .last;
      expect(plate.rect.left, item.bounds.left + 4);
      expect(plate.rect.top, item.bounds.top + 4);
      expect(plate.rect.width, item.bounds.width - 8);
      expect(plate.rect.height, item.bounds.height - 8);
      expect(plate.radiusX, 8);
    });

    test('a plate without a radius fills the whole row', () async {
      final item = MenuItem(text: 'Next document');
      final menu = Menu(items: [item]);
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      menu.highlight(item);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final plate = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.rect.width == item.bounds.width)
          .single;
      expect(plate.rect.left, item.bounds.left);
      expect(plate.rect.top, item.bounds.top);
    });

    test('a menu without a mark keeps no column for the marks', () async {
      final menu = Menu(
        items: [
          MenuItem(text: 'Bold')..checkWidth = 20,
          MenuItem(text: 'Italic')..checkWidth = 20,
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(menu.keepsCheckColumn, isFalse);
      final item = menu.items.first;
      expect(item.resolvedCheckWidth, 0);
      final text = renderer.commands.whereType<DrawTextCommand>().firstWhere(
        (command) => command.text == 'Bold',
      );
      // The text stands at the room of the row, with no column before it.
      expect(text.position.x, item.bounds.left + item.itemPadding);
    });

    test('a menu with a mark keeps the column for every row', () async {
      final menu = Menu(
        items: [
          MenuItem(text: 'Status bar', isCheckable: true)..checkWidth = 20,
          MenuItem(text: 'Next document')..checkWidth = 20,
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(menu.keepsCheckColumn, isTrue);
      final item = menu.items.last;
      expect(item.resolvedCheckWidth, 20);
      final text = renderer.commands.whereType<DrawTextCommand>().firstWhere(
        (command) => command.text == 'Next document',
      );
      expect(text.position.x, item.bounds.left + item.itemPadding + 20);
    });

    test(
      'the widest text and the widest hotkey keep the room between them',
      () async {
        final wide = MenuItem(text: 'Restore default zoom')
          ..hotkeyGap = 24
          ..itemPadding = 10;
        final keyed = MenuItem(text: 'Zoom', hotkey: 'Ctrl+Shift+0')
          ..hotkeyGap = 24
          ..itemPadding = 10;
        final menu = Menu(items: [wide, keyed]);
        final window = Window(width: 400, height: 200, content: menu);
        await window.show();
        window.updateLayout();
        final renderer = RecordingDrawingContext();

        window.renderFrame(renderer);

        final text = renderer.commands.whereType<DrawTextCommand>().firstWhere(
          (command) => command.text == 'Restore default zoom',
        );
        final key = renderer.commands.whereType<DrawTextCommand>().firstWhere(
          (command) => command.text == 'Ctrl+Shift+0',
        );
        // The hotkey of another row never comes closer than the gap to the
        // widest text of the menu.
        expect(
          key.position.x - (text.position.x + wide.textWidth),
          greaterThanOrEqualTo(24),
        );
      },
    );

    test('the menu measures itself again when a row takes a hotkey', () async {
      final item = MenuItem(text: 'Restore default zoom')..hotkeyGap = 24;
      final menu = Menu(items: [item]);
      final window = Window(width: 400, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final before = menu.desiredSize.width;

      item.hotkey = 'Ctrl+0';
      window.updateLayout();

      expect(menu.desiredSize.width, greaterThan(before));
    });

    test('the line of a separator keeps the room of its row', () async {
      final separator = MenuItem(isSeparator: true)..separatorInset = 10;
      final menu = Menu(
        items: [
          MenuItem(text: 'Bold'),
          separator,
        ],
      );
      final window = Window(width: 240, height: 200, content: menu);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final line = renderer.commands.whereType<DrawLineCommand>().firstWhere(
        (command) => command.from.y == separator.bounds.top + 4,
      );
      expect(line.from.x, separator.bounds.left + 10);
      expect(line.to.x, separator.bounds.right - 10);
    });
  });

  group('PopupMenu', () {
    test('the popup shows the menu in the layer of the window', () async {
      final button = Button(content: Label(text: 'Menu'));
      final window = Window(
        width: 240,
        height: 240,
        content: StackPanel(children: [button]),
      );
      await window.show();
      window.updateLayout();
      final popup = PopupMenu(
        menu: Menu(items: [MenuItem(text: 'Open')]),
      );

      popup.showUnder(button);
      window.updateLayout();

      expect(popup.isOpen, isTrue);
      expect(window.overlay.isOpen, isTrue);
      expect(window.overlay.content, same(popup.menu));
      expect(popup.menu.bounds.top, greaterThanOrEqualTo(button.bounds.bottom));
    });

    test('a click on an item chooses it and closes the popup', () async {
      final chosen = <String>[];
      final button = Button(content: Label(text: 'Menu'));
      final window = Window(
        width: 240,
        height: 240,
        content: StackPanel(children: [button]),
      );
      await window.show();
      window.updateLayout();
      final popup = PopupMenu(
        menu: Menu(
          items: [
            MenuItem(text: 'Open', onClick: (item) => chosen.add(item.text)),
          ],
        ),
      );
      popup.showUnder(button);
      window.updateLayout();
      final item = popup.menu.items.first;
      final point = Point(item.bounds.left + 4, item.bounds.top + 4);

      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(chosen, ['Open']);
      expect(popup.isOpen, isFalse);
      expect(window.overlay.isOpen, isFalse);
    });

    test('the escape key closes the popup', () async {
      final button = Button(content: Label(text: 'Menu'));
      final window = Window(
        width: 240,
        height: 240,
        content: StackPanel(children: [button]),
      );
      await window.show();
      window.updateLayout();
      final popup = PopupMenu(
        menu: Menu(items: [MenuItem(text: 'Open')]),
      );
      popup.showUnder(button);
      window.updateLayout();

      window.dispatchKeyDown('escape');

      expect(popup.isOpen, isFalse);
      expect(window.overlay.isOpen, isFalse);
    });

    test('a click outside of the popup closes it', () async {
      final button = Button(content: Label(text: 'Menu'));
      final window = Window(
        width: 240,
        height: 240,
        content: StackPanel(children: [button]),
      );
      await window.show();
      window.updateLayout();
      final popup = PopupMenu(
        menu: Menu(items: [MenuItem(text: 'Open')]),
      );
      popup.showUnder(button);
      window.updateLayout();

      window.dispatchPointerDown(Point(200, 200));

      expect(popup.isOpen, isFalse);
      expect(window.overlay.isOpen, isFalse);
    });
  });

  group('ContextMenu', () {
    test('the secondary button opens the menu at the pointer', () async {
      final label = Label(text: 'Right click');
      final window = Window(
        width: 240,
        height: 240,
        content: StackPanel(children: [label]),
      );
      await window.show();
      window.updateLayout();
      final context = ContextMenu(
        menu: Menu(items: [MenuItem(text: 'Copy')]),
      );
      context.attachTo(label);

      window.dispatchPointerDown(
        Point(10, 10),
        button: PointerButton.secondary,
      );
      window.updateLayout();

      expect(context.isOpen, isTrue);
      expect(window.overlay.isOpen, isTrue);
      expect(window.overlay.content, same(context.menu));
      expect(context.menu.bounds.left, 10);
      expect(context.menu.bounds.top, 10);
    });

    test('the primary button does not open the menu', () async {
      final label = Label(text: 'Right click');
      final window = Window(
        width: 240,
        height: 240,
        content: StackPanel(children: [label]),
      );
      await window.show();
      window.updateLayout();
      final context = ContextMenu(
        menu: Menu(items: [MenuItem(text: 'Copy')]),
      );
      context.attachTo(label);

      window.dispatchPointerDown(Point(10, 10));

      expect(context.isOpen, isFalse);
    });

    test('the menu closes when the item is chosen', () async {
      final chosen = <String>[];
      final label = Label(text: 'Right click');
      final window = Window(
        width: 240,
        height: 240,
        content: StackPanel(children: [label]),
      );
      await window.show();
      window.updateLayout();
      final context = ContextMenu(
        menu: Menu(
          items: [
            MenuItem(text: 'Copy', onClick: (item) => chosen.add(item.text)),
          ],
        ),
      );
      context.attachTo(label);
      window.dispatchPointerDown(
        Point(10, 10),
        button: PointerButton.secondary,
      );
      window.updateLayout();
      final item = context.menu.items.first;
      final point = Point(item.bounds.left + 4, item.bounds.top + 4);

      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(chosen, ['Copy']);
      expect(context.isOpen, isFalse);
    });
  });
}
