import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('events tunnel and bubble through the retained tree', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    final calls = <String>[];

    root.addHandler(
      UIElement.previewPointerDown,
      (_, __) => calls.add('root preview'),
    );
    child.addHandler(
      UIElement.previewPointerDown,
      (_, __) => calls.add('child preview'),
    );
    child.addHandler(
      UIElement.pointerDown,
      (_, __) => calls.add('child bubble'),
    );
    root.addHandler(UIElement.pointerDown, (_, __) => calls.add('root bubble'));

    window.dispatchPointerDown(const Point(1, 1));

    expect(calls, [
      'root preview',
      'child preview',
      'child bubble',
      'root bubble',
    ]);
  });

  test('handled event stops bubbling', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    var rootCalled = false;

    child.addHandler(UIElement.pointerDown, (_, args) => args.handled = true);
    root.addHandler(UIElement.pointerDown, (_, __) => rootCalled = true);

    window.dispatchPointerDown(const Point(1, 1));

    expect(rootCalled, isFalse);
  });

  test('a direct event goes to the element alone', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    final calls = <String>[];

    child.addHandler(UIElement.pointerEnter, (_, __) => calls.add('child'));
    root.addHandler(UIElement.pointerEnter, (_, __) => calls.add('root'));

    child.raiseEvent(
      UIElement.pointerEnter,
      PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
    );

    expect(calls, ['child']);
  });

  test('the pointer tells the controls that it came over them', () async {
    final first = Label(text: 'One');
    final second = Label(text: 'Two');
    final window = Window(
      width: 200,
      height: 100,
      content: StackPanel(children: [first, second]),
    );
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    first.addHandler(
      UIElement.pointerEnter,
      (_, __) => calls.add('first enter'),
    );
    first.addHandler(
      UIElement.pointerLeave,
      (_, __) => calls.add('first leave'),
    );
    second.addHandler(
      UIElement.pointerEnter,
      (_, __) => calls.add('second enter'),
    );
    second.addHandler(
      UIElement.pointerLeave,
      (_, __) => calls.add('second leave'),
    );

    // The pointer comes over the first label and stays there.
    window.dispatchPointerMove(_centerOf(first.bounds));
    window.dispatchPointerMove(_centerOf(first.bounds));
    expect(calls, ['first enter']);
    expect(first.isPointerOver, isTrue);

    // The pointer comes over the second label, so it left the first one.
    window.dispatchPointerMove(_centerOf(second.bounds));
    expect(calls, ['first enter', 'first leave', 'second enter']);
    expect(first.isPointerOver, isFalse);
    expect(second.isPointerOver, isTrue);

    // The pointer leaves the window, so it left the second label.
    window.dispatchPointerMove(const Point(500, 500));
    expect(calls, [
      'first enter',
      'first leave',
      'second enter',
      'second leave',
    ]);
    expect(second.isPointerOver, isFalse);
  });
}

/// The middle of a rectangle.
Point _centerOf(Rect bounds) =>
    Point(bounds.left + bounds.width / 2, bounds.top + bounds.height / 2);
