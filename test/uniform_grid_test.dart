import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the children stand in equal cells', () {
    final children = List.generate(
      4,
      (index) => _FixedElement(const Size(10, 10)),
    );
    final grid = UniformGrid(columns: 2, children: children);

    _layout(grid);

    expect(children[0].bounds, const Rect.fromLTWH(0, 0, 100, 50));
    expect(children[1].bounds, const Rect.fromLTWH(100, 0, 100, 50));
    expect(children[2].bounds, const Rect.fromLTWH(0, 50, 100, 50));
    expect(children[3].bounds, const Rect.fromLTWH(100, 50, 100, 50));
    expect(grid.desiredSize, const Size(200, 100));
  });

  test('the rows are counted from the children', () {
    final children = List.generate(
      5,
      (index) => _FixedElement(const Size(10, 10)),
    );
    final grid = UniformGrid(columns: 3, children: children);

    _layout(grid, const Size(300, 100));

    expect(children[0].bounds, const Rect.fromLTWH(0, 0, 100, 50));
    expect(children[1].bounds, const Rect.fromLTWH(100, 0, 100, 50));
    expect(children[2].bounds, const Rect.fromLTWH(200, 0, 100, 50));
    expect(children[3].bounds, const Rect.fromLTWH(0, 50, 100, 50));
    expect(children[4].bounds, const Rect.fromLTWH(100, 50, 100, 50));
  });

  test('the columns are counted from the children', () {
    final children = List.generate(
      3,
      (index) => _FixedElement(const Size(10, 10)),
    );
    final grid = UniformGrid(rows: 2, children: children);

    _layout(grid, const Size(200, 100));

    expect(children[0].bounds, const Rect.fromLTWH(0, 0, 100, 50));
    expect(children[1].bounds, const Rect.fromLTWH(100, 0, 100, 50));
    expect(children[2].bounds, const Rect.fromLTWH(0, 50, 100, 50));
  });

  test('without a count every child stands in a column of its own', () {
    final children = List.generate(
      3,
      (index) => _FixedElement(const Size(10, 10)),
    );
    final grid = UniformGrid(children: children);

    _layout(grid, const Size(200, 300));

    expect(children[0].bounds, const Rect.fromLTWH(0, 0, 200, 100));
    expect(children[1].bounds, const Rect.fromLTWH(0, 100, 200, 100));
    expect(children[2].bounds, const Rect.fromLTWH(0, 200, 200, 100));
  });

  test('the spacing keeps the cells apart', () {
    final children = List.generate(
      4,
      (index) => _FixedElement(const Size(10, 10)),
    );
    final grid = UniformGrid(columns: 2, spacing: 10, children: children);

    _layout(grid, const Size(210, 110));

    expect(children[0].bounds, const Rect.fromLTWH(0, 0, 100, 50));
    expect(children[1].bounds, const Rect.fromLTWH(110, 0, 100, 50));
    expect(children[2].bounds, const Rect.fromLTWH(0, 60, 100, 50));
    expect(children[3].bounds, const Rect.fromLTWH(110, 60, 100, 50));
    expect(grid.desiredSize, const Size(210, 110));
  });

  test('a cell without a limit takes the size of the largest child', () {
    final first = _FixedElement(const Size(20, 10));
    final second = _FixedElement(const Size(30, 15));
    final grid = UniformGrid(columns: 2, children: [first, second]);

    grid.measure(const Size(double.infinity, double.infinity));

    expect(grid.desiredSize, const Size(60, 15));
  });

  test('the hidden children are not counted', () {
    final first = _FixedElement(const Size(10, 10));
    final hidden = _FixedElement(const Size(10, 10))..isVisible = false;
    final second = _FixedElement(const Size(10, 10));
    final grid = UniformGrid(columns: 2, children: [first, hidden, second]);

    _layout(grid);

    expect(first.bounds, const Rect.fromLTWH(0, 0, 100, 100));
    expect(second.bounds, const Rect.fromLTWH(100, 0, 100, 100));
  });

  test('the alignment of the child decides where it stands in its cell', () {
    final child = _FixedElement(const Size(20, 10));
    final grid = UniformGrid(columns: 1, children: [child]);

    child.horizontalAlignment = HorizontalAlignment.center;
    child.verticalAlignment = VerticalAlignment.center;
    _layout(grid);

    expect(child.bounds, const Rect.fromLTWH(90, 45, 20, 10));
  });

  test('the grid rejects an invalid count and an invalid spacing', () {
    expect(() => UniformGrid(columns: -1), throwsArgumentError);
    expect(() => UniformGrid(rows: -1), throwsArgumentError);
    expect(() => UniformGrid(spacing: -1), throwsArgumentError);
    expect(() => UniformGrid(spacing: double.infinity), throwsArgumentError);

    final grid = UniformGrid();
    expect(() => grid.columns = -1, throwsArgumentError);
    expect(() => grid.rows = -1, throwsArgumentError);
    expect(() => grid.spacing = -1, throwsArgumentError);
    expect(grid.columns, 0);
    expect(grid.rows, 0);
    expect(grid.spacing, 0);
  });

  test('the count of the grid changes the cells', () {
    final children = List.generate(
      4,
      (index) => _FixedElement(const Size(10, 10)),
    );
    final grid = UniformGrid(columns: 2, children: children);

    _layout(grid);
    expect(children[1].bounds.left, 100);

    grid.columns = 1;
    _layout(grid);

    expect(children[0].bounds, const Rect.fromLTWH(0, 0, 200, 25));
    expect(children[1].bounds, const Rect.fromLTWH(0, 25, 200, 25));
  });
}

void _layout(UniformGrid grid, [Size available = const Size(200, 100)]) {
  grid.measure(available);
  grid.arrange(Rect.fromLTWH(0, 0, available.width, available.height));
}

final class _FixedElement extends UIElement {
  _FixedElement(this.size);

  final Size size;

  @override
  Size measureCore(Size availableSize) => size;
}
