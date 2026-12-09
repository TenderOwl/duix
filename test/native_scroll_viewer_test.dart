@Tags(['native'])
library;

import 'package:duix/dui.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:test/test.dart';

/// The number of the steps that the page of the test scrolls.
const _scrollSteps = 10;

/// Builds a content that is taller than the viewport of the test window.
UIElement _buildContent() {
  return StackPanel(
    children: [
      for (var index = 0; index < 40; index++) Label(text: 'Строка $index'),
    ],
  );
}

/// Builds a page with a header, a footer and a scrolling body.
///
/// The header and the footer span the whole width of the window, and the cards
/// of the body fill the width of the viewport. A theme paints a card, a header
/// and a button with a shadow or a gradient, and such a shape is expensive to
/// draw, so the backend keeps its drawing in a cache.
({DockPanel panel, ScrollViewer viewer}) _buildThemedPage() {
  final header = Border(
    padding: const EdgeInsets.all(12),
    content: Label(text: 'Заголовок'),
  );
  DockPanel.setDock(header, Dock.top);

  final footer = Border(
    padding: const EdgeInsets.all(12),
    content: Label(text: 'Подвал'),
  );
  DockPanel.setDock(footer, Dock.bottom);

  final body = ScrollViewer(
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(12),
      children: [
        for (var index = 0; index < 8; index++)
          Border(
            padding: const EdgeInsets.all(12),
            content: StackPanel(
              spacing: 8,
              children: [
                Label(text: 'Карточка $index'),
                Button(content: Label(text: 'Кнопка $index')),
              ],
            ),
          ),
      ],
    ),
  );

  return (panel: DockPanel(children: [header, footer, body]), viewer: body);
}

void main() {
  test(
    'native ScrollViewer drags its thumb and scrolls with the keyboard',
    () async {
      final host = await SdlSkiaHost.initialize();
      final viewer = ScrollViewer(content: _buildContent());
      final window = Window(width: 320, height: 200, content: viewer);
      try {
        await host.showWindow(window);
        window.updateLayout();

        expect(
          viewer.isVerticalScrollBarVisible,
          isTrue,
          reason: 'the content must overflow the viewport',
        );
        final maximumOffset = viewer.extentHeight - viewer.viewportHeight;
        expect(maximumOffset, greaterThan(0));

        final thumb = viewer.verticalThumbRect;
        final track = viewer.verticalTrackRect;
        final travel = track.height - thumb.height;
        expect(travel, greaterThan(0));
        final start = Point(
          thumb.left + thumb.width / 2,
          thumb.top + thumb.height / 2,
        );

        // Dragging the thumb over the whole free track length scrolls to the end.
        window.dispatchPointerDown(start);
        expect(window.hasPointerCapture(viewer.verticalScrollBar), isTrue);
        window.dispatchPointerMove(Point(start.x, start.y + travel));
        expect(viewer.verticalOffset, closeTo(maximumOffset, 0.001));

        window.updateLayout();
        expect(viewer.verticalThumbRect.bottom, closeTo(track.bottom, 0.001));

        // The offset stays inside the boundaries while the drag continues.
        window.dispatchPointerMove(Point(start.x, start.y + travel * 2));
        expect(viewer.verticalOffset, closeTo(maximumOffset, 0.001));
        window.dispatchPointerMove(Point(start.x, start.y - travel * 2));
        expect(viewer.verticalOffset, 0);

        window.dispatchPointerUp(start);
        expect(window.hasPointerCapture(viewer.verticalScrollBar), isFalse);

        // A click on the track below the thumb scrolls by one viewport.
        window.dispatchPointerDown(
          Point(track.left + track.width / 2, track.bottom - 3),
        );
        window.dispatchPointerUp(
          Point(track.left + track.width / 2, track.bottom - 3),
        );
        expect(viewer.verticalOffset, closeTo(viewer.viewportHeight, 0.001));

        // The keyboard scrolls the viewer when it owns the focus.
        expect(viewer.focus(), isTrue);
        window.dispatchKeyDown('down');
        expect(
          viewer.verticalOffset,
          closeTo(
            viewer.viewportHeight + ScrollViewer.lineScrollDistance,
            0.001,
          ),
        );
        window.dispatchKeyDown('pageup');
        expect(
          viewer.verticalOffset,
          closeTo(ScrollViewer.lineScrollDistance, 0.001),
        );
        window.dispatchKeyDown('end');
        expect(viewer.verticalOffset, closeTo(maximumOffset, 0.001));
        window.dispatchKeyDown('home');
        expect(viewer.verticalOffset, 0);

        // The content follows the offset after the layout pass.
        window.dispatchKeyDown('pagedown');
        window.updateLayout();
        expect(
          viewer.content!.bounds.top,
          closeTo(viewer.viewportRect.top - viewer.verticalOffset, 0.001),
        );
      } finally {
        await host.closeWindow(window);
        host.dispose();
      }
    },
  );

  test(
    'native ScrollViewer keeps the drawings of a themed page while it scrolls',
    () async {
      final host = await SdlSkiaHost.initialize();
      try {
        for (final theme in <Theme>[blueprintLightTheme, aquaLightTheme]) {
          final page = _buildThemedPage();
          final window = Window(width: 320, height: 200, content: page.panel);
          window.theme = theme;
          await host.showWindow(window);
          try {
            window.updateLayout();
            host.presentWindow(window);
            // The first frame fills the cache of the drawings.
            host.presentWindow(window);

            final before = host.shapeCacheStatsFor(window)!;
            expect(
              before.draws,
              greaterThan(0),
              reason: 'the theme must paint shapes with a shadow or a gradient',
            );
            expect(
              before.entries,
              greaterThan(0),
              reason: 'the cache must hold the drawings of the shapes',
            );

            // The page scrolls, and the shapes of the body move with it.
            for (var step = 0; step < _scrollSteps; step++) {
              page.viewer.scrollTo(vertical: step * 24.0);
              window.updateLayout();
              host.presentWindow(window);
            }
            final after = host.shapeCacheStatsFor(window)!;

            // The page scrolls with a fraction, like the handle of the scroll
            // bar does when it is dragged.
            final beforeFraction = host.shapeCacheStatsFor(window)!;
            for (var step = 0; step < _scrollSteps; step++) {
              page.viewer.scrollTo(vertical: step * 24.0 + 0.4);
              window.updateLayout();
              host.presentWindow(window);
            }
            final afterFraction = host.shapeCacheStatsFor(window)!;

            // A shape that is drawn at once is drawn again in every frame, and
            // the blur of its shadow costs more than a frame, so the page
            // would stutter while it scrolls.
            expect(
              after.direct - before.direct,
              0,
              reason: 'the shapes of the page must not be drawn at once',
            );
            expect(
              afterFraction.direct - before.direct,
              0,
              reason: 'the shapes of the page must not be drawn at once',
            );
            expect(
              after.evictions - before.evictions,
              0,
              reason: 'the cache of the drawings must not start over',
            );

            // The shapes of the page keep their drawings while the page
            // scrolls. Only the handles of the scroll bars move on their own,
            // and the theme of Aqua paints them with a gradient, so they take
            // a new drawing in every frame.
            expect(
              after.misses - before.misses,
              lessThanOrEqualTo(3 * _scrollSteps),
              reason: 'the shapes of the page must keep their drawings',
            );
            expect(
              afterFraction.misses - beforeFraction.misses,
              lessThanOrEqualTo(3 * _scrollSteps),
              reason: 'the shapes of the page must keep their drawings',
            );
          } finally {
            await host.closeWindow(window);
          }
        }
      } finally {
        host.dispose();
      }
    },
  );
}
