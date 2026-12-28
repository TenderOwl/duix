import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A theme that holds the scale of the grid and nothing else.
const _scaledTheme = Theme(name: 'scaled', scale: ThemeScale());

void main() {
  group('the grid of the spacing', () {
    test('holds six steps and zero', () {
      expect(Spacing.values, <double>[4, 8, 12, 16, 24, 32]);
      for (final step in Spacing.values) {
        expect(Spacing.contains(step), isTrue, reason: 'step $step');
      }
      expect(Spacing.contains(0), isTrue);
      expect(Spacing.contains(6), isFalse);
      expect(Spacing.contains(20), isFalse);
    });

    test('takes the smaller step between two steps', () {
      expect(Spacing.nearest(20), 16);
      expect(Spacing.nearest(5), 4);
      expect(Spacing.nearest(30), 32);
      expect(Spacing.nearest(2), 0);
      expect(Spacing.nearest(-8), 0);
    });
  });

  group('the concentric radius', () {
    test('is the outer radius without the inset', () {
      expect(Radii.concentric(12, 4), 8);
      expect(Radii.concentric(12, 8), 4);
      expect(Radii.concentric(8, 0), 8);
    });

    test('leaves square corners when the inset takes the whole radius', () {
      expect(Radii.concentric(12, 12), 0);
      expect(Radii.concentric(12, 16), 0);
    });
  });

  group('the scale of a theme', () {
    test('is nothing for a theme that holds none', () {
      final surface = Surface()..padding = const EdgeInsets.all(10);
      Window(content: surface);

      expect(surface.padding, const EdgeInsets.all(10));
    });

    test('takes the steps of the theme', () {
      final surface = Surface();
      Window(content: surface).theme = const Theme(
        name: 'scaled',
        scale: ThemeScale(),
        styles: [
          Style<Surface>(
            setters: [DuiSetter(Surface.paddingProperty, EdgeInsets.all(16))],
          ),
        ],
      );

      expect(surface.padding, const EdgeInsets.all(16));
    });

    test('fails an assertion on a spacing that is not a step', () {
      final surface = Surface();
      Window(content: surface).theme = _scaledTheme;
      surface.padding = const EdgeInsets.all(10);

      expect(() => surface.padding, throwsA(isA<AssertionError>()));
    });

    test('fails an assertion on a gap that is not a step', () {
      final dialog = Dialog(
        title: 'Title',
        content: Label(text: 'Body'),
      );
      Window(content: dialog).theme = _scaledTheme;
      dialog.actionsGap = 10;

      expect(() => dialog.actionsGap, throwsA(isA<AssertionError>()));
    });

    test('leaves the properties that no scale measures alone', () {
      final surface = Surface();
      Window(content: surface).theme = _scaledTheme;
      surface.cornerRadius = 7;

      expect(surface.cornerRadius, 7);
    });

    test('reaches the descendants of an element that holds the theme', () {
      final surface = Surface();
      final root = StackPanel(children: [surface]);
      Window(content: root).theme = _scaledTheme;
      surface.padding = const EdgeInsets.all(6);

      expect(() => surface.padding, throwsA(isA<AssertionError>()));
    });

    test('reaches a theme that continues a theme with a scale', () {
      const child = Theme(name: 'child', parent: _scaledTheme);
      final surface = Surface();
      Window(content: surface).theme = child;
      surface.padding = const EdgeInsets.all(6);

      expect(child.allScale, isNotNull);
      expect(() => surface.padding, throwsA(isA<AssertionError>()));
    });

    test('keeps a spacing that a theme without a scale holds', () {
      const theme = Theme(
        name: 'free',
        styles: [
          Style<Surface>(
            setters: [DuiSetter(Surface.paddingProperty, EdgeInsets.all(10))],
          ),
        ],
      );
      final surface = Surface();
      Window(content: surface).theme = theme;

      expect(surface.padding, const EdgeInsets.all(10));
    });

    test('brings the margin to the scale', () {
      final label = Label(text: 'Text');
      Window(content: label).theme = _scaledTheme;
      label.margin = const EdgeInsets.only(left: 10);

      expect(() => label.margin, throwsA(isA<AssertionError>()));
    });

    test('keeps a margin that is a step of the scale', () {
      final label = Label(text: 'Text');
      Window(content: label).theme = _scaledTheme;
      label.margin = const EdgeInsets.symmetric(horizontal: 8, vertical: 4);

      expect(
        label.margin,
        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      );
    });
  });

  group('the scale itself', () {
    test('takes the closest step of its own steps', () {
      const scale = ThemeScale(spacing: <double>[8, 16]);

      expect(scale.allowsSpacing(8), isTrue);
      expect(scale.allowsSpacing(0), isTrue);
      expect(scale.allowsSpacing(4), isFalse);
      expect(scale.nearestSpacing(4), 0);
      expect(scale.nearestSpacing(12), 8);
      expect(scale.nearestSpacing(14), 16);
    });

    test('brings every side of a padding to the scale', () {
      const scale = ThemeScale();

      expect(
        scale.governInsets(const EdgeInsets.all(8), 'padding'),
        const EdgeInsets.all(8),
      );
    });
  });
}
