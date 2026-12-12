import 'package:duix/dui.dart';
import 'package:duix_inspector/duix_inspector.dart';
import 'package:test/test.dart';

ElementProperty _entryOf(UIElement element, String name) =>
    propertiesOf(element).firstWhere((entry) => entry.name == name);

void main() {
  group('The properties of an element', () {
    test('the properties of a label hold its text and its look', () {
      final label = Label(text: 'Hello');
      final entries = propertiesOf(label);
      final names = entries.map((entry) => entry.name);

      expect(names, containsAll(['isVisible', 'isEnabled', 'text', 'color']));
      expect(names, contains('font-size'));
      // Every layered property comes once.
      final properties = entries
          .map((entry) => entry.property)
          .whereType<DuiProperty<dynamic, dynamic>>()
          .toList();
      expect(properties.toSet().length, properties.length);
      expect(_entryOf(label, 'text').kind, ElementPropertyKind.text);
      expect(_entryOf(label, 'isVisible').kind, ElementPropertyKind.flag);
    });

    test('the value of a property comes from the layer of its source', () {
      final label = Label(text: 'Hello');
      final entry = _entryOf(label, 'font-size');

      expect(readProperty(label, entry), 14);
      expect(sourceOf(label, entry), DuiValueSource.defaultValue);

      writeProperty(label, entry, 20.0);

      expect(readProperty(label, entry), 20.0);
      expect(label.fontSize, 20.0);
      expect(sourceOf(label, entry), DuiValueSource.local);

      resetProperty(label, entry);

      expect(readProperty(label, entry), 14);
      expect(sourceOf(label, entry), DuiValueSource.defaultValue);
      // A value that does not fit the property never reaches the element.
      expect(() => writeProperty(label, entry, 20), throwsArgumentError);
    });

    test('the write of a value of states keeps the other states', () {
      final button = Button(content: Label(text: 'Press'));
      button.setValue(
        Button.backgroundProperty,
        const StateValue<Color>(
          normal: Color(0xFFFF0000),
          hovered: Color(0xFF0000FF),
        ),
      );
      final entry = _entryOf(button, 'background');

      final value = parseProperty(button, entry, '#00FF00');
      writeProperty(button, entry, value);

      final background = button.getValue(Button.backgroundProperty);
      expect(background.normal?.value, 0xFF00FF00);
      expect(background.hovered?.value, 0xFF0000FF);
      expect(sourceOf(button, entry), DuiValueSource.local);
    });

    test(
      'the local value stands above a binding and the reset gives it back',
      () {
        final text = ObservableValue<String>('From the model');
        final label = Label()..bind(Label.textProperty, text.asBinding());
        final entry = _entryOf(label, 'text');

        expect(readProperty(label, entry), 'From the model');
        expect(sourceOf(label, entry), DuiValueSource.binding);

        writeProperty(label, entry, 'From the inspector');

        expect(label.text, 'From the inspector');
        expect(sourceOf(label, entry), DuiValueSource.local);

        text.value = 'From the model again';
        expect(label.text, 'From the inspector');

        resetProperty(label, entry);

        expect(label.text, 'From the model again');
        expect(sourceOf(label, entry), DuiValueSource.binding);
      },
    );

    test('a plain field of the element is written and has no layers', () {
      final label = Label(text: 'Hello');
      final entry = _entryOf(label, 'isVisible');

      expect(readProperty(label, entry), isTrue);
      expect(sourceOf(label, entry), isNull);

      writeProperty(label, entry, false);

      expect(label.isVisible, isFalse);
    });

    test('the text of a color is the hexadecimal form', () {
      // The form of CSS: the channels come first and the alpha comes last.
      expect(formatPropertyValue(const Color(0xFF3584E4)), '#3584E4');
      expect(
        formatPropertyValue(
          const StateValue<Color>.constant(Color(0x0A000000)),
        ),
        '#0000000A',
      );
      expect(formatPropertyValue(12.0), '12');
      expect(formatPropertyValue(1.5), '1.5');
      expect(formatPropertyValue(null), '');
      expect(formatPropertyValue(Orientation.vertical), 'vertical');
    });

    test('the text of a value is parsed the way the property asks', () {
      final label = Label(text: 'Hello');
      final number = _entryOf(label, 'font-size');
      final color = _entryOf(label, 'color');

      expect(parseProperty(label, number, '18px'), 18);
      expect(
        parseProperty(label, color, '#FF3584E4'),
        isA<StateValue<Color>>(),
      );
      expect(() => parseProperty(label, number, 'big'), throwsFormatException);
      expect(
        () => parseProperty(label, color, 'not a color'),
        throwsFormatException,
      );
    });

    test('a choice reads the name of the value', () {
      final slider = Slider();
      final entry = _entryOf(slider, 'orientation');

      expect(entry.kind, ElementPropertyKind.choice);
      expect(entry.choices, contains(Orientation.vertical));
      expect(parseProperty(slider, entry, 'vertical'), Orientation.vertical);
      expect(
        () => parseProperty(slider, entry, 'sideways'),
        throwsFormatException,
      );
    });

    test('a property that cannot be edited is read only', () {
      final entry = ElementProperty.content(UIElement.themeProperty);

      expect(entry.isEditable, isFalse);
      expect(entry.kind, ElementPropertyKind.readOnly);
      expect(
        () => parseProperty(Label(), entry, 'anything'),
        throwsFormatException,
      );
    });
  });
}
