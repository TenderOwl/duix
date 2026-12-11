import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:duix/native.dart';

/// The pages of a notebook.
///
/// The control holds the pages, and every page has a header: the title of the
/// page and the icon of it. A click on a header chooses its page, and the
/// keyboard moves the choice with the arrows and with the page up and the page
/// down keys.
///
/// The theme paints the headers the way it paints the text of the program, and
/// the line under the chosen header is the line of the accent of the theme.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final status = Label(text: 'The chosen page is the first one.');

  final tabs = TabControl(
    tabs: [
      Tab(
        title: 'Overview',
        icon: 'house',
        content: StackPanel(
          spacing: 8,
          children: [
            Label(text: 'Overview', fontSize: 18),
            Label(text: 'The first page of the notebook.'),
          ],
        ),
      ),
      Tab(
        title: 'Files',
        icon: 'folder',
        content: StackPanel(
          spacing: 8,
          children: [
            Label(text: 'Files', fontSize: 18),
            Label(text: 'The second page of the notebook.'),
          ],
        ),
      ),
      Tab(
        title: 'Settings',
        icon: 'gear',
        content: StackPanel(
          spacing: 8,
          children: [
            Label(text: 'Settings', fontSize: 18),
            Label(text: 'The third page of the notebook.'),
          ],
        ),
      ),
    ],
  );

  // The control tells about the change of the chosen page.
  tabs.addChangedListener((control, oldPage, newPage) {
    status.text = 'The chosen page is "${newPage?.title}".';
  });

  final window = Window(
    title: 'DUI — вкладки',
    width: 640,
    height: 400,
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(24),
      children: [tabs, status],
    ),
  );

  // The theme of the window paints the headers of the pages.
  window.theme = blueprintLightTheme;

  // The theme of the window holds the icons of the set.
  window.iconTheme.addAll(phosphorIcons);

  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // The control shows the content of the chosen page.
      if (tabs.selectedIndex != 0) {
        throw StateError('The control did not choose the first page.');
      }
      if (tabs.selectedTab?.title != 'Overview') {
        throw StateError('The control chose another page.');
      }

      // The theme painted the headers of the pages.
      if (tabs.labelColor.normal != const Color(0xFF1C2127)) {
        throw StateError('The theme did not reach the headers.');
      }
      if (tabs.underlineColor != const Color(0xFF2D72D2)) {
        throw StateError('The theme did not reach the line of the accent.');
      }

      // A click on a header chooses its page.
      final rect = tabs.headerRect(1);
      if (rect == Rect.zero) {
        throw StateError('The header of the page has no place.');
      }
      final position = Point(rect.left + 4, rect.top + 4);
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      if (tabs.selectedTab?.title != 'Files') {
        throw StateError('The click did not choose the page of the header.');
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
