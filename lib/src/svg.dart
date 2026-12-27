import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'path.dart';
import 'picture.dart';

/// A picture of shapes.
///
/// The picture keeps the shapes in the units of the drawing, so it can be
/// drawn at any size: the shapes are scaled to the rectangle of the picture.
final class SvgPicture extends Picture {
  const SvgPicture(this.shapes, this.size);

  /// The shapes of the picture.
  final List<SvgShape> shapes;

  /// The natural size of the picture in logical units.
  final Size size;

  @override
  Size naturalSize(double displayScale) => size;

  @override
  void draw(DrawingContext context, Rect rect, Paint paint) {
    if (size.width <= 0 || size.height <= 0) return;
    if (rect.width <= 0 || rect.height <= 0) return;
    final scaleX = rect.width / size.width;
    final scaleY = rect.height / size.height;
    for (final shape in shapes) {
      final path = shape.path.scaled(scaleX, scaleY, rect.left, rect.top);
      final fill = shape.fill;
      if (fill != null) {
        context.drawPath(path, _withOpacity(fill, paint.opacity));
      }
      final stroke = shape.stroke;
      if (stroke != null) {
        context.drawPath(path, _withOpacity(stroke, paint.opacity));
      }
    }
  }
}

/// A shape of a vector picture.
final class SvgShape {
  const SvgShape(this.path, {this.fill, this.stroke});

  /// The outline of the shape in the units of the picture.
  final Path path;

  /// The paint of the filled shape, if the shape is filled.
  final Paint? fill;

  /// The paint of the outline, if the shape has an outline.
  final Paint? stroke;
}

/// Parses the markup of an SVG picture.
///
/// The parser understands the part of SVG that icons and drawings use: the
/// shapes, the paths, the groups, the transforms, the colors and the viewBox.
/// It throws a [FormatException] when the markup has no SVG picture.
///
/// The [color] is the color of `currentColor`: a picture that is drawn with the
/// color of its control takes the color that is given here, so the same markup
/// gives a picture of any color.
SvgPicture parseSvg(String markup, {Color? color}) =>
    _SvgParser(markup, color: color).parse();

/// The paint of a shape with another transparency.
Paint _withOpacity(Paint paint, double opacity) {
  if (opacity >= 1) return paint;
  return Paint(
    paint.color,
    strokeWidth: paint.strokeWidth,
    opacity: paint.opacity * opacity,
    blendMode: paint.blendMode,
    shadow: paint.shadow,
  );
}

/// Reads the markup of a picture.
final class _SvgParser {
  _SvgParser(this.markup, {this.color});

  final String markup;

  /// The color of `currentColor`.
  final Color? color;

  SvgPicture parse() {
    final document = _parseXml(markup);
    final root = _findSvg(document);
    if (root == null) {
      throw const FormatException('The markup has no SVG picture.');
    }
    final viewBox = _parseViewBox(root.attribute('viewBox'));
    var width = _parseLength(root.attribute('width'));
    var height = _parseLength(root.attribute('height'));
    if ((width == null || width <= 0) && viewBox != null) {
      width = viewBox.width;
    }
    if ((height == null || height <= 0) && viewBox != null) {
      height = viewBox.height;
    }
    final size = Size(width ?? 0, height ?? 0);
    var matrix = _Matrix.identity;
    if (viewBox != null) {
      matrix = _viewBoxMatrix(
        viewBox,
        size,
        root.attribute('preserveAspectRatio'),
      );
    }
    final shapes = <SvgShape>[];
    // The attributes of the root of the picture belong to the picture itself,
    // so the children of the root take them: the fill of the root is the fill
    // of every shape that does not have a fill of its own.
    _walk(
      root,
      matrix,
      _styleFor(root, _Style.initial(color: color)),
      shapes,
      _collectIds(document),
    );
    return SvgPicture(shapes, size);
  }

  /// Walks the tree of the picture and collects its shapes.
  void _walk(
    _Element element,
    _Matrix matrix,
    _Style style,
    List<SvgShape> shapes,
    Map<String, _Element> ids,
  ) {
    for (final child in element.children) {
      switch (child.name) {
        case 'defs':
        case 'symbol':
        case 'title':
        case 'desc':
        case 'metadata':
        case 'style':
        case 'text':
        case 'image':
        case 'filter':
        case 'mask':
        case 'clipPath':
        case 'pattern':
          continue;
      }
      final childMatrix = matrix.multiply(
        _parseTransform(child.attribute('transform')),
      );
      final childStyle = _styleFor(child, style);
      final path = _pathFor(child, ids);
      if (path != null) {
        final shape = _shapeFor(path, childMatrix, childStyle);
        if (shape != null) shapes.add(shape);
      }
      _walk(child, childMatrix, childStyle, shapes, ids);
    }
  }

  /// The path of a shape, or null when the element is not a shape.
  Path? _pathFor(_Element element, Map<String, _Element> ids) {
    switch (element.name) {
      case 'path':
        final data = element.attribute('d');
        if (data == null) return null;
        return _PathBuilder(data, _Matrix.identity).build();
      case 'rect':
        return _rectPath(element);
      case 'circle':
      case 'ellipse':
        return _ellipsePath(element);
      case 'line':
        return _linePath(element);
      case 'polyline':
      case 'polygon':
        return _pointsPath(element);
      case 'use':
        final href =
            element.attribute('href') ?? element.attribute('xlink:href');
        if (href == null || !href.startsWith('#')) return null;
        final target = ids[href.substring(1)];
        if (target == null) return null;
        final x = _parseLength(element.attribute('x')) ?? 0;
        final y = _parseLength(element.attribute('y')) ?? 0;
        final inner = _pathFor(target, ids);
        if (inner == null) return null;
        return inner.scaled(1, 1, x, y);
      default:
        return null;
    }
  }

