import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:test/test.dart';

/// A control with two pages and the names of them.
({TabControl control, Tab first, Tab second}) _control({
  TabPosition tabPosition = TabPosition.top,
}) {
  final first = Tab(
    title: 'One',
    content: Label(text: 'First page'),
  );
  final second = Tab(
    title: 'Two',
    content: Label(text: 'Second page'),
  );
  final control = TabControl(tabs: [first, second], tabPosition: tabPosition);
  return (control: control, first: first, second: second);
}

/// The texts of the frame of the window.
List<String> _textsOf(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawTextCommand>()
    .map((command) => command.text)
    .toList();

void main() {
  group('The tab control', () {
    test('the control shows the content of the chosen page', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      expect(pages.control.selectedTab, same(pages.first));
      expect(pages.control.selectedIndex, 0);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);
      expect(texts, contains('First page'));
      expect(texts, isNot(contains('Second page')));
    });

    test('the headers of all the pages are drawn', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);
      expect(texts, contains('One'));
      expect(texts, contains('Two'));
    });

    test('a click on a header chooses its page', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final rect = pages.control.headerRect(1);
      expect(rect, isNot(Rect.zero));
      final position = Point(rect.left + 4, rect.top + 4);
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      expect(pages.control.selectedTab, same(pages.second));
      expect(pages.control.selectedIndex, 1);
    });

    test('the chosen page is told that it is chosen', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      expect(pages.first.isSelected, isTrue);
      expect(pages.second.isSelected, isFalse);

      pages.control.selectedIndex = 1;

      expect(pages.first.isSelected, isFalse);
      expect(pages.second.isSelected, isTrue);
    });

    test('the listener hears about the change of the chosen page', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final changes = <(Tab?, Tab?)>[];
      pages.control.addChangedListener((control, oldPage, newPage) {
        changes.add((oldPage, newPage));
      });

      pages.control.selectedIndex = 1;

      expect(changes, hasLength(1));
      expect(changes.first.$1, same(pages.first));
      expect(changes.first.$2, same(pages.second));
    });

    test('the page up and the page down keys move the choice', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();
      pages.control.focus();

      window.dispatchKeyDown('pagedown', controlPressed: true);
      expect(pages.control.selectedTab, same(pages.second));

      window.dispatchKeyDown('pageup', controlPressed: true);
      expect(pages.control.selectedTab, same(pages.first));
    });

    test('the arrows move the choice of a focused control', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();
      pages.control.focus();

      window.dispatchKeyDown('right');
      expect(pages.control.selectedTab, same(pages.second));

      window.dispatchKeyDown('left');
      expect(pages.control.selectedTab, same(pages.first));
    });

    test('the icon of a header is drawn', () async {
      final page = Tab(
        title: 'One',
        icon: 'plus',
        content: Label(text: 'Text'),
      );
      final control = TabControl(tabs: [page]);
      final window = Window(width: 400, height: 200, content: control);
      window.iconTheme.addAll(phosphorIcons);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final paths = renderer.commands.whereType<DrawPathCommand>();
      expect(paths, isNotEmpty);
    });

    test('the line under the chosen header is drawn', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final rects = renderer.commands.whereType<DrawRectCommand>().toList();
      expect(rects, isNotEmpty);
      expect(
        rects.any(
          (command) => command.paint.color == pages.control.underlineColor,
        ),
        isTrue,
      );
    });

    test('the strip of the headers stands where the position says', () async {
      final pages = _control(tabPosition: TabPosition.bottom);
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final area = pages.control.tabArea;
      expect(area.bottom, closeTo(pages.control.bounds.bottom, 0.01));
      expect(area.top, greaterThan(pages.control.bounds.top));
    });

    test('the strip of the headers stands at the top by default', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final area = pages.control.tabArea;
      expect(area.top, closeTo(pages.control.bounds.top, 0.01));
      expect(area.left, closeTo(pages.control.bounds.left, 0.01));
    });

    test('the page that leaves the control takes the choice with it', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      pages.control.selectedIndex = 1;
      pages.control.tabs.removeAt(0);

      expect(pages.control.selectedTab, same(pages.second));
      expect(pages.control.selectedIndex, 0);
    });

    test('the ring of the focus stands around the chosen header', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final ring = pages.control.focusRingBounds;
      final header = pages.control.headerRect(0);
      expect(ring.left, closeTo(header.left, 0.01));
      expect(ring.top, closeTo(header.top, 0.01));
      expect(ring.width, closeTo(header.width, 0.01));
    });

    test(
      'a page that may be closed has a cross at the end of its header',
      () async {
        final first = Tab(
          title: 'One',
          content: Label(text: 'First page'),
        );
        final second = Tab(
          title: 'Two',
          isClosable: true,
          content: Label(text: 'Second page'),
        );
        final control = TabControl(tabs: [first, second]);
        final window = Window(width: 400, height: 200, content: control);
        await window.show();
        window.updateLayout();

        expect(control.closeRect(0), Rect.zero);
        final cross = control.closeRect(1);
        final header = control.headerRect(1);
        expect(cross, isNot(Rect.zero));
        expect(header.contains(Point(cross.left + 1, cross.top + 1)), isTrue);
        expect(
          cross.right,
          closeTo(header.right - TabControl.headerPadding.right, 0.01),
        );

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);
        final lines = renderer.commands.whereType<DrawLineCommand>().toList();
        expect(
          lines.where((command) => command.paint.strokeWidth == 1.5),
          hasLength(2),
        );
      },
    );

    test(
      'a click on the cross closes the page and does not choose it',
      () async {
        final first = Tab(
          title: 'One',
          content: Label(text: 'First page'),
        );
        final second = Tab(
          title: 'Two',
          isClosable: true,
          content: Label(text: 'Second page'),
        );
        final control = TabControl(tabs: [first, second]);
        final window = Window(width: 400, height: 200, content: control);
        await window.show();
        window.updateLayout();

        final cross = control.closeRect(1);
        final position = Point(cross.left + 2, cross.top + 2);
        window.dispatchPointerDown(position);
        window.dispatchPointerUp(position);
        await Future<void>.delayed(Duration.zero);

        expect(control.tabs, hasLength(1));
        expect(control.tabs.first, same(first));
        expect(control.selectedTab, same(first));
      },
    );

    test('the program is asked before a page closes', () async {
      final first = Tab(
        title: 'One',
        content: Label(text: 'First page'),
      );
      final second = Tab(
        title: 'Two',
        isClosable: true,
        content: Label(text: 'Second page'),
      );
      final control = TabControl(tabs: [first, second]);
      final window = Window(width: 400, height: 200, content: control);
      await window.show();
      window.updateLayout();

      final asked = <Tab>[];
      control.onCloseTab = (tab) {
        asked.add(tab);
        return false;
      };

      final cross = control.closeRect(1);
      final position = Point(cross.left + 2, cross.top + 2);
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);
      await Future<void>.delayed(Duration.zero);

      expect(asked, hasLength(1));
      expect(asked.first, same(second));
      expect(control.tabs, hasLength(2));

      control.onCloseTab = (tab) => true;
      await control.closeTab(second);

      expect(control.tabs, hasLength(1));
      expect(await control.closeTab(second), isFalse);
    });

    test('the button of a new page asks the program for a page', () async {
      final first = Tab(
        title: 'One',
        content: Label(text: 'First page'),
      );
      final control = TabControl(tabs: [first]);
      final window = Window(width: 400, height: 200, content: control);
      await window.show();
      window.updateLayout();

      expect(control.newTabButtonRect, Rect.zero);

      control.showNewTabButton = true;
      window.updateLayout();

      final rect = control.newTabButtonRect;
      expect(rect, isNot(Rect.zero));
      expect(rect.left, closeTo(control.headerRect(0).right, 0.01));

      var asked = 0;
      control.onNewTab = () => asked++;
      final position = Point(rect.left + rect.width / 2, rect.top + 2);
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      expect(asked, 1);
      expect(control.selectedTab, same(first));
      expect(control.tabs, hasLength(1));
    });

    test('the pages are buttons of the tree of the semantics', () async {
      final pages = _control();
      final window = Window(width: 400, height: 200, content: pages.control);
      await window.show();
      window.updateLayout();

      final tree = window.semanticsTree;
      final first = tree.nodeFor(pages.first);
      final second = tree.nodeFor(pages.second);
      expect(first, isNotNull);
      expect(first!.role, SemanticsRole.button);
      expect(first.name, 'One');
      expect(first.state.selected, isTrue);
      expect(second!.state.selected, isFalse);
    });
  });
}
