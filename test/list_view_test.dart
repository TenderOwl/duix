import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('ListView', () {
    test('the list shows the items of the model', () async {
      final model = ListModel<String>(['one', 'two', 'three']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts.map((command) => command.text), ['one', 'two', 'three']);
    });

    test('the list shows the items of the filter model', () async {
      final model = ListModel<String>(['one', 'two', 'three']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item.startsWith('t'),
      );
      final list = ListView<String>(model: model, filterModel: filter);
      final window = Window(width: 240, height: 200, content: list);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts.map((command) => command.text), ['two', 'three']);
    });

    test('a click chooses the item under the pointer', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 25));

      expect(list.selectionModel.selectedIndex, 1);
      expect(list.selectedItem, 'two');
    });

    test('the arrows move the choice', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list);
      list.focus();

      window.dispatchKeyDown('down');
      expect(list.selectionModel.selectedIndex, 0);

      window.dispatchKeyDown('down');
      expect(list.selectionModel.selectedIndex, 1);

      window.dispatchKeyDown('up');
      expect(list.selectionModel.selectedIndex, 0);

      window.dispatchKeyDown('end');
      expect(list.selectionModel.selectedIndex, 2);

      window.dispatchKeyDown('home');
      expect(list.selectionModel.selectedIndex, 0);
    });

    test('Space activates the chosen item', () {
      final model = ListModel<String>(['one', 'two']);
      final activated = <String>[];
      final list = ListView<String>(
        model: model,
        onItemActivated: activated.add,
      );
      final window = Window(width: 240, height: 200, content: list);
      list.focus();
      window.dispatchKeyDown('down');

      window.dispatchKeyDown('space');

      expect(activated, ['one']);
    });

    test('the choice moves with the items of the model', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();
      list.selectionModel.select(2);

      model.removeAt(0);

      expect(list.selectionModel.selectedIndex, 1);
      expect(list.selectedItem, 'three');
    });

    test('the chosen item that leaves the model leaves the choice', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();
      list.selectionModel.select(1);

      model.removeAt(1);

      expect(list.selectionModel.selectedIndexes, isEmpty);
      expect(list.selectedItem, isNull);
    });

    test('the list follows the model when the items change', () async {
      final model = ListModel<String>(['one']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list);
      await window.show();
      window.updateLayout();

      model.add('two');
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts.map((command) => command.text), ['one', 'two']);
    });

    test('the chosen items are marked with the color of the theme', () async {
      final model = ListModel<String>(['one', 'two']);
      final list = ListView<String>(model: model);
      final window = Window(width: 240, height: 200, content: list)
        ..theme = aquaLightTheme;
      await window.show();
      window.updateLayout();
      list.selectionModel.select(0);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The list does not hold the focus, so the choice stands back to a
      // neutral color and the plate of it is rounded.
      final plates = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(
        plates.map((command) => command.paint.color.value),
        contains(0x14000000),
      );
      expect(plates.any((command) => command.radiusX > 0), isTrue);
    });

    test('the semantics of the list carry the role of a list', () {
      final model = ListModel<String>(['one']);
      final list = ListView<String>(model: model);

      final tree = SemanticsTree.fromElement(list);
      final node = tree.nodeFor(list)!;

      expect(node.role, SemanticsRole.list);
      expect(node.value, '0 of 1');
    });

    test('the filter model of the list must wrap the model of the list', () {
      final model = ListModel<String>(['one']);
      final other = ListModel<String>(['two']);
      final filter = FilterModel<String>(other);

      expect(
        () => ListView<String>(model: model, filterModel: filter),
        throwsArgumentError,
      );
    });
  });

  group('ListBox', () {
    test('the box draws its frame and its background', () async {
      final model = ListModel<String>(['one']);
      final box = ListBox<String>(model: model);
      final window = Window(width: 240, height: 200, content: box)
        ..theme = aquaLightTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rects = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      // The background of the box, the shine on it and the line around it.
      expect(rects, hasLength(3));
      expect(rects.first.paint.color.value, 0xFFFFFFFF);
      expect(rects.last.paint.color.value, 0xFFC8C8CC);
      expect(rects.last.paint.strokeWidth, 1.0);
    });

    test('the items of the box stand inside its frame', () async {
      final model = ListModel<String>(['one']);
      final box = ListBox<String>(model: model);
      final window = Window(width: 240, height: 200, content: box);
      await window.show();
      window.updateLayout();

      // The content of the row stands in the middle of the row, and the row
      // keeps the room of the plate of it.
      expect(
        box.elementAt(0)!.bounds.top,
        box.bounds.top + 1 + ListBox.innerGap + 1,
      );
    });
  });
}