  /// The shape of a path with its paints.
  SvgShape? _shapeFor(Path path, _Matrix matrix, _Style style) {
    final fillColor = style.fillColor;
    final strokeColor = style.strokeColor;
    if (fillColor == null && strokeColor == null) return null;
    final transformed = _transformPath(path, matrix);
    final fill = fillColor == null
        ? null
        : Paint(fillColor, opacity: style.opacity * style.fillOpacity);
    final stroke = strokeColor == null
        ? null
        : Paint(
            strokeColor,
            strokeWidth: style.strokeWidth * matrix.averageScale,
            opacity: style.opacity * style.strokeOpacity,
          );
    return SvgShape(transformed, fill: fill, stroke: stroke);
  }

  /// The path of a rectangle with its rounded corners.
  Path? _rectPath(_Element element) {
    final x = _parseLength(element.attribute('x')) ?? 0;
    final y = _parseLength(element.attribute('y')) ?? 0;
    final width = _parseLength(element.attribute('width')) ?? 0;
    final height = _parseLength(element.attribute('height')) ?? 0;
    if (width <= 0 || height <= 0) return null;
    var rx = _parseLength(element.attribute('rx'));
    var ry = _parseLength(element.attribute('ry'));
    rx ??= ry;
    ry ??= rx;
    rx = (rx ?? 0).clamp(0.0, width / 2);
    ry = (ry ?? 0).clamp(0.0, height / 2);
    final path = Path();
    if (rx <= 0 || ry <= 0) {
      path.addRect(Rect.fromLTWH(x, y, width, height));
      return path;
    }
    // The corners are drawn with curves, the way a rounded rectangle of the
    // specification looks.
    const kappa = 0.5522847498307936;
    final cx = rx * kappa;
    final cy = ry * kappa;
    path.moveTo(Point(x + rx, y));
    path.lineTo(Point(x + width - rx, y));
    path.cubicTo(
      Point(x + width - rx + cx, y),
      Point(x + width, y + ry - cy),
      Point(x + width, y + ry),
    );
    path.lineTo(Point(x + width, y + height - ry));
    path.cubicTo(
      Point(x + width, y + height - ry + cy),
      Point(x + width - rx + cx, y + height),
      Point(x + width - rx, y + height),
    );
    path.lineTo(Point(x + rx, y + height));
    path.cubicTo(
      Point(x + rx - cx, y + height),
      Point(x, y + height - ry + cy),
      Point(x, y + height - ry),
    );
    path.lineTo(Point(x, y + ry));
    path.cubicTo(
      Point(x, y + ry - cy),
      Point(x + rx - cx, y),
      Point(x + rx, y),
    );
    path.close();
    return path;
  }

  /// The path of a circle or an ellipse.
  Path? _ellipsePath(_Element element) {
    final cx = _parseLength(element.attribute('cx')) ?? 0;
    final cy = _parseLength(element.attribute('cy')) ?? 0;
    final rx = element.name == 'circle'
        ? _parseLength(element.attribute('r')) ?? 0
        : _parseLength(element.attribute('rx')) ?? 0;
    final ry = element.name == 'circle'
        ? rx
        : _parseLength(element.attribute('ry')) ?? 0;
    if (rx <= 0 || ry <= 0) return null;
    const kappa = 0.5522847498307936;
    final cxk = rx * kappa;
    final cyk = ry * kappa;
    final path = Path();
    path.moveTo(Point(cx + rx, cy));
    path.cubicTo(
      Point(cx + rx, cy + cyk),
      Point(cx + cxk, cy + ry),
      Point(cx, cy + ry),
    );
    path.cubicTo(
      Point(cx - cxk, cy + ry),
      Point(cx - rx, cy + cyk),
      Point(cx - rx, cy),
    );
    path.cubicTo(
      Point(cx - rx, cy - cyk),
      Point(cx - cxk, cy - ry),
      Point(cx, cy - ry),
    );
    path.cubicTo(
      Point(cx + cxk, cy - ry),
      Point(cx + rx, cy - cyk),
      Point(cx + rx, cy),
    );
    path.close();
    return path;
  }

  /// The path of a line.
  Path? _linePath(_Element element) {
    final x1 = _parseLength(element.attribute('x1')) ?? 0;
    final y1 = _parseLength(element.attribute('y1')) ?? 0;
    final x2 = _parseLength(element.attribute('x2')) ?? 0;
    final y2 = _parseLength(element.attribute('y2')) ?? 0;
    final path = Path();
    path.moveTo(Point(x1, y1));
    path.lineTo(Point(x2, y2));
    return path;
  }

  /// The path of a polyline or a polygon.
  Path? _pointsPath(_Element element) {
    final points = element.attribute('points');
    if (points == null) return null;
    final numbers = _numbers(points);
    if (numbers.length < 4) return null;
    final path = Path();
    path.moveTo(Point(numbers[0], numbers[1]));
    for (var index = 2; index + 1 < numbers.length; index += 2) {
      path.lineTo(Point(numbers[index], numbers[index + 1]));
    }
    if (element.name == 'polygon') path.close();
    return path;
  }

