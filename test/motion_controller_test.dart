import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the controller tells when the pointer comes and goes', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    target.addController(
      MotionController()
        ..addMotionListener((args) => calls.add(args.phase.name)),
    );

    window.dispatchPointerMove(_centerOf(target.bounds));
    expect(calls, ['enter', 'motion']);

    // The pointer went away from the window, so it left the element.
    window.dispatchPointerMove(const Point(500, 500));
    expect(calls, ['enter', 'motion', 'leave']);
  });

  test('the controller tells how the pointer goes', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final deltas = <Point>[];

    target.addController(
      MotionController()..addMotionListener((args) {
        if (args.phase == MotionPhase.motion) deltas.add(args.delta);
      }),
    );

    final start = _centerOf(target.bounds);
    window.dispatchPointerMove(start);
    window.dispatchPointerMove(Point(start.x + 10, start.y + 5));
    window.dispatchPointerMove(Point(start.x + 25, start.y + 5));

    // The first movement stands still: the pointer came over the element and
    // did not go yet.
    expect(deltas, [const Point(0, 0), const Point(10, 5), const Point(15, 0)]);
  });

  test(
    'the controller of a container hears the pointer over its children',
    () async {
      final child = Label(text: 'child');
      final parent = StackPanel(children: [child]);
      final window = Window(width: 200, height: 100, content: parent);
      await window.show();
      window.updateLayout();
      final calls = <String>[];

      parent.addController(
        MotionController()
          ..addMotionListener((args) => calls.add(args.phase.name)),
      );

      window.dispatchPointerMove(_centerOf(child.bounds));

      expect(calls, ['enter', 'motion']);
    },
  );

  test('the pointer tells a panel that it came over it', () async {
    final child = Label(text: 'child');
    final parent = StackPanel(children: [child]);
    final window = Window(width: 200, height: 100, content: parent);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    parent.addHandler(UIElement.pointerEnter, (_, __) => calls.add('enter'));
    parent.addHandler(UIElement.pointerLeave, (_, __) => calls.add('leave'));

    window.dispatchPointerMove(_centerOf(child.bounds));
    expect(calls, ['enter']);

    window.dispatchPointerMove(const Point(500, 500));
    expect(calls, ['enter', 'leave']);
  });

  test('the controller does not hear the pointer of another tree', () async {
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

    first.addController(
      MotionController()
        ..addMotionListener((args) => calls.add(args.phase.name)),
    );

    window.dispatchPointerMove(_centerOf(second.bounds));

    expect(calls, isEmpty);
  });

  test(
    'the pointer that stays inside the element does not enter it again',
    () async {
      final first = Label(text: 'One');
      final second = Label(text: 'Two');
      final parent = StackPanel(children: [first, second]);
      final window = Window(width: 200, height: 100, content: parent);
      await window.show();
      window.updateLayout();
      final calls = <String>[];

      parent.addController(
        MotionController()
          ..addMotionListener((args) => calls.add(args.phase.name)),
      );

      window.dispatchPointerMove(_centerOf(first.bounds));
      window.dispatchPointerMove(_centerOf(second.bounds));

      // The parent was under the pointer all the time, so it entered only once.
      expect(calls, ['enter', 'motion', 'motion']);
    },
  );

  test('a controller hears the events in its own phase', () {
    final controller = EventController(phase: EventPhase.bubble);

    expect(controller.phaseOf(UIElement.pointerDown), EventPhase.bubble);
    expect(controller.phaseOf(UIElement.pointerMove), EventPhase.bubble);
  });

  test('the controller of the movement refuses another phase', () {
    final controller = MotionController();

    expect(() => controller.phase = EventPhase.bubble, throwsUnsupportedError);
  });

  test('the controller knows that the pointer is over the element', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();

    final controller = MotionController();
    target.addController(controller);

    expect(controller.isPointerOver, isFalse);

    window.dispatchPointerMove(_centerOf(target.bounds));
    expect(controller.isPointerOver, isTrue);

    window.dispatchPointerMove(const Point(500, 500));
    expect(controller.isPointerOver, isFalse);
  });

  test('the listener can be taken off the movement', () async {
    final target = Label(text: 'target');
    final window = Window(width: 200, height: 100, content: target);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    void listener(MotionEventArgs args) => calls.add(args.phase.name);

    final controller = MotionController()..addMotionListener(listener);
    target.addController(controller);

    window.dispatchPointerMove(_centerOf(target.bounds));
    expect(calls, ['enter', 'motion']);

    controller.removeMotionListener(listener);
    window.dispatchPointerMove(const Point(500, 500));
    expect(calls, ['enter', 'motion']);
  });

  test('the pointer does not come over a disabled element', () async {
    final child = Label(text: 'child');
    final parent = StackPanel(children: [child])..isEnabled = false;
    final window = Window(width: 200, height: 100, content: parent);
    await window.show();
    window.updateLayout();
    final calls = <String>[];

    parent.addHandler(UIElement.pointerEnter, (_, __) => calls.add('parent'));
    child.addHandler(UIElement.pointerEnter, (_, __) => calls.add('child'));

    window.dispatchPointerMove(_centerOf(child.bounds));

    // The disabled element does not let the pointer through to its children.
    expect(calls, isEmpty);
  });
}

/// The middle of a rectangle.
Point _centerOf(Rect bounds) =>
    Point(bounds.left + bounds.width / 2, bounds.top + bounds.height / 2);
