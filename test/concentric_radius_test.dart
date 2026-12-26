import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A theme that gives a button the radius of a control of its own.
const _theme = Theme(
  name: 'radii',
  styles: [
    Style<Button>(setters: [DuiSetter(Button.cornerRadiusProperty, 8.0)]),
  ],
);

void main() {
  group('the concentric radius', () {
    test('is the radius of the surface without the room between', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button);
      Window(content: card).theme = _theme;
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(4);

      expect(button.cornerRadius, 8);
      expect(button.resolvedCornerRadius, 8);
    });

    test('takes the room of every container of the way', () {
      final button = Button(content: Label(text: 'Buy'));
      final stack = StackPanel(
        padding: const EdgeInsets.all(4),
        children: [button],
      );
      final card = Surface(content: stack);
      Window(content: card);
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(4);

      expect(button.resolvedCornerRadius, 4);
    });

    test('leaves square corners when the room takes the whole radius', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button);
      Window(content: card);
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(16);

      expect(button.resolvedCornerRadius, 0);
    });

    test('keeps a radius that the program set itself', () {
      final button = Button(content: Label(text: 'Buy'))..cornerRadius = 2;
      final card = Surface(content: button);
      Window(content: card).theme = _theme;
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(4);

      expect(button.resolvedCornerRadius, 2);
    });

    test('keeps the radius of the theme when the room takes more', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button);
      Window(content: card).theme = _theme;
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(16);

      // The theme asked for the radius of a control, so the room between the
      // button and the surface never takes the curve away from the button.
      expect(button.resolvedCornerRadius, 8);
    });

    test('keeps the radius of a control that stands outside a surface', () {
      final button = Button(content: Label(text: 'Buy'));
      Window(content: button).theme = _theme;

      expect(button.ambientCornerRadius, isNull);
      expect(button.resolvedCornerRadius, 8);
    });

    test('makes a frame inside a surface concentric', () {
      final frame = Border(content: Label(text: 'Text'));
      final card = Surface(content: frame);
      Window(content: card);
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(4);

      expect(frame.resolvedCornerRadius, 8);
    });

    test('keeps the radius of a surface that stands inside a surface', () {
      final inner = Surface(content: Label(text: 'Text'));
      final outer = Surface(content: inner);
      Window(content: outer);
      outer.cornerRadius = 12;
      outer.padding = const EdgeInsets.all(4);
      inner.cornerRadius = 12;

      // A surface holds the radius of its own: the room around it never
      // makes its corners square.
      expect(inner.resolvedCornerRadius, 12);
    });

    test('makes a control inside a surface of the theme concentric', () {
      final button = Button(content: Label(text: 'Buy'));
      final inner = Surface(content: button);
      final outer = Surface(content: inner);
      Window(content: outer).theme = const Theme(
        name: 'surfaces',
        styles: [
          Style<Surface>(
            setters: [DuiSetter(Surface.cornerRadiusProperty, 12.0)],
          ),
        ],
      );
      outer.padding = const EdgeInsets.all(4);
      inner.padding = const EdgeInsets.all(4);

      expect(inner.cornerRadius, 12);
      expect(button.resolvedCornerRadius, 8);
    });

    test(
      'takes the largest side of a room that is not the same on every side',
      () {
        final button = Button(content: Label(text: 'Buy'));
        final card = Surface(content: button);
        Window(content: card);
        card.cornerRadius = 12;
        card.padding = const EdgeInsets.only(left: 4, top: 8);

        expect(button.resolvedCornerRadius, 4);
      },
    );

    test('follows the room of a border', () {
      final button = Button(content: Label(text: 'Buy'));
      final frame = Border(content: button);
      Window(content: frame);
      frame.cornerRadius = 12;
      frame.padding = const EdgeInsets.all(8);

      expect(button.resolvedCornerRadius, 4);
    });

    test('is followed by the ring of the focus', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button);
      Window(content: card).theme = _theme;
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(4);

      expect(button.focusRingRadius, 8);
    });

    test('takes the radius of the nearest surface', () {
      final button = Button(content: Label(text: 'Buy'));
      final inner = Surface(content: button);
      final outer = Surface(content: inner);
      Window(content: outer);
      outer.cornerRadius = 16;
      outer.padding = const EdgeInsets.all(4);
      inner.cornerRadius = 8;
      inner.padding = const EdgeInsets.all(4);

      expect(button.resolvedCornerRadius, 4);
    });

    test('is never below the radius of the element itself', () {
      final button = Button(content: Label(text: 'Buy'));
      final card = Surface(content: button);
      Window(content: card).theme = _theme;
      card.cornerRadius = 12;
      card.padding = const EdgeInsets.all(16);

      expect(button.ambientCornerRadius, 0);
      expect(button.ambientCornerRadiusAbove(8), 8);
    });
  });
}
