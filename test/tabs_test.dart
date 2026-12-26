import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A view with two pages and the bar of their buttons.
({TabView view, TabBar bar, TabPage first, TabPage second}) _tabs() {
  final first = TabPage(
    title: 'One',
    content: Label(text: 'First page'),
  );
  final second = TabPage(
    title: 'Two',
    isClosable: true,
    content: Label(text: 'Second page'),
  );
  final view = TabView(pages: [first, second]);
  final bar = TabBar(view: view);
  return (view: view, bar: bar, first: first, second: second);
}

/// The texts of the frame of the window.
List<String> _textsOf(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawTextCommand>()
    .map((command) => command.text)
    .toList();

void main() {
  group('The view of the pages', () {
    test('the view shows the content of the chosen page', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      expect(tabs.view.selectedPage, same(tabs.first));
      expect(tabs.view.selectedIndex, 0);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);
      expect(texts, contains('First page'));
      expect(texts, isNot(contains('Second page')));
    });

    test('the chosen page is told that it is chosen', () async {
      final tabs = _tabs();

      expect(tabs.first.isSelected, isTrue);
      expect(tabs.second.isSelected, isFalse);

      tabs.view.selectedIndex = 1;

      expect(tabs.first.isSelected, isFalse);
      expect(tabs.second.isSelected, isTrue);
    });

    test('the listener hears about the change of the chosen page', () async {
      final tabs = _tabs();
      final changes = <String>[];
      tabs.view.addChangedListener((view, oldPage, newPage) {
        changes.add('${oldPage?.title} to ${newPage?.title}');
      });

      tabs.view.selectedIndex = 1;

      expect(changes, <String>['One to Two']);
    });

    test('the page that leaves takes the choice with it', () async {
      final tabs = _tabs();

      tabs.view.removePage(tabs.second);

      expect(tabs.view.selectedPage, same(tabs.first));
      expect(tabs.view.pages.length, 1);
    });

    test('the view has no choice when the last page leaves', () async {
      final tabs = _tabs();
      tabs.view.selectedIndex = 1;

      tabs.view.removePage(tabs.second);
      // The choice moves to the page that stands next to the one that left.
      expect(tabs.view.selectedPage, same(tabs.first));

      tabs.view.removePage(tabs.first);

      expect(tabs.view.selectedPage, isNull);
      expect(tabs.view.selectedIndex, -1);
    });

    test('the program is asked before a page is closed', () async {
      final tabs = _tabs();
      var asked = 0;
      tabs.view.onClosePage = (page) {
        asked++;
        return true;
      };

      expect(await tabs.view.closePage(tabs.second), isTrue);

      expect(asked, 1);
      expect(tabs.view.pages.length, 1);
    });

    test('the program may keep the page', () async {
      final tabs = _tabs();
      tabs.view.onClosePage = (page) => false;

      expect(await tabs.view.closePage(tabs.second), isFalse);

      expect(tabs.view.pages.length, 2);
    });

    test('the page up and the page down keys move the choice', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      tabs.view.focus();

      window.dispatchKeyDown('pagedown', controlPressed: true);
      expect(tabs.view.selectedPage, same(tabs.second));

      window.dispatchKeyDown('pageup', controlPressed: true);
      expect(tabs.view.selectedPage, same(tabs.first));
    });

    test('the view takes the free room of its container', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      // The view asks for the free room of the panel, so the page and the
      // content of the page stretch to the whole height of the view.
      expect(tabs.view.bounds.height, greaterThan(100));
      expect(tabs.first.bounds.height, tabs.view.bounds.height);
      expect(tabs.first.content!.bounds.height, tabs.view.bounds.height);
    });

    test('the pages move along the strip', () async {
      final tabs = _tabs();

      tabs.view.reorderForward(tabs.first);
      expect(tabs.view.pages.first, same(tabs.second));

      tabs.view.reorderBackward(tabs.first);
      expect(tabs.view.pages.first, same(tabs.first));
    });
  });

  group('The bar of the buttons', () {
    test('the bar shows the button of every page', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      expect(tabs.bar.buttons.length, 2);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);
      expect(texts, contains('One'));
      expect(texts, contains('Two'));
    });

    test('a click on a button chooses its page', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      final button = tabs.bar.buttons[1];
      final position = Point(
        button.bounds.left + button.bounds.width / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      expect(tabs.view.selectedPage, same(tabs.second));
    });

    test('a click on the cross closes the page', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      tabs.view.selectedIndex = 1;

      final button = tabs.bar.buttons[1];
      // The cross stands at the end of the button.
      final position = Point(
        button.bounds.right - 16,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);
      await Future<void>.delayed(Duration.zero);

      expect(tabs.view.pages.length, 1);
      expect(tabs.view.pages.first, same(tabs.first));
    });

    test('the bar follows the view', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      tabs.view.addPage(TabPage(title: 'Three'));

      expect(tabs.bar.buttons.length, 3);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_textsOf(renderer), contains('Three'));
    });

    test('the title of a page that changes is drawn again', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      tabs.first.title = 'Changed';

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_textsOf(renderer), contains('Changed'));
    });

    test('the theme reaches the buttons of the pages', () async {
      final tabs = _tabs();
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      window.theme = blueprintLightTheme;
      await window.show();
      window.updateLayout();

      final button = tabs.bar.buttons.first;
      expect(button.labelColor.normal, const Color(0xFF5C7080));
      expect(button.selectedLabelColor.normal, const Color(0xFF1C2127));
      expect(button.underlineColor, const Color(0xFF2D72D2));
      expect(tabs.bar.dividerColor, const Color(0x26111418));
    });
  });

  group('The strip of the chrome', () {
    test('the strip keeps the height the program gave it', () async {
      final tabs = _tabs();
      tabs.bar.themeMinHeight = 34;
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      expect(tabs.bar.minHeight, 34);
      expect(tabs.bar.bounds.height, greaterThanOrEqualTo(34));
    });

    test(
      'the height the program allows wins over the height of the theme',
      () async {
        final tabs = _tabs();
        tabs.bar
          ..themeMinHeight = 34
          ..maxHeight = 26;
        final window = Window(
          width: 400,
          height: 200,
          content: StackPanel(children: [tabs.bar, tabs.view]),
        );
        await window.show();
        window.updateLayout();

        expect(tabs.bar.minHeight, 26);
        expect(tabs.bar.bounds.height, 26);
      },
    );

    test('the strip paints the fill of the chrome', () async {
      final tabs = _tabs();
      tabs.bar.background = const Color(0xFFF3F4F6);
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final fills = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.color == const Color(0xFFF3F4F6))
          .toList();
      expect(fills, hasLength(1));
      expect(fills.single.rect.height, tabs.bar.bounds.height);
    });

    test('the part after the buttons stands in the strip', () async {
      final tabs = _tabs();
      var clicked = 0;
      final add = Button(
        content: Label(text: '+'),
        onClick: () => clicked++,
      );
      tabs.bar.trailing = add;
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      expect(tabs.bar.logicalChildren, contains(add));
      expect(
        add.bounds.left,
        greaterThanOrEqualTo(tabs.bar.buttons.last.bounds.right),
      );
      expect(add.bounds.top, greaterThanOrEqualTo(tabs.bar.bounds.top));
      expect(add.bounds.bottom, lessThanOrEqualTo(tabs.bar.bounds.bottom));

      final position = Point(
        add.bounds.left + add.bounds.width / 2,
        add.bounds.top + add.bounds.height / 2,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      expect(clicked, 1);
    });

    test('the part leaves the strip when the program takes it away', () {
      final tabs = _tabs();
      final add = Button(content: Label(text: '+'));
      tabs.bar.trailing = add;

      tabs.bar.trailing = null;

      expect(tabs.bar.logicalChildren, isNot(contains(add)));
      expect(add.logicalParent, isNull);
    });

    test('a part that belongs to another strip is not taken', () {
      final tabs = _tabs();
      final other = TabBar();
      final add = Button(content: Label(text: '+'));
      other.trailing = add;

      expect(() => tabs.bar.trailing = add, throwsStateError);
    });

    test('the chosen tab takes the fill of the canvas', () async {
      final tabs = _tabs();
      final chosen = tabs.bar.buttons.first;
      chosen
        ..cornerRadius = 8
        ..bottomCornerRadius = 0
        ..selectedFill = StateValue.constant(const Color(0xFFFFFFFF))
        ..borderColor = StateValue.constant(const Color(0x14000000))
        ..borderWidth = 1
        ..underlineWidth = 0;
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final paths = renderer.commands.whereType<DrawPathCommand>().toList();
      // Only the chosen tab takes a plate: a tab that rests has none.
      final fills = paths.where((command) => command.strokeWidth == 0);
      expect(fills, hasLength(1));
      expect(fills.single.paint.color, const Color(0xFFFFFFFF));
      // The line of a tab that is attached to the canvas has no lower edge.
      final lines = paths.where((command) => command.strokeWidth > 0).toList();
      expect(lines, hasLength(1));
      expect(
        lines.single.path.commands.any(
          (command) => command.type == PathCommandType.close,
        ),
        isFalse,
      );
    });

    test('the tab that stands free keeps its lower corners', () async {
      final tabs = _tabs();
      final chosen = tabs.bar.buttons.first;
      chosen
        ..cornerRadius = 8
        ..bottomCornerRadius = 8
        ..selectedFill = StateValue.constant(const Color(0xFFFFFFFF))
        ..borderColor = StateValue.constant(const Color(0x14000000))
        ..borderWidth = 1
        ..underlineWidth = 0;
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final lines = renderer.commands
          .whereType<DrawPathCommand>()
          .where((command) => command.strokeWidth > 0)
          .toList();
      expect(lines, hasLength(1));
      expect(
        lines.single.path.commands.any(
          (command) => command.type == PathCommandType.close,
        ),
        isTrue,
      );
    });

    test('the line of the accent stays away when its width is zero', () async {
      final tabs = _tabs();
      tabs.bar.buttons.first.underlineWidth = 0;
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(renderer.commands.whereType<DrawRectCommand>(), isEmpty);
    });

    test(
      'the cross of a tab is small, thin and stands in its own room',
      () async {
        final tabs = _tabs();
        final button = tabs.bar.buttons[1]
          ..closeSize = 9
          ..closeGap = 10
          ..closeStrokeWidth = 1.2
          ..padding = const EdgeInsets.only(
            left: 12,
            right: 8,
            top: 4,
            bottom: 4,
          );
        final window = Window(
          width: 400,
          height: 200,
          content: StackPanel(children: [tabs.bar, tabs.view]),
        );
        await window.show();
        window.updateLayout();
        final renderer = RecordingDrawingContext();

        window.renderFrame(renderer);

        final lines = renderer.commands
            .whereType<DrawLineCommand>()
            .where((command) => command.strokeWidth == 1.2)
            .toList();
        expect(lines, hasLength(2));
        // The cross is 9 pixels wide and stands 8 pixels from the end of the
        // tab.
        expect(lines.first.to.x - lines.first.from.x, 9);
        expect(button.bounds.right - lines.first.to.x, 8);
      },
    );

    test('a round plate stands behind the cross under the pointer', () async {
      final tabs = _tabs();
      final button = tabs.bar.buttons[1]
        ..closeSize = 9
        ..closeHoverSize = 16
        ..closeHoverColor = StateValue.constant(const Color(0x14000000));
      final window = Window(
        width: 400,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      var renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(renderer.commands.whereType<DrawRoundedRectCommand>(), isEmpty);

      final cross = Point(
        button.bounds.right - button.padding.right - button.closeSize / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerMove(cross);
      expect(button.isCloseHovered, isTrue);

      renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final plate = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .single;
      expect(plate.rect.width, 16);
      expect(plate.rect.height, 16);
      expect(plate.rect.left + 8, cross.x);
      expect(plate.rect.top + 8, cross.y);

      window.dispatchPointerMove(Point(button.bounds.left + 2, cross.y));
      expect(button.isCloseHovered, isFalse);
    });
  });

  group('The width of a tab', () {
    /// The title of a page that is longer than any tab.
    const longTitle = '15.09.2026-14.59_Бюджет_transcript-17081057.txt';

    /// The width of a letter of the layout of the tests.
    const letterWidth = TabButton.defaultFontSize * 0.6;

    test('a tab is not wider than its limit and cuts its title', () async {
      final page = TabPage(title: longTitle, isClosable: true);
      final view = TabView(pages: [page]);
      final bar = TabBar(view: view);
      final button = bar.buttons.first..maxTabWidth = 200;
      final window = Window(
        width: 600,
        height: 200,
        content: StackPanel(children: [bar, view]),
      );
      await window.show();
      window.updateLayout();

      expect(button.bounds.width, 200);
      expect(button.isTruncated, isTrue);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);
      // The title is cut, so the whole title is not drawn.
      expect(texts, isNot(contains(longTitle)));
      final drawn = texts.firstWhere((text) => text.endsWith('…'));
      // The cut title ends 8 pixels before the cross of the page.
      final room =
          button.bounds.width -
          button.padding.horizontal -
          button.closeSize -
          button.ellipsisGap;
      expect(drawn.length * letterWidth, lessThanOrEqualTo(room + 0.01));
    });

    test(
      'the cross keeps its place at the end of a tab that was cut',
      () async {
        final page = TabPage(title: longTitle, isClosable: true);
        final view = TabView(pages: [page]);
        final bar = TabBar(view: view);
        final button = bar.buttons.first
          ..maxTabWidth = 200
          ..closeSize = 9
          ..closeGap = 10
          ..padding = const EdgeInsets.only(
            left: 12,
            right: 8,
            top: 4,
            bottom: 4,
          );
        final window = Window(
          width: 600,
          height: 200,
          content: StackPanel(children: [bar, view]),
        );
        await window.show();
        window.updateLayout();
        final renderer = RecordingDrawingContext();

        window.renderFrame(renderer);

        final lines = renderer.commands
            .whereType<DrawLineCommand>()
            .where((command) => command.strokeWidth == button.closeStrokeWidth)
            .toList();
        expect(lines, hasLength(2));
        expect(button.bounds.right - lines.first.to.x, 8);
        expect(button.bounds.right - lines.last.from.x, 8);
      },
    );

    test('a tab is not narrower than the least width of its state', () async {
      final first = TabPage(title: 'A');
      final second = TabPage(title: 'B');
      final view = TabView(pages: [first, second]);
      final bar = TabBar(view: view);
      for (final button in bar.buttons) {
        button
          ..minTabWidth = 60
          ..selectedMinTabWidth = 96;
      }
      final window = Window(
        width: 600,
        height: 200,
        content: StackPanel(children: [bar, view]),
      );
      await window.show();
      window.updateLayout();

      expect(bar.buttons.first.bounds.width, 96);
      expect(bar.buttons.last.bounds.width, 60);

      view.selectedIndex = 1;
      window.updateLayout();

      expect(bar.buttons.first.bounds.width, 60);
      expect(bar.buttons.last.bounds.width, 96);
    });

    test('a tab without a limit takes the width of its title', () async {
      final page = TabPage(title: longTitle, isClosable: true);
      final view = TabView(pages: [page]);
      final bar = TabBar(view: view);
      final button = bar.buttons.first;
      final window = Window(
        width: 900,
        height: 200,
        content: StackPanel(children: [bar, view]),
      );
      await window.show();
      window.updateLayout();

      expect(button.isTruncated, isFalse);
      expect(button.bounds.width, greaterThan(longTitle.length * letterWidth));
    });

    test('the hint shows the whole title of a tab that was cut', () async {
      final cut = TabPage(title: longTitle, isClosable: true);
      final whole = TabPage(title: 'Short');
      final view = TabView(pages: [cut, whole]);
      final bar = TabBar(view: view);
      bar.buttons.first.maxTabWidth = 200;
      final window = Window(
        width: 600,
        height: 200,
        content: StackPanel(children: [bar, view]),
      );
      await window.show();
      window.updateLayout();
      final button = bar.buttons.first;

      window.dispatchPointerMove(
        Point(button.bounds.left + 4, button.bounds.top + 4),
      );
      // The hint waits for its time before it comes.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(window.tooltipLayer.hasContent, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 350));

      expect(window.tooltipLayer.hasContent, isTrue);
      expect((window.tooltipLayer.content! as TooltipCard).text, longTitle);

      // A tab whose title fits shows no hint.
      final other = bar.buttons.last;
      window.dispatchPointerMove(
        Point(other.bounds.left + 4, other.bounds.top + 4),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));

      expect(window.tooltipLayer.hasContent, isFalse);
    });
  });

  group('The two zones of the bar', () {
    /// A view with more pages than a narrow bar can show.
    ({TabView view, TabBar bar}) manyTabs() {
      final view = TabView(
        pages: [
          for (var index = 0; index < 12; index++)
            TabPage(title: 'Document number $index'),
        ],
      );
      return (view: view, bar: TabBar(view: view));
    }

    test(
      'the part stands right after the last tab while the tabs fit',
      () async {
        final tabs = _tabs();
        final add = Button(content: Label(text: '+'));
        tabs.bar.trailing = add;
        final window = Window(
          width: 600,
          height: 200,
          content: StackPanel(children: [tabs.bar, tabs.view]),
        );
        await window.show();
        window.updateLayout();

        expect(tabs.bar.isScrollable, isFalse);
        expect(add.bounds.left, tabs.bar.buttons.last.bounds.right);
        expect(tabs.bar.stripViewport.width, tabs.bar.bounds.width);
      },
    );

    test(
      'the part stays at the end of the bar when the tabs do not fit',
      () async {
        final tabs = manyTabs();
        final add = Button(content: Label(text: '+'));
        tabs.bar.trailing = add;
        final window = Window(
          width: 300,
          height: 200,
          content: StackPanel(children: [tabs.bar, tabs.view]),
        );
        await window.show();
        window.updateLayout();

        expect(tabs.bar.isScrollable, isTrue);
        // The part keeps its place at the end of the bar with the room between
        // it and the edge, and the strip of the tabs ends where the part begins.
        expect(tabs.bar.bounds.right - add.bounds.right, tabs.bar.trailingGap);
        expect(tabs.bar.stripViewport.right, add.bounds.left);
        // The last tab stands outside of the strip.
        expect(
          tabs.bar.buttons.last.bounds.right,
          greaterThan(tabs.bar.stripViewport.right),
        );
      },
    );

    test('the strip of the tabs is cut by the room of the bar', () async {
      final tabs = manyTabs();
      final window = Window(
        width: 300,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final clips = renderer.commands
          .whereType<PushClipRectCommand>()
          .map((command) => command.rect)
          .toList();
      expect(clips, contains(tabs.bar.stripViewport));
    });

    test('the place of the strip stays inside its room', () async {
      final tabs = manyTabs();
      final window = Window(
        width: 300,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();

      tabs.bar.scrollOffset = 100000;
      expect(tabs.bar.scrollOffset, tabs.bar.maxScrollOffset);
      expect(tabs.bar.buttons.last.bounds.right, tabs.bar.stripViewport.right);

      tabs.bar.scrollOffset = -100;
      expect(tabs.bar.scrollOffset, 0);
      expect(tabs.bar.buttons.first.bounds.left, tabs.bar.stripViewport.left);
    });

    test('a tab that is cut away by the strip takes no click', () async {
      final tabs = manyTabs();
      final window = Window(
        width: 300,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      tabs.bar.scrollOffset = tabs.bar.maxScrollOffset;
      final first = tabs.bar.buttons.first;
      expect(
        first.bounds.right,
        lessThanOrEqualTo(tabs.bar.stripViewport.left),
      );

      // The first tab stands outside of the strip, so a click on its place
      // does not choose its page.
      final position = Point(
        tabs.bar.stripViewport.left + 1,
        tabs.bar.bounds.top + 4,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      expect(tabs.view.selectedPage, isNot(same(first.page)));
    });
  });

  group('The scroll of the strip', () {
    /// A view with more pages than a narrow bar can show.
    ({TabView view, TabBar bar}) manyTabs() {
      final view = TabView(
        pages: [
          for (var index = 0; index < 12; index++)
            TabPage(title: 'Document number $index'),
        ],
      );
      return (view: view, bar: TabBar(view: view));
    }

    /// A window that shows the bar of the tabs.
    Window windowOf(TabBar bar, TabView view) => Window(
      width: 300,
      height: 200,
      content: StackPanel(children: [bar, view]),
    );

    /// The fades that were drawn in the frame.
    List<DrawRectCommand> fadesOf(RecordingDrawingContext renderer) => renderer
        .commands
        .whereType<DrawRectCommand>()
        .where((command) => command.paint.gradient != null)
        .toList();

    test('the wheel over the bar scrolls the strip', () async {
      final tabs = manyTabs();
      final window = windowOf(tabs.bar, tabs.view);
      await window.show();
      window.updateLayout();
      final position = Point(
        tabs.bar.bounds.left + 20,
        tabs.bar.bounds.top + 4,
      );

      // The wheel of a real device gives a negative delta when it goes down.
      window.dispatchMouseWheel(position, deltaY: -1);
      expect(tabs.bar.scrollOffset, TabBar.wheelScrollDistance);

      window.dispatchMouseWheel(position, deltaY: 1);
      expect(tabs.bar.scrollOffset, 0);
    });

    test('the strip follows the chosen tab with a room at the edge', () async {
      final tabs = manyTabs();
      final window = windowOf(tabs.bar, tabs.view);
      await window.show();
      window.updateLayout();

      tabs.view.selectedIndex = 6;
      window.updateLayout();
      // The strip comes to the tab over its time, so it is still at rest.
      expect(tabs.bar.scrollOffset, 0);
      await Future<void>.delayed(const Duration(milliseconds: 400));

      final button = tabs.bar.buttons[6];
      final viewport = tabs.bar.stripViewport;
      final margin = tabs.bar.ensureVisibleMargin;
      expect(
        button.bounds.left,
        greaterThanOrEqualTo(viewport.left + margin - 0.01),
      );
      expect(
        button.bounds.right,
        lessThanOrEqualTo(viewport.right - margin + 0.01),
      );
    });

    test('the strip jumps to the chosen tab when it takes no time', () async {
      final tabs = manyTabs();
      tabs.bar.scrollDuration = Duration.zero;
      final window = windowOf(tabs.bar, tabs.view);
      await window.show();
      window.updateLayout();

      tabs.view.selectedIndex = 6;
      window.updateLayout();

      final button = tabs.bar.buttons[6];
      expect(
        button.bounds.right,
        lessThanOrEqualTo(tabs.bar.stripViewport.right),
      );
      expect(tabs.bar.scrollOffset, greaterThan(0));
    });

    test('a fade stands at the edge of the strip that cuts a tab', () async {
      final tabs = manyTabs();
      tabs.bar.background = const Color(0xFFF3F4F6);
      final window = windowOf(tabs.bar, tabs.view);
      await window.show();
      window.updateLayout();
      var renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The strip stands at its start, so only its end cuts a tab.
      var fades = fadesOf(renderer);
      expect(fades, hasLength(1));
      expect(fades.single.rect.right, tabs.bar.stripViewport.right);
      expect(fades.single.rect.width, tabs.bar.fadeWidth);
      expect(fades.single.rect.height, tabs.bar.stripViewport.height);
      final gradient = fades.single.paint.gradient!;
      expect(gradient.colors.last, const Color(0xFFF3F4F6));
      expect(gradient.colors.first.alpha, 0);
      // The color of the strip covers the edge that cuts the tab and thins out
      // inside the strip, so a cut tab fades into the strip.
      expect(gradient.to.x, tabs.bar.stripViewport.right);
      expect(
        gradient.from.x,
        tabs.bar.stripViewport.right - tabs.bar.fadeWidth,
      );

      tabs.bar.scrollOffset = tabs.bar.maxScrollOffset / 2;
      renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      // The strip stands in the middle, so both of its edges cut a tab.
      fades = fadesOf(renderer);
      expect(fades, hasLength(2));
      expect(fades.first.rect.left, tabs.bar.stripViewport.left);
      expect(fades.last.rect.right, tabs.bar.stripViewport.right);
      expect(fades.first.paint.gradient!.to.x, tabs.bar.stripViewport.left);
      expect(
        fades.first.paint.gradient!.from.x,
        tabs.bar.stripViewport.left + tabs.bar.fadeWidth,
      );
    });

    test('a strip that fits its room has no fade', () async {
      final tabs = _tabs();
      tabs.bar.background = const Color(0xFFF3F4F6);
      final window = Window(
        width: 600,
        height: 200,
        content: StackPanel(children: [tabs.bar, tabs.view]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(fadesOf(renderer), isEmpty);
    });

    test('a strip without a color of its own has no fade', () async {
      final tabs = manyTabs();
      final window = windowOf(tabs.bar, tabs.view);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(fadesOf(renderer), isEmpty);
    });
  });

  group('The overview of the pages', () {
    test('the overview shows the pages of the view', () async {
      final overview = TabOverview();
      final view = TabView(
        pages: [
          TabPage(
            title: 'One',
            content: Label(text: 'First page'),
          ),
          TabPage(
            title: 'Two',
            content: Label(text: 'Second page'),
          ),
          overview,
        ],
      );
      final window = Window(width: 400, height: 200, content: view);
      await window.show();
      window.updateLayout();

      expect(view.overview, same(overview));
      expect(overview.view, same(view));

      view.selectedPage = overview;
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);
      expect(texts, contains('One'));
      expect(texts, contains('Two'));
    });

    test('a click on a page of the overview chooses it', () async {
      final overview = TabOverview();
      final first = TabPage(
        title: 'One',
        content: Label(text: 'First page'),
      );
      final second = TabPage(
        title: 'Two',
        content: Label(text: 'Second page'),
      );
      final view = TabView(pages: [first, second, overview]);
      final window = Window(width: 400, height: 200, content: view);
      await window.show();
      window.updateLayout();
      view.selectedPage = overview;
      window.updateLayout();

      final button = _buttonOf(overview, 'One');
      expect(button, isNotNull);

      final position = Point(
        button!.bounds.left + button.bounds.width / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      expect(view.selectedPage, same(first));
    });
  });
}

/// The button of the page with the given name in the overview.
Button? _buttonOf(TabOverview overview, String title) {
  final panel = overview.content;
  if (panel is! WrapPanel) return null;
  for (final child in panel.children) {
    if (child is! Button) continue;
    final content = child.content;
    if (content is Label && content.text == title) return child;
  }
  return null;
}
