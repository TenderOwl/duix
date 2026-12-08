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

    // The data of the list.
    final model = ListModel<String>([
      'Widgets',
      'Windows',
      'Themes',
      'Bindings',
      'Selection',
      'Filters',
      'Models',
    ]);

    // The rule of the filter follows the search text.
    final search = ObservableValue<String>('');
    final filter = FilterModel<String>(
      model,
      filter: (item) => item.toLowerCase().contains(search.value.toLowerCase()),
    );
    search.addListener(() {
      filter.filter = (item) =>
          item.toLowerCase().contains(search.value.toLowerCase());
    });

    final activated = ObservableValue<String>('nothing');
    final chosen = ObservableValue<String>('nothing');
    final clicked = ObservableValue<String>('nothing');
    final doubleClicked = ObservableValue<String>('nothing');
    final list = ListView<String>(
      model: model,
      filterModel: filter,
      onItemActivated: (item) => activated.value = item,
      onItemClicked: (item) => clicked.value = item,
      onItemDoubleClicked: (item) => doubleClicked.value = item,
      itemTemplate: (item) => Label(text: item, fontSize: 15),
    );
    list.selectionModel.addSelectionChangedListener((model, added, removed) {
      final item = list.selectedItem;
      if (item != null) chosen.value = item;
    });

    // The list box shows the same items in a frame.
    final box = ListBox<String>(
      model: model,
      itemTemplate: (item) => Label(text: item, fontSize: 15),
    );

    final searchBox = TextBox(text: '')
      ..bind(TextBox.textProperty, search.asBinding());

    application = Application(host: host);
    window = Window(
      title: 'DUI — ListView',
      width: 560,
      height: 620,
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'ListView', fontSize: 28),
          Label(
            text:
                'A list keeps a chain of models: the model holds the items, '
                'the filter model holds the visible items and the selection '
                'model holds the chosen ones. The choice moves with the '
                'items. The press chooses the row and the release tells the '
                'click.',
            fontSize: 14,
            color: const Color(0xFF555555),
          ),
          searchBox,
          list,
          Label(text: 'ListBox', fontSize: 20),
          box,
          Label(fontSize: 14)..bind(
            Label.textProperty,
            chosen.map((value) => 'Chosen: $value').asBinding(),
          ),
          Label(fontSize: 14)..bind(
            Label.textProperty,
            activated.map((value) => 'Activated: $value').asBinding(),
          ),
          Label(fontSize: 14)..bind(
            Label.textProperty,
            clicked.map((value) => 'Clicked: $value').asBinding(),
          ),
          Label(fontSize: 14)..bind(
            Label.textProperty,
            doubleClicked.map((value) => 'Double clicked: $value').asBinding(),
          ),
        ],
      ),
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The list shows every item of the model.
      if (list.selectionModel.count != 7) {
        throw StateError('The list does not show every item of the model.');
      }

      // The filter hides the items that do not pass its rule.
      search.value = 'm';
      window.updateLayout();
      if (list.selectionModel.count != 2) {
        throw StateError('The filter of the list does not hide the items.');
      }

      // A click chooses the item under the pointer.
      window.dispatchPointerDown(
        Point(list.bounds.left + 10, list.bounds.top + 5),
      );
      if (list.selectionModel.selectedIndex != 0) {
        throw StateError('The click did not choose the item under it.');
      }
      window.dispatchPointerUp(
        Point(list.bounds.left + 10, list.bounds.top + 5),
      );
      if (clicked.value != 'Themes') {
        throw StateError('The click did not tell the item under it.');
      }

      // A double click chooses the item under the pointer.
      window.dispatchPointerDown(
        Point(list.bounds.left + 10, list.bounds.top + 5),
      );
      window.dispatchPointerUp(
        Point(list.bounds.left + 10, list.bounds.top + 5),
      );
      if (doubleClicked.value != 'Themes') {
        throw StateError('The double click did not tell the item under it.');
      }
      if (activated.value != 'Themes') {
        throw StateError('The double click did not choose the item.');
      }

      // The arrows move the choice.
      window.dispatchKeyDown('down');
      if (list.selectionModel.selectedIndex != 1) {
        throw StateError('The arrow did not move the choice.');
      }

      // Space activates the chosen item.
      window.dispatchKeyDown('space');
      if (activated.value != 'Models') {
        throw StateError('The chosen item was not activated.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the ListView smoke ended.',
        );
      }
      print('Native ListView smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