  /// The style of an element with the style of its parent.
  _Style _styleFor(_Element element, _Style inherited) {
    final attributes = element.attributes;
    var fill = attributes.containsKey('fill')
        ? attributes['fill']
        : inherited.fill;
    var stroke = attributes.containsKey('stroke')
        ? attributes['stroke']
        : inherited.stroke;
    var strokeWidth = attributes.containsKey('stroke-width')
        ? _parseLength(attributes['stroke-width']) ?? inherited.strokeWidth
        : inherited.strokeWidth;
    var fillOpacity = attributes.containsKey('fill-opacity')
        ? _parseOpacity(attributes['fill-opacity']) ?? inherited.fillOpacity
        : inherited.fillOpacity;
    var strokeOpacity = attributes.containsKey('stroke-opacity')
        ? _parseOpacity(attributes['stroke-opacity']) ?? inherited.strokeOpacity
        : inherited.strokeOpacity;
    var color = attributes.containsKey('color')
        ? _parseColorValue(attributes['color'], inherited.color) ??
              inherited.color
        : inherited.color;
    // The opacity of an element is not inherited, but the opacity of the
    // groups above it still dims the shape.
    var opacity = attributes.containsKey('opacity')
        ? _parseOpacity(attributes['opacity']) ?? 1
        : 1.0;
    final inline = attributes['style'];
    if (inline != null) {
      for (final declaration in inline.split(';')) {
        final colon = declaration.indexOf(':');
        if (colon < 0) continue;
        final name = declaration.substring(0, colon).trim().toLowerCase();
        final value = declaration.substring(colon + 1).trim();
        switch (name) {
          case 'fill':
            fill = value;
          case 'stroke':
            stroke = value;
          case 'stroke-width':
            strokeWidth = _parseLength(value) ?? strokeWidth;
          case 'fill-opacity':
            fillOpacity = _parseOpacity(value) ?? fillOpacity;
          case 'stroke-opacity':
            strokeOpacity = _parseOpacity(value) ?? strokeOpacity;
          case 'opacity':
            opacity = _parseOpacity(value) ?? opacity;
          case 'color':
            color = _parseColorValue(value, color) ?? color;
        }
      }
    }
    return _Style(
      fill: fill,
      stroke: stroke,
      strokeWidth: strokeWidth,
      fillOpacity: fillOpacity,
      strokeOpacity: strokeOpacity,
      opacity: inherited.opacity * opacity,
      color: color,
    );
  }

  /// The matrix that puts the viewBox into the size of the picture.
  _Matrix _viewBoxMatrix(_ViewBox viewBox, Size size, String? preserve) {
    if (viewBox.width <= 0 || viewBox.height <= 0) return _Matrix.identity;
    final parts = (preserve ?? '').trim().split(RegExp(r'\s+'));
    final align = parts.isNotEmpty && parts.first.isNotEmpty
        ? parts.first
        : 'xMidYMid';
    final slice = parts.length > 1 && parts[1] == 'slice';
    var xShare = 0.5;
    var yShare = 0.5;
    if (align == 'none') {
      xShare = 0;
      yShare = 0;
    } else {
      if (align.startsWith('xMin')) xShare = 0;
      if (align.startsWith('xMax')) xShare = 1;
      if (align.endsWith('YMin')) yShare = 0;
      if (align.endsWith('YMax')) yShare = 1;
    }
    final scaleX = size.width / viewBox.width;
    final scaleY = size.height / viewBox.height;
    var factorX = scaleX;
    var factorY = scaleY;
    if (align != 'none') {
      final factor = slice
          ? math.max(scaleX, scaleY)
          : math.min(scaleX, scaleY);
      factorX = factor;
      factorY = factor;
    }
    final offsetX =
        (size.width - viewBox.width * factorX) * xShare -
        viewBox.minX * factorX;
    final offsetY =
        (size.height - viewBox.height * factorY) * yShare -
        viewBox.minY * factorY;
    return _Matrix(factorX, 0, 0, factorY, offsetX, offsetY);
  }

  /// The transform of an element.
  _Matrix _parseTransform(String? text) {
    if (text == null || text.trim().isEmpty) return _Matrix.identity;
    var result = _Matrix.identity;
    final pattern = RegExp(r'([a-zA-Z]+)\s*\(([^)]*)\)');
    for (final match in pattern.allMatches(text)) {
      final name = match.group(1)!.toLowerCase();
      final numbers = _numbers(match.group(2)!);
      final matrix = switch (name) {
        'translate' => _Matrix(
          1,
          0,
          0,
          1,
          numbers.isNotEmpty ? numbers[0] : 0.0,
          numbers.length > 1 ? numbers[1] : 0.0,
        ),
        'scale' => _Matrix(
          numbers.isNotEmpty ? numbers[0] : 1.0,
          0,
          0,
          numbers.length > 1
              ? numbers[1]
              : (numbers.isNotEmpty ? numbers[0] : 1.0),
          0,
          0,
        ),
        'rotate' => _rotation(numbers),
        'skewx' => _Matrix(
          1,
          0,
          math.tan((numbers.isNotEmpty ? numbers[0] : 0.0) * math.pi / 180),
          1,
          0,
          0,
        ),
        'skewy' => _Matrix(
          1,
          math.tan((numbers.isNotEmpty ? numbers[0] : 0.0) * math.pi / 180),
          0,
          1,
          0,
          0,
        ),
        'matrix' =>
          numbers.length >= 6
              ? _Matrix(
                  numbers[0],
                  numbers[1],
                  numbers[2],
                  numbers[3],
                  numbers[4],
                  numbers[5],
                )
              : _Matrix.identity,
        _ => _Matrix.identity,
      };
      result = result.multiply(matrix);
    }
    return result;
  }

