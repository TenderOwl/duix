import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The plates that the list painted with the given color.
List<DrawRoundedRectCommand> _plates(
  RecordingDrawingContext renderer,
  Color color,
) => renderer.commands
    .whereType<DrawRoundedRectCommand>()
    .where((command) => command.paint.color == color)
    .toList();

void main() {
  group('the rows of a list', () {
    test('the plate of a chosen row stands inside the row', () async {
      final model = ListModel<String>(['one', 'two']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list)
        ..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();
      list.selectionModel.select(0);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final row = list.rowBoundsAt(0)!;
      final plates = _plates(renderer, list.resolvedSelectionColor);
      expect(plates, hasLength(1));
      // The plate keeps the margin of the row away from the edges of the
      // list and a gap to the rows around it.
      expect(plates.first.rect.left, row.left + 4);
      expect(plates.first.rect.right, row.right - 4);
      expect(plates.first.rect.top, row.top + 1);
      expect(plates.first.rect.bottom, row.bottom - 1);
      // The corners of the plate are rounded.
      expect(plates.first.radiusX, 6);
      expect(plates.first.radiusY, 6);
    });

    test('the row of a list takes the height of the theme', () async {
      final model = ListModel<String>(['one', 'two']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list)
        ..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();

      expect(list.rowBoundsAt(0)!.height, 28);
      expect(list.rowBoundsAt(1)!.height, 28);
    });

    test('the choice of a list follows the focus of the program', () async {
      final model = ListModel<String>(['one', 'two']);
      final list = ListView<String>(model: model);
      final button = Button(content: Label(text: 'Other'));
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [list, button]),
      )..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();
      list.selectionModel.select(0);

      // The list holds the focus, so the choice takes the accent of the
      // theme.
      list.focus();
      expect(list.isFocused, isTrue);
      expect(list.resolvedSelectionColor, const Color(0x2E3584E4));

      // The focus stands somewhere else, so the choice stands back to a
      // neutral color.
      button.focus();
      expect(list.isFocused, isFalse);
      expect(list.resolvedSelectionColor, const Color(0x14000000));
    });

    test('the text of a chosen row takes the color of the choice', () async {
      final model = ListModel<String>(['one', 'two']);
      final list = ListView<String>(
        model: model,
        itemTemplate: (item) => Label(text: item),
      );
      final window = Window(width: 240, height: 200, content: list)
        ..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();
      list.focus();
      list.selectionModel.select(0);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(list.elementAt(0)!.hasCssClass(ListView.selectedCssClass), isTrue);
      expect(
        list.elementAt(1)!.hasCssClass(ListView.selectedCssClass),
        isFalse,
      );
      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts.first.color, const Color(0xFF3584E4));
      expect(texts.last.color, const Color(0xFF1C1E21));
    });
  });

  group('the rows of a list box', () {
    test('the box draws a line between the rows', () async {
      final model = ListModel<String>(['one', 'two', 'three']);
      final box = ListBox<String>(model: model);
      final window = Window(width: 240, height: 200, content: box)
        ..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final lines = renderer.commands
          .whereType<DrawLineCommand>()
          .where((command) => command.from.y == command.to.y)
          .toList();
      expect(lines, hasLength(2));
      // The line keeps the room of the inset from the edges of the box.
      expect(lines.first.from.x, box.bounds.left + 4 + 12);
      expect(lines.first.to.x, box.bounds.right - 4 - 12);
    });

    test('the box leaves the line away next to a chosen row', () async {
      final model = ListModel<String>(['one', 'two', 'three']);
      final box = ListBox<String>(model: model);
      final window = Window(width: 240, height: 200, content: box)
        ..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();
      box.selectionModel.select(1);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final lines = renderer.commands
          .whereType<DrawLineCommand>()
          .where((command) => command.from.y == command.to.y)
          .toList();
      // The line between the first and the second row and the line between
      // the second and the third row are left away, and only the line
      // between the first and the second row of the box is left.
      expect(lines, hasLength(0));
    });
  });

  group('the rows of a tree', () {
    test('the tree draws a guide under a node that stands open', () async {
      final child = TreeNode<String>('child');
      final root = TreeNode<String>('root', children: [child]);
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree)
        ..theme = tactileLightTheme;
      await window.show();
      window.updateLayout();
      final closed = RecordingDrawingContext();

      window.renderFrame(closed);

      expect(
        closed.commands.whereType<DrawLineCommand>(),
        isEmpty,
        reason: 'A closed node has no guide under it.',
      );

      tree.expand(root);
      window.updateLayout();
      final opened = RecordingDrawingContext();

      window.renderFrame(opened);

      final guides = opened.commands
          .whereType<DrawLineCommand>()
          .where((command) => command.from.x == command.to.x)
          .toList();
      expect(guides, hasLength(1));
      // The guide stands under the marker of the node.
      expect(guides.first.from.x, tree.rowBoundsAt(0)!.left + 4 + 4.5);
      expect(guides.first.from.y, tree.rowBoundsAt(0)!.bottom);
      expect(guides.first.to.y, tree.rowBoundsAt(1)!.bottom);
    });

    test('the marker of the tree turns when the node opens', () async {
      final child = TreeNode<String>('child');
      final root = TreeNode<String>('root', children: [child]);
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      final closed = RecordingDrawingContext();

      window.renderFrame(closed);

      final before = _markerPath(closed);

      tree.expand(root);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      window.updateLayout();
      final opened = RecordingDrawingContext();

      window.renderFrame(opened);

      final after = _markerPath(opened);
      expect(after, isNotNull);
      // The marker turns a quarter of a circle while the node opens.
      expect(after, isNot(before));
    });
  });
}

/// The points of the marker of the tree.
String? _markerPath(RecordingDrawingContext renderer) {
  final paths = renderer.commands.whereType<DrawPathCommand>().toList();
  if (paths.isEmpty) return null;
  return paths.first.path.commands
      .map((command) => '${command.x1},${command.y1}')
      .join(' ');
}
