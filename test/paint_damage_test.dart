import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('the damaged region of the window', () {
    test('the first frame paints the whole window', () async {
      final window = Window(
        width: 200,
        height: 100,
        content: Label(text: 'Aqua'),
      );

      await window.show();

      expect(window.takePaintDamage(), isNull);
    });

    test('a changed control damages the region around it', () async {
      final button = Button(content: Label(text: 'OK'));
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [button]),
      );

      await window.show();
      window.updateLayout();
      window.takePaintDamage();

      button.invalidatePaint();
      final damage = window.takePaintDamage();

      expect(damage, isNotNull);
      final bounds = button.bounds;
      expect(damage!.left, lessThanOrEqualTo(bounds.left));
      expect(damage.top, lessThanOrEqualTo(bounds.top));
      expect(damage.right, greaterThanOrEqualTo(bounds.right));
      expect(damage.bottom, greaterThanOrEqualTo(bounds.bottom));
      expect(damage.height, lessThan(window.logicalSize.height));
    });

    test('the region of a control holds the margin of the window', () async {
      final button = Button(content: Label(text: 'OK'));
      final window = Window(width: 200, height: 100, content: button);

      await window.show();
      window.updateLayout();
      window.takePaintDamage();

      button.invalidatePaint();
      final damage = window.takePaintDamage()!;
      final bounds = button.bounds;

      expect(damage.left, bounds.left - UIElement.damageMargin);
      expect(damage.top, bounds.top - UIElement.damageMargin);
    });

    test(
      'a control that paints outside of its bounds names the distance',
      () async {
        final button = Button(content: Label(text: 'OK'))..paintMargin = 40;
        final window = Window(width: 200, height: 100, content: button);

        await window.show();
        window.updateLayout();
        window.takePaintDamage();

        button.invalidatePaint();
        final damage = window.takePaintDamage()!;

        expect(damage.left, button.bounds.left - 40 - UIElement.damageMargin);
      },
    );

    test('two changed controls damage the region around both', () async {
      final left = Button(content: Label(text: 'Left'));
      final right = Button(content: Label(text: 'Right'));
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [left, right]),
      );

      await window.show();
      window.updateLayout();
      window.takePaintDamage();

      left.invalidatePaint();
      right.invalidatePaint();
      final damage = window.takePaintDamage()!;

      expect(damage.left, lessThanOrEqualTo(left.bounds.left));
      expect(damage.right, greaterThanOrEqualTo(right.bounds.right));
    });

    test('a change of the layout damages the whole window', () async {
      final label = Label(text: 'Aqua');
      final window = Window(width: 200, height: 100, content: label);

      await window.show();
      window.updateLayout();
      window.takePaintDamage();

      label.invalidateMeasure();

      expect(window.takePaintDamage(), isNull);
    });

    test('a change of the theme damages the whole window', () async {
      final label = Label(text: 'Aqua');
      final window = Window(width: 200, height: 100, content: label);

      await window.show();
      window.updateLayout();
      window.takePaintDamage();

      window.theme = aquaLightTheme;

      expect(window.takePaintDamage(), isNull);
    });

    test('the controls outside of the region keep their pixels', () async {
      final left = Label(text: 'Left');
      final right = Label(text: 'Right');
      final window = Window(
        width: 400,
        height: 100,
        content: StackPanel(
          orientation: Orientation.horizontal,
          spacing: 200,
          children: [left, right],
        ),
      );

      await window.show();
      window.updateLayout();

      var renderer = RecordingDrawingContext();
      window.takePaintDamage();
      window.renderFrame(renderer);

      final whole = _texts(renderer);
      expect(whole, containsAll(<String>['Left', 'Right']));

      right.invalidatePaint();
      renderer = RecordingDrawingContext();
      window.takePaintDamage();
      window.renderFrame(renderer);

      final painted = _texts(renderer);
      expect(painted, contains('Right'));
      expect(painted, isNot(contains('Left')));
    });
  });
}

List<String> _texts(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawTextCommand>()
    .map((command) => command.text)
    .toList();