  /// The transform that turns the drawing around a point.
  _Matrix _rotation(List<double> numbers) {
    final angle = numbers.isNotEmpty ? numbers[0] : 0.0;
    final radians = angle * math.pi / 180;
    final cos = math.cos(radians);
    final sin = math.sin(radians);
    if (numbers.length >= 3) {
      final centerX = numbers[1];
      final centerY = numbers[2];
      return _Matrix(
        cos,
        sin,
        -sin,
        cos,
        centerX - centerX * cos + centerY * sin,
        centerY - centerX * sin - centerY * cos,
      );
    }
    return _Matrix(cos, sin, -sin, cos, 0, 0);
  }

  /// The path of an element with every point moved by the matrix.
  Path _transformPath(Path path, _Matrix matrix) {
    if (matrix == _Matrix.identity) return path;
    final result = Path();
    Point map(double x, double y) => matrix.map(x, y);
    for (final command in path.commands) {
      switch (command.type) {
        case PathCommandType.move:
          result.moveTo(map(command.x1, command.y1));
        case PathCommandType.line:
          result.lineTo(map(command.x1, command.y1));
        case PathCommandType.quad:
          result.quadTo(
            map(command.x1, command.y1),
            map(command.x2, command.y2),
          );
        case PathCommandType.cubic:
          result.cubicTo(
            map(command.x1, command.y1),
            map(command.x2, command.y2),
            map(command.x3, command.y3),
          );
        case PathCommandType.close:
          result.close();
      }
    }
    return result;
  }

  /// The numbers of a text.
  List<double> _numbers(String text) {
    final result = <double>[];
    for (final match in RegExp(
      r'[-+]?[0-9]*\.?[0-9]+(?:[eE][-+]?[0-9]+)?',
    ).allMatches(text)) {
      final value = double.tryParse(match.group(0)!);
      if (value != null) result.add(value);
    }
    return result;
  }

  /// The length of an attribute.
  double? _parseLength(String? text) {
    if (text == null) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final match = RegExp(
      r'^([-+]?[0-9]*\.?[0-9]+(?:[eE][-+]?[0-9]+)?)\s*([a-z%]*)$',
    ).firstMatch(trimmed);
    if (match == null) return null;
    final value = double.tryParse(match.group(1)!);
    if (value == null) return null;
    final unit = match.group(2) ?? '';
    switch (unit) {
      case '':
      case 'px':
        return value;
      case 'pt':
        return value * 96 / 72;
      case 'pc':
        return value * 16;
      case 'mm':
        return value * 96 / 25.4;
      case 'cm':
        return value * 96 / 2.54;
      case 'in':
        return value * 96;
      default:
        return value;
    }
  }

  /// The transparency of an attribute.
  double? _parseOpacity(String? text) {
    if (text == null) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.endsWith('%')) {
      final value = double.tryParse(trimmed.substring(0, trimmed.length - 1));
      if (value == null) return null;
      return (value / 100).clamp(0.0, 1.0);
    }
    final value = double.tryParse(trimmed);
    if (value == null) return null;
    return value.clamp(0.0, 1.0);
  }

  /// The viewBox of the picture.
  _ViewBox? _parseViewBox(String? text) {
    if (text == null) return null;
    final numbers = _numbers(text);
    if (numbers.length < 4) return null;
    return _ViewBox(numbers[0], numbers[1], numbers[2], numbers[3]);
  }

  /// The root of the picture.
  _Element? _findSvg(List<_Element> elements) {
    for (final element in elements) {
      if (element.name == 'svg') return element;
      final found = _findSvg(element.children);
      if (found != null) return found;
    }
    return null;
  }

  /// The elements of the markup with their names.
  List<_Element> _parseXml(String text) {
    final root = _Element('#document', const {});
    final stack = <_Element>[root];
    var index = 0;
    while (index < text.length) {
      final start = text.indexOf('<', index);
      if (start < 0) break;
      index = start + 1;
      if (text.startsWith('!--', index)) {
        final end = text.indexOf('-->', index);
        index = end < 0 ? text.length : end + 3;
        continue;
      }
      if (text.startsWith('![CDATA[', index)) {
        final end = text.indexOf(']]>', index);
        index = end < 0 ? text.length : end + 3;
        continue;
      }
      if (text.startsWith('?', index) || text.startsWith('!', index)) {
        final end = text.indexOf('>', index);
        index = end < 0 ? text.length : end + 1;
        continue;
      }
      final end = text.indexOf('>', index);
      if (end < 0) break;
      final tag = text.substring(index, end);
      index = end + 1;
      if (tag.startsWith('/')) {
        if (stack.length > 1) stack.removeLast();
        continue;
      }
      final isClosed = tag.endsWith('/');
      final body = isClosed ? tag.substring(0, tag.length - 1) : tag;
      final space = body.indexOf(RegExp(r'\s'));
      final name = space < 0 ? body : body.substring(0, space);
      final attributes = space < 0
          ? const <String, String>{}
          : _parseAttributes(body.substring(space));
      final element = _Element(_localName(name), attributes);
      stack.last.children.add(element);
      if (!isClosed) stack.add(element);
    }
    return root.children;
  }

  /// The attributes of a tag.
  Map<String, String> _parseAttributes(String text) {
    final result = <String, String>{};
    final pattern = RegExp(
      r'''([^\s=/>]+)\s*=\s*("([^"]*)"|'([^']*)'|([^\s"'>]+))''',
    );
    for (final match in pattern.allMatches(text)) {
      final name = match.group(1)!;
      final value = match.group(3) ?? match.group(4) ?? match.group(5) ?? '';
      result[name] = _decodeEntities(value);
    }
    return result;
  }

  /// The text of an attribute with its entities.
  String _decodeEntities(String text) {
    if (!text.contains('&')) return text;
    return text.replaceAllMapped(RegExp(r'&(#x?[0-9A-Fa-f]+|[A-Za-z]+);'), (
      match,
    ) {
      final name = match.group(1)!;
      switch (name) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
      }
      if (name.startsWith('#')) {
        final hex = name.length > 1 && (name[1] == 'x' || name[1] == 'X');
        final code = hex
            ? int.tryParse(name.substring(2), radix: 16)
            : int.tryParse(name.substring(1));
        if (code == null) return match.group(0)!;
        return String.fromCharCode(code);
      }
      return match.group(0)!;
    });
  }

  /// The elements of the markup that other elements can use.
  Map<String, _Element> _collectIds(List<_Element> elements) {
    final result = <String, _Element>{};
    void walk(List<_Element> children) {
      for (final element in children) {
        final id = element.attribute('id');
        if (id != null) result[id] = element;
        walk(element.children);
      }
    }

    walk(elements);
    return result;
  }
}

