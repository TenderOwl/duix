import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the click gesture recognizes a click', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      ClickGesture()..addGestureListener((args) => calls.add(args.phase.name)),
    );

    window.dispatchPointerDown(_centerOf(target.bounds));
    window.dispatchPointerUp(_centerOf(target.bounds));

    expect(calls, ['begin', 'end']);
  });

  test('the click gesture does not recognize a drag', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      ClickGesture()..addGestureListener((args) => calls.add(args.phase.name)),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    window.dispatchPointerMove(Point(start.x + 30, start.y));
    window.dispatchPointerUp(Point(start.x + 30, start.y));

    expect(calls, ['cancel']);
  });

  test('the drag gesture begins after the threshold', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];
    final deltas = <Point>[];

    target.addController(
      DragGesture()..addGestureListener((args) {
        calls.add(args.phase.name);
        if (args.phase == GesturePhase.update) deltas.add(args.delta);
      }),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    // The pointer went a little, but not far enough.
    window.dispatchPointerMove(Point(start.x + 2, start.y));
    expect(calls, isEmpty);

    window.dispatchPointerMove(Point(start.x + 10, start.y));
    expect(calls, ['begin']);

    window.dispatchPointerMove(Point(start.x + 20, start.y));
    expect(calls, ['begin', 'update']);
    expect(deltas, [const Point(10, 0)]);

    window.dispatchPointerUp(Point(start.x + 20, start.y));
    expect(calls, ['begin', 'update', 'end']);
  });

  test('the gestures of a group compete for the pointer', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final group = GestureGroup();
    final clickCalls = <String>[];
    final dragCalls = <String>[];

    target.addController(
      ClickGesture(group: group)
        ..addGestureListener((args) => clickCalls.add(args.phase.name)),
    );
    target.addController(
      DragGesture(group: group)
        ..addGestureListener((args) => dragCalls.add(args.phase.name)),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    window.dispatchPointerMove(Point(start.x + 10, start.y));

    // The drag took the sequence, so the click was denied it.
    expect(dragCalls, ['begin']);
    expect(clickCalls, ['cancel']);
    expect(group.claimedGesture, isNotNull);
  });

  test('the gesture does not begin on the press of a child', () async {
    final child = Label(text: 'child');
    final parent = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: parent);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    parent.addController(
      ClickGesture()..addGestureListener((args) => calls.add(args.phase.name)),
    );

    window.dispatchPointerDown(_centerOf(child.bounds));

    expect(calls, isEmpty);
  });

  test('the gesture does not begin on a disabled element', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      ClickGesture()..addGestureListener((args) => calls.add(args.phase.name)),
    );
    target.isEnabled = false;

    window.dispatchPointerDown(_centerOf(target.bounds));

    expect(calls, isEmpty);
  });

  test('the gesture counts the clicks', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final counts = <int>[];

    target.addController(
      ClickGesture()..addGestureListener((args) {
        if (args.phase == GesturePhase.end) counts.add(args.pressCount);
      }),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    window.dispatchPointerUp(start);
    window.dispatchPointerDown(start);
    window.dispatchPointerUp(start);

    expect(counts, [1, 2]);
  });

  test('the gesture does not see the pointer that left the element', () async {
    final target = Label(text: 'target');
    final other = Label(text: 'other');
    final window = Window(
      width: 200,
      height: 100,
      content: StackPanel(children: [target, other]),
    );
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      DragGesture()..addGestureListener((args) => calls.add(args.phase.name)),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    // The pointer left the element before the gesture took the sequence, so
    // the gesture did not see it.
    window.dispatchPointerMove(_centerOf(other.bounds));
    window.dispatchPointerUp(_centerOf(other.bounds));
    expect(calls, isEmpty);

    // The next press tells the gesture that the sequence is over.
    window.dispatchPointerDown(start);
    expect(calls, ['cancel']);
  });

  test('the swipe gesture needs a fast pointer', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      SwipeGesture()..addGestureListener((args) => calls.add(args.phase.name)),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    // The pointer went far, but slowly.
    window.dispatchPointerMove(Point(start.x + 60, start.y));
    expect(calls, isEmpty);

    window.dispatchPointerUp(Point(start.x + 60, start.y));
    expect(calls, ['cancel']);
  });

  test('the swipe gesture recognizes a fast pointer', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      SwipeGesture()..addGestureListener((args) => calls.add(args.phase.name)),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    window.dispatchPointerMove(Point(start.x + 60, start.y));

    expect(calls, ['begin']);

    window.dispatchPointerUp(Point(start.x + 60, start.y));
    expect(calls, ['begin', 'end']);
  });
}

/// The middle of a rectangle.
Point _centerOf(Rect bounds) =>
    Point(bounds.left + bounds.width / 2, bounds.top + bounds.height / 2);
