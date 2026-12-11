import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('NumberField', () {
    test('the number of the field is the text of it', () {
      final field = NumberField(text: '42');
      expect(field.value, 42);
    });

    test('the text that is not a number has no number', () {
      final field = NumberField(text: 'not a number');
      expect(field.value, isNull);
    });

    test('the program hears about every change of the number', () {
      final changes = <double?>[];
      final field = NumberField(text: '1')
        ..addValueChangedHandler((f) => changes.add(f.value));

      field.text = '2';
      field.text = 'three';

      expect(changes, [2, null]);
    });

    test('the signs of the field change the number', () async {
      final field = NumberField(text: '5', step: 2);
      final window = Window(width: 400, height: 200, content: field);
      await window.show();
      window.updateLayout();

      final area = field.increaseBounds;
      final point = Point(
        area.left + area.width / 2,
        area.top + area.height / 2,
      );
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(field.value, 7);
      expect(field.text, '7');
    });

    test('the sign that lowers the number takes a step down', () async {
      final field = NumberField(text: '5', step: 2);
      final window = Window(width: 400, height: 200, content: field);
      await window.show();
      window.updateLayout();

      final area = field.decreaseBounds;
      final point = Point(
        area.left + area.width / 2,
        area.top + area.height / 2,
      );
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(field.value, 3);
    });

    test('the arrow keys change the number', () {
      final field = NumberField(text: '5', step: 3);
      final window = Window(content: field);
      field.focus();

      window.dispatchKeyDown('up');
      expect(field.value, 8);

      window.dispatchKeyDown('down');
      expect(field.value, 5);
    });

    test('the number stays inside the limits of the field', () {
      final field = NumberField(text: '5', minimum: 0, maximum: 6, step: 4);

      field.increase();
      expect(field.value, 6);

      field.decrease();
      expect(field.value, 2);
    });

    test('the program sets the number and the text follows it', () {
      final field = NumberField();

      field.value = 12;

      expect(field.text, '12');
      expect(field.value, 12);
    });

    test('the number shows the digits of the field', () {
      final field = NumberField(digits: 2);

      field.value = 1.5;

      expect(field.text, '1.5');
    });

    test('the text gives the room of the signs away', () async {
      const text = 'a rather long text of the field';
      final plain = TextBox(text: text);
      final field = NumberField(text: text);
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [plain, field]),
      );
      await window.show();
      window.updateLayout();

      expect(
        field.desiredSize.width,
        closeTo(plain.desiredSize.width + field.spinRoom, 0.001),
      );
      expect(field.textPart.bounds.right, lessThan(field.increaseBounds.left));
    });
  });
}