/// The name of an element without its namespace.
String _localName(String name) {
  final colon = name.indexOf(':');
  return colon < 0 ? name : name.substring(colon + 1);
}

/// An element of the markup.
final class _Element {
  _Element(this.name, this.attributes);

  final String name;
  final Map<String, String> attributes;
  final List<_Element> children = <_Element>[];

  String? attribute(String name) => attributes[name];
}

/// The viewBox of a picture.
final class _ViewBox {
  const _ViewBox(this.minX, this.minY, this.width, this.height);

  final double minX;
  final double minY;
  final double width;
  final double height;
}

/// The style of an element.
final class _Style {
  _Style({
    required this.fill,
    required this.stroke,
    required this.strokeWidth,
    required this.fillOpacity,
    required this.strokeOpacity,
    required this.opacity,
    required this.color,
  });

  factory _Style.initial({Color? color}) => _Style(
    fill: 'black',
    stroke: null,
    strokeWidth: 1,
    fillOpacity: 1,
    strokeOpacity: 1,
    opacity: 1,
    color: color ?? const Color(0xFF000000),
  );

  final String? fill;
  final String? stroke;
  final double strokeWidth;
  final double fillOpacity;
  final double strokeOpacity;
  final double opacity;
  final Color color;

  Color? get fillColor => _parseColorValue(fill, color);
  Color? get strokeColor => _parseColorValue(stroke, color);
}

/// The color of a style.
Color? _parseColorValue(String? value, Color currentColor) {
  if (value == null) return null;
  final text = value.trim().toLowerCase();
  if (text.isEmpty || text == 'none' || text == 'transparent') return null;
  if (text == 'currentcolor') return currentColor;
  if (text.startsWith('#')) {
    final digits = text.substring(1);
    if (digits.length == 3 || digits.length == 4) {
      final red = int.parse(digits[0], radix: 16) * 17;
      final green = int.parse(digits[1], radix: 16) * 17;
      final blue = int.parse(digits[2], radix: 16) * 17;
      final alpha = digits.length == 4
          ? int.parse(digits[3], radix: 16) * 17
          : 255;
      return Color((alpha << 24) | (red << 16) | (green << 8) | blue);
    }
    if (digits.length == 6 || digits.length == 8) {
      final number = int.parse(digits, radix: 16);
      if (digits.length == 6) return Color(0xFF000000 | number);
      return Color(number);
    }
    return null;
  }
  if (text.startsWith('rgb(') || text.startsWith('rgba(')) {
    final parts = text
        .substring(text.indexOf('(') + 1)
        .replaceAll(')', '')
        .split(',')
        .map((part) => part.trim())
        .toList();
    if (parts.length < 3) return null;
    int channel(String part) {
      if (part.endsWith('%')) {
        final share = double.tryParse(part.substring(0, part.length - 1));
        if (share == null) return 0;
        return (share / 100 * 255).round().clamp(0, 255);
      }
      final number = double.tryParse(part);
      if (number == null) return 0;
      return number.round().clamp(0, 255);
    }

    final red = channel(parts[0]);
    final green = channel(parts[1]);
    final blue = channel(parts[2]);
    var alpha = 255;
    if (parts.length > 3) {
      final share = double.tryParse(parts[3]);
      if (share != null) alpha = (share * 255).round().clamp(0, 255);
    }
    return Color((alpha << 24) | (red << 16) | (green << 8) | blue);
  }
  return _namedColors[text];
}

/// A transform of two dimensions.
final class _Matrix {
  const _Matrix(this.a, this.b, this.c, this.d, this.e, this.f);

  static const identity = _Matrix(1, 0, 0, 1, 0, 0);

  final double a;
  final double b;
  final double c;
  final double d;
  final double e;
  final double f;

  /// The point after the transform.
  Point map(double x, double y) => Point(a * x + c * y + e, b * x + d * y + f);

  /// The average scale of the transform.
  double get averageScale =>
      (math.sqrt(a * a + b * b) + math.sqrt(c * c + d * d)) / 2;

  /// The transform that applies this one and then the other one.
  _Matrix multiply(_Matrix other) => _Matrix(
    other.a * a + other.c * b,
    other.b * a + other.d * b,
    other.a * c + other.c * d,
    other.b * c + other.d * d,
    other.a * e + other.c * f + other.e,
    other.b * e + other.d * f + other.f,
  );
}

