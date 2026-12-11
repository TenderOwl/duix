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

  test('the controllers hear the events in the phase they say', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    final calls = <String>[];

    root.addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('capture')),
    );
    child.addController(
      EventController(phase: EventPhase.target)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('target')),
    );
    child.addController(
      EventController(phase: EventPhase.bubble)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('bubble')),
    );

    window.dispatchPointerDown(const Point(1, 1));

    expect(calls, ['capture', 'target', 'bubble']);
  });

  test(
    'the handlers of the element hear the event before its controllers',
    () async {
      final child = Label(text: 'target');
      final root = StackPanel(children: [child]);
      final window = Window(width: 200, height: 100, content: root);
      await window.show();
      final calls = <String>[];

      child.addHandler(UIElement.pointerDown, (_, __) => calls.add('handler'));
      child.addController(
        EventController(phase: EventPhase.target)
          ..addHandler(UIElement.pointerDown, (_, __) => calls.add('target')),
      );
      child.addController(
        EventController(phase: EventPhase.bubble)
          ..addHandler(UIElement.pointerDown, (_, __) => calls.add('bubble')),
      );

      window.dispatchPointerDown(const Point(1, 1));

      expect(calls, ['handler', 'target', 'bubble']);
    },
  );

  test('a controller that took the event stops the propagation', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    final calls = <String>[];

    root.addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, (_, args) {
          calls.add('capture');
          args.handled = true;
        }),
    );
    child.addHandler(UIElement.pointerDown, (_, __) => calls.add('handler'));

    window.dispatchPointerDown(const Point(1, 1));

    expect(calls, ['capture']);
  });

  test('the same controller hears the events of several elements', () async {
    final first = Label(text: 'One');
    final second = Label(text: 'Two');
    final root = StackPanel(children: [first, second]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    final calls = <String>[];

    final controller = EventController(phase: EventPhase.target)
      ..addHandler(UIElement.pointerDown, (_, __) => calls.add('target'));
    first.addController(controller);
    second.addController(controller);

    first.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
    );
    second.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(pointerId: 1, position: const Point(2, 2)),
    );

    expect(calls, ['target', 'target']);
  });

  test('a controller can be taken off the element', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    final calls = <String>[];

    final controller = EventController(phase: EventPhase.target)
      ..addHandler(UIElement.pointerDown, (_, __) => calls.add('target'));
    child.addController(controller);
    child.removeController(controller);

    window.dispatchPointerDown(const Point(1, 1));

    expect(calls, isEmpty);
  });

  test('the controller of the window hears the events of the tree', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    final calls = <String>[];

    window.addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('capture')),
    );
    window.addController(
      EventController(phase: EventPhase.bubble)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('bubble')),
    );
    await window.show();

    window.dispatchPointerDown(const Point(1, 1));

    expect(calls, ['capture', 'bubble']);
  });

  test('the controller of the window follows the new content', () async {
    final window = Window(width: 200, height: 100);
    final calls = <String>[];

    window.addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('capture')),
    );

    final first = Label(text: 'One');
    window.content = first;
    await window.show();
    first.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
    );
    expect(calls, ['capture']);

    // The content changes, so the controller moves to the new content.
    calls.clear();
    final second = Label(text: 'Two');
    window.content = second;
    second.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
    );
    expect(calls, ['capture']);

    // The old content does not call the controller any more.
    calls.clear();
    first.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
    );
    expect(calls, isEmpty);
  });

  test('the controller of the window hears the events of a popup', () async {
    final window = Window(
      width: 200,
      height: 200,
      content: Label(text: 'Base'),
    );
    final calls = <String>[];

    window.addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('capture')),
    );
    await window.show();

    window.overlay.open(
      Label(text: 'Popup'),
      ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
    );
    window.updateLayout();

    window.dispatchPointerDown(_centerOf(window.overlay.popupRect));

    expect(calls, ['capture']);
  });

  test(
    'a direct event does not reach the controllers of the parents',
    () async {
      final child = Label(text: 'target');
      final root = StackPanel(children: [child]);
      final window = Window(width: 200, height: 100, content: root);
      await window.show();
      final calls = <String>[];

      root.addController(
        EventController(phase: EventPhase.target)
          ..addHandler(UIElement.pointerEnter, (_, __) => calls.add('root')),
      );
      window.addController(
        EventController(phase: EventPhase.target)
          ..addHandler(UIElement.pointerEnter, (_, __) => calls.add('window')),
      );
      child.addController(
        EventController(phase: EventPhase.target)
          ..addHandler(UIElement.pointerEnter, (_, __) => calls.add('child')),
      );

      child.raiseEvent(
        UIElement.pointerEnter,
        PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
      );

      expect(calls, ['child']);
    },
  );

  test('a tunnel event comes down the tree only', () async {
    final child = Label(text: 'target');
    final root = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: root);
    await window.show();
    final calls = <String>[];

    root.addController(
      EventController(phase: EventPhase.capture)..addHandler(
        UIElement.previewPointerDown,
        (_, __) => calls.add('capture'),
      ),
    );
    root.addController(
      EventController(phase: EventPhase.bubble)..addHandler(
        UIElement.previewPointerDown,
        (_, __) => calls.add('bubble'),
      ),
    );
    child.addController(
      EventController(phase: EventPhase.target)..addHandler(
        UIElement.previewPointerDown,
        (_, __) => calls.add('target'),
      ),
    );

    window.dispatchPointerDown(const Point(1, 1));

    expect(calls, ['capture']);
  });

  test('the popup takes the click that comes outside of it', () async {
    final window = Window(
      width: 200,
      height: 200,
      content: Label(text: 'Base'),
    );
    final calls = <String>[];

    window.addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('capture')),
    );
    window.addController(
      EventController(phase: EventPhase.bubble)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('bubble')),
    );
    await window.show();

    window.overlay.open(
      Label(text: 'Popup'),
      ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
    );
    window.updateLayout();

    // The click comes outside of the popup, so the popup takes it and the
    // bubble phase does not come.
    window.dispatchPointerDown(const Point(150, 150));

    expect(calls, ['capture']);
    expect(window.overlay.isOpen, isFalse);
  });

  test('a disposed window does not call its controllers', () async {
    final content = Label(text: 'Base');
    final window = Window(width: 200, height: 200, content: content);
    final calls = <String>[];

    window.addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, (_, __) => calls.add('capture')),
    );
    await window.show();

    window.dispose();

    content.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
    );
    window.overlay.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(pointerId: 1, position: const Point(1, 1)),
    );

    expect(calls, isEmpty);
  });

  test('the pointer events tell the state of the modifier keys', () async {
    final label = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: label);
    await window.show();
    PointerEventArgs? down;

    label.addHandler(UIElement.pointerDown, (_, args) => down = args);

    window.dispatchPointerDown(
      const Point(1, 1),
      controlPressed: true,
      shiftPressed: true,
    );

    expect(down, isNotNull);
    expect(down!.controlPressed, isTrue);
    expect(down!.shiftPressed, isTrue);
    expect(down!.primaryShortcutPressed, isTrue);
    expect(down!.altPressed, isFalse);
    expect(down!.metaPressed, isFalse);
  });
}

/// The middle of a rectangle.
Point _centerOf(Rect bounds) =>
    Point(bounds.left + bounds.width / 2, bounds.top + bounds.height / 2);
