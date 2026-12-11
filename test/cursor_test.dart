import 'package:duix/dui.dart';
import 'package:duix/src/split_handle.dart';
import 'package:test/test.dart';

/// The point over the element.
Point _over(UIElement element) =>
    Point(element.bounds.left + 2, element.bounds.top + 2);

void main() {
  group('The shape of the pointer', () {
    test('the element takes the usual arrow', () {
      final label = Label(text: 'text');

      expect(label.cursor, Cursor.arrow);
    });

    test('the child follows the shape of its parent', () {
      final label = Label(text: 'text');
      final panel = StackPanel(children: [label]);

      panel.cursor = Cursor.text;

      expect(label.cursor, Cursor.text);
    });

    test('the child with a shape of its own keeps it', () {
      final label = Label(text: 'text')..cursor = Cursor.pointer;
      final panel = StackPanel(children: [label]);

      panel.cursor = Cursor.text;

      expect(label.cursor, Cursor.pointer);
    });

    test('the shape of the parent reaches the child that came later', () {
      final panel = StackPanel()..cursor = Cursor.text;
      final label = Label(text: 'text');

      panel.children.add(label);

      expect(label.cursor, Cursor.text);
    });
  });

  group('The shape of the pointer of the controls', () {
    test('the field of text takes the I-beam', () {
      expect(TextBox().cursor, Cursor.text);
      expect(TextArea().cursor, Cursor.text);
    });

    test('the shape of the field reaches the text of it', () {
      final field = TextBox();

      expect(field.part('text')!.cursor, Cursor.text);
    });

    test('the link takes the hand', () {
      expect(Hyperlink(text: 'link').cursor, Cursor.pointer);
    });

    test('the border of the split view takes the arrows of the width', () {
      final handle = SplitHandle(onDragged: (_) {});

      expect(handle.cursor, Cursor.resizeHorizontal);
    });

    test('the button takes the usual arrow', () {
      expect(Button(content: Label(text: 'Go')).cursor, Cursor.arrow);
    });
  });

  group('The window and the shape of the pointer', () {
    test(
      'the window tells the shape of the element under the pointer',
      () async {
        final shapes = <Cursor>[];
        final field = Label(text: 'field')..cursor = Cursor.text;
        final plain = Label(text: 'plain');
        final window = Window(
          width: 240,
          height: 200,
          content: StackPanel(children: [field, plain]),
        );
        window.cursorHandler = shapes.add;
        await window.show();
        window.updateLayout();

        window.dispatchPointerMove(_over(field));

        expect(shapes, [Cursor.text]);
      },
    );

    test('the shape follows the pointer from one element to another', () async {
      final shapes = <Cursor>[];
      final field = Label(text: 'field')..cursor = Cursor.text;
      final plain = Label(text: 'plain');
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [field, plain]),
      );
      window.cursorHandler = shapes.add;
      await window.show();
      window.updateLayout();

      window.dispatchPointerMove(_over(field));
      window.dispatchPointerMove(_over(plain));

      expect(shapes, [Cursor.text, Cursor.arrow]);
    });

    test(
      'the shape of the element under the pointer follows its change',
      () async {
        final shapes = <Cursor>[];
        final field = Label(text: 'field')..cursor = Cursor.text;
        final window = Window(
          width: 240,
          height: 200,
          content: StackPanel(children: [field]),
        );
        window.cursorHandler = shapes.add;
        await window.show();
        window.updateLayout();
        window.dispatchPointerMove(_over(field));

        field.cursor = Cursor.pointer;

        expect(shapes, [Cursor.text, Cursor.pointer]);
      },
    );

    test('the pointer over nothing takes the usual arrow', () async {
      final shapes = <Cursor>[];
      final field = Label(text: 'field')..cursor = Cursor.text;
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [field]),
      );
      window.cursorHandler = shapes.add;
      await window.show();
      window.updateLayout();
      window.dispatchPointerMove(_over(field));

      window.dispatchPointerMove(const Point(230, 190));

      expect(shapes, [Cursor.text, Cursor.arrow]);
    });

    test('the new content of the window takes the usual arrow', () async {
      final shapes = <Cursor>[];
      final field = Label(text: 'field')..cursor = Cursor.text;
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [field]),
      );
      window.cursorHandler = shapes.add;
      await window.show();
      window.updateLayout();
      window.dispatchPointerMove(_over(field));

      window.content = Label(text: 'other');

      expect(shapes, [Cursor.text, Cursor.arrow]);
    });
  });
}
