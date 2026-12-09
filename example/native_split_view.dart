import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A window with a sidebar and a panel that stands over the content.
///
/// The window shows the two kinds of a split view of the set: the sidebar of
/// the window is a `NavigationSplitView`, and the panel on the right of the
/// content is an `OverlaySplitView`. A narrow window has no room for both,
/// so the sidebar steps over the content and the panel steps over the page.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final selected = ObservableValue<String>('Файлы');
  final properties = ObservableValue<String>('Свойства файла не выбраны');

  final sidebar = StackPanel(
    spacing: 4,
    padding: const EdgeInsets.all(12),
    children: [
      Label(text: 'Места', fontSize: 20),
      _place('Документы', selected, 'Открытые документы'),
      _place('Загрузки', selected, 'Загруженные файлы'),
      _place('Изображения', selected, 'Картинки и фотографии'),
    ],
  );

  final overlay = Border(
    padding: const EdgeInsets.all(16),
    content: StackPanel(
      spacing: 8,
      children: [
        Label(text: 'Свойства', fontSize: 18),
        Label()..bind(Label.textProperty, properties.map((v) => v).asBinding()),
      ],
    ),
  );

  final page = Border(
    padding: const EdgeInsets.all(16),
    content: StackPanel(
      spacing: 8,
      children: [
        Label()..bind(Label.textProperty, selected.map((v) => v).asBinding()),
        Label(text: 'Панель справа налезает на страницу, когда окно узкое.'),
      ],
    ),
  );

  final content = OverlaySplitView(
    content: page,
    overlay: overlay,
    overlayWidth: 260,
    minContentWidth: 320,
  );

  late final NavigationSplitView split;
  final header = DockPanel(
    children: [
      Label(text: 'Дуй', fontSize: 18),
      Button(
        content: Label(text: 'Свернуть панель'),
        onClick: () => split.collapsed = true,
      ),
      Button(
        content: Label(text: 'Показать панель'),
        onClick: () => split.showSidebar(),
      ),
    ],
  );
  DockPanel.setDock(header, Dock.top);

  split = NavigationSplitView(
    sidebar: sidebar,
    content: DockPanel(children: [header, content]),
  );

  final window = Window(
    title: 'DUI — окно с сайдбаром',
    width: 900,
    height: 560,
    content: split,
  );
  // The flag --blueprint and the flag --aqua paint the window in the theme,
  // so the split views can be seen in the themes of the set.
  final theme = _themeOf(args);
  if (theme != null) window.theme = theme;

  final application = Application(host: host);
  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      if (sidebar.bounds.left != 0 || sidebar.bounds.width != 240) {
        throw StateError('The sidebar did not take its place in the window.');
      }
      if (content.bounds.left != 240) {
        throw StateError('The content did not take the room of the sidebar.');
      }

      // The border between the sidebar and the content follows the pointer.
      window.dispatchPointerDown(Point(240, 300));
      window.dispatchPointerMove(Point(300, 300));
      window.dispatchPointerUp(Point(300, 300));
      window.updateLayout();
      if (split.sidebarWidth != 300) {
        throw StateError('The border of the split view did not follow.');
      }

      // The window is narrower than the sidebar and the room of the content
      // together: the sidebar gives the room to the content and the text of
      // its buttons has no room at all. The window must live through it.
      host.resizeWindow(window, 405, 560);
      _waitForSize(host, window, 405, 560);
      window.updateLayout();
      if (split.isCollapsed) {
        throw StateError('The window collapsed the split view too early.');
      }

      // The narrow window has no room for the sidebar, so it steps over the
      // content. The window of the system is resized here, so the split view
      // takes the same size as in a real program.
      host.resizeWindow(window, 360, 560);
      _waitForSize(host, window, 360, 560);
      window.updateLayout();
      if (!split.isCollapsed) {
        throw StateError('The narrow window did not collapse the split view.');
      }
      if (content.bounds.left != 0 || content.bounds.width != 360) {
        throw StateError('The content did not take the whole narrow window.');
      }

      // The panel of the overlay steps over the page as well.
      if (!content.isCollapsed) {
        throw StateError('The narrow window did not collapse the overlay.');
      }
      if (overlay.bounds.right != 360) {
        throw StateError('The panel did not stand over the page.');
      }

      split.showSidebar();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      window.updateLayout();
      if (!split.isSidebarShown || sidebar.bounds.left != 0) {
        throw StateError('The sidebar did not slide over the content.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native split view smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
  } finally {
    host.dispose();
  }
}

/// Waits until the window of the system takes the new size.
///
/// The resize of the window comes as an event of the system, so the window is
/// painted when the events are served. The size of the window of the system is
/// rounded to its pixels, so the size of the content is compared with a
/// tolerance of a pixel.
void _waitForSize(
  SdlSkiaHost host,
  Window window,
  double width,
  double height,
) {
  for (var round = 0; round < 200; round++) {
    final size = window.logicalSize;
    if ((size.width - width).abs() <= 1 && (size.height - height).abs() <= 1) {
      return;
    }
    host.waitForEvent(window);
    host.presentWindow(window);
  }
  throw StateError('The window did not take the new size.');
}

/// The theme of the window of the example.
///
/// The flags of the command line name the theme: `--blueprint` and `--aqua`.
/// Without them the window keeps the theme of the set.
Theme? _themeOf(List<String> args) {
  if (args.contains('--blueprint')) return blueprintLightTheme;
  if (args.contains('--aqua')) return aquaLightTheme;
  return null;
}

/// A place of the sidebar that chooses what the content shows.
UIElement _place(
  String title,
  ObservableValue<String> selected,
  String description,
) {
  final label = Label(text: title, fontSize: 15);
  return Button(content: label, onClick: () => selected.value = description);
}