/// Reads the path of an SVG shape.
final class _PathBuilder {
  _PathBuilder(this.data, this.matrix);

  final String data;
  final _Matrix matrix;
  final Path path = Path();
  var _index = 0;
  Point _current = const Point(0, 0);
  Point _start = const Point(0, 0);
  Point? _lastCubicControl;
  Point? _lastQuadControl;

  /// The path of the data.
  Path build() {
    var command = _readCommand();
    while (command != null) {
      _run(command);
      command = _readCommand() ?? _repetition(command);
      if (command == null) break;
    }
    return path;
  }

  /// The command that repeats the arguments of the last one.
  String? _repetition(String command) {
    if (!_hasNumber()) return null;
    final upper = command.toUpperCase();
    if (upper == 'Z') return null;
    if (upper == 'M') return command == 'M' ? 'L' : 'l';
    return command;
  }

  void _run(String command) {
    final upper = command.toUpperCase();
    final relative = command != upper;
    switch (upper) {
      case 'M':
        _move(relative);
      case 'L':
        _line(relative);
      case 'H':
        _horizontal(relative);
      case 'V':
        _vertical(relative);
      case 'C':
        _curve(relative);
      case 'S':
        _smoothCurve(relative);
      case 'Q':
        _quad(relative);
      case 'T':
        _smoothQuad(relative);
      case 'A':
        _arc(relative);
      case 'Z':
        _close();
    }
  }

  void _move(bool relative) {
    var isFirst = true;
    while (true) {
      final x = _readNumber();
      final y = _readNumber();
      if (x == null || y == null) break;
      final point = relative
          ? Point(_current.x + x, _current.y + y)
          : Point(x, y);
      if (isFirst) {
        path.moveTo(matrix.map(point.x, point.y));
        _start = point;
        isFirst = false;
      } else {
        path.lineTo(matrix.map(point.x, point.y));
      }
      _current = point;
    }
    _lastCubicControl = null;
    _lastQuadControl = null;
  }

  void _line(bool relative) {
    while (true) {
      final x = _readNumber();
      final y = _readNumber();
      if (x == null || y == null) break;
      final point = relative
          ? Point(_current.x + x, _current.y + y)
          : Point(x, y);
      path.lineTo(matrix.map(point.x, point.y));
      _current = point;
    }
    _lastCubicControl = null;
    _lastQuadControl = null;
  }

  void _horizontal(bool relative) {
    while (true) {
      final x = _readNumber();
      if (x == null) break;
      final point = relative
          ? Point(_current.x + x, _current.y)
          : Point(x, _current.y);
      path.lineTo(matrix.map(point.x, point.y));
      _current = point;
    }
    _lastCubicControl = null;
    _lastQuadControl = null;
  }

  void _vertical(bool relative) {
    while (true) {
      final y = _readNumber();
      if (y == null) break;
      final point = relative
          ? Point(_current.x, _current.y + y)
          : Point(_current.x, y);
      path.lineTo(matrix.map(point.x, point.y));
      _current = point;
    }
    _lastCubicControl = null;
    _lastQuadControl = null;
  }

  void _curve(bool relative) {
    while (true) {
      final x1 = _readNumber();
      final y1 = _readNumber();
      final x2 = _readNumber();
      final y2 = _readNumber();
      final x = _readNumber();
      final y = _readNumber();
      if (x1 == null ||
          y1 == null ||
          x2 == null ||
          y2 == null ||
          x == null ||
          y == null) {
        break;
      }
      final control1 = relative
          ? Point(_current.x + x1, _current.y + y1)
          : Point(x1, y1);
      final control2 = relative
          ? Point(_current.x + x2, _current.y + y2)
          : Point(x2, y2);
      final end = relative
          ? Point(_current.x + x, _current.y + y)
          : Point(x, y);
      path.cubicTo(
        matrix.map(control1.x, control1.y),
        matrix.map(control2.x, control2.y),
        matrix.map(end.x, end.y),
      );
      _current = end;
      _lastCubicControl = control2;
      _lastQuadControl = null;
    }
  }

  void _smoothCurve(bool relative) {
    while (true) {
      final x2 = _readNumber();
      final y2 = _readNumber();
      final x = _readNumber();
      final y = _readNumber();
      if (x2 == null || y2 == null || x == null || y == null) break;
      final last = _lastCubicControl;
      final control1 = last == null
          ? _current
          : Point(2 * _current.x - last.x, 2 * _current.y - last.y);
      final control2 = relative
          ? Point(_current.x + x2, _current.y + y2)
          : Point(x2, y2);
      final end = relative
          ? Point(_current.x + x, _current.y + y)
          : Point(x, y);
      path.cubicTo(
        matrix.map(control1.x, control1.y),
        matrix.map(control2.x, control2.y),
        matrix.map(end.x, end.y),
      );
      _current = end;
      _lastCubicControl = control2;
      _lastQuadControl = null;
    }
  }

  void _quad(bool relative) {
    while (true) {
      final x1 = _readNumber();
      final y1 = _readNumber();
      final x = _readNumber();
      final y = _readNumber();
      if (x1 == null || y1 == null || x == null || y == null) break;
      final control = relative
          ? Point(_current.x + x1, _current.y + y1)
          : Point(x1, y1);
      final end = relative
          ? Point(_current.x + x, _current.y + y)
          : Point(x, y);
      path.quadTo(matrix.map(control.x, control.y), matrix.map(end.x, end.y));
      _current = end;
      _lastQuadControl = control;
      _lastCubicControl = null;
    }
  }

