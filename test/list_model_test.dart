import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('ListModel', () {
    test('the model holds the items and gives them by the index', () {
      final model = ListModel<String>(['one', 'two']);

      expect(model.count, 2);
      expect(model.itemAt(0), 'one');
      expect(model.itemAt(1), 'two');
      expect(model.items, ['one', 'two']);
    });

    test('the items of the model cannot be changed through the list', () {
      final model = ListModel<String>(['one']);

      expect(() => model.items.add('two'), throwsUnsupportedError);
    });

    test('adding an item tells where it was added', () {
      final model = ListModel<String>(['one']);
      final events = <ItemsChangedEvent>[];
      model.addItemsChangedListener(events.add);

      model.add('two');

      expect(events, hasLength(1));
      expect(events.first.index, 1);
      expect(events.first.added, 1);
      expect(events.first.removed, 0);
      expect(model.count, 2);
    });

    test('inserting an item tells where it was put', () {
      final model = ListModel<String>(['one', 'three']);
      final events = <ItemsChangedEvent>[];
      model.addItemsChangedListener(events.add);

      model.insert(1, 'two');

      expect(events.first.index, 1);
      expect(events.first.added, 1);
      expect(model.items, ['one', 'two', 'three']);
    });

    test('taking an item out tells where it was gone', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final events = <ItemsChangedEvent>[];
      model.addItemsChangedListener(events.add);

      final taken = model.removeAt(1);

      expect(taken, 'two');
      expect(events.first.index, 1);
      expect(events.first.removed, 1);
      expect(model.items, ['one', 'three']);
    });

    test('replacing an item tells that one is gone and one is new', () {
      final model = ListModel<String>(['one']);
      final events = <ItemsChangedEvent>[];
      model.addItemsChangedListener(events.add);

      model.replace(0, 'two');

      expect(events.first.index, 0);
      expect(events.first.removed, 1);
      expect(events.first.added, 1);
      expect(model.itemAt(0), 'two');
    });

    test('clearing the model tells that every item is gone', () {
      final model = ListModel<String>(['one', 'two']);
      final events = <ItemsChangedEvent>[];
      model.addItemsChangedListener(events.add);

      model.clear();

      expect(events.first.index, 0);
      expect(events.first.removed, 2);
      expect(model.count, 0);
    });

    test('the content of an item can change without the item leaving', () {
      final model = ListModel<String>(['one']);
      final events = <ItemsChangedEvent>[];
      final itemEvents = <int>[];
      model.addItemsChangedListener(events.add);
      model.addItemChangedListener((index, item) => itemEvents.add(index));

      model.notifyItemChanged(0);

      expect(events, isEmpty);
      expect(itemEvents, [0]);
    });

    test('an item that is not there is an error', () {
      final model = ListModel<String>(['one']);

      expect(() => model.itemAt(5), throwsRangeError);
      expect(() => model.removeAt(5), throwsRangeError);
    });

    test('the model tells the items that come into it', () {
      final model = ListModel<String>(['one']);
      final inserted = <String>[];
      model.addItemInsertedHandler((index, item) => inserted.add(item));

      model.add('two');
      model.insert(0, 'zero');

      expect(inserted, ['two', 'zero']);
    });

    test('the model tells the items that leave it', () {
      final model = ListModel<String>(['one', 'two', 'three']);
      final removed = <String>[];
      model.addItemRemovedHandler((index, item) => removed.add(item));

      model.removeAt(1);

      expect(removed, ['two']);
    });

    test('the model tells the items that are replaced', () {
      final model = ListModel<String>(['one']);
      final inserted = <String>[];
      final removed = <String>[];
      model.addItemInsertedHandler((index, item) => inserted.add(item));
      model.addItemRemovedHandler((index, item) => removed.add(item));

      model.replace(0, 'two');

      expect(removed, ['one']);
      expect(inserted, ['two']);
    });

    test('the model tells every item that leaves it at once', () {
      final model = ListModel<String>(['one', 'two']);
      final removed = <String>[];
      model.addItemRemovedHandler((index, item) => removed.add(item));

      model.clear();

      expect(removed, ['two', 'one']);
    });

    test('the handler of a signal can be taken away', () {
      final model = ListModel<String>(['one']);
      final inserted = <String>[];
      void handler(int index, String item) => inserted.add(item);
      model.addItemInsertedHandler(handler);

      model.removeItemInsertedHandler(handler);
      model.add('two');

      expect(inserted, isEmpty);
    });
  });
}
