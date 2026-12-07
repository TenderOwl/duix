import 'package:duix/dui.dart';
import 'package:test/test.dart';

const _lookGradientTop = Color(0xFFDDDDDD);
const _lookGradientBottom = Color(0xFF999999);

void main() {
  group('the look of a control', () {
    test('a button paints its body with the gradient of the look', () async {
      final button = Button(content: Label(text: 'Aqua'), cornerRadius: 6)
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 120, height: 50, content: button);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final body = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      final gradient = body.paint.gradient!;
      expect(gradient.colors, [_lookGradientTop, _lookGradientBottom]);
      // The gradient runs along the body, from its top edge to its bottom one.
      expect(gradient.from.y, body.rect.top);
      expect(gradient.to.y, body.rect.bottom);
    });

    test('a button without a look keeps its own color', () async {
      final button = Button(content: Label(text: 'Aqua'));
      final window = Window(width: 120, height: 50, content: button);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final body = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.color.value == 0xFFE0E0E0)
          .single;
      expect(body.paint.gradient, isNull);
      expect(body.paint.shadow, isNull);
    });

    test('the shine of the look covers the upper half of the body', () async {
      final button = Button(content: Label(text: 'Aqua'), cornerRadius: 6)
        ..look = StateValue.constant(const ControlLook(gloss: 0.5));
      final window = Window(width: 120, height: 50, content: button);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final shine = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      final body = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient == null)
          .single;
      expect(shine.rect.top, body.rect.top);
      expect(shine.rect.height, closeTo(body.rect.height / 2, 0.0001));
      // The shine fades from the white of the look to nothing.
      final gradient = shine.paint.gradient!;
      expect(gradient.colors.first.value, 0x80FFFFFF);
      expect(gradient.colors.last.value, 0x00FFFFFF);
    });

    test('the shadow of the look falls under the body', () async {
      final button = Button(content: Label(text: 'Aqua'))
        ..look = StateValue.constant(
          const ControlLook(
            shadowColor: Color(0x40000000),
            shadowBlur: 3,
            shadowOffsetY: 1,
          ),
        );
      final window = Window(width: 120, height: 50, content: button);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final body = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.shadow != null)
          .single;
      expect(body.paint.shadow!.color.value, 0x40000000);
      expect(body.paint.shadow!.blurRadius, 3);
      expect(body.paint.shadow!.offsetY, 1);
    });

    test('the look of the state right now is used', () async {
      final button = Button(content: Label(text: 'Aqua'))
        ..look = StateValue(
          normal: const ControlLook(
            gradientTop: Color(0xFFAAAAAA),
            gradientBottom: Color(0xFF888888),
          ),
          pressed: const ControlLook(
            gradientTop: Color(0xFFCCCCCC),
            gradientBottom: Color(0xFF999999),
          ),
        );
      final window = Window(width: 120, height: 50, content: button);
      await window.show();

      var renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_gradientOf(renderer).colors.first.value, 0xFFAAAAAA);

      button.updatePressed(true);
      renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_gradientOf(renderer).colors.first.value, 0xFFCCCCCC);
    });

    test('a check box takes the look of the theme', () async {
      final box = CheckBox(text: 'Check', isChecked: true)
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 40, content: box);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final fill = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(fill.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('a switch takes the look on its thumb', () async {
      final control = Switch(text: 'Switch')
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 40, content: control);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final thumb = renderer.commands
          .whereType<DrawPathCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(thumb.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('a slider takes the look on its thumb', () async {
      final control = Slider(value: 40)
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 40, content: control);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final thumb = renderer.commands
          .whereType<DrawPathCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(thumb.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('an indicator takes the look on its filled part', () async {
      final control = ProgressBar(value: 0.5)
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 40, content: control);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final filled = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(filled.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('a frame takes the look on its fill', () async {
      final frame = Border(content: Label(text: 'Frame'))
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 40, content: frame);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final fill = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(fill.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('a field takes the look on its background', () async {
      final field = TextBox(text: 'Field')
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 40, content: field);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final fill = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(fill.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('a combo box takes the look on its field', () async {
      final combo = ComboBox<String>(model: ListModel<String>(['One']))
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 40, content: combo);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final fill = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(fill.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('a menu takes the look on its panel', () async {
      final menu = Menu(items: [MenuItem(text: 'One')])
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 80, content: menu);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final fill = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(fill.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test('a list box takes the look on its frame', () async {
      final box = ListBox<String>(model: ListModel<String>(['One']))
        ..look = StateValue.constant(
          const ControlLook(
            gradientTop: _lookGradientTop,
            gradientBottom: _lookGradientBottom,
          ),
        );
      final window = Window(width: 160, height: 80, content: box);
      await window.show();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final fill = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.gradient != null)
          .single;
      expect(fill.paint.gradient!.colors, [
        _lookGradientTop,
        _lookGradientBottom,
      ]);
    });

    test(
      'a radio button fills its circle with the gradient of the look',
      () async {
        final radio =
            RadioButton<String>(value: 'a', text: 'Radio', isChecked: true)
              ..look = StateValue.constant(
                const ControlLook(
                  gradientTop: _lookGradientTop,
                  gradientBottom: _lookGradientBottom,
                  gloss: 0.4,
                ),
              );
        final window = Window(width: 160, height: 40, content: radio);
        await window.show();

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);

        final paths = renderer.commands.whereType<DrawPathCommand>().toList();
        final ball = paths
            .where(
              (command) =>
                  command.paint.gradient?.colors.last.value ==
                  _lookGradientBottom.value,
            )
            .single;
        expect(ball.paint.gradient!.colors.first.value, _lookGradientTop.value);
        // The shine of the ball fades from the white of the look to nothing.
        final shine = paths
            .where(
              (command) =>
                  command.paint.gradient?.colors.last.value == 0x00FFFFFF,
            )
            .single;
        expect(shine.paint.gradient!.colors.first.value, 0x66FFFFFF);
      },
    );
  });

  group('the color with another alpha', () {
    test('the alpha of the color is replaced', () {
      expect(const Color(0xFF123456).withAlpha(0x80).value, 0x80123456);
      expect(const Color(0xFF123456).withAlpha(0).value, 0x00123456);
      expect(const Color(0xFF123456).withAlpha(255).value, 0xFF123456);
    });

    test('an alpha outside of the range is cut off', () {
      expect(const Color(0xFF123456).withAlpha(-10).value, 0x00123456);
      expect(const Color(0xFF123456).withAlpha(300).value, 0xFF123456);
    });
  });
}

LinearGradient _gradientOf(RecordingDrawingContext renderer) => renderer
    .commands
    .whereType<DrawRectCommand>()
    .map((command) => command.paint.gradient)
    .whereType<LinearGradient>()
    .single;
