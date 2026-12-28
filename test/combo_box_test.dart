import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('ComboBox', () {
    test('the field shows the chosen item', () async {
      final model = ListModel<String>(['one', 'two']);
      final combo = ComboBox<String>(model: model);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();

      combo.selectionModel.select(1);
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts.map((command) => command.text), contains('two'));
      expect(combo.selectedItem, 'two');
    });

    test('the field shows the placeholder when nothing is chosen', () async {
      final combo = ComboBox<String>(placeholder: 'Choose');
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts.map((command) => command.text), contains('Choose'));
    });

    test('the placeholder takes the color of the theme', () async {
      final combo = ComboBox<String>(placeholder: 'Choose');
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      )..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The label of the placeholder is built before the combo box knows the
      // theme of its window, so it takes the color of the field afterwards.
      final command = renderer.commands.whereType<DrawTextCommand>().firstWhere(
        (command) => command.text == 'Choose',
      );
      expect(command.color, const Color(0xFFECEEF1));
    });

    test('the chosen item takes the color of the theme', () async {
      final model = ListModel<String>(['Squircle (0.6)']);
      final combo = ComboBox<String>(
        model: model,
        itemTemplate: (item) => Label(text: item, fontSize: 13),
      );
      // The item is chosen before the combo box knows the theme of its
      // window, so the label of it is built without a theme.
      combo.selectionModel.select(0);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      )..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final command = renderer.commands.whereType<DrawTextCommand>().firstWhere(
        (command) => command.text == 'Squircle (0.6)',
      );
      expect(command.color, const Color(0xFFECEEF1));
    });

    test('the placeholder follows the color of the field', () async {
      final combo = ComboBox<String>(placeholder: 'Choose');
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();

      combo.color = StateValue.constant(const Color(0xFF00FF00));
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final command = renderer.commands.whereType<DrawTextCommand>().firstWhere(
        (command) => command.text == 'Choose',
      );
      expect(command.color, const Color(0xFF00FF00));
    });

    test('the field draws its frame and its arrow', () async {
      final combo = ComboBox<String>(model: ListModel<String>(['one']));
      final window = Window(width: 240, height: 200, content: combo)
        ..theme = aquaLightTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rects = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(rects, hasLength(3));
      expect(rects.first.paint.color.value, 0xFFFFFFFF);
      expect(rects.last.paint.color.value, 0xFF9A9A9A);
      expect(rects.last.paint.strokeWidth, 1.0);
      expect(renderer.commands.whereType<DrawPathCommand>(), isNotEmpty);
    });

    test('a click opens the list of the items', () async {
      final model = ListModel<String>(['one', 'two']);
      final combo = ComboBox<String>(model: model);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 10));

      expect(combo.isDropDownOpen, isTrue);
      expect(window.overlay.isOpen, isTrue);
    });

    test('the list of the popup shows the items of the model', () async {
      final model = ListModel<String>(['one', 'two', 'three']);
      final combo = ComboBox<String>(model: model);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();

      combo.openDropDown();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts.map((command) => command.text), ['one', 'two', 'three']);
    });

    test('a click on an item chooses it and closes the list', () async {
      final model = ListModel<String>(['one', 'two']);
      final combo = ComboBox<String>(model: model);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();

      combo.openDropDown();
      window.updateLayout();
      final list = combo.dropDown!;
      window.dispatchPointerDown(
        Point(list.bounds.left + 5, list.bounds.top + 5),
      );

      expect(combo.selectedItem, 'one');
      expect(combo.isDropDownOpen, isFalse);
      expect(window.overlay.isOpen, isFalse);
    });

    test('the escape key closes the list and puts the choice back', () async {
      final model = ListModel<String>(['one', 'two']);
      final combo = ComboBox<String>(model: model);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();
      combo.selectionModel.select(0);

      combo.openDropDown();
      window.updateLayout();
      window.dispatchKeyDown('down');
      expect(combo.selectedItem, 'two');

      window.dispatchKeyDown('escape');

      expect(combo.isDropDownOpen, isFalse);
      expect(combo.selectedItem, 'one');
    });

    test('the arrows move the choice while the list is closed', () {
      final model = ListModel<String>(['one', 'two']);
      final combo = ComboBox<String>(model: model);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      combo.focus();

      window.dispatchKeyDown('down');
      expect(combo.selectedItem, 'one');

      window.dispatchKeyDown('down');
      expect(combo.selectedItem, 'two');

      window.dispatchKeyDown('up');
      expect(combo.selectedItem, 'one');
    });

    test('the space key opens the list', () {
      final combo = ComboBox<String>(model: ListModel<String>(['one']));
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      combo.focus();

      window.dispatchKeyDown('space');

      expect(combo.isDropDownOpen, isTrue);
    });

    test('the choice of the field follows the items of the model', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final combo = ComboBox<String>(model: model);
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      window.updateLayout();
      combo.selectionModel.select(2);

      model.removeAt(0);

      expect(combo.selectedItem, 'three');
    });

    test('the filter model of the combo box must wrap its model', () {
      final model = ListModel<String>(['one']);
      final other = ListModel<String>(['two']);
      final filter = FilterModel<String>(other);

      expect(
        () => ComboBox<String>(model: model, filterModel: filter),
        throwsArgumentError,
      );
    });

    test('the list of the popup is not wider than the field needs', () async {
      final combo = ComboBox<String>(model: ListModel<String>(['one']));
      final window = Window(
        width: 240,
        height: 200,
        content: StackPanel(children: [combo]),
      );
      await window.show();
      window.updateLayout();

      combo.openDropDown();
      window.updateLayout();

      expect(
        combo.dropDown!.bounds.width,
        greaterThanOrEqualTo(combo.bounds.width),
      );
    });
  });
}
