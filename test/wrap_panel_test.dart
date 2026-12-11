import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the children wrap into a new line when they do not fit', () {
    final first = _FixedElement(const Size(60, 20));
    final second = _FixedElement(const Size(60, 20));
    final third = _FixedElement(const Size(60, 20));
    final fourth = _FixedElement(const Size(60, 20));
    final panel = WrapPanel(children: [first, second, third, fourth]);

    _layout(panel);

    // The three first children fit into the line, the fourth one starts a new
    // line under them.
    expect(first.bounds, const Rect.fromLTWH(0, 0, 60, 20));
    expect(second.bounds, const Rect.fromLTWH(60, 0, 60, 20));
    expect(third.bounds, const Rect.fromLTWH(120, 0, 60, 20));
    expect(fourth.bounds, const Rect.fromLTWH(0, 20, 60, 20));
    expect(panel.desiredSize, const Size(180, 40));
  });

  test('the line takes the size of its tallest child', () {
    final low = _FixedElement(const Size(50, 10));
    final high = _FixedElement(const Size(50, 30));
    final panel = WrapPanel(children: [low, high]);

    _layout(panel);

    expect(low.bounds, const Rect.fromLTWH(0, 0, 50, 30));
    expect(high.bounds, const Rect.fromLTWH(50, 0, 50, 30));

    // The alignment of the child decides where it stands in the line.
    low.verticalAlignment = VerticalAlignment.center;

    _layout(panel);

    expect(low.bounds, const Rect.fromLTWH(0, 10, 50, 10));
  });

  test('the spacing keeps the children apart and the lines apart too', () {
    final first = _FixedElement(const Size(40, 20));
    final second = _FixedElement(const Size(40, 20));
    final third = _FixedElement(const Size(40, 20));
    final panel = WrapPanel(
      spacing: 10,
      lineSpacing: 5,
      children: [first, second, third],
    );

    _layout(panel, const Size(100, 100));

    expect(first.bounds, const Rect.fromLTWH(0, 0, 40, 20));
    expect(second.bounds, const Rect.fromLTWH(50, 0, 40, 20));
    expect(third.bounds, const Rect.fromLTWH(0, 25, 40, 20));
    expect(panel.desiredSize, const Size(90, 45));
  });

  test('a vertical panel wraps into a new column', () {
    final first = _FixedElement(const Size(20, 40));
    final second = _FixedElement(const Size(20, 40));
    final third = _FixedElement(const Size(20, 40));
    final panel = WrapPanel(
      orientation: Orientation.vertical,
      children: [first, second, third],
    );

    _layout(panel);

    expect(first.bounds, const Rect.fromLTWH(0, 0, 20, 40));
    expect(second.bounds, const Rect.fromLTWH(0, 40, 20, 40));
    expect(third.bounds, const Rect.fromLTWH(20, 0, 20, 40));
    expect(panel.desiredSize, const Size(40, 80));
  });

  test('the children that expand share the space left in the line', () {
    final fixed = _FixedElement(const Size(40, 20));
    final expanding = _FixedElement(const Size(20, 20))
      ..expandsHorizontally = true;
    final panel = WrapPanel(children: [fixed, expanding]);

    _layout(panel);

    expect(fixed.bounds, const Rect.fromLTWH(0, 0, 40, 20));
    expect(expanding.bounds, const Rect.fromLTWH(40, 0, 160, 20));
  });

  test('a horizontal panel runs from right to left in such a tree', () {
    final first = _FixedElement(const Size(40, 20));
    final second = _FixedElement(const Size(40, 20));
    final panel = WrapPanel(children: [first, second]);

    panel.flowDirection = FlowDirection.rightToLeft;
    _layout(panel);

    expect(first.bounds, const Rect.fromLTWH(160, 0, 40, 20));
    expect(second.bounds, const Rect.fromLTWH(120, 0, 40, 20));
  });

  test('a child that is wider than the panel takes a line of its own', () {
    final first = _FixedElement(const Size(40, 20));
    final wide = _FixedElement(const Size(300, 20));
    final panel = WrapPanel(children: [first, wide]);

    _layout(panel, const Size(100, 100));

    expect(first.bounds, const Rect.fromLTWH(0, 0, 40, 20));
    expect(wide.bounds, const Rect.fromLTWH(0, 20, 100, 20));
  });

  test(
    'a panel without a limit of the width keeps the children in one line',
    () {
      final first = _FixedElement(const Size(40, 20));
      final second = _FixedElement(const Size(40, 20));
      final panel = WrapPanel(children: [first, second]);

      panel.measure(const Size(double.infinity, double.infinity));

      expect(panel.desiredSize, const Size(80, 20));
    },
  );

  test('the hidden children stay out of the lines', () {
    final first = _FixedElement(const Size(40, 20));
    final hidden = _FixedElement(const Size(40, 20))..isVisible = false;
    final second = _FixedElement(const Size(40, 20));
    final panel = WrapPanel(children: [first, hidden, second]);

    _layout(panel);

    expect(first.bounds, const Rect.fromLTWH(0, 0, 40, 20));
    expect(second.bounds, const Rect.fromLTWH(40, 0, 40, 20));
    expect(panel.desiredSize, const Size(80, 20));
  });

  test('the panel rejects an invalid spacing', () {
    expect(() => WrapPanel(spacing: -1), throwsArgumentError);
    expect(() => WrapPanel(spacing: double.infinity), throwsArgumentError);
    expect(() => WrapPanel(lineSpacing: -1), throwsArgumentError);
    expect(() => WrapPanel(lineSpacing: double.nan), throwsArgumentError);

    final panel = WrapPanel();
    expect(() => panel.spacing = -1, throwsArgumentError);
    expect(() => panel.lineSpacing = double.infinity, throwsArgumentError);
    expect(panel.spacing, 0);
    expect(panel.lineSpacing, 0);
  });

  test('the orientation of the panel changes the lines', () {
    final first = _FixedElement(const Size(20, 40));
    final second = _FixedElement(const Size(20, 40));
    final panel = WrapPanel(children: [first, second]);

    _layout(panel);
    expect(second.bounds, const Rect.fromLTWH(20, 0, 20, 40));

    panel.orientation = Orientation.vertical;
    _layout(panel);
    expect(second.bounds, const Rect.fromLTWH(0, 40, 20, 40));
  });
}

void _layout(WrapPanel panel, [Size available = const Size(200, 100)]) {
  panel.measure(available);
  panel.arrange(Rect.fromLTWH(0, 0, available.width, available.height));
}

final class _FixedElement extends UIElement {
  _FixedElement(this.size);

  final Size size;

  @override
  Size measureCore(Size availableSize) => size;
}
