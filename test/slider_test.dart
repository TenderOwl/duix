import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Slider', () {
    Slider build({
      double minimum = 0,
      double maximum = 100,
      double value = 0,
      double step = 0,
      Orientation orientation = Orientation.horizontal,
      void Function(double value)? onChanged,
    }) {
      return Slider(
        minimum: minimum,
        maximum: maximum,
        value: value,
        step: step,
        orientation: orientation,
        onChanged: onChanged,
      );
    }

    Window host(Slider slider, {double width = 200, double height = 100}) {
      final window = Window(
        width: width,
        height: height,
        content: StackPanel(children: [slider]),
      );
      window.updateLayout();
      return window;
    }

    test(
      'the thumb stands at the start of the track at the smallest value',
      () {
        final slider = build(minimum: 0, maximum: 100, value: 0);
        host(slider);

        expect(slider.value, 0);
        expect(slider.ratio, 0);
        expect(
          slider.thumbRect.left,
          slider.bounds.left + slider.trackRect.left - slider.bounds.left,
        );
        expect(slider.thumbRect.left, closeTo(slider.bounds.left, 0.001));
      },
    );

    test('the thumb stands at the end of the track at the largest value', () {
      final slider = build(minimum: 0, maximum: 100, value: 100);
      host(slider);

      expect(slider.ratio, 1);
      expect(slider.thumbRect.right, closeTo(slider.bounds.right, 0.001));
    });

    test(
      'the value in the middle of the range puts the thumb in the middle',
      () {
        final slider = build(minimum: 0, maximum: 100, value: 50);
        host(slider);

        final thumb = slider.thumbRect;
        final center = thumb.left + thumb.width / 2;
        expect(
          center,
          closeTo(slider.bounds.left + slider.trackLength / 2, 0.001),
        );
      },
    );

    test('the thumb can be dragged and the value follows the pointer', () {
      final slider = build(minimum: 0, maximum: 100);
      final window = host(slider);
      final thumb = slider.thumbRect;
      final grab = Point(thumb.left + 2, thumb.top + thumb.height / 2);

      window.dispatchPointerDown(grab);
      expect(window.hasPointerCapture(slider), isTrue);

      final middle = slider.bounds.left + slider.trackLength / 2;
      window.dispatchPointerMove(Point(middle, grab.y));
      expect(slider.value, closeTo(50, 0.001));

      window.dispatchPointerMove(Point(slider.bounds.right + 100, grab.y));
      expect(slider.value, 100);

      window.dispatchPointerMove(Point(slider.bounds.left - 100, grab.y));
      expect(slider.value, 0);

      window.dispatchPointerUp(const Point(0, 0));
      expect(window.hasPointerCapture(slider), isFalse);
    });

    test('a click on the track moves the thumb to the clicked place', () {
      final slider = build(minimum: 0, maximum: 100);
      final window = host(slider);

      // The centre of the thumb comes to the place of the click.
      final quarter =
          slider.bounds.left +
          Slider.thumbSize / 2 +
          0.25 * (slider.trackLength - Slider.thumbSize);
      window.dispatchPointerDown(Point(quarter, slider.bounds.top + 9));
      window.dispatchPointerUp(Point(quarter, slider.bounds.top + 9));

      expect(slider.value, closeTo(25, 0.001));
    });

    test('grabbing the thumb keeps its place', () {
      final slider = build(minimum: 0, maximum: 100, value: 50);
      final window = host(slider);
      final thumb = slider.thumbRect;

      window.dispatchPointerDown(Point(thumb.left + 1, thumb.top + 1));

      expect(slider.value, 50);
    });

    test('the value stays inside the range', () {
      final slider = build(minimum: 10, maximum: 50);
      host(slider);

      slider.value = -100;
      expect(slider.value, 10);
      slider.value = 100;
      expect(slider.value, 50);
    });

    test('the step snaps the value to the grid of the step', () {
      final slider = build(minimum: 0, maximum: 100, step: 25);
      host(slider);

      slider.value = 30;
      expect(slider.value, 25);
      slider.value = 40;
      expect(slider.value, 50);
      slider.value = 12.5;
      expect(slider.value, 25);
    });

    test('a slider without a step takes every value of its range', () {
      final slider = build(minimum: 0, maximum: 100);
      host(slider);

      slider.value = 33.3;
      expect(slider.value, closeTo(33.3, 0.0001));
    });

    test('the arrows move the value by the step', () {
      final slider = build(minimum: 0, maximum: 100, value: 50, step: 10);
      final window = host(slider);
      slider.focus();

      window.dispatchKeyDown('right');
      expect(slider.value, 60);
      window.dispatchKeyDown('left');
      expect(slider.value, 50);
    });

    test('the arrows move the value by a hundredth of the range without a '
        'step', () {
      final slider = build(minimum: 0, maximum: 100, value: 50);
      final window = host(slider);
      slider.focus();

      window.dispatchKeyDown('right');
      expect(slider.value, closeTo(51, 0.0001));
      window.dispatchKeyDown('left');
      expect(slider.value, closeTo(50, 0.0001));
    });

    test('the page keys move the value by a bigger step', () {
      final slider = build(minimum: 0, maximum: 100, value: 50, step: 10);
      final window = host(slider);
      slider.focus();

      window.dispatchKeyDown('pagedown');
      expect(slider.value, 100);
      window.dispatchKeyDown('pageup');
      expect(slider.value, 0);
    });

    test('Home and End take the value to the ends of the range', () {
      final slider = build(minimum: 10, maximum: 90, value: 50);
      final window = host(slider);
      slider.focus();

      window.dispatchKeyDown('end');
      expect(slider.value, 90);
      window.dispatchKeyDown('home');
      expect(slider.value, 10);
    });

    test('the vertical slider moves its thumb down', () {
      final slider = build(
        minimum: 0,
        maximum: 100,
        value: 100,
        orientation: Orientation.vertical,
      );
      final window = Window(width: 200, height: 100, content: slider);
      window.updateLayout();

      expect(slider.thumbRect.bottom, closeTo(slider.bounds.bottom, 0.001));

      slider.value = 0;
      expect(slider.thumbRect.top, closeTo(slider.bounds.top, 0.001));
    });

    test('the arrows of a vertical slider move the value up and down', () {
      final slider = build(
        minimum: 0,
        maximum: 100,
        value: 50,
        orientation: Orientation.vertical,
      );
      final window = Window(width: 200, height: 100, content: slider);
      window.updateLayout();
      slider.focus();

      window.dispatchKeyDown('down');
      expect(slider.value, closeTo(51, 0.0001));
      window.dispatchKeyDown('up');
      expect(slider.value, closeTo(50, 0.0001));
    });

    test('the horizontal slider of a right to left tree grows to the left', () {
      final slider = build(minimum: 0, maximum: 100, value: 0)
        ..flowDirection = FlowDirection.rightToLeft;
      host(slider);

      expect(slider.thumbRect.right, closeTo(slider.bounds.right, 0.001));

      slider.value = 100;
      expect(slider.thumbRect.left, closeTo(slider.bounds.left, 0.001));
    });

    test('a two-way binding keeps the model and the control equal', () {
      final model = ObservableValue<double>(20);
      final slider = build(minimum: 0, maximum: 100)
        ..bind(
          Slider.valueProperty,
          model.asBinding(),
          mode: BindingMode.twoWay,
        );
      host(slider);

      expect(slider.value, 20);

      slider.value = 70;
      expect(model.value, 70);

      model.value = 30;
      expect(slider.value, 30);
    });

    test('the changed handler is called with the new value', () {
      final values = <double>[];
      final slider = build(onChanged: values.add);
      host(slider);

      slider.value = 40;

      expect(values, [40]);
    });

    test('a disabled control does not change its value', () {
      final slider = build()..isEnabled = false;
      final window = host(slider);

      final middle = slider.bounds.left + slider.trackLength / 2;
      window.dispatchPointerDown(Point(middle, slider.bounds.top + 9));
      window.dispatchPointerUp(Point(middle, slider.bounds.top + 9));

      expect(slider.value, 0);
    });

    test('the focus ring stands around the thumb', () {
      final slider = build(value: 50);
      host(slider);

      final ring = slider.focusRingBounds;
      final thumb = slider.thumbRect;

      expect(slider.defaultFocusRingShape, FocusRingShape.ellipse);
      expect(ring.left, lessThan(thumb.left));
      expect(ring.right, greaterThan(thumb.right));
      expect(ring.top, lessThan(thumb.top));
      expect(ring.bottom, greaterThan(thumb.bottom));
    });

    test(
      'the control draws the track, the filled part and the thumb',
      () async {
        final slider = build(value: 50);
        final window = Window(
          width: 200,
          height: 100,
          content: StackPanel(children: [slider]),
        );
        await window.show();
        window.updateLayout();
        final renderer = RecordingDrawingContext();

        window.renderFrame(renderer);

        final tracks = renderer.commands.whereType<DrawRoundedRectCommand>();
        final thumbs = renderer.commands.whereType<DrawPathCommand>();
        expect(tracks, hasLength(2), reason: 'the track and its filled part');
        expect(thumbs, hasLength(1), reason: 'the thumb');
      },
    );

    test('a theme draws a line around the thumb', () async {
      final slider = build(value: 50);
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [slider]),
      )..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // A white thumb on a white card keeps its shape with the line the theme
      // gives it: the line stands inside the edge of the thumb.
      final paths = renderer.commands.whereType<DrawPathCommand>().toList();
      expect(paths, hasLength(2), reason: 'the thumb and the line around it');
      expect(paths.last.strokeWidth, 1.0);
      expect(paths.last.paint.color, const Color(0x2E000000));
    });

    test('a disabled control draws the thumb in gray', () async {
      final slider = build()..isEnabled = false;
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [slider]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final thumb = renderer.commands.whereType<DrawPathCommand>().single;
      expect(thumb.paint.color.value, Slider.disabledThumbColor.value);
    });

    test('the semantics of the control carry the value and the role', () {
      final slider = build(value: 40);

      final tree = SemanticsTree.fromElement(slider);
      final node = tree.nodeFor(slider)!;

      expect(node.role, SemanticsRole.slider);
      expect(node.value, '40');
    });

    test('the control keeps the focus when it is pressed', () {
      final slider = build();
      final window = host(slider);

      window.dispatchPointerDown(Point(10, 9));

      expect(slider.isFocused, isTrue);
      expect(slider.state.pressed, isTrue);
    });
  });
}
