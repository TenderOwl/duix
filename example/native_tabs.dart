import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:duix/native.dart';

/// The pages of a program.
///
/// The view holds the pages and shows one of them, the bar shows the button of
/// every page and keeps them in step with the view, and the overview is a page
/// that shows all the pages at once.
///
/// The theme paints the buttons of the pages the way it paints the text of the
/// program, and the line under the chosen page is the line of the accent of
/// the theme.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final status = Label(text: 'The chosen page is the first one.');

  final overview = TabOverview();
  final view = TabView(
    pages: [
      TabPage(
        title: 'Home',
        icon: 'house',
        content: StackPanel(
          spacing: 8,
          children: [
            Label(text: 'Home', fontSize: 18),
            Label(text: 'The first page of the program.'),
          ],
        ),
      ),
      TabPage(
        title: 'Files',
        icon: 'folder',
        isClosable: true,
        content: StackPanel(
          spacing: 8,
          children: [
            Label(text: 'Files', fontSize: 18),
            Label(text: 'The second page of the program.'),
          ],
        ),
      ),
      TabPage(
        title: 'Settings',
        icon: 'gear',
        content: StackPanel(
          spacing: 8,
          children: [
            Label(text: 'Settings', fontSize: 18),
            Label(text: 'The third page of the program.'),
          ],
        ),
      ),
      overview,
    ],
  );

  // The view tells about the change of the chosen page.
  view.addChangedListener((control, oldPage, newPage) {
    status.text = 'The chosen page is "${newPage?.title}".';
  });

  final bar = TabBar(view: view);

  final window = Window(
    title: 'DUI — вкладки',
    width: 640,
    height: 400,
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(24),
      children: [bar, view, status],
    ),
  );

  // The theme of the window paints the buttons of the pages.
  window.theme = blueprintLightTheme;

  // The theme of the window holds the icons of the set.
  window.iconTheme.addAll(phosphorIcons);

  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // The view shows the content of the chosen page.
      if (view.selectedIndex != 0) {
        throw StateError('The view did not choose the first page.');
      }
      if (view.selectedPage?.title != 'Home') {
        throw StateError('The view chose another page.');
      }

      // The bar shows the button of every page.
      if (bar.buttons.length != 4) {
        throw StateError('The bar did not show the buttons of the pages.');
      }

      // The theme painted the buttons of the pages.
      final button = bar.buttons.first;
      if (button.labelColor.normal != const Color(0xFF5C7080)) {
        throw StateError('The theme did not reach the buttons of the pages.');
      }
      if (button.underlineColor != const Color(0xFF2D72D2)) {
        throw StateError('The theme did not reach the line of the accent.');
      }

      // A click on a button chooses its page.
      final bounds = button.bounds;
      final position = Point(bounds.left + 4, bounds.top + 4);
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      if (view.selectedPage?.title != 'Home') {
        throw StateError('The click did not choose the page of the button.');
      }

      // The overview shows the pages of the view.
      final last = bar.buttons.last;
      final overviewPosition = Point(
        last.bounds.left + last.bounds.width / 2,
        last.bounds.top + last.bounds.height / 2,
      );
      window.dispatchPointerDown(overviewPosition);
      window.dispatchPointerUp(overviewPosition);
      window.updateLayout();

      if (view.selectedPage != overview) {
        throw StateError('The overview did not come to the front.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native tabs smoke passed: 3 frames rendered.');
    } else {
      await host.runWindow(window);
    }
  } finally {
    host.dispose();
  }
}
