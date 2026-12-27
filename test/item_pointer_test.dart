import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The place of the second row of a list of three items.
const _secondRow = Point(10, 25);

void main() {
  test('the press chooses the row and the release tells the click', () {
    final model = ListModel<String>(['one', 'two', 'three']);
    final clicked = <String>[];
    final list = ListView<String>(model: model, onItemClicked: clicked.add);
    final window = Window(width: 240, height: 200, content: list);
    window.updateLayout();

    window.dispatchPointerDown(_secondRow);

    // The press chooses the row, and the click is not told yet.
    expect(list.selectedItem, 'two');
    expect(clicked, isEmpty);

    window.dispatchPointerUp(_secondRow);

    expect(clicked, ['two']);
  });

  test('the release outside the list tells nothing', () {
    final model = ListModel<String>(['one', 'two', 'three']);
    final clicked = <String>[];
    final list = ListView<String>(model: model, onItemClicked: clicked.add);
    final window = Window(width: 240, height: 200, content: list);
    window.updateLayout();

    window.dispatchPointerDown(_secondRow);
    window.dispatchPointerUp(Point(10, 190));

    expect(clicked, isEmpty);
  });

  test('the row under the pointer stands out', () async {
    final model = ListModel<String>(['one', 'two', 'three']);
    final list = ListView<String>(model: model);
    final window = Window(width: 240, height: 200, content: list);
    await window.show();
    window.updateLayout();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    // The pointer is not over the list, so no row stands out.
    expect(_hoverRects(renderer, list), isEmpty);

    window.dispatchPointerMove(_secondRow);

    final hovered = RecordingDrawingContext();
    window.renderFrame(hovered);

    expect(_hoverRects(hovered, list), hasLength(1));
  });

  test('the press on a button in a row does not choose the row', () {
    final model = ListModel<String>(['one', 'two', 'three']);
    final pressed = <String>[];
    final list = ListView<String>(
      model: model,
      itemTemplate: (item) => Button(
        content: Label(text: item),
        onClick: () => pressed.add(item),
      ),
    );
    final window = Window(width: 240, height: 200, content: list);
    window.updateLayout();

    final button = list.elementAt(1)!;
    final place = Point(
      button.bounds.left + 4,
      button.bounds.top + button.bounds.height / 2,
    );
    window.dispatchPointerDown(place);
    window.dispatchPointerUp(place);

    // The press belongs to the button of the row, so the row is not chosen.
    expect(list.selectedItem, isNull);
    expect(pressed, ['two']);
  });

  test('the press on a text box in a row does not choose the row', () {
    final model = ListModel<String>(['one', 'two', 'three']);
    final list = ListView<String>(
      model: model,
      itemTemplate: (item) => TextBox(text: item),
    );
    final window = Window(width: 240, height: 200, content: list);
    window.updateLayout();

    final field = list.elementAt(1)!;
    final place = Point(
      field.bounds.left + 4,
      field.bounds.top + field.bounds.height / 2,
    );
    window.dispatchPointerDown(place);
    window.dispatchPointerUp(place);

    // The press belongs to the field of the row, so the row is not chosen.
    expect(list.selectedItem, isNull);
  });

  test('the tree tells the click of the node under the pointer', () {
    final root = TreeNode<String>('root');
    final clicked = <String>[];
    final tree = TreeView<String>(
      nodes: [root],
      onItemClicked: (node) => clicked.add(node.value),
    );
    final window = Window(width: 240, height: 200, content: tree);
    window.updateLayout();

    final row = tree.elementAt(0)!;
    final place = Point(row.bounds.right - 4, row.bounds.top + 4);
    window.dispatchPointerDown(place);

    expect(tree.selectedNode, same(root));
    expect(clicked, isEmpty);

    window.dispatchPointerUp(place);

    expect(clicked, ['root']);
  });
}

/// The plates that the list painted with the color of the row under the
/// pointer.
List<DrawRoundedRectCommand> _hoverRects(
  RecordingDrawingContext renderer,
  ListView<String> list,
) => renderer.commands
    .whereType<DrawRoundedRectCommand>()
    .where((command) => command.paint.color == list.resolvedHoverColor)
    .toList();
