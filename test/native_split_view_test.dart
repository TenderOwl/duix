@Tags(['native'])
library;

import 'package:duix/dui.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:test/test.dart';

/// The split views on the native backend.
void main() {
  test('the text of a squeezed pane does not break the window', () async {
    final host = await SdlSkiaHost.initialize();
    final label = Label(text: 'Документы', fontSize: 15);
    final sidebar = StackPanel(
      spacing: 4,
      padding: const EdgeInsets.all(12),
      children: [Button(content: label)],
    );
    final split = NavigationSplitView(
      sidebar: sidebar,
      content: Label(text: 'content'),
    );
    final window = Window(width: 900, height: 400, content: split);
    window.theme = blueprintLightTheme;
    try {
      await host.showWindow(window);
      window.updateLayout();
      host.presentWindow(window);

      // The window is narrower than the sidebar and the room of the content
      // together, so the sidebar gives the room to the content and the text of
      // the button has no room at all. The native backend cannot build a text
      // layout without a width, so the window must live without it.
      window.resize(405, 400);
      window.updateLayout();
      host.presentWindow(window);

      expect(label.bounds.width, 0);
      expect(label.bounds.height, 0);

      // The window grows again and the text of the sidebar comes back.
      window.resize(900, 400);
      window.updateLayout();
      host.presentWindow(window);

      expect(label.bounds.width, greaterThan(0));
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}
