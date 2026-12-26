import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('the column of content of a desktop', () {
    test('keeps a button at the width of its text', () async {
      final button = Button(content: Label(text: 'OK'))
        ..horizontalAlignment = HorizontalAlignment.start;
      final panel = StackPanel(children: [button]);
      final window = Window(width: 800, height: 200, content: panel);
      await window.show();
      window.updateLayout();

      // The panel stretches its children, so the button says that it keeps the
      // size of its content.
      expect(panel.bounds.width, 800);
      expect(button.bounds.width, lessThan(200));
      expect(button.bounds.left, panel.bounds.left);
    });

    test('stretches a button that says nothing', () async {
      final button = Button(content: Label(text: 'OK'));
      final panel = StackPanel(children: [button]);
      final window = Window(width: 800, height: 200, content: panel);
      await window.show();
      window.updateLayout();

      expect(button.bounds.width, 800);
    });

    test(
      'stands in the middle of the window and never grows past its width',
      () async {
        final card = Surface(content: Label(text: 'A card'));
        final column = StackPanel(children: [card])
          ..maxWidth = 680
          ..minWidth = 680
          ..horizontalAlignment = HorizontalAlignment.center;
        final window = Window(width: 1040, height: 400, content: column);
        await window.show();
        window.updateLayout();

        expect(column.bounds.width, 680);
        expect(column.bounds.left, closeTo((1040 - 680) / 2, 0.01));
        // The cards of the column take the width of the column.
        expect(card.bounds.width, 680);
      },
    );

    test(
      'takes the width of a window that is narrower than the column',
      () async {
        final card = Surface(content: Label(text: 'A card'));
        final column = StackPanel(children: [card])
          ..maxWidth = 680
          ..minWidth = 680
          ..horizontalAlignment = HorizontalAlignment.center;
        final window = Window(width: 480, height: 400, content: column);
        await window.show();
        window.updateLayout();

        expect(column.bounds.width, 480);
        expect(column.bounds.left, 0);
      },
    );
  });
}
