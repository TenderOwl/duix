import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('NavigationSplitView', () {
    test(
      'the sidebar stands at the start and the content takes the rest',
      () async {
        final sidebar = Label(text: 'menu');
        final content = Label(text: 'content');
        final split = NavigationSplitView(sidebar: sidebar, content: content);
        final window = Window(width: 600, height: 400, content: split);
        await window.show();
        window.updateLayout();

        expect(sidebar.bounds.left, closeTo(0, 0.001));
        expect(sidebar.bounds.width, closeTo(230, 0.001));
        expect(sidebar.bounds.height, closeTo(400, 0.001));
        expect(content.bounds.left, closeTo(230, 0.001));
        expect(content.bounds.width, closeTo(370, 0.001));
        expect(content.bounds.height, closeTo(400, 0.001));
      },
    );

    test(
      'the sidebar stands at the right edge in a right to left tree',
      () async {
        final sidebar = Label(text: 'menu');
        final content = Label(text: 'content');
        final split = NavigationSplitView(sidebar: sidebar, content: content)
          ..flowDirection = FlowDirection.rightToLeft;
        final window = Window(width: 600, height: 400, content: split);
        await window.show();
        window.updateLayout();

        expect(sidebar.bounds.right, closeTo(600, 0.001));
        expect(sidebar.bounds.width, closeTo(230, 0.001));
        expect(content.bounds.right, closeTo(370, 0.001));
        expect(content.bounds.width, closeTo(370, 0.001));
      },
    );

    test('the border between the parts can be dragged', () async {
      final sidebar = Label(text: 'menu');
      final content = Label(text: 'content');
      final split = NavigationSplitView(sidebar: sidebar, content: content);
      final window = Window(width: 900, height: 400, content: split);
      await window.show();
      window.updateLayout();

      // The border stands at the end of the sidebar.
      window.dispatchPointerDown(Point(230, 200));
      window.dispatchPointerMove(Point(280, 200));
      window.dispatchPointerUp(Point(280, 200));
      window.updateLayout();

      expect(split.sidebarWidth, closeTo(280, 0.001));
      expect(sidebar.bounds.width, closeTo(280, 0.001));
      expect(content.bounds.left, closeTo(280, 0.001));
    });

    test(
      'the sidebar keeps the room between the smallest and the biggest width',
      () async {
        final split = NavigationSplitView(
          sidebar: Label(text: 'menu'),
          content: Label(text: 'content'),
          minSidebarWidth: 200,
          maxSidebarWidth: 260,
        );
        final window = Window(width: 900, height: 400, content: split);
        await window.show();
        window.updateLayout();

        window.dispatchPointerDown(Point(230, 200));
        window.dispatchPointerMove(Point(600, 200));
        window.dispatchPointerUp(Point(600, 200));
        window.updateLayout();
        expect(split.sidebarWidth, closeTo(260, 0.001));

        // The border stands at the end of the sidebar, which is wider now.
        window.dispatchPointerDown(Point(260, 200));
        window.dispatchPointerMove(Point(0, 200));
        window.dispatchPointerUp(Point(0, 200));
        window.updateLayout();
        expect(split.sidebarWidth, closeTo(200, 0.001));
      },
    );

    test('the content keeps the room it needs', () async {
      final sidebar = Label(text: 'menu');
      final content = Label(text: 'content');
      final split = NavigationSplitView(
        sidebar: sidebar,
        content: content,
        sidebarWidth: 300,
        minContentWidth: 360,
      );
      final window = Window(width: 500, height: 400, content: split);
      await window.show();
      window.updateLayout();

      // The window is narrower than the sidebar and the room of the content
      // together, so the sidebar gives the content its room.
      expect(sidebar.bounds.width, closeTo(140, 0.001));
      expect(content.bounds.width, closeTo(360, 0.001));
    });

    test(
      'the sidebar steps over the content when the window is narrow',
      () async {
        final sidebar = Label(text: 'menu');
        final content = Label(text: 'content');
        final split = NavigationSplitView(sidebar: sidebar, content: content);
        final window = Window(width: 320, height: 400, content: split);
        await window.show();
        window.updateLayout();

        expect(split.isCollapsed, isTrue);
        expect(split.isSidebarShown, isFalse);
        // The content takes the whole window.
        expect(content.bounds.width, closeTo(320, 0.001));
        expect(content.bounds.left, closeTo(0, 0.001));
      },
    );

    test('the sidebar stays beside the content in a wide window', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final window = Window(width: 900, height: 400, content: split);
      await window.show();
      window.updateLayout();

      expect(split.isCollapsed, isFalse);
      expect(split.isSidebarShown, isTrue);
    });

    test('the sidebar can be shown over the content', () async {
      final sidebar = Label(text: 'menu');
      final content = Label(text: 'content');
      final split = NavigationSplitView(sidebar: sidebar, content: content);
      final window = Window(width: 320, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.showSidebar();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();

      expect(split.isSidebarShown, isTrue);
      // The panel stands at the start of the window over the content.
      expect(sidebar.bounds.left, closeTo(0, 0.001));
      expect(sidebar.bounds.width, closeTo(230, 0.001));
      // The content keeps the whole window.
      expect(content.bounds.width, closeTo(320, 0.001));
    });

    test('the sidebar can be taken away from the content', () async {
      final sidebar = Label(text: 'menu');
      final split = NavigationSplitView(
        sidebar: sidebar,
        content: Label(text: 'content'),
      );
      final window = Window(width: 320, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.showSidebar();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isSidebarShown, isTrue);

      split.hideSidebar();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isSidebarShown, isFalse);
    });

    test('the program can collapse the split view', () async {
      final sidebar = Label(text: 'menu');
      final content = Label(text: 'content');
      final split = NavigationSplitView(sidebar: sidebar, content: content);
      final window = Window(width: 900, height: 400, content: split);
      await window.show();
      window.updateLayout();
      expect(split.isCollapsed, isFalse);

      split.collapsed = true;
      window.updateLayout();

      expect(split.isCollapsed, isTrue);
      expect(content.bounds.width, closeTo(900, 0.001));
    });

    test(
      'the sidebar of a wide window comes back when the window grows',
      () async {
        final sidebar = Label(text: 'menu');
        final content = Label(text: 'content');
        final split = NavigationSplitView(sidebar: sidebar, content: content);
        final window = Window(width: 320, height: 400, content: split);
        await window.show();
        window.updateLayout();
        expect(split.isCollapsed, isTrue);

        // The window grows: the sidebar stands beside the content again.
        split.collapsed = false;
        window.resize(900, 400);
        window.updateLayout();

        expect(split.isCollapsed, isFalse);
        expect(sidebar.bounds.width, closeTo(230, 0.001));
        expect(content.bounds.left, closeTo(230, 0.001));
      },
    );

    test('the panel closes when the mouse clicks outside of it', () async {
      final sidebar = Label(text: 'menu');
      final content = Label(text: 'content');
      final split = NavigationSplitView(sidebar: sidebar, content: content);
      final window = Window(width: 320, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.showSidebar();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isSidebarShown, isTrue);

      // A click inside of the panel leaves it alone.
      window.dispatchPointerDown(const Point(100, 200));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isSidebarShown, isTrue);

      // A click outside of the panel closes it.
      window.dispatchPointerDown(const Point(300, 200));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      expect(split.isSidebarShown, isFalse);
    });

    test('the click outside of the panel does not reach the content', () async {
      final sidebar = Label(text: 'menu');
      final content = Label(text: 'content');
      var clicks = 0;
      content.addHandler(UIElement.pointerDown, (_, __) => clicks++);
      final split = NavigationSplitView(sidebar: sidebar, content: content);
      final window = Window(width: 320, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.showSidebar();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();

      window.dispatchPointerDown(const Point(300, 200));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();

      expect(split.isSidebarShown, isFalse);
      // The click belongs to the panel that closes, so the content under it
      // does not see it.
      expect(clicks, 0);
    });

    test('the sidebar can be replaced', () async {
      final first = Label(text: 'first');
      final second = Label(text: 'second');
      final split = NavigationSplitView(
        sidebar: first,
        content: Label(text: 'content'),
      );
      final window = Window(width: 600, height: 400, content: split);
      await window.show();
      window.updateLayout();

      split.sidebar = second;
      window.updateLayout();

      expect(split.sidebar, same(second));
      expect(second.bounds.width, closeTo(230, 0.001));
      expect(first.logicalParent, isNull);
    });
  });

  group('the border of a split view', () {
    test('takes the pointer in a narrow band around the line', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final window = Window(width: 900, height: 400, content: split)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();

      // The band is six pixels wide and it stands on the line: three pixels
      // on the one side and three on the other.
      expect(split.handleWidth, 6);
      expect(split.handle.bounds.width, closeTo(6, 0.001));
      expect(split.handle.bounds.left, closeTo(227, 0.001));

      // The line of the border is a hairline of the theme.
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(split.handle.color, const Color(0x1FFFFFFF));
    });

    test('stands out under a pointer that rests over it', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final window = Window(width: 900, height: 400, content: split)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();

      // The line stands out with the accent of the theme, but only after the
      // pointer has rested over it for a moment: a pointer that passes over
      // the border on its way somewhere else leaves no trace.
      expect(split.handleHoverColor, const Color(0x99589CF0));
      expect(split.handleHoverDelay, const Duration(milliseconds: 120));

      window.dispatchPointerMove(const Point(230, 200));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(split.handle.isHighlighted, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(split.handle.isHighlighted, isTrue);

      // The pointer leaves the line, and the line goes back to its own color
      // at once.
      window.dispatchPointerMove(const Point(100, 200));
      expect(split.handle.isHighlighted, isFalse);
    });
  });
}
