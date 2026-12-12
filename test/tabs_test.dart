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
