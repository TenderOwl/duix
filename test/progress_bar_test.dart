import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('ProgressBar', () {
    Window host(ProgressBar bar, {double width = 200, double height = 40}) {
      final window = Window(
        width: width,
        height: height,
        content: StackPanel(children: [bar]),
      );
      window.updateLayout();
      return window;
    }

    test('the bar starts empty and the value fills it', () {
      final bar = ProgressBar();
      host(bar);

      expect(bar.value, 0);
      expect(bar.filledRect.width, 0);
    });

    test('the value fills the share of the track', () {
      final bar = ProgressBar(value: 0.4);
      host(bar);

      final track = bar.trackRect;
      expect(bar.filledRect.width, closeTo(track.width * 0.4, 0.001));
      expect(bar.filledRect.left, closeTo(track.left, 0.001));
    });

    test('the value stays between zero and one', () {
      final bar = ProgressBar();
      host(bar);

      bar.value = -1;
      expect(bar.value, 0);
      bar.value = 5;
      expect(bar.value, 1);
    });

    test('the vertical bar fills from the bottom up', () {
      final bar = ProgressBar(value: 0.5, orientation: Orientation.vertical);
      final window = Window(width: 200, height: 100, content: bar);
      window.updateLayout();

      final track = bar.trackRect;
      expect(bar.filledRect.height, closeTo(track.height * 0.5, 0.001));
      expect(bar.filledRect.bottom, closeTo(track.bottom, 0.001));
    });

    test('the bar of a right to left tree fills from the right', () {
      final bar = ProgressBar(value: 0.4)
        ..flowDirection = FlowDirection.rightToLeft;
      host(bar);

      final track = bar.trackRect;
      expect(bar.filledRect.width, closeTo(track.width * 0.4, 0.001));
      expect(bar.filledRect.right, closeTo(track.right, 0.001));
    });

    test('the indeterminate bar moves its segment along the track', () async {
      final bar = ProgressBar(
        isIndeterminate: true,
        animationDuration: const Duration(milliseconds: 400),
      );
      addTearDown(() => bar.isIndeterminate = false);
      host(bar);

      final start = bar.segmentRect.left;

      await Future<void>.delayed(const Duration(milliseconds: 60));
      final moved = bar.segmentRect.left;

      expect(moved, greaterThan(start));
      expect(bar.isAnimating, isTrue);
    });

    test('the run of the indeterminate bar starts again', () async {
      final bar = ProgressBar(
        isIndeterminate: true,
        animationDuration: const Duration(milliseconds: 200),
      );
      addTearDown(() => bar.isIndeterminate = false);
      host(bar);

      await Future<void>.delayed(const Duration(milliseconds: 260));

      expect(bar.isAnimating, isTrue);
    });

    test(
      'the indeterminate bar stops when it turns to the known mode',
      () async {
        final bar = ProgressBar(
          isIndeterminate: true,
          animationDuration: const Duration(milliseconds: 400),
        );
        addTearDown(() => bar.isIndeterminate = false);
        host(bar);

        expect(bar.isAnimating, isTrue);

        bar.isIndeterminate = false;

        expect(bar.isAnimating, isFalse);
      },
    );

    test('the determinate bar does not move on its own', () async {
      final bar = ProgressBar(value: 0.5);
      host(bar);

      final filled = bar.filledRect;
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(bar.isAnimating, isFalse);
      expect(bar.filledRect, filled);
    });

    test('a two-way binding keeps the model and the control equal', () {
      final model = ObservableValue<double>(0.3);
      final bar = ProgressBar()
        ..bind(
          ProgressBar.valueProperty,
          model.asBinding(),
          mode: BindingMode.twoWay,
        );
      host(bar);

      expect(bar.value, closeTo(0.3, 0.0001));

      bar.value = 0.7;
      expect(model.value, closeTo(0.7, 0.0001));

      model.value = 0.2;
      expect(bar.value, closeTo(0.2, 0.0001));
    });

    test('the control draws the track and the filled part', () async {
      final bar = ProgressBar(value: 0.5);
      final window = Window(
        width: 200,
        height: 40,
        content: StackPanel(children: [bar]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final tracks = renderer.commands.whereType<DrawRoundedRectCommand>();
      expect(tracks, hasLength(2), reason: 'the track and its filled part');
    });

    test(
      'the indeterminate bar draws the segment instead of the filled part',
      () async {
        final bar = ProgressBar(
          isIndeterminate: true,
          animationDuration: const Duration(milliseconds: 400),
        );
        addTearDown(() => bar.isIndeterminate = false);
        final window = Window(
          width: 200,
          height: 40,
          content: StackPanel(children: [bar]),
        );
        await window.show();
        window.updateLayout();
        final renderer = RecordingDrawingContext();

        window.renderFrame(renderer);

        final tracks = renderer.commands.whereType<DrawRoundedRectCommand>();
        expect(tracks, hasLength(2), reason: 'the track and its segment');
      },
    );

    test('a disabled control draws the filled part in gray', () async {
      final bar = ProgressBar(value: 0.5)..isEnabled = false;
      final window = Window(
        width: 200,
        height: 40,
        content: StackPanel(children: [bar]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final tracks = renderer.commands.whereType<DrawRoundedRectCommand>();
      expect(
        tracks.last.paint.color.value,
        ProgressBar.disabledAccentColor.value,
      );
    });

    test('the semantics of the control carry the value and the role', () {
      final bar = ProgressBar(value: 0.4);

      final tree = SemanticsTree.fromElement(bar);
      final node = tree.nodeFor(bar)!;

      expect(node.role, SemanticsRole.progressBar);
      expect(node.value, '40%');
    });

    test('the bar does not take the focus', () {
      final bar = ProgressBar();
      host(bar);

      expect(bar.isFocusable, isFalse);
    });
  });
}
