import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A window that changes the state of its widgets when it crosses a
/// breakpoint.
///
/// The window holds a `BreakpointView` with a `NavigationSplitView` inside it.
/// The view watches the size of the window: a narrow window gives the sidebar
/// less room and a wide one gives it more. The label in the header tells the
/// size of the window, so the change of the breakpoint is visible.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final size = ObservableValue<String>('900 × 560');

  final sidebar = StackPanel(
    spacing: 4,
    padding: const EdgeInsets.all(12),
    children: [
      Label(text: 'Места', fontSize: 20),
      Label(text: 'Документы'),
      Label(text: 'Загрузки'),
      Label(text: 'Изображения'),
    ],
  );

  final page = Border(
    padding: const EdgeInsets.all(16),
    content: StackPanel(
      spacing: 8,
      children: [
        Label(text: 'Сайдбар меняет ширину, когда окно пересекает брейкпойнт.'),
        Label(text: 'Узкое окно даёт сайдбару меньше места, широкое — больше.'),
      ],
    ),
  );

  final header = DockPanel(
    children: [
      Label(text: 'Дуй', fontSize: 18),
      Label()..bind(Label.textProperty, size.map((v) => v).asBinding()),
    ],
  );
  DockPanel.setDock(header, Dock.top);

  final split = NavigationSplitView(
    sidebar: sidebar,
    content: DockPanel(children: [header, page]),
  );

  // The view watches the size of the window and writes the width of the
  // sidebar into the split view while the condition of the breakpoint is met.
  final view = BreakpointView(
    content: split,
    breakpoints: [
      Breakpoint(
        condition: const BreakpointCondition.maxWidth(600),
        setters: [
          BreakpointSetter(
            split,
            NavigationSplitView.sidebarWidthProperty,
            200,
          ),
        ],
      ),
      Breakpoint(
        condition: const BreakpointCondition.minWidth(700),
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

  final window = Window(
    title: 'DUI — брейкпойнты',
    width: 900,
    height: 560,
    content: view,
  );
  window.addSizeChangedListener((value) {
    size.value = '${value.width.round()} × ${value.height.round()}';
  });

  final application = Application(host: host);
  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // A wide window gives the sidebar more room.
      if (split.sidebarWidth != 300) {
        throw StateError('The wide window did not apply its breakpoint.');
      }
      if (sidebar.bounds.width != 300) {
        throw StateError(
          'The sidebar did not take the room of the breakpoint.',
        );
      }

      // A narrow window gives the sidebar less room.
      host.resizeWindow(window, 560, 560);
      _waitForSize(host, window, 560, 560);
      window.updateLayout();
      if (split.sidebarWidth != 200) {
        throw StateError('The narrow window did not apply its breakpoint.');
      }
      if (sidebar.bounds.width != 200) {
        throw StateError(
          'The sidebar did not take the room of the breakpoint.',
        );
      }

      // The window grows again, so the value of the breakpoint comes back.
      host.resizeWindow(window, 900, 560);
      _waitForSize(host, window, 900, 560);
      window.updateLayout();
      if (split.sidebarWidth != 300) {
        throw StateError('The wide window did not come back.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native breakpoint view smoke passed: 3 frames rendered.');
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
