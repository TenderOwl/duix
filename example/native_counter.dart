import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );
  final counter = ObservableValue<int>(0);

  final title = Label(fontSize: 24)
    ..bind(
      Label.textProperty,
      counter.map((value) => 'Нажатий: $value').asBinding(),
    );

  final window = Window(
    title: 'DUI — SDL3 + Skia',
    width: 400,
    height: 240,
    content: StackPanel(
      padding: EdgeInsets.all(12),
      children: [
        Box(
          spacing: 12,
          orientation: .vertical,
          children: [
            title,
            Box(
              orientation: .horizontal,
              spacing: 12,
              children: [
                Button(
                  content: Label(text: '-', fontSize: 16),
                  onClick: () => counter.value--,
                ),
                Button(
                  content: Label(text: 'Reset', fontSize: 16),
                  onClick: () => counter.value = 0,
                ),
                Button(
                  content: Label(text: '+', fontSize: 16),
                  onClick: () => counter.value++,
                ),
              ],
            )..maxWidth = .infinity,
          ],
        ),
      ],
    ),
  )..theme = aquaTheme(isDark: false);

  final application = Application(host: host);
  try {
    await application.run(window);
  } finally {
    host.dispose();
  }
}
