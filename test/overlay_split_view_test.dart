import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('OverlaySplitView', () {
    test(
      'the overlay stands at the end and the content takes the rest',
      () async {
        final content = Label(text: 'content');
        final overlay = Label(text: 'overlay');
        final split = OverlaySplitView(content: content, overlay: overlay);
        final window = Window(width: 1000, height: 400, content: split);
        await window.show();
        window.updateLayout();

        expect(content.bounds.left, closeTo(0, 0.001));
        expect(content.bounds.width, closeTo(680, 0.001));
        expect(overlay.bounds.left, closeTo(680, 0.001));
        expect(overlay.bounds.width, closeTo(320, 0.001));
        expect(overlay.bounds.right, closeTo(1000, 0.001));
      },
    );

    test(
      'the overlay stands at the left edge in a right to left tree',
      () async {
        final content = Label(text: 'content');
        final overlay = Label(text: 'overlay');
        final split = OverlaySplitView(content: content, overlay: overlay)
          ..flowDirection = FlowDirection.rightToLeft;
        final window = Window(width: 1000, height: 400, content: split);
        await window.show();
        window.updateLayout();

        expect(overlay.bounds.left, closeTo(0, 0.001));
        expect(overlay.bounds.width, closeTo(320, 0.001));
        expect(content.bounds.right, closeTo(1000, 0.001));
        expect(content.bounds.width, closeTo(680, 0.001));
      },
    );

    test('the border between the parts can be dragged', () async {
      final content = Label(text: 'content');
      final overlay = Label(text: 'overlay');
      final split = OverlaySplitView(content: content, overlay: overlay);
      final window = Window(width: 1000, height: 400, content: split);
      await window.show();
      window.updateLayout();

      // The border stands at the start of the overlay.
      window.dispatchPointerDown(Point(680, 200));
      window.dispatchPointerMove(Point(600, 200));
      window.dispatchPointerUp(Point(600, 200));
      window.updateLayout();

      expect(split.overlayWidth, closeTo(400, 0.001));
      expect(overlay.bounds.width, closeTo(400, 0.001));
      expect(content.bounds.width, closeTo(600, 0.001));
    });

    test(
      'the overlay steps over the content when the window is narrow',
      () async {
        final content = Label(text: 'content');
        final overlay = Label(text: 'overlay');
        final split = OverlaySplitView(content: content, overlay: overlay);
        final window = Window(width: 500, height: 400, content: split);
        await window.show();
        window.updateLayout();

        expect(split.isCollapsed, isTrue);
        // The content keeps the room it needs, so the overlay stands over it.
        expect(content.bounds.width, closeTo(500, 0.001));
        expect(overlay.bounds.width, closeTo(320, 0.001));
        expect(overlay.bounds.right, closeTo(500, 0.001));
        expect(overlay.bounds.left, closeTo(180, 0.001));
      },
    );

    test(
      'the overlay stands beside the content when the window is wide',
      () async {
        final content = Label(text: 'content');
        final overlay = Label(text: 'overlay');
        final split = OverlaySplitView(content: content, overlay: overlay);
        final window = Window(width: 900, height: 400, content: split);
        await window.show();
        window.updateLayout();

        expect(content.bounds.width, closeTo(580, 0.001));
        expect(overlay.bounds.left, closeTo(580, 0.001));
        expect(overlay.bounds.width, closeTo(320, 0.001));
      },
    );

    test('the program can put the overlay over the content', () async {
      final content = Label(text: 'content');
      final overlay = Label(text: 'overlay');
      final split = OverlaySplitView(content: content, overlay: overlay);
      final window = Window(width: 1000, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.collapsed = true;
      window.updateLayout();

      // The content takes the whole window and the overlay stands over it.
      expect(content.bounds.width, closeTo(1000, 0.001));
      expect(overlay.bounds.right, closeTo(1000, 0.001));
      expect(overlay.bounds.width, closeTo(320, 0.001));
    });

    test('the overlay can be taken away from the content', () async {
      final content = Label(text: 'content');
      final overlay = Label(text: 'overlay');
      final split = OverlaySplitView(content: content, overlay: overlay);
      final window = Window(width: 500, height: 400, content: split);
      await window.show();
      window.updateLayout();
      expect(split.isOverlayShown, isTrue);

      split.hideOverlay();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();

      expect(split.isOverlayShown, isFalse);
    });

    test('the overlay can be shown again over the content', () async {
      final content = Label(text: 'content');
      final overlay = Label(text: 'overlay');
      final split = OverlaySplitView(content: content, overlay: overlay);
      final window = Window(width: 500, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.hideOverlay();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isOverlayShown, isFalse);

      split.showOverlay();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isOverlayShown, isTrue);
      expect(overlay.bounds.right, closeTo(500, 0.001));
    });

    test('the panel closes when the mouse clicks outside of it', () async {
      final content = Label(text: 'content');
      final overlay = Label(text: 'overlay');
      final split = OverlaySplitView(content: content, overlay: overlay);
      final window = Window(width: 500, height: 400, content: split);
      await window.show();
      window.updateLayout();

      expect(split.isOverlayShown, isTrue);

      // A click inside of the panel leaves it alone.
      window.dispatchPointerDown(const Point(300, 200));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isOverlayShown, isTrue);

      // A click outside of the panel closes it.
      window.dispatchPointerDown(const Point(100, 200));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isOverlayShown, isFalse);
    });

    test('the click outside of the panel does not reach the content', () async {
      final content = Label(text: 'content');
      final overlay = Label(text: 'overlay');
      var clicks = 0;
      content.addHandler(UIElement.pointerDown, (_, __) => clicks++);
      final split = OverlaySplitView(content: content, overlay: overlay);
      final window = Window(width: 500, height: 400, content: split);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(const Point(100, 200));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();

      expect(split.isOverlayShown, isFalse);
      // The click belongs to the panel that closes, so the content under it
      // does not see it.
      expect(clicks, 0);
    });

    test('the overlay can be replaced', () async {
      final first = Label(text: 'first');
      final second = Label(text: 'second');
      final split = OverlaySplitView(
        content: Label(text: 'content'),
        overlay: first,
      );
      final window = Window(width: 1000, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.overlay = second;
      window.updateLayout();

      expect(split.overlay, same(second));
      expect(second.bounds.width, closeTo(320, 0.001));
      expect(first.logicalParent, isNull);
    });
  });
}
