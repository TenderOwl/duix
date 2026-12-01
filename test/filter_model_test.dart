import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('FilterModel', () {
    test('the filter shows the items that pass the rule', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item.startsWith('t'),
      );

      expect(filter.count, 2);
      expect(filter.itemAt(0), 'two');
      expect(filter.itemAt(1), 'three');
    });

    test('without a rule every item is visible', () {
      final model = ListModel<String>(['one', 'two']);
      final filter = FilterModel<String>(model);

      expect(filter.count, 2);
      expect(filter.items, ['one', 'two']);
    });

    test('the filter tells where the visible item stands in the model', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item != 'one',
      );

      expect(filter.sourceIndexOf(0), 1);
      expect(filter.sourceIndexOf(1), 2);
      expect(filter.filteredIndexOf(1), 0);
      expect(filter.filteredIndexOf(2), 1);
      expect(filter.filteredIndexOf(0), -1);
      expect(filter.isVisible(1), isTrue);
      expect(filter.isVisible(0), isFalse);
    });

    test('an item that comes to the model lands in its place', () {
      final model = ListModel<String>(['one', 'three']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item.startsWith('t'),
      );
      final events = <ItemsChangedEvent>[];
      filter.addItemsChangedListener(events.add);

      model.insert(1, 'two');

      expect(filter.count, 2);
      expect(filter.items, ['two', 'three']);
      // The new item stands between the visible items, so the change is told
      // in the numbers of the visible items.
      expect(events.single.index, 0);
      expect(events.single.added, 1);
      expect(events.single.removed, 0);
    });

    test('an item that leaves the model takes its place with it', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item.startsWith('t'),
      );
      final events = <ItemsChangedEvent>[];
      filter.addItemsChangedListener(events.add);

      model.removeAt(0);

      expect(filter.items, ['two', 'three']);
      // The item that left the model was not visible, so the visible items
      // stayed as they were and nothing is told.
      expect(events, isEmpty);
    });

    test('a visible item that leaves the model is told as gone', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item.startsWith('t'),
      );
      final events = <ItemsChangedEvent>[];
      filter.addItemsChangedListener(events.add);

      model.removeAt(1);

      expect(filter.items, ['three']);
      expect(events.single.index, 0);
      expect(events.single.removed, 1);
      expect(events.single.added, 0);
    });

    test('the rule of the filter can be changed', () {
      final model = ListModel<String>(['one', 'two']);
      final filter = FilterModel<String>(model);
      expect(filter.count, 2);

      filter.filter = (item) => item == 'two';

      expect(filter.count, 1);
      expect(filter.itemAt(0), 'two');
    });

    test('the items that stay visible keep their places', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item != 'two',
      );
      final events = <ItemsChangedEvent>[];
      filter.addItemsChangedListener(events.add);

      filter.filter = (item) => item != 'one';

      expect(filter.items, ['two', 'three']);
      // The item that stayed visible keeps its number, so the change is told
      // as one item gone and one item new.
      expect(events.single.index, 0);
      expect(events.single.removed, 1);
      expect(events.single.added, 1);
    });

    test('the filter tells the items that became visible and hidden', () {
      final model = ListModel<String>(['one', 'two']);
      final filter = FilterModel<String>(model);
      final changed = <String>[];
      filter.addVisibilityChangedHandler(
        (item, visible) => changed.add(visible ? item : 'no $item'),
      );

      filter.filter = (item) => item == 'two';

      // The item that stayed visible is not told.
      expect(changed, ['no one']);
    });

    test('the items that changed are told one by one', () {
      final model = ListModel<String>(['one', 'two']);
      final filter = FilterModel<String>(
        model,
        filter: (item) => item != 'one',
      );
      final changed = <String>[];
      filter.addVisibilityChangedHandler(
        (item, visible) => changed.add(item),
      );

      filter.filter = (item) => item != 'two';

      expect(changed, ['one', 'two']);
    });
  });
}
