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
    final download = ObservableValue<double>(0.65);
    final downloadBar = ProgressBar(value: 0.65)
      ..bind(
        ProgressBar.valueProperty,
        download.asBinding(),
        mode: BindingMode.twoWay,
      );
    final loading = ProgressBar(isIndeterminate: true);
    final state = Label(fontSize: 14, color: const Color(0xFF555555));
    void showState() {
      state.text = 'The model of the binding holds '
          '${(download.value * 100).round()} percent.';
    }

    showState();
    download.addListener(showState);

    Label caption(String text) => Label(text: text, fontSize: 14)
      ..verticalAlignment = VerticalAlignment.center;

    final downloadCaption = caption('Downloading');
    final loadingCaption = caption('Loading');
    Grid.setRow(downloadCaption, 0);
    Grid.setColumn(downloadCaption, 0);
    Grid.setRow(loadingCaption, 1);
    Grid.setColumn(loadingCaption, 0);
    Grid.setRow(downloadBar, 0);
    Grid.setColumn(downloadBar, 1);
    Grid.setRow(loading, 1);
    Grid.setColumn(loading, 1);

    final grid = Grid(
      columns: [
        ColumnDefinition(width: GridLength.pixel(160)),
        ColumnDefinition(width: GridLength.star()),
      ],
      rows: [RowDefinition(), RowDefinition()],
      columnSpacing: 16,
      rowSpacing: 18,
      children: [
        downloadCaption,
        downloadBar,
        loadingCaption,
        loading,
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — ProgressBar',
      width: 640,
      height: 360,
      content: StackPanel(
        spacing: 16,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'ProgressBar', fontSize: 28),
          Label(
            text: 'The bar shows how much of a task is done. A bar in the '
                'indeterminate mode does not know the length of the task: its '
                'segment slides along the track.',
            fontSize: 16,
            color: const Color(0xFF555555),
          ),
          grid,
          state,
        ],
      ),
    );

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The known bar fills the share of the track.
      final track = downloadBar.trackRect;
      if ((downloadBar.filledRect.width - track.width * 0.65).abs() > 0.5) {
        throw StateError('The bar did not fill the share of the track.');
      }

      // The unknown bar moves its segment along the track.
      final start = loading.segmentRect.left;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (loading.segmentRect.left <= start) {
        throw StateError('The segment of the bar did not move.');
      }

      // The two-way binding carries the value of the bar into the model.
      downloadBar.value = 0.25;
      if ((download.value - 0.25).abs() > 0.0001) {
        throw StateError('The two-way binding did not carry the state.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the ProgressBar smoke ended.',
        );
      }
      print('Native ProgressBar smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
