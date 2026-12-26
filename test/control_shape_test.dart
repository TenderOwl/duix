import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the button without a radius keeps the plain rect', () async {
    final renderer = await _render(Button(content: Label(text: 'Go')));

    expect(renderer.commands.whereType<DrawRectCommand>(), hasLength(1));
    expect(renderer.commands.whereType<DrawRoundedRectCommand>(), isEmpty);
  });

  test('the button with a radius is drawn as a rounded rect', () async {
    final renderer = await _render(
      Button(content: Label(text: 'Go'), cornerRadius: 6),
    );

    final rounded = renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .toList();
    expect(rounded, hasLength(1));
    expect(rounded.single.radiusX, 6);
    expect(rounded.single.radiusY, 6);
    expect(rounded.single.strokeWidth, 0);
  });

  test('the button with a border draws a frame of that color', () async {
    final renderer = await _render(
      Button(
        content: Label(text: 'Go'),
        cornerRadius: 6,
        borderColor: const Color(0xFFB0B0B5),
        borderWidth: 2,
      ),
    );

    final rounded = renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .toList();
    expect(rounded, hasLength(2));
    expect(rounded.last.strokeWidth, 2);
    expect(rounded.last.paint.color.value, 0xFFB0B0B5);
  });

  test('the field without a radius keeps the plain rect', () async {
    final renderer = await _render(TextBox(text: 'Field'));

    expect(renderer.commands.whereType<DrawRectCommand>(), hasLength(1));
    expect(renderer.commands.whereType<DrawRoundedRectCommand>(), isEmpty);
  });

  test('the field with a radius and a border draws a rounded frame', () async {
    final renderer = await _render(
      TextBox(
        text: 'Field',
        cornerRadius: 5,
        borderColor: const Color(0xFFC7C7CC),
        borderWidth: 1,
      ),
    );

    final rounded = renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .toList();
    expect(rounded, hasLength(2));
    expect(rounded.first.radiusX, 5);
    expect(rounded.first.strokeWidth, 0);
    expect(rounded.last.strokeWidth, 1);
    expect(rounded.last.paint.color.value, 0xFFC7C7CC);
  });

  test('the area with a radius and a border draws a rounded frame', () async {
    final renderer = await _render(
      TextArea(
        text: 'Area',
        cornerRadius: 5,
        borderColor: const Color(0xFFC7C7CC),
        borderWidth: 1,
      ),
    );

    final rounded = renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .toList();
    expect(rounded, hasLength(2));
    expect(rounded.first.radiusX, 5);
    expect(rounded.last.strokeWidth, 1);
  });

  test(
    'the light Aqua theme gives the button the corners and the frame',
    () async {
      final renderer = await _render(
        Button(content: Label(text: 'Go')),
        theme: aquaLightTheme,
      );

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, hasLength(3));
      expect(rounded.first.radiusX, 7);
      expect(rounded.last.strokeWidth, 1);
      expect(rounded.last.paint.color.value, 0xFFB4B4B4);
    },
  );

  test(
    'the dark Aqua theme gives the button the corners and the frame',
    () async {
      final renderer = await _render(
        Button(content: Label(text: 'Go')),
        theme: aquaDarkTheme,
      );

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, hasLength(3));
      expect(rounded.first.radiusX, 7);
      expect(rounded.last.strokeWidth, 1);
      expect(rounded.last.paint.color.value, 0xFF55555A);
    },
  );

  test(
    'the light Aqua theme gives the field the corners and the frame',
    () async {
      final renderer = await _render(
        TextBox(text: 'Field'),
        theme: aquaLightTheme,
      );

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, hasLength(3));
      expect(rounded.first.radiusX, 4);
      expect(rounded.last.strokeWidth, 1);
      expect(rounded.last.paint.color.value, 0xFF9A9A9A);
    },
  );

  test(
    'the dark Aqua theme gives the field the corners and the frame',
    () async {
      final renderer = await _render(
        TextBox(text: 'Field'),
        theme: aquaDarkTheme,
      );

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, hasLength(3));
      expect(rounded.first.radiusX, 4);
      expect(rounded.last.strokeWidth, 1);
      expect(rounded.last.paint.color.value, 0xFF55555A);
    },
  );

  test('the frame of the button follows the state of the control', () {
    final button = Button(content: Label(text: 'Go'))
      ..borderColor = const StateValue(
        normal: Color(0xFFCFCFCF),
        disabled: Color(0xFFE0E0E0),
      )
      ..borderWidth = 1;

    expect(button.resolvedBorderColor.value, 0xFFCFCFCF);
    button.isEnabled = false;
    expect(button.resolvedBorderColor.value, 0xFFE0E0E0);
  });

  test('the frame without a radius keeps the plain rect', () async {
    final renderer = await _render(Border(content: Label(text: 'Frame')));

    expect(renderer.commands.whereType<DrawRectCommand>(), hasLength(1));
    expect(renderer.commands.whereType<DrawRoundedRectCommand>(), isEmpty);
  });

  test('the frame with a radius and a border draws a rounded frame', () async {
    final renderer = await _render(
      Border(
        content: Label(text: 'Frame'),
        cornerRadius: 8,
        borderColor: const Color(0xFFD0D0D0),
        borderWidth: 1,
      ),
    );

    final rounded = renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .toList();
    expect(rounded, hasLength(2));
    expect(rounded.first.radiusX, 8);
    expect(rounded.first.strokeWidth, 0);
    expect(rounded.last.strokeWidth, 1);
    expect(rounded.last.paint.color.value, 0xFFD0D0D0);
  });

  test('the check box with a radius draws a rounded box', () async {
    final renderer = await _render(
      CheckBox(text: 'Check', isChecked: true, boxRadius: 4.5),
    );

    final rounded = renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .toList();
    expect(rounded, hasLength(2));
    expect(rounded.first.radiusX, 4.5);
    // The line of the box stands inside the box, so its corners stay
    // concentric with the corners of the box.
    expect(rounded.last.radiusX, 4);
    expect(rounded.last.strokeWidth, 1);
  });

  test(
    'the light Aqua theme gives the frame the corners and the outline',
    () async {
      final renderer = await _render(
        Border(content: Label(text: 'Frame')),
        theme: aquaLightTheme,
      );

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, hasLength(3));
      expect(rounded.first.radiusX, 8);
      expect(rounded.last.strokeWidth, 1);
      expect(rounded.last.paint.color.value, 0xFFC8C8CC);
    },
  );

  test(
    'the dark Aqua theme gives the frame the corners and the outline',
    () async {
      final renderer = await _render(
        Border(content: Label(text: 'Frame')),
        theme: aquaDarkTheme,
      );

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, hasLength(3));
      expect(rounded.first.radiusX, 8);
      expect(rounded.last.strokeWidth, 1);
      expect(rounded.last.paint.color.value, 0xFF3D3D3F);
    },
  );

  test('the Aqua theme gives the check box the corners of its style', () async {
    final renderer = await _render(
      CheckBox(text: 'Check'),
      theme: aquaLightTheme,
    );

    final rounded = renderer.commands
        .whereType<DrawRoundedRectCommand>()
        .toList();
    expect(rounded, hasLength(3));
    expect(rounded.first.radiusX, 3);
    expect(rounded.last.strokeWidth, 1);
  });

  test('the shape of the frame and the check box comes from the theme', () {
    final frame = Border(content: Label(text: 'Frame'))..theme = aquaLightTheme;
    final checkBox = CheckBox(text: 'Check')..theme = aquaLightTheme;

    expect(frame.cornerRadius, 8);
    expect(frame.borderWidth, 1);
    expect(checkBox.boxRadius, 3);
    expect(
      frame.getValueSource(Border.cornerRadiusProperty),
      DuiValueSource.implicit,
    );
    expect(
      checkBox.getValueSource(CheckBox.boxRadiusProperty),
      DuiValueSource.implicit,
    );
  });

  test('the shape of the control comes from the theme', () {
    final button = Button(content: Label(text: 'Go'))..theme = aquaLightTheme;

    expect(button.cornerRadius, 7);
    expect(button.borderWidth, 1);
    expect(
      button.getValueSource(Button.cornerRadiusProperty),
      DuiValueSource.implicit,
    );
    expect(
      button.getValueSource(Button.borderColorProperty),
      DuiValueSource.implicit,
    );
  });

  test('the shape of the field comes from the theme', () {
    final box = TextBox(text: 'Field')..theme = aquaLightTheme;

    expect(box.cornerRadius, 4);
    expect(box.borderWidth, 1);
    expect(
      box.getValueSource(TextBox.cornerRadiusProperty),
      DuiValueSource.implicit,
    );
  });
}

Future<RecordingDrawingContext> _render(
  UIElement control, {
  Theme? theme,
}) async {
  final window = Window(width: 240, height: 160, content: control);
  if (theme != null) window.theme = theme;
  await window.show();
  final renderer = RecordingDrawingContext();
  window.renderFrame(renderer);

  return renderer;
}
