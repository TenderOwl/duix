import 'package:duix/dui.dart';
import 'package:duix_inspector/duix_inspector.dart';
import 'package:test/test.dart';

ElementProperty _entryOf(UIElement element, String name) =>
    propertiesOf(element).firstWhere((entry) => entry.name == name);

/// A control of a program that declares a property of its own.
final class _Gauge extends Control {
  static const levelProperty = DuiProperty<_Gauge, double>(
    name: 'level',
    defaultValue: 0,
  );

  double get level => getValue(levelProperty);
  set level(double value) => setValue(levelProperty, value);

  @override
  bool get isFocusable => false;

  @override
  Size measureCore(Size availableSize) => const Size(10, 10);

  @override
  void renderCore(DrawingContext context) {}

  @override
  UIElement? hitTestCore(Point position) => null;
}

void main() {
  group('The properties that the mirrors find', () {
    test('every property of the classes of an element comes to the panel', () {
      final button = Button(content: Label(text: 'Press'));
      final entries = propertiesOf(button);
      final names = entries.map((entry) => entry.name);

      expect(
        names,
        containsAll([
          'icon',
          'iconSize',
          'iconColor',
          'template',
          'command',
          'variant',
          'pulseDuration',
        ]),
      );
      // Every layered property comes once.
      final properties = entries
          .map((entry) => entry.property)
          .whereType<DuiProperty<dynamic, dynamic>>()
          .toList();
      expect(properties.toSet().length, properties.length);
    });

    test('a property the inspector did not know is read and written', () {
      final button = Button(content: Label(text: 'Press'));
      final entry = _entryOf(button, 'icon');

      expect(entry.kind, ElementPropertyKind.text);
      expect(readProperty(button, entry), isNull);
      expect(sourceOf(button, entry), DuiValueSource.defaultValue);

      writeProperty(button, entry, parseProperty(button, entry, 'star'));

      expect(button.getValue(Button.iconProperty), 'star');
      expect(sourceOf(button, entry), DuiValueSource.local);

      resetProperty(button, entry);

      expect(readProperty(button, entry), isNull);
      expect(sourceOf(button, entry), DuiValueSource.defaultValue);
    });

    test(
      'an empty text of a property that may hold nothing writes nothing',
      () {
        final button = Button(content: Label(text: 'Press'));
        final entry = _entryOf(button, 'icon');
        writeProperty(button, entry, 'star');

        final value = parseProperty(button, entry, '');
        writeProperty(button, entry, value);

        expect(value, isNull);
        expect(readProperty(button, entry), isNull);
        expect(sourceOf(button, entry), DuiValueSource.local);
      },
    );

    test('the write goes through the setter of the element', () {
      final label = Label(text: 'Hello');
      final entry = _entryOf(label, 'styleId');

      writeProperty(label, entry, parseProperty(label, entry, 'buy'));

      expect(label.styleId, 'buy');
      expect(sourceOf(label, entry), DuiValueSource.local);
    });

    test('a value that equals the default still leaves a local layer', () {
      final button = Button(content: Label(text: 'Press'));
      final entry = _entryOf(button, 'pulseDuration');
      final current = readProperty(button, entry);

      writeProperty(button, entry, current);

      expect(sourceOf(button, entry), DuiValueSource.local);

      resetProperty(button, entry);

      expect(sourceOf(button, entry), DuiValueSource.defaultValue);
    });

    test('the states of a value of states are kept', () {
      final button = Button(content: Label(text: 'Press'));
      button.setValue(
        Button.iconColorProperty,
        const StateValue<Color>(
          normal: Color(0xFFFF0000),
          hovered: Color(0xFF0000FF),
        ),
      );
      final entry = _entryOf(button, 'iconColor');

      final value =
          parseProperty(button, entry, '#00FF00') as StateValue<Color>;

      expect(value.normal?.value, 0xFF00FF00);
      expect(value.hovered?.value, 0xFF0000FF);
      // The property may hold nothing, so an empty text takes the value away.
      expect(parseProperty(button, entry, ''), isNull);
    });

    test('a value of an enumeration is a choice', () {
      final button = Button(content: Label(text: 'Press'));
      final entry = _entryOf(button, 'variant');

      expect(entry.kind, ElementPropertyKind.choice);
      expect(entry.choices, contains(ButtonVariant.outline));
      expect(parseProperty(button, entry, 'minimal'), ButtonVariant.minimal);
      expect(() => parseProperty(button, entry, 'wide'), throwsFormatException);
    });

    test('a value that cannot be read from a text is read only', () {
      final button = Button(content: Label(text: 'Press'));
      final entry = _entryOf(button, 'command');

      expect(entry.kind, ElementPropertyKind.readOnly);
      expect(entry.isEditable, isFalse);
      expect(
        () => parseProperty(button, entry, 'anything'),
        throwsFormatException,
      );
    });

    test('a property that duix attaches to an element is there', () {
      final label = Label(text: 'Hello');
      final entry = _entryOf(label, 'Grid.row');

      expect(readProperty(label, entry), 0);

      writeProperty(label, entry, 2);

      expect(Grid.getRow(label), 2);
      expect(sourceOf(label, entry), DuiValueSource.local);
    });

    test('a list of texts is read from a text', () {
      final label = Label(text: 'Hello');
      final entry = _entryOf(label, 'cssClasses');

      writeProperty(label, entry, parseProperty(label, entry, 'danger, wide'));

      expect(label.cssClasses, ['danger', 'wide']);
      expect(sourceOf(label, entry), DuiValueSource.local);
    });

    test('a property of a control of the program comes to the panel', () {
      final gauge = _Gauge();
      final entry = _entryOf(gauge, 'level');

      expect(entry.kind, ElementPropertyKind.text);

      writeProperty(gauge, entry, parseProperty(gauge, entry, '0.5'));

      expect(gauge.level, 0.5);
      expect(sourceOf(gauge, entry), DuiValueSource.local);
    });

    test('the text of a value the panel writes itself', () {
      expect(
        formatPropertyValue(
          const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        ),
        '4 8 4 8',
      );
      expect(formatPropertyValue(const Duration(milliseconds: 300)), '300ms');
      expect(formatPropertyValue(['danger', 'wide']), 'danger, wide');
      expect(formatPropertyValue(ButtonVariant.outline), 'outline');
    });
  });
}
