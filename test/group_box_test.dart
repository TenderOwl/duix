import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('GroupBox', () {
    test('the measure of the control holds the frame and the title', () {
      final group = GroupBox(
        header: 'Group',
        content: Label(text: 'one', fontSize: 14),
      );

      final size = group.measure(const Size(200, 200));

      // The title of the group is 13 pixels high and a line is 1.3 of the
      // font, the content is 14 pixels high and the frame takes a pixel on
      // every side with eight pixels of padding.
      expect(size.height, closeTo(16.9 + 18.2 + 2 + 16, 0.001));
      // The title needs more room than the content.
      expect(
        size.width,
        closeTo(5 * 13 * 0.6 + 2 * GroupBox.headerMargin, 0.001),
      );
    });

    test('the content of the group stands inside the frame', () async {
      final label = Label(text: 'one', fontSize: 14);
      final group = GroupBox(header: 'Group', content: label);
      final window = Window(width: 300, height: 200, content: group);
      await window.show();
      window.updateLayout();

      expect(label.bounds.left, closeTo(group.bounds.left + 1 + 8, 0.001));
      expect(label.bounds.top, closeTo(group.bounds.top + 16.9 + 1 + 8, 0.001));
    });

    test('the frame of the group is broken under the title', () async {
      final group = GroupBox(
        header: 'Group',
        content: Label(text: 'one'),
      );
      final window = Window(width: 300, height: 200, content: group);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final path = renderer.commands.whereType<DrawPathCommand>().single.path;
      final moves = path.commands
          .where((command) => command.type == PathCommandType.move)
          .toList();
      // The pen is lifted twice: the edge stops before the title and
      // continues after it.
      expect(moves, hasLength(2));
    });

    test('the frame of a group without a title stays closed', () async {
      final group = GroupBox(content: Label(text: 'one'));
      final window = Window(width: 300, height: 200, content: group);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final path = renderer.commands.whereType<DrawPathCommand>().single.path;
      final moves = path.commands
          .where((command) => command.type == PathCommandType.move)
          .toList();
      expect(moves, hasLength(1));
    });

    test(
      'the title of the group stands on the top edge of the frame',
      () async {
        final group = GroupBox(
          header: 'Group',
          content: Label(text: 'one'),
        );
        final window = Window(width: 300, height: 200, content: group);
        await window.show();
        window.updateLayout();
        final renderer = RecordingDrawingContext();

        window.renderFrame(renderer);

        final title = renderer.commands
            .whereType<DrawTextCommand>()
            .where((command) => command.text == 'Group')
            .single;
        expect(title.text, 'Group');
        // The title starts a little away from the left edge of the frame.
        expect(title.position.x, group.bounds.left + GroupBox.headerMargin);
        // The title is centered on the top edge of the frame, so its own top
        // stands at the top of the control.
        expect(title.position.y, group.bounds.top);
      },
    );

    test('the semantics of the group carry the role and the title', () {
      final group = GroupBox(
        header: 'Group',
        content: Label(text: 'one'),
      );

      final tree = SemanticsTree.fromElement(group);
      final node = tree.nodeFor(group)!;

      expect(node.role, SemanticsRole.group);
      expect(node.name, 'Group');
    });

    test('the group does not take the focus', () {
      final group = GroupBox(header: 'Group');

      expect(group.isFocusable, isFalse);
    });

    test('the theme paints the group box with its own colors', () async {
      final group = GroupBox(
        header: 'Group',
        content: Label(text: 'one'),
      );
      final window = Window(width: 300, height: 200, content: group)
        ..theme = aquaLightTheme;
      await window.show();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final path = renderer.commands.whereType<DrawPathCommand>().single;
      expect(path.paint.color.value, 0xFFC8C8CC);
      expect(path.paint.strokeWidth, 1.0);
    });

    test('the theme gives the frame of the group rounded corners', () async {
      final group = GroupBox(
        header: 'Group',
        content: Label(text: 'one'),
      );
      final window = Window(width: 300, height: 200, content: group)
        ..theme = aquaLightTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final path = renderer.commands.whereType<DrawPathCommand>().single.path;
      final curves = path.commands
          .where((command) => command.type == PathCommandType.quad)
          .toList();
      expect(curves, hasLength(4));
    });
  });
}
