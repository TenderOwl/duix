import 'dart:async';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

const _theme = Theme(
  name: 'window',
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFF1E1E1E)),
        ),
      ],
    ),
  ],
);

/// A host that only records what the application asks of it.
final class _RecordingHost implements NativeHost {
  @override
  Future<void> showWindow(Window window) async {
    await window.show();
  }

  @override
  Future<void> closeWindow(Window window) async {
    window.close();
  }

  @override
  Future<void> runWindow(Window window) async {
    await showWindow(window);
  }
}

void main() {
  test('the theme paints the background of the window', () {
    final window = Window(content: Label(text: 'Themed'))..theme = _theme;

    expect(window.resolvedBackground.value, 0xFF1E1E1E);
    expect(
      window.getValueSource(Window.backgroundProperty),
      DuiValueSource.implicit,
    );
  });

  test('the background of the constructor leaves the theme free', () {
    final window = Window()..theme = _theme;

    expect(window.resolvedBackground.value, 0xFF1E1E1E);
    expect(
      window.getValueSource(Window.backgroundProperty),
      DuiValueSource.implicit,
    );
  });

  test('the color of the program is stronger than the theme', () {
    final window = Window(background: const Color(0xFF101010))..theme = _theme;

    expect(window.resolvedBackground.value, 0xFF101010);
    expect(
      window.getValueSource(Window.backgroundProperty),
      DuiValueSource.local,
    );
  });

  test('a new theme without a style takes the style of the window away', () {
    final window = Window()..theme = _theme;
    expect(window.resolvedBackground.value, 0xFF1E1E1E);

    window.theme = const Theme(name: 'plain');

    expect(window.resolvedBackground.value, 0xFFFFFFFF);
    expect(
      window.getValueSource(Window.backgroundProperty),
      DuiValueSource.defaultValue,
    );
  });

  test(
    'a theme that continues another one keeps the background of the parent',
    () {
      const parent = Theme(
        name: 'parent',
        styles: [
          Style<Window>(
            setters: [
              DuiSetter(
                Window.backgroundProperty,
                StateValue.constant(Color(0xFF1E1E1E)),
              ),
            ],
          ),
        ],
      );
      const child = Theme(name: 'child', parent: parent);
      final window = Window()..theme = child;

      expect(window.resolvedBackground.value, 0xFF1E1E1E);
    },
  );

  test(
    'the theme of the application paints the background of a window',
    () async {
      final host = _RecordingHost();
      final application = Application(host: host, theme: _theme);
      final window = Window(content: Label(text: 'Themed'));

      await application.run(window);

      expect(window.resolvedBackground.value, 0xFF1E1E1E);
    },
  );

  test('the window tells about the change of its background', () {
    final window = Window();
    final events = <PropertyChangedEvent>[];
    window.addPropertyListener(events.add);

    window.background = StateValue.constant(const Color(0xFF202020));

    expect(events, hasLength(1));
    expect(events.single.property, 'background');
    expect(
      (events.single.newValue! as StateValue<Color>).normal?.value,
      0xFF202020,
    );
  });

  test('a setter of another type does not fit the background of a window', () {
    final theme = Theme(
      name: 'wrong',
      styles: [
        Style<Window>(
          setters: [DuiSetter(Window.backgroundProperty, 'not a color')],
        ),
      ],
    );
    final window = Window();

    expect(
      () => window.theme = theme,
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('cannot take a value of type'),
        ),
      ),
    );
  });
}
