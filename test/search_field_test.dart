import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('SearchField', () {
    test('the sign of the field appears with the text', () async {
      final empty = SearchField();
      final filled = SearchField(text: 'hello');
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [empty, filled]),
      );
      await window.show();
      window.updateLayout();

      expect(empty.clearBounds.width, 0);
      expect(filled.clearBounds.width, greaterThan(0));
    });

    test('the sign of the field takes the text away', () async {
      final field = SearchField(text: 'hello');
      final window = Window(width: 400, height: 200, content: field);
      await window.show();
      window.updateLayout();

      final area = field.clearBounds;
      final point = Point(
        area.left + area.width / 2,
        area.top + area.height / 2,
      );
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(field.text, isEmpty);
    });

    test('the escape key takes the text away', () {
      final field = SearchField(text: 'hello');
      final window = Window(content: field);
      field.focus();

      window.dispatchKeyDown('escape');

      expect(field.text, isEmpty);
    });

    test('the program hears about every change of the text', () {
      final changes = <String>[];
      final field = SearchField()..addSearchHandler((f) => changes.add(f.text));

      field.text = 'first';
      field.text = 'second';
      field.clear();

      expect(changes, ['first', 'second', '']);
    });

    test('the text gives the room of the sign away', () async {
      const text = 'a rather long text of the field';
      final plain = TextBox(text: text);
      final field = SearchField(text: text);
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [plain, field]),
      );
      await window.show();
      window.updateLayout();

      // The field is wider than the plain one by the room of the sign.
      expect(
        field.desiredSize.width,
        closeTo(plain.desiredSize.width + field.clearRoom, 0.001),
      );
      // The text of the field ends before the sign of it.
      expect(field.textPart.bounds.right, lessThan(field.clearBounds.left));
    });
  });
}
