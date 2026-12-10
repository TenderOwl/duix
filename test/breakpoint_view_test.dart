import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('BreakpointCondition', () {
    test('the condition tells when the breakpoint is applied', () {
      const maxWidth = BreakpointCondition.maxWidth(400);
      expect(maxWidth.isMet(const Size(400, 800)), isTrue);
      expect(maxWidth.isMet(const Size(399, 800)), isTrue);
      expect(maxWidth.isMet(const Size(401, 800)), isFalse);

      const minWidth = BreakpointCondition.minWidth(400);
      expect(minWidth.isMet(const Size(400, 800)), isTrue);
      expect(minWidth.isMet(const Size(401, 800)), isTrue);
      expect(minWidth.isMet(const Size(399, 800)), isFalse);

      const maxHeight = BreakpointCondition.maxHeight(400);
      expect(maxHeight.isMet(const Size(800, 400)), isTrue);
      expect(maxHeight.isMet(const Size(800, 401)), isFalse);

      const minHeight = BreakpointCondition.minHeight(400);
      expect(minHeight.isMet(const Size(800, 400)), isTrue);
      expect(minHeight.isMet(const Size(800, 399)), isFalse);
    });
  });

  group('BreakpointSetter', () {
    test('a whole number fits into a property of fractions', () {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final setter = BreakpointSetter(
        split,
        NavigationSplitView.sidebarWidthProperty,
        300,
      );

      expect(setter.value, 300.0);
    });

    test('a value of another type is refused', () {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );

      expect(
        () => BreakpointSetter(
          split,
          NavigationSplitView.collapsedProperty,
          'yes',
        ),
        throwsArgumentError,
      );
    });
  });

  group('BreakpointView', () {
    test('the setters change the state of another widget', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final view = BreakpointView(
        content: split,
        breakpoints: [
          Breakpoint(
            condition: const BreakpointCondition.maxWidth(400),
            setters: [
              BreakpointSetter(
                split,
                NavigationSplitView.sidebarWidthProperty,
                300,
              ),
            ],
          ),
        ],
      );
      final window = Window(width: 600, height: 400, content: view);
      await window.show();
      window.updateLayout();

      expect(split.sidebarWidth, closeTo(240, 0.001));

      // The window becomes narrow, so the breakpoint is applied.
      window.resize(380, 400);
      window.updateLayout();
      expect(split.sidebarWidth, closeTo(300, 0.001));

      // The window grows again, so the value that the property had before the
      // breakpoint was applied comes back.
      window.resize(600, 400);
      window.updateLayout();
      expect(split.sidebarWidth, closeTo(240, 0.001));
    });

    test(
      'a window that was made narrow applies the breakpoint at once',
      () async {
        final split = NavigationSplitView(
          sidebar: Label(text: 'menu'),
          content: Label(text: 'content'),
        );
        final view = BreakpointView(
          content: split,
          breakpoints: [
            Breakpoint(
              condition: const BreakpointCondition.maxWidth(400),
              setters: [
                BreakpointSetter(
                  split,
                  NavigationSplitView.sidebarWidthProperty,
                  300,
                ),
              ],
            ),
          ],
        );
        final window = Window(width: 380, height: 400, content: view);
        await window.show();
        window.updateLayout();

        expect(split.sidebarWidth, closeTo(300, 0.001));
      },
    );

    test('every breakpoint of the view is applied on its own', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final narrow = Breakpoint(
        condition: const BreakpointCondition.maxWidth(400),
        setters: [
          BreakpointSetter(
            split,
            NavigationSplitView.sidebarWidthProperty,
            300,
          ),
        ],
      );
      final wide = Breakpoint(
        condition: const BreakpointCondition.minWidth(800),
        setters: [
          BreakpointSetter(
            split,
            NavigationSplitView.sidebarWidthProperty,
            200,
          ),
        ],
      );
      final view = BreakpointView(content: split, breakpoints: [narrow, wide]);
      final window = Window(width: 600, height: 400, content: view);
      await window.show();
      window.updateLayout();

      expect(view.isApplied(narrow), isFalse);
      expect(view.isApplied(wide), isFalse);

      window.resize(380, 400);
      window.updateLayout();
      expect(view.isApplied(narrow), isTrue);
      expect(view.isApplied(wide), isFalse);
      expect(split.sidebarWidth, closeTo(300, 0.001));

      window.resize(900, 400);
      window.updateLayout();
      expect(view.isApplied(narrow), isFalse);
      expect(view.isApplied(wide), isTrue);
      expect(split.sidebarWidth, closeTo(200, 0.001));
    });

    test('the view stops watching the window when it leaves the tree', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final view = BreakpointView(
        content: split,
        breakpoints: [
          Breakpoint(
            condition: const BreakpointCondition.maxWidth(400),
            setters: [
              BreakpointSetter(
                split,
                NavigationSplitView.sidebarWidthProperty,
                300,
              ),
            ],
          ),
        ],
      );
      final window = Window(width: 600, height: 400, content: view);
      await window.show();
      window.updateLayout();

      window.content = null;
      window.resize(380, 400);
      window.updateLayout();

      // The view is not in the tree any more, so the breakpoint is not applied.
      expect(split.sidebarWidth, closeTo(240, 0.001));
    });

    test('the height of the window is a condition too', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final view = BreakpointView(
        content: split,
        breakpoints: [
          Breakpoint(
            condition: const BreakpointCondition.maxHeight(300),
            setters: [
              BreakpointSetter(
                split,
                NavigationSplitView.sidebarWidthProperty,
                300,
              ),
            ],
          ),
        ],
      );
      final window = Window(width: 600, height: 400, content: view);
      await window.show();
      window.updateLayout();
      expect(split.sidebarWidth, closeTo(240, 0.001));

      window.resize(600, 250);
      window.updateLayout();
      expect(split.sidebarWidth, closeTo(300, 0.001));
    });

    test(
      'two breakpoints that write into one property keep it for the last',
      () async {
        final split = NavigationSplitView(
          sidebar: Label(text: 'menu'),
          content: Label(text: 'content'),
        );
        final narrow = Breakpoint(
          condition: const BreakpointCondition.maxWidth(400),
          setters: [
            BreakpointSetter(
              split,
              NavigationSplitView.sidebarWidthProperty,
              300,
            ),
          ],
        );
        final veryNarrow = Breakpoint(
          condition: const BreakpointCondition.maxWidth(200),
          setters: [
            BreakpointSetter(
              split,
              NavigationSplitView.sidebarWidthProperty,
              180,
            ),
          ],
        );
        final view = BreakpointView(
          content: split,
          breakpoints: [narrow, veryNarrow],
        );
        final window = Window(width: 600, height: 400, content: view);
        await window.show();
        window.updateLayout();

        window.resize(380, 400);
        window.updateLayout();
        expect(split.sidebarWidth, closeTo(300, 0.001));

        // The narrow breakpoint writes into the same property, so the value of
        // the first one stays.
        window.resize(180, 400);
        window.updateLayout();
        expect(split.sidebarWidth, closeTo(180, 0.001));

        // The narrow breakpoint stays applied, so it writes its value again.
        window.resize(380, 400);
        window.updateLayout();
        expect(split.sidebarWidth, closeTo(300, 0.001));

        // The last breakpoint leaves, so the value that the property had before
        // comes back.
        window.resize(600, 400);
        window.updateLayout();
        expect(split.sidebarWidth, closeTo(240, 0.001));
      },
    );

    test('the breakpoints of the view can be replaced', () async {
      final split = NavigationSplitView(
        sidebar: Label(text: 'menu'),
        content: Label(text: 'content'),
      );
      final narrow = Breakpoint(
        condition: const BreakpointCondition.maxWidth(400),
        setters: [
          BreakpointSetter(
            split,
            NavigationSplitView.sidebarWidthProperty,
            300,
          ),
        ],
      );
      final view = BreakpointView(content: split, breakpoints: [narrow]);
      final window = Window(width: 600, height: 400, content: view);
      await window.show();
      window.updateLayout();

      window.resize(380, 400);
      window.updateLayout();
      expect(split.sidebarWidth, closeTo(300, 0.001));

      // The breakpoint is gone, so the value that the property had before it
      // came back.
      view.breakpoints = const [];
      window.updateLayout();
      expect(split.sidebarWidth, closeTo(240, 0.001));
    });
  });
}