  void _smoothQuad(bool relative) {
    while (true) {
      final x = _readNumber();
      final y = _readNumber();
      if (x == null || y == null) break;
      final last = _lastQuadControl;
      final control = last == null
          ? _current
          : Point(2 * _current.x - last.x, 2 * _current.y - last.y);
      final end = relative
          ? Point(_current.x + x, _current.y + y)
          : Point(x, y);
      path.quadTo(matrix.map(control.x, control.y), matrix.map(end.x, end.y));
      _current = end;
      _lastQuadControl = control;
      _lastCubicControl = null;
    }
  }

  void _arc(bool relative) {
    while (true) {
      final rx = _readNumber();
      final ry = _readNumber();
      final rotation = _readNumber();
      final largeArc = _readFlag();
      final sweep = _readFlag();
      final x = _readNumber();
      final y = _readNumber();
      if (rx == null ||
          ry == null ||
          rotation == null ||
          largeArc == null ||
          sweep == null ||
          x == null ||
          y == null) {
        break;
      }
      final end = relative
          ? Point(_current.x + x, _current.y + y)
          : Point(x, y);
      _addArc(
        matrix.map(_current.x, _current.y),
        matrix.map(end.x, end.y),
        rx,
        ry,
        rotation,
        largeArc,
        sweep,
        matrix,
      );
      _current = end;
      _lastCubicControl = null;
      _lastQuadControl = null;
    }
  }

  void _close() {
    path.close();
    _current = _start;
    _lastCubicControl = null;
    _lastQuadControl = null;
  }

  /// Adds an arc to the path with curves.
  void _addArc(
    Point from,
    Point to,
    double rx,
    double ry,
    double rotation,
    bool largeArc,
    bool sweep,
    _Matrix transform,
  ) {
    if (rx == 0 || ry == 0) {
      path.lineTo(to);
      return;
    }
    rx = rx.abs();
    ry = ry.abs();
    final radians = rotation * math.pi / 180;
    final cosRotation = math.cos(radians);
    final sinRotation = math.sin(radians);
    final dx = (from.x - to.x) / 2;
    final dy = (from.y - to.y) / 2;
    final x1 = cosRotation * dx + sinRotation * dy;
    final y1 = -sinRotation * dx + cosRotation * dy;
    var radiusX = rx;
    var radiusY = ry;
    final lambda =
        (x1 * x1) / (radiusX * radiusX) + (y1 * y1) / (radiusY * radiusY);
    if (lambda > 1) {
      final factor = math.sqrt(lambda);
      radiusX *= factor;
      radiusY *= factor;
    }
    final rx2 = radiusX * radiusX;
    final ry2 = radiusY * radiusY;
    final numerator = rx2 * ry2 - rx2 * y1 * y1 - ry2 * x1 * x1;
    final denominator = rx2 * y1 * y1 + ry2 * x1 * x1;
    var factor = 0.0;
    if (denominator > 0) {
      // The radii grow until they reach the ends of the arc, and then the
      // numerator is zero. The rounding of the numbers can make it a little
      // less than zero, and a root of a negative number is not a number: the
      // arc would be a path of nothing, and the picture would stay empty.
      factor = math.sqrt(math.max(0.0, numerator / denominator));
    }
    if (largeArc == sweep) factor = -factor;
    final cx1 = factor * radiusX * y1 / radiusY;
    final cy1 = -factor * radiusY * x1 / radiusX;
    final middleX = (from.x + to.x) / 2;
    final middleY = (from.y + to.y) / 2;
    final centerX = middleX + (cosRotation * cx1 - sinRotation * cy1);
    final centerY = middleY + (sinRotation * cx1 + cosRotation * cy1);
    final ux = (x1 - cx1) / radiusX;
    final uy = (y1 - cy1) / radiusY;
    final vx = (-x1 - cx1) / radiusX;
    final vy = (-y1 - cy1) / radiusY;
    final start = _angleBetween(1, 0, ux, uy);
    var sweepAngle = _angleBetween(ux, uy, vx, vy);
    if (!sweep && sweepAngle > 0) {
      sweepAngle -= 2 * math.pi;
    } else if (sweep && sweepAngle < 0) {
      sweepAngle += 2 * math.pi;
    }
    final segments = (sweepAngle.abs() / (math.pi / 2)).ceil().clamp(1, 8);
    final step = sweepAngle / segments;
    final control = 4 / 3 * math.tan(step / 4);
    var angle = start;
    for (var index = 0; index < segments; index++) {
      final next = angle + step;
      _addArcSegment(
        centerX,
        centerY,
        radiusX,
        radiusY,
        cosRotation,
        sinRotation,
        angle,
        next,
        control,
        transform,
      );
      angle = next;
    }
  }

  void _addArcSegment(
    double centerX,
    double centerY,
    double radiusX,
    double radiusY,
    double cosRotation,
    double sinRotation,
    double start,
    double end,
    double control,
    _Matrix transform,
  ) {
    final cosStart = math.cos(start);
    final sinStart = math.sin(start);
    final cosEnd = math.cos(end);
    final sinEnd = math.sin(end);
    final x1 =
        centerX + radiusX * (cosRotation * cosStart - sinRotation * sinStart);
    final y1 =
        centerY + radiusY * (sinRotation * cosStart + cosRotation * sinStart);
    final x2 =
        centerX + radiusX * (cosRotation * cosEnd - sinRotation * sinEnd);
    final y2 =
        centerY + radiusY * (sinRotation * cosEnd + cosRotation * sinEnd);
    final dx1 =
        -radiusX * (cosRotation * sinStart + sinRotation * cosStart) * control;
    final dy1 =
        -radiusY * (sinRotation * sinStart - cosRotation * cosStart) * control;
    final dx2 =
        radiusX * (cosRotation * sinEnd + sinRotation * cosEnd) * control;
    final dy2 =
        radiusY * (sinRotation * sinEnd - cosRotation * cosEnd) * control;
    path.cubicTo(
      transform.map(x1 + dx1, y1 + dy1),
      transform.map(x2 + dx2, y2 + dy2),
      transform.map(x2, y2),
    );
  }

