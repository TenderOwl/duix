import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The field of a search, the field of a number and the dialog of saving.
///
/// The field of the search narrows the list while a person types, the field of
/// the number changes its number with its signs and with the arrow keys, and
/// the button opens the dialog of saving of the system.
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

    // The status bar tells what happened last.
    final status = StatusBar(text: 'Ready');

    // The items of the list.
    final model = ListModel<String>([
      'Widgets',
      'Windows',
      'Themes',
      'Bindings',
      'Selection',
      'Filters',
      'Models',
    ]);

    // The field of the search narrows the list while a person types.
    final filter = FilterModel<String>(model, filter: (item) => false);
    final search = SearchField();
    search.addSearchHandler((field) {
      filter.filter = (item) =>
          item.toLowerCase().contains(field.text.toLowerCase());
      status.text = '${filter.count} of ${model.count} items.';
    });

    final list = ListView<String>(
      model: model,
      filterModel: filter,
      itemTemplate: (item) => Label(text: item, fontSize: 15),
    );

    // The field of the number counts the steps of the program.
    final count = NumberField(value: 3, minimum: 0, maximum: 10, step: 1);
    count.addValueChangedHandler((field) {
      status.text = 'The number is ${field.value}.';
    });

    // The button opens the dialog of saving of the system.
    final save = Button(content: Label(text: 'Save the file'));
    save.addClickHandler(() async {
      final path = await window!.showSaveFileDialog(
        title: 'Save the file',
        defaultName: 'document.txt',
        filters: const [
          FileDialogFilter(name: 'Text', extensions: ['txt', 'md']),
        ],
      );
      status.text = path == null
          ? 'The file was not saved.'
          : 'The file is saved to $path.';
    });

    final content = DockPanel(
      children: [
        status,
        StackPanel(
          spacing: 12,
          padding: const EdgeInsets.all(20),
          children: [
            Label(text: 'The fields of the input', fontSize: 26),
            Label(
              text:
                  'The field of the search narrows the list while a person '
                  'types. The field of the number changes its number with its '
                  'signs and with the arrow keys.',
              fontSize: 13,
              color: const Color(0xFF555555),
            ),
            search,
            count,
            save,
            list,
          ],
        ),
      ],
    );
    DockPanel.setDock(status, Dock.bottom);

    window = Window(
      title: 'DUI — The fields of the input',
      width: 520,
      height: 520,
      content: content,
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The field of the search narrows the list.
      search.text = 'win';
      window.updateLayout();
      if (filter.count != 1) {
        throw StateError('The search did not narrow the list.');
      }
      if (search.clearBounds.width <= 0) {
        throw StateError('The sign of the field did not come.');
      }

      // The sign of the field takes the text away.
      final area = search.clearBounds;
      final point = Point(
        area.left + area.width / 2,
        area.top + area.height / 2,
      );
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);
      if (search.text.isNotEmpty) {
        throw StateError('The sign of the field did not take the text away.');
      }
      if (filter.count != model.count) {
        throw StateError('The list did not come back.');
      }

      // The field of the number changes its number.
      count.increase();
      window.updateLayout();
      if (count.value != 4) {
        throw StateError('The number did not change.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the fields smoke ended.',
        );
      }
      print('Native Search Fields smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
