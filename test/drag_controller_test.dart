import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the drag begins on the press and ends on the release', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      DragController()..addDragListener((args) => calls.add(args.phase.name)),
    );

    window.dispatchPointerDown(_centerOf(target.bounds));
    window.dispatchPointerMove(const Point(20, 20));
    window.dispatchPointerUp(const Point(20, 20));

    expect(calls, ['begin', 'update', 'end']);
  });

  test('the drag takes the pointer and gives it back', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();

    target.addController(DragController());

    window.dispatchPointerDown(_centerOf(target.bounds));
    expect(target.hasPointerCapture, isTrue);

    window.dispatchPointerUp(_centerOf(target.bounds));
    expect(target.hasPointerCapture, isFalse);
  });

  test('the drag follows the pointer that left the element', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      DragController()..addDragListener((args) => calls.add(args.phase.name)),
    );

    window.dispatchPointerDown(_centerOf(target.bounds));
    // The pointer went far away from the element, but the element holds the
    // pointer, so the drag goes on.
    window.dispatchPointerMove(const Point(500, 500));
    window.dispatchPointerUp(const Point(500, 500));

    expect(calls, ['begin', 'update', 'end']);
  });

  test('the press on a child does not start the drag', () async {
    final child = Label(text: 'child');
    final parent = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: parent);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    parent.addController(
      DragController()..addDragListener((args) => calls.add(args.phase.name)),
    );

    window.dispatchPointerDown(_centerOf(child.bounds));

    expect(calls, isEmpty);
  });

  test('a disabled element does not drag', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      DragController()..addDragListener((args) => calls.add(args.phase.name)),
    );
    target.isEnabled = false;

    window.dispatchPointerDown(_centerOf(target.bounds));

    expect(calls, isEmpty);
    expect(target.hasPointerCapture, isFalse);
  });

  test('the drag can be cancelled', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    final controller = DragController()
      ..addDragListener((args) => calls.add(args.phase.name));
    target.addController(controller);

    window.dispatchPointerDown(_centerOf(target.bounds));
    controller.cancel();

    expect(calls, ['begin', 'cancel']);
    expect(target.hasPointerCapture, isFalse);
    expect(controller.isDragging, isFalse);
  });

  test('the element that leaves the tree gives the pointer back', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    final controller = DragController()
      ..addDragListener((args) => calls.add(args.phase.name));
    target.addController(controller);

    window.dispatchPointerDown(_centerOf(target.bounds));
    expect(target.hasPointerCapture, isTrue);

    // The element leaves the tree, so the drag is over and the pointer goes
    // back to the tree.
    window.content = Label(text: 'other');
    expect(calls, ['begin', 'cancel']);
    expect(target.hasPointerCapture, isFalse);

    window.dispatchPointerMove(const Point(50, 50));
    expect(calls, ['begin', 'cancel']);
  });

  test('the drag tells the way the pointer went', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final deltas = <Point>[];
    final totals = <Point>[];

    target.addController(
      DragController()..addDragListener((args) {
        if (args.phase != DragPhase.update) return;
        deltas.add(args.delta);
        totals.add(args.totalDelta);
      }),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerDown(start);
    window.dispatchPointerMove(Point(start.x + 10, start.y));
    window.dispatchPointerMove(Point(start.x + 25, start.y + 5));

    expect(deltas, [const Point(10, 0), const Point(15, 5)]);
    expect(totals, [const Point(10, 0), const Point(25, 5)]);
  });
}

/// The middle of a rectangle.
Point _centerOf(Rect bounds) =>
    Point(bounds.left + bounds.width / 2, bounds.top + bounds.height / 2);
