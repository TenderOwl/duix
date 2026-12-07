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
    final volume = ObservableValue<double>(40);
    final volumeSlider = Slider(
      minimum: 0,
      maximum: 100,
      value: 40,
    )..bind(Slider.valueProperty, volume.asBinding(), mode: BindingMode.twoWay);
    final steps = Slider(minimum: 0, maximum: 100, value: 50, step: 10);
    final brightness = Slider(
      minimum: 0,
      maximum: 100,
      value: 70,
      orientation: Orientation.vertical,
    );
    final state = Label(fontSize: 14, color: const Color(0xFF555555));
    void showState() {
      state.text = 'The model of the binding holds ${volume.value.round()}.';
    }

    showState();
    volume.addListener(showState);

    Label caption(String text) =>
        Label(text: text, fontSize: 14)
          ..verticalAlignment = VerticalAlignment.center;

    final volumeCaption = caption('Volume');
    final stepsCaption = caption('Steps of ten');
    final brightnessCaption = caption('Brightness');
    Grid.setRow(volumeCaption, 0);
    Grid.setColumn(volumeCaption, 0);
    Grid.setRow(stepsCaption, 1);
    Grid.setColumn(stepsCaption, 0);
    Grid.setRow(brightnessCaption, 2);
    Grid.setColumn(brightnessCaption, 0);
    Grid.setRow(volumeSlider, 0);
    Grid.setColumn(volumeSlider, 1);
    Grid.setRow(steps, 1);
    Grid.setColumn(steps, 1);
    Grid.setRow(brightness, 2);
    Grid.setColumn(brightness, 1);

    final grid = Grid(
      columns: [
        ColumnDefinition(width: GridLength.pixel(160)),
        ColumnDefinition(width: GridLength.star()),
      ],
      rows: [
        RowDefinition(),
        RowDefinition(),
        RowDefinition(height: GridLength.pixel(150)),
      ],
      columnSpacing: 16,
      rowSpacing: 14,
      children: [
        volumeCaption,
        volumeSlider,
        stepsCaption,
        steps,
        brightnessCaption,
        brightness,
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Slider',
      width: 640,
      height: 460,
      content: StackPanel(
        spacing: 16,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Slider', fontSize: 28),
          Label(
            text:
                'The thumb follows the pointer, and the keyboard moves it '
                'as well: the arrows move it by a step, the page keys by a '
                'bigger one.',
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

      // The thumb follows the pointer.
      final thumb = volumeSlider.thumbRect;
      final grab = Point(thumb.left + 2, thumb.top + thumb.height / 2);
      final quarter =
          volumeSlider.bounds.left +
          Slider.thumbSize / 2 +
          0.25 * (volumeSlider.trackLength - Slider.thumbSize);
      window.dispatchPointerDown(grab);
      window.dispatchPointerMove(Point(quarter, grab.y));
      window.dispatchPointerUp(Point(quarter, grab.y));
      if ((volume.value - 25).abs() > 0.5) {
        throw StateError('The thumb of the slider did not follow the pointer.');
      }

      // The keyboard moves the value of the slider.
      volumeSlider.focus();
      window.dispatchKeyDown('right');
      if (volume.value <= 25) {
        throw StateError('The arrow key did not move the slider.');
      }
      window.dispatchKeyDown('end');
      if (volume.value != 100) {
        throw StateError('The end key did not take the slider to its end.');
      }

      // The two-way binding carries the value of the slider into the model.
      volume.value = 30;
      if (volumeSlider.value != 30) {
        throw StateError('The two-way binding did not carry the state.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Slider smoke ended.',
        );
      }
      print('Native Slider smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
