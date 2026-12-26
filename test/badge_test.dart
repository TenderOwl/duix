import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Badge', () {
    test('the badge keeps the least size', () async {
      final badge = Badge(text: '3');
      final window = Window(width: 200, height: 120, content: badge);
      await window.show();
      window.updateLayout();

      expect(
        badge.desiredSize.width,
        greaterThanOrEqualTo(Badge.defaultMinSize),
      );
      expect(
        badge.desiredSize.height,
        greaterThanOrEqualTo(Badge.defaultMinSize),
      );
    });

    test('the badge paints its text', () async {
      final badge = Badge(text: '3');
      final window = Window(width: 200, height: 120, content: badge);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().map(
        (command) => command.text,
      );
      expect(texts, contains('3'));
    });

    test('the badge paints a round body', () async {
      final badge = Badge(text: '3');
      final window = Window(width: 200, height: 120, content: badge);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rounded = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rounded, isNotEmpty);
      expect(rounded.first.radiusX, Badge.defaultCornerRadius);
    });

    test('the text of a badge stands on the middle of its capitals', () async {
      final badge = Badge(text: '12');
      final window = Window(width: 200, height: 120, content: badge);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final command = renderer.commands.whereType<DrawTextCommand>().firstWhere(
        (command) => command.text == '12',
      );
      final layout = badge.textLayout(
        text: '12',
        fontSize: badge.fontSize,
        maxWidth: double.infinity,
      );
      // The space under the letters of a line would push the digits up, so
      // the middle of the capitals is the middle of the badge.
      final capitals =
          command.position.y +
          layout.baseline -
          badge.fontSize * TextRendering.capHeightShare / 2;
      final middle = badge.bounds.top + badge.bounds.height / 2;

      expect(capitals, closeTo(middle, 0.01));
    });
  });

  group('Chip', () {
    test('the chip shows the sign that takes it away', () async {
      final chip = Chip(text: 'Tag', removable: true);
      final window = Window(width: 200, height: 120, content: chip);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().map(
        (command) => command.text,
      );
      expect(texts, contains('Tag'));
      expect(texts, contains(Chip.closeGlyph));
      expect(chip.closeBounds.width, greaterThan(0));
    });

    test('the chip without the sign keeps no room for it', () async {
      final chip = Chip(text: 'Tag');
      final window = Window(width: 200, height: 120, content: chip);
      await window.show();
      window.updateLayout();

      expect(chip.closeBounds, Rect.zero);
    });

    test('the press of the sign takes the chip away', () async {
      var closed = 0;
      final chip = Chip(
        text: 'Tag',
        removable: true,
        onClose: (value) => closed++,
      );
      final window = Window(width: 200, height: 120, content: chip);
      await window.show();
      window.updateLayout();
      final sign = chip.closeBounds;

      window.dispatchPointerDown(
        Point(sign.left + sign.width / 2, sign.top + sign.height / 2),
      );

      expect(closed, 1);
    });

    test('the press outside of the sign does not take the chip away', () async {
      var closed = 0;
      final chip = Chip(
        text: 'Tag',
        removable: true,
        onClose: (value) => closed++,
      );
      final window = Window(width: 200, height: 120, content: chip);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(const Point(2, 2));

      expect(closed, 0);
    });
  });
}