  /// The angle between two directions.
  double _angleBetween(double ux, double uy, double vx, double vy) {
    final dot = ux * vx + uy * vy;
    final length = math.sqrt(ux * ux + uy * uy) * math.sqrt(vx * vx + vy * vy);
    if (length == 0) return 0;
    var angle = math.acos((dot / length).clamp(-1.0, 1.0));
    if (ux * vy - uy * vx < 0) angle = -angle;
    return angle;
  }

  /// The next command of the data.
  String? _readCommand() {
    if (!_skipSeparators()) return null;
    final char = data[_index];
    const commands = 'MmZzLlHhVvCcSsQqTtAa';
    if (!commands.contains(char)) return null;
    _index++;
    return char;
  }

  /// The next number of the data.
  double? _readNumber() {
    if (!_skipSeparators()) return null;
    final start = _index;
    if (_index < data.length && (data[_index] == '+' || data[_index] == '-')) {
      _index++;
    }
    while (_index < data.length) {
      final code = data.codeUnitAt(_index);
      if (code == 0x2E || (code >= 0x30 && code <= 0x39)) {
        _index++;
        continue;
      }
      break;
    }
    if (_index < data.length && (data[_index] == 'e' || data[_index] == 'E')) {
      _index++;
      if (_index < data.length &&
          (data[_index] == '+' || data[_index] == '-')) {
        _index++;
      }
      while (_index < data.length) {
        final code = data.codeUnitAt(_index);
        if (code < 0x30 || code > 0x39) break;
        _index++;
      }
    }
    if (_index == start) return null;
    return double.tryParse(data.substring(start, _index));
  }

  /// The next flag of the data.
  bool? _readFlag() {
    if (!_skipSeparators()) return null;
    final char = data[_index];
    if (char != '0' && char != '1') return null;
    _index++;
    return char == '1';
  }

  /// Whether the data has another number.
  bool _hasNumber() {
    final start = _index;
    final number = _readNumber();
    _index = start;
    return number != null;
  }

  /// Skips the spaces and the commas of the data.
  bool _skipSeparators() {
    while (_index < data.length) {
      final char = data[_index];
      if (char == ' ' ||
          char == '\t' ||
          char == '\n' ||
          char == '\r' ||
          char == ',') {
        _index++;
        continue;
      }
      break;
    }
    return _index < data.length;
  }
}

/// The colors of the specification.
const _namedColors = <String, Color>{
  'black': Color(0xFF000000),
  'silver': Color(0xFFC0C0C0),
  'gray': Color(0xFF808080),
  'grey': Color(0xFF808080),
  'white': Color(0xFFFFFFFF),
  'maroon': Color(0xFF800000),
  'red': Color(0xFFFF0000),
  'purple': Color(0xFF800080),
  'fuchsia': Color(0xFFFF00FF),
  'magenta': Color(0xFFFF00FF),
  'green': Color(0xFF008000),
  'lime': Color(0xFF00FF00),
  'olive': Color(0xFF808000),
  'yellow': Color(0xFFFFFF00),
  'navy': Color(0xFF000080),
  'blue': Color(0xFF0000FF),
  'teal': Color(0xFF008080),
  'aqua': Color(0xFF00FFFF),
  'cyan': Color(0xFF00FFFF),
  'orange': Color(0xFFFFA500),
  'pink': Color(0xFFFFC0CB),
  'brown': Color(0xFFA52A2A),
  'gold': Color(0xFFFFD700),
  'indigo': Color(0xFF4B0082),
  'violet': Color(0xFFEE82EE),
  'salmon': Color(0xFFFA8072),
  'tan': Color(0xFFD2B48C),
  'tomato': Color(0xFFFF6347),
  'turquoise': Color(0xFF40E0D0),
  'crimson': Color(0xFFDC143C),
  'coral': Color(0xFFFF7F50),
  'chocolate': Color(0xFFD2691E),
  'azure': Color(0xFFF0FFFF),
  'ivory': Color(0xFFFFFFF0),
  'lavender': Color(0xFFE6E6FA),
  'linen': Color(0xFFFAF0E6),
  'wheat': Color(0xFFF5DEB3),
  'snow': Color(0xFFFFFAFA),
  'skyblue': Color(0xFF87CEEB),
  'steelblue': Color(0xFF4682B4),
  'royalblue': Color(0xFF4169E1),
  'seagreen': Color(0xFF2E8B57),
  'forestgreen': Color(0xFF228B22),
  'goldenrod': Color(0xFFDAA520),
  'firebrick': Color(0xFFB22222),
  'darkblue': Color(0xFF00008B),
  'darkgreen': Color(0xFF006400),
  'darkred': Color(0xFF8B0000),
  'darkorange': Color(0xFFFF8C00),
  'lightblue': Color(0xFFADD8E6),
  'lightgreen': Color(0xFF90EE90),
  'lightgray': Color(0xFFD3D3D3),
  'lightgrey': Color(0xFFD3D3D3),
};
