import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The field with the suggestions.
///
/// The field shows the text and the suggestions that fit it stand in a popup
/// under the field: the arrow keys move the choice between them and the Enter
/// key takes the chosen one.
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

    // The status bar tells what was chosen last.
    final status = StatusBar(text: 'Ready');

    // The field of the city takes the suggestions that begin with the text.
    final city = AutoCompleteBox(
      suggestions: const [
        'Amsterdam',
        'Berlin',
        'Bruges',
        'Copenhagen',
        'Dublin',
        'Edinburgh',
        'Hamburg',
        'Lisbon',
        'Madrid',
        'Oslo',
        'Porto',
        'Prague',
        'Vienna',
      ],
      visibleRows: 6,
    );
    city.addSearchHandler((box) {
      status.text = 'The text is "${box.text}".';
    });
    city.addSuggestionChosenHandler((box) {
      status.text = 'The city is ${box.text}.';
    });

    // The field of the theme takes the suggestions that hold the text.
    final theme = AutoCompleteBox(
      suggestions: const ['Blue', 'Dark', 'Dark Blue', 'Grey', 'Light'],
      match: (suggestion, text) =>
          suggestion.toLowerCase().contains(text.toLowerCase()),
    );

    final content = DockPanel(
      children: [
        status,
        StackPanel(
          spacing: 12,
          padding: const EdgeInsets.all(20),
          children: [
            Label(text: 'The field of the suggestions', fontSize: 26),
            Label(
              text:
                  'The field shows the text and the suggestions that fit it '
                  'stand in a popup under the field. The arrow keys move the '
                  'choice and the Enter key takes it.',
              fontSize: 13,
              color: const Color(0xFF555555),
            ),
            Label(text: 'The city', fontSize: 15),
            city,
            Label(text: 'The theme', fontSize: 15),
            theme,
          ],
        ),
      ],
    );
    DockPanel.setDock(status, Dock.bottom);

    window = Window(
      title: 'DUI — The field of the suggestions',
      width: 520,
      height: 420,
      content: content,
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The text of the field opens the list of the suggestions.
      city.text = 'B';
      window.updateLayout();
      if (!city.isSuggestionsOpen) {
        throw StateError('The list of the suggestions did not open.');
      }
      if (city.matchingSuggestions.length != 2) {
        throw StateError('The list of the suggestions is wrong.');
      }

      // The arrow keys move the choice, and the Enter key takes it.
      city.focus();
      window.dispatchKeyDown('down');
      if (city.selectedSuggestion != 'Bruges') {
        throw StateError('The choice did not move.');
      }
      window.dispatchKeyDown('enter');
      if (city.text != 'Bruges') {
        throw StateError('The suggestion was not taken.');
      }
      if (city.isSuggestionsOpen) {
        throw StateError('The list of the suggestions did not close.');
      }

      // The Escape key closes the list.
      city.text = 'B';
      window.updateLayout();
      window.dispatchKeyDown('escape');
      if (city.isSuggestionsOpen) {
        throw StateError('The list of the suggestions did not close.');
      }

      // The rule of the program takes the suggestions that hold the text.
      theme.text = 'ar';
      window.updateLayout();
      if (theme.matchingSuggestions.length != 2) {
        throw StateError('The rule of the program did not work.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the completion smoke ended.',
        );
      }
      print('Native AutoComplete smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
