import 'package:duix/dui.dart';
import 'package:duix_inspector/duix_inspector.dart';
import 'package:test/test.dart';

void main() {
  group('The panel of the properties', () {
    test('the panel shows the properties of the element', () {
      final label = Label(text: 'Hello');
      final panel = PropertyPanel()..show(label);

      expect(panel.element, same(label));
      expect(panel.rows, isNotEmpty);
      expect(panel.rowOf('text')!.textBox?.text, 'Hello');
      // The constructor of the label wrote the text, so it is a local value.
      expect(panel.rowOf('text')!.source.text, 'local');
      expect(panel.rowOf('font-size')!.textBox?.text, '14');
      expect(panel.rowOf('font-size')!.source.text, 'default');
      expect(panel.rowOf('isVisible')!.checkBox, isNotNull);
      expect(panel.rowOf('color')!.swatch, isNotNull);
    });

    test('the text of a field changes the element at once', () {
      final label = Label(text: 'Hello');
      var changes = 0;
      final panel = PropertyPanel(onChanged: () => changes++)..show(label);
      final row = panel.rowOf('text')!;

      row.textBox!.text = 'World';

      expect(label.text, 'World');
      expect(row.source.text, 'local');
      expect(row.reset.isEnabled, isTrue);
      expect(changes, 1);
    });

    test('a text that is not a value leaves the element alone', () {
      final label = Label(text: 'Hello');
      final panel = PropertyPanel()..show(label);
      final row = panel.rowOf('font-size')!;

      row.textBox!.text = 'big';

      expect(label.fontSize, 14);
      expect(row.source.text, PropertyRow.invalidText);

      row.textBox!.text = '18px';

      expect(label.fontSize, 18);
      expect(row.source.text, 'local');
    });

    test('the flag of a row changes the element', () {
      final label = Label(text: 'Hello');
      final panel = PropertyPanel()..show(label);
      final row = panel.rowOf('isVisible')!;

      row.checkBox!.isChecked = false;

      expect(label.isVisible, isFalse);
      expect(row.source.text, 'field');
      expect(row.reset.isEnabled, isFalse);
    });

    test('the reset gives the layer under the local value back', () {
      final label = Label(text: 'Hello');
      final panel = PropertyPanel()..show(label);
      final row = panel.rowOf('font-size')!;
      row.textBox!.text = '24';
      expect(label.fontSize, 24);

      row.reset.activate();

      expect(label.fontSize, 14);
      expect(row.source.text, 'default');
      expect(row.reset.isEnabled, isFalse);

      // A reset that has nothing to take away does nothing.
      row.reset.activate();
      expect(label.fontSize, 14);
    });

    test('the choice of a row writes the value', () {
      final slider = Slider();
      final panel = PropertyPanel()..show(slider);
      final row = panel.rowOf('orientation')!;
      expect(row.combo, isNotNull);

      row.combo!.selectionModel.select(1);

      expect(slider.getValue(Slider.orientationProperty), Orientation.vertical);
      expect(row.source.text, 'local');
    });

    test('the panel follows the element when its value changes', () {
      final label = Label(text: 'Hello');
      final panel = PropertyPanel()..show(label);

      label.text = 'Changed';
      panel.refresh();

      expect(panel.rowOf('text')!.textBox?.text, 'Changed');
    });

    test('the panel shows a property that the classes of the element hold', () {
      final button = Button(content: Label(text: 'Press'));
      final panel = PropertyPanel()..show(button);
      final row = panel.rowOf('icon')!;

      expect(row.textBox?.text, '');
      expect(row.source.text, 'default');

      row.textBox!.text = 'star';

      expect(button.getValue(Button.iconProperty), 'star');
      expect(row.source.text, 'local');

      row.reset.activate();

      expect(button.getValue(Button.iconProperty), isNull);
      expect(row.source.text, 'default');
    });

    test('the panel shows nothing when nothing is chosen', () {
      final panel = PropertyPanel()..show(null);

      expect(panel.element, isNull);
      expect(panel.rows, isEmpty);
    });

    test('the panel takes another element', () {
      final check = CheckBox(text: 'Agree', isChecked: true);
      final panel = PropertyPanel()..show(check);

      expect(panel.rowOf('isChecked')!.checkBox?.isChecked, isTrue);
      expect(panel.rowOf('text')!.textBox?.text, 'Agree');
    });
  });
}
