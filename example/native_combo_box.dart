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

    // The data of the combo box.
    final model = ListModel<String>([
      'Widgets',
      'Windows',
      'Themes',
      'Bindings',
      'Selection',
      'Filters',
      'Models',
    ]);

    final chosen = ObservableValue<String>('nothing');

    // The combo box keeps the same chain of models as a list.
    final combo = ComboBox<String>(
      model: model,
      placeholder: 'Choose a part',
      itemTemplate: (item) => Label(text: item, fontSize: 15),
    );
    combo.selectionModel.addSelectionChangedListener((model, added, removed) {
      final item = combo.selectedItem;
      if (item != null) chosen.value = item;
    });

    // The same combo box with a filter: the search hides the items that do
    // not pass its rule.
    final search = ObservableValue<String>('');
    final filter = FilterModel<String>(
      model,
      filter: (item) => item.toLowerCase().contains(search.value.toLowerCase()),
    );
    search.addListener(() {
      filter.filter = (item) =>
          item.toLowerCase().contains(search.value.toLowerCase());
    });
    final searchBox = TextBox(text: '')
      ..bind(TextBox.textProperty, search.asBinding());
    final filtered = ComboBox<String>(
      model: model,
      filterModel: filter,
      placeholder: 'Search and choose',
      itemTemplate: (item) => Label(text: item, fontSize: 15),
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — ComboBox',
      width: 480,
      height: 340,
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'ComboBox', fontSize: 28),
          Label(
            text:
                'The field shows the chosen item and opens a list of the '
                'items. The list lives in the popup layer of the window, and '
                'the choice follows the items of the model.',
            fontSize: 14,
            color: const Color(0xFF555555),
          ),
          Label(text: 'Choose a part', fontSize: 16),
          combo,
          Label(text: 'Search and choose', fontSize: 16),
          searchBox,
          filtered,
          Label(fontSize: 14)..bind(
            Label.textProperty,
            chosen.map((value) => 'Chosen: $value').asBinding(),
          ),
        ],
      ),
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The field shows the placeholder while nothing is chosen.
      if (combo.selectedItem != null) {
        throw StateError('The field chose an item without a choice.');
      }

      // A click opens the list of the items.
      window.dispatchPointerDown(
        Point(combo.bounds.left + 10, combo.bounds.top + 10),
      );
      window.updateLayout();
      if (!combo.isDropDownOpen) {
        throw StateError('The click did not open the list of the items.');
      }

      // The list shows every item of the model.
      final list = combo.dropDown;
      if (list == null || list.containerCount != 7) {
        throw StateError('The list does not show every item of the model.');
      }

      // A click on an item chooses it and closes the list.
      window.dispatchPointerDown(
        Point(list.bounds.left + 10, list.bounds.top + 10),
      );
      if (combo.selectedItem != 'Widgets') {
        throw StateError('The click did not choose the item under it.');
      }
      if (combo.isDropDownOpen) {
        throw StateError('The list stayed open after the choice.');
      }

      // The escape key puts the choice back.
      combo.openDropDown();
      window.updateLayout();
      window.dispatchKeyDown('down');
      if (combo.selectedItem != 'Windows') {
        throw StateError('The arrow did not move the choice.');
      }
      window.dispatchKeyDown('escape');
      if (combo.selectedItem != 'Widgets') {
        throw StateError('The escape key did not put the choice back.');
      }
      if (combo.isDropDownOpen) {
        throw StateError('The escape key did not close the list.');
      }

      // The filter hides the items that do not pass its rule.
      search.value = 'm';
      window.updateLayout();
      filtered.openDropDown();
      window.updateLayout();
      if (filtered.dropDown!.containerCount != 2) {
        throw StateError(
          'The filter of the combo box does not hide the items.',
        );
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the ComboBox smoke ended.',
        );
      }
      print('Native ComboBox smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
