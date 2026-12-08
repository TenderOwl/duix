import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Overlay', () {
    test('the main child of the overlay takes the whole area', () async {
      final base = Label(text: 'base');
      final overlay = Overlay(child: base);
      final window = Window(width: 300, height: 200, content: overlay);
      await window.show();
      window.updateLayout();

      expect(base.bounds.width, closeTo(300, 0.001));
      expect(base.bounds.height, closeTo(200, 0.001));
    });

    test('an overlay child stands at the start of the area', () async {
      final base = Label(text: 'base');
      final badge = Label(text: 'badge');
      final overlay = Overlay(child: base)..addOverlay(badge);
      final window = Window(width: 300, height: 200, content: overlay);
      await window.show();
      window.updateLayout();

      expect(badge.bounds.left, closeTo(overlay.bounds.left, 0.001));
      expect(badge.bounds.top, closeTo(overlay.bounds.top, 0.001));
      // The overlay child keeps the size it asks for.
      expect(badge.bounds.width, lessThan(overlay.bounds.width));
    });

    test('the alignment of an overlay child says where it stands', () async {
      final base = Label(text: 'base');
      final badge = Label(text: 'badge');
      final overlay = Overlay(child: base)
        ..addOverlay(
          badge,
          horizontal: HorizontalAlignment.center,
          vertical: VerticalAlignment.bottom,
        );
      final window = Window(width: 300, height: 200, content: overlay);
      await window.show();
      window.updateLayout();

      final badgeCenter = badge.bounds.left + badge.bounds.width / 2;
      final areaCenter = overlay.bounds.left + overlay.bounds.width / 2;
      expect(badgeCenter, closeTo(areaCenter, 0.001));
      expect(badge.bounds.bottom, closeTo(overlay.bounds.bottom, 0.001));
    });

    test('the stretched overlay child takes the whole area', () async {
      final base = Label(text: 'base');
      final cover = Label(text: 'cover');
      final overlay = Overlay(child: base)
        ..addOverlay(
          cover,
          horizontal: HorizontalAlignment.stretch,
          vertical: VerticalAlignment.stretch,
        );
      final window = Window(width: 300, height: 200, content: overlay);
      await window.show();
      window.updateLayout();

      expect(cover.bounds.width, closeTo(overlay.bounds.width, 0.001));
      expect(cover.bounds.height, closeTo(overlay.bounds.height, 0.001));
    });

    test(
      'the overlay child stands at the end in a right to left tree',
      () async {
        final base = Label(text: 'base');
        final badge = Label(text: 'badge');
        final overlay = Overlay(child: base)
          ..flowDirection = FlowDirection.rightToLeft;
        overlay.addOverlay(badge);
        final window = Window(width: 300, height: 200, content: overlay);
        await window.show();
        window.updateLayout();

        expect(badge.bounds.right, closeTo(overlay.bounds.right, 0.001));
        expect(badge.bounds.top, closeTo(overlay.bounds.top, 0.001));
      },
    );

    test('the overlay that stands on top takes the press', () async {
      final base = Label(text: 'base');
      final badge = Label(text: 'badge');
      final overlay = Overlay(child: base)..addOverlay(badge);
      final window = Window(width: 300, height: 200, content: overlay);
      await window.show();
      window.updateLayout();

      final onBadge = overlay.hitTest(
        Point(overlay.bounds.left + 2, overlay.bounds.top + 2),
      );
      expect(onBadge, same(badge));

      // The press that misses the overlay child reaches the main child.
      final onBase = overlay.hitTest(
        Point(overlay.bounds.right - 2, overlay.bounds.bottom - 2),
      );
      expect(onBase, same(base));
    });

    test('the overlay child keeps its alignment when it is moved', () async {
      final badge = Label(text: 'badge');
      final overlay = Overlay(child: Label(text: 'base'))
        ..addOverlay(
          badge,
          horizontal: HorizontalAlignment.end,
          vertical: VerticalAlignment.bottom,
        );
      final window = Window(width: 300, height: 200, content: overlay);
      await window.show();
      window.updateLayout();

      expect(overlay.alignmentOf(badge).horizontal, HorizontalAlignment.end);
      expect(overlay.alignmentOf(badge).vertical, VerticalAlignment.bottom);
      expect(badge.bounds.right, closeTo(overlay.bounds.right, 0.001));
    });
  });
}
