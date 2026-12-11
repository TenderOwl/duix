import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('a vertical box stacks its children with spacing between them', () {
    final first = _FixedElement(const Size(30, 20));
    final second = _FixedElement(const Size(50, 10));
    final box = Box(spacing: 5, children: [first, second]);

    _layout(box);

    expect(box.desiredSize, const Size(50, 35));
    expect(first.bounds, const Rect.fromLTWH(0, 0, 200, 20));
    expect(second.bounds, const Rect.fromLTWH(0, 25, 200, 10));
  });

  test('a horizontal box runs from right to left in such a tree', () {
    final first = _FixedElement(const Size(20, 20));
    final second = _FixedElement(const Size(30, 10));
    final box = Box(
      orientation: Orientation.horizontal,
      spacing: 4,
      children: [first, second],
    );

    _layout(box);

    expect(box.desiredSize, const Size(54, 20));
    expect(first.bounds, const Rect.fromLTWH(0, 0, 20, 100));
    expect(second.bounds, const Rect.fromLTWH(24, 0, 30, 100));

    box.flowDirection = FlowDirection.rightToLeft;
    _layout(box);

    expect(first.bounds, const Rect.fromLTWH(180, 0, 20, 100));
    expect(second.bounds, const Rect.fromLTWH(146, 0, 30, 100));
  });

  test('a homogeneous box gives every child the same size along the axis', () {
    final small = _FixedElement(const Size(20, 10));
    final large = _FixedElement(const Size(50, 30));
    final box = Box(
      orientation: Orientation.horizontal,
      homogeneous: true,
      children: [small, large],
    );

    _layout(box);

    expect(box.desiredSize, const Size(100, 30));
    expect(small.bounds, const Rect.fromLTWH(0, 0, 50, 100));
    expect(large.bounds, const Rect.fromLTWH(50, 0, 50, 100));
  });

  test('the children that expand share the space that is left over', () {
    final fixed = _FixedElement(const Size(40, 20));
    final expanding = _FixedElement(const Size(20, 20))..isExpanding = true;
    final box = Box(
      orientation: Orientation.horizontal,
      spacing: 10,
      children: [fixed, expanding],
    );

    _layout(box);

    expect(fixed.bounds, const Rect.fromLTWH(0, 0, 40, 100));
    expect(expanding.bounds, const Rect.fromLTWH(50, 0, 150, 100));
  });

  test('a child asks for the free space along its own axis only', () {
    final fixed = _FixedElement(const Size(40, 20));
    final horizontal = _FixedElement(const Size(20, 20))
      ..expandsHorizontally = true;
    final box = Box(
      orientation: Orientation.horizontal,
      spacing: 10,
      children: [fixed, horizontal],
    );

    _layout(box);

    // The child asks for the free space along the width, and the box gives
    // it to the child that asked for it.
    expect(fixed.bounds, const Rect.fromLTWH(0, 0, 40, 100));
    expect(horizontal.bounds, const Rect.fromLTWH(50, 0, 150, 100));

    // The other axis asks for nothing, so the space stays where it is.
    final plain = _FixedElement(const Size(40, 20));
    final vertical = _FixedElement(const Size(20, 20))
      ..expandsVertically = true;
    final tallBox = Box(
      orientation: Orientation.horizontal,
      spacing: 10,
      children: [plain, vertical],
    );

    _layout(tallBox);

    expect(plain.bounds, const Rect.fromLTWH(0, 0, 40, 100));
    expect(vertical.bounds, const Rect.fromLTWH(50, 0, 20, 100));
  });

  test('the shorthand of the expansion asks for both axes', () {
    final element = _FixedElement(const Size(10, 10));

    expect(element.isExpanding, isFalse);

    element.isExpanding = true;

    expect(element.expandsHorizontally, isTrue);
    expect(element.expandsVertically, isTrue);
    expect(element.isExpanding, isTrue);

    element.expandsVertically = false;

    expect(element.isExpanding, isFalse);
    expect(element.expandsHorizontally, isTrue);
  });

  test('the margins of the box keep the children away from its edges', () {
    final child = _FixedElement(const Size(30, 20));
    final box = Box(margins: const EdgeInsets.all(10), children: [child]);

    _layout(box);

    expect(box.desiredSize, const Size(50, 40));
    expect(box.bounds, const Rect.fromLTWH(10, 10, 180, 80));
    expect(child.bounds, const Rect.fromLTWH(10, 10, 180, 20));
  });

  test('the margins can be written side by side', () {
    final box = Box(margins: const EdgeInsets.all(10));

    box.marginTop = 4;
    box.marginLeft = 0;

    expect(
      box.margins,
      const EdgeInsets.only(left: 0, top: 4, right: 10, bottom: 10),
    );
    expect(box.margins, box.margin);
    expect(box.marginRight, 10);
    expect(box.marginBottom, 10);
  });

  test('an invisible child takes no space', () {
    final visible = _FixedElement(const Size(20, 10));
    final hidden = _FixedElement(const Size(100, 50))..isVisible = false;
    final box = Box(spacing: 5, children: [visible, hidden]);

    _layout(box);

    expect(box.desiredSize, const Size(20, 10));
    expect(visible.bounds, const Rect.fromLTWH(0, 0, 200, 10));
    expect(hidden.bounds, Rect.zero);
  });

  test('the properties of the box lay it out again', () {
    final first = _FixedElement(const Size(20, 20));
    final second = _FixedElement(const Size(30, 20));
    final box = Box(
      orientation: Orientation.horizontal,
      children: [first, second],
    );

    _layout(box);
    expect(first.bounds, const Rect.fromLTWH(0, 0, 20, 100));
    expect(second.bounds, const Rect.fromLTWH(20, 0, 30, 100));

    box.spacing = 10;
    _layout(box);
    expect(second.bounds, const Rect.fromLTWH(30, 0, 30, 100));

    box.homogeneous = true;
    _layout(box);
    expect(first.bounds, const Rect.fromLTWH(0, 0, 30, 100));
    expect(second.bounds, const Rect.fromLTWH(40, 0, 30, 100));

    box.orientation = Orientation.vertical;
    _layout(box);
    expect(first.bounds, const Rect.fromLTWH(0, 0, 200, 20));
    expect(second.bounds, const Rect.fromLTWH(0, 30, 200, 20));
  });

  test('append, prepend and appendAfter place the children', () {
    final first = _FixedElement(const Size(10, 10));
    final second = _FixedElement(const Size(10, 10));
    final third = _FixedElement(const Size(10, 10));
    final fourth = _FixedElement(const Size(10, 10));
    final box = Box(children: [first]);

    box.append(second);
    box.prepend(third);
    expect(box.children, [third, first, second]);

    box.appendAfter(fourth, first);
    expect(box.children, [third, first, fourth, second]);

    // A null sibling puts the child at the beginning, as GTK does.
    final fifth = _FixedElement(const Size(10, 10));
    box.appendAfter(fifth, null);
    expect(box.children, [fifth, third, first, fourth, second]);

    // The last sibling puts the child at the end.
    final sixth = _FixedElement(const Size(10, 10));
    box.appendAfter(sixth, second);
    expect(box.children, [fifth, third, first, fourth, second, sixth]);
  });

  test('remove and reorderAfter change the order of the children', () {
    final first = _FixedElement(const Size(10, 10));
    final second = _FixedElement(const Size(10, 10));
    final third = _FixedElement(const Size(10, 10));
    final box = Box(children: [first, second, third]);

    box.remove(second);
    expect(box.children, [first, third]);
    expect(second.logicalParent, isNull);

    box.reorderAfter(third, null);
    expect(box.children, [third, first]);

    box.reorderAfter(third, first);
    expect(box.children, [first, third]);

    // Moving a child after itself leaves the order alone.
    box.reorderAfter(first, first);
    expect(box.children, [first, third]);
  });

  test('a moved child stays mounted and keeps its parent', () {
    final first = _FixedElement(const Size(20, 20));
    final second = _FixedElement(const Size(20, 20));
    final box = Box(children: [first, second]);
    final window = Window(width: 200, height: 100, content: box);
    window.updateLayout();

    expect(first.isMounted, isTrue);
    expect(first.bounds, const Rect.fromLTWH(0, 0, 200, 20));

    box.reorderAfter(second, null);
    window.updateLayout();

    expect(box.children.first, same(second));
    expect(second.isMounted, isTrue);
    expect(second.logicalParent, same(box));
    expect(second.bounds, const Rect.fromLTWH(0, 0, 200, 20));
    expect(first.bounds, const Rect.fromLTWH(0, 20, 200, 20));
  });

  test('the box rejects a child and a sibling it does not hold', () {
    final foreign = _FixedElement(const Size(10, 10));
    final other = Box(children: [foreign]);
    final box = Box();

    expect(() => box.remove(foreign), throwsArgumentError);
    expect(
      () => box.appendAfter(_FixedElement(Size.zero), foreign),
      throwsArgumentError,
    );
    expect(() => box.reorderAfter(foreign, null), throwsArgumentError);
    expect(() => box.reorderAfter(foreign, foreign), throwsArgumentError);
    expect(() => box.append(foreign), throwsStateError);
    expect(box.children, isEmpty);
    expect(other.children, [foreign]);
  });

  test('the box rejects invalid spacing and margins', () {
    expect(() => Box(spacing: -1), throwsArgumentError);
    expect(() => Box(spacing: double.infinity), throwsArgumentError);

    final box = Box();
    expect(() => box.spacing = -1, throwsArgumentError);
    expect(() => box.spacing = double.nan, throwsArgumentError);
    expect(() => box.margins = const EdgeInsets.all(-1), throwsArgumentError);
    expect(() => box.marginTop = double.nan, throwsArgumentError);
    expect(box.spacing, 0);
    expect(box.margins, EdgeInsets.zero);
  });

  test('insert and moveTo reject a place outside the list', () {
    final child = _FixedElement(const Size(10, 10));
    final box = Box(children: [child]);

    expect(
      () => box.children.insert(2, _FixedElement(Size.zero)),
      throwsRangeError,
    );
    expect(
      () => box.children.insert(-1, _FixedElement(Size.zero)),
      throwsRangeError,
    );
    expect(() => box.children.moveTo(1, child), throwsRangeError);
    expect(
      () => box.children.moveTo(0, _FixedElement(Size.zero)),
      throwsArgumentError,
    );
    expect(box.children, [child]);
  });
}

void _layout(Box box, [Size available = const Size(200, 100)]) {
  box.measure(available);
  box.arrange(Rect.fromLTWH(0, 0, available.width, available.height));
}

final class _FixedElement extends UIElement {
  _FixedElement(this.size);

  final Size size;

  @override
  Size measureCore(Size availableSize) => size;
}
