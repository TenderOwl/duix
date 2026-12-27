import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('the space of Oklch', () {
    test('gives the black and the white of the screen', () {
      expect(oklch(0, 0, 0), const Color(0xFF000000));
      expect(oklch(1, 0, 0), const Color(0xFFFFFFFF));
    });

    test('gives a gray of the lightness that it names', () {
      // A gray of the middle of the space stands at the middle of the space
      // of the screen.
      final middle = oklch(0.5, 0, 0);
      expect(middle.red, closeTo(99, 1));
      expect(middle.green, closeTo(99, 1));
      expect(middle.blue, closeTo(99, 1));
    });

    test('gives the layers of the dark theme of the set', () {
      // The canvas of the content, the card above it and the sidebar under it
      // are steps of the lightness apart.
      expect(oklch(0.180, 0.012, 255), const Color(0xFF0E1217));
      expect(oklch(0.215, 0.012, 255), const Color(0xFF161A1F));
      expect(oklch(0.254, 0.014, 255), const Color(0xFF1E2329));
    });

    test('keeps the alpha of the color', () {
      expect(oklch(0.5, 0, 0, alpha: 0x40).alpha, 0x40);
      expect(oklch(0.5, 0, 0, alpha: 0x40).red, oklch(0.5, 0, 0).red);
    });

    test('turns a layer into its color', () {
      expect(const Oklch(0.180, 0.012, 255).toColor(), const Color(0xFF0E1217));
      expect(const Oklch(0.180, 0.012, 255).toColor(alpha: 0x40).alpha, 0x40);
    });

    test('cuts a color that the screen cannot show', () {
      // A color that stands outside of the space of the screen comes back
      // inside of it, so the screen never shows a broken color.
      final color = oklch(0.5, 0.4, 0);
      expect(color.red, inInclusiveRange(0, 255));
      expect(color.green, inInclusiveRange(0, 255));
      expect(color.blue, inInclusiveRange(0, 255));
    });
  });
}
