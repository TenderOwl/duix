@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// Fills a native paint with a gradient, a shadow and a glow.
void _fillPaint(
  Pointer<DuiPaintStruct> paint, {
  int blendMode = 0,
  bool withGradient = true,
}) {
  paint.ref
    ..structSize = sizeOf<DuiPaintStruct>()
    ..rgba = 0xFF3584E4
    ..strokeWidth = 0
    ..opacity = 1
    ..blendMode = blendMode
    ..shadowRgba = 0x80000000
    ..shadowBlur = 6
    ..shadowDx = 2
    ..shadowDy = 4
    ..glowRgba = 0x803584E4
    ..glowBlur = 4
    ..glowWidth = 2
    ..gradientStopCount = 0
    ..gradientX0 = 20
    ..gradientY0 = 10
    ..gradientX1 = 20
    ..gradientY1 = 60
    ..gradientPositions[0] = 0.0
    ..gradientPositions[1] = 0.5
    ..gradientPositions[2] = 1.0
    ..gradientColors[0] = 0xFFFFFFFF
    ..gradientColors[1] = 0xFF3584E4
    ..gradientColors[2] = 0xFF123A80;
  if (!withGradient) return;
  paint.ref.gradientStopCount = 3;
}

/// Reads the pixels of the window into a list of colors.
List<int> _readPixels(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
) {
  final metrics = using((arena) => bindings.windowMetrics(window, arena));
  final width = metrics.physicalWidth;
  final height = metrics.physicalHeight;
  final buffer = calloc<Uint32>(width * height);
  try {
    expect(
      bindings.windowReadPixels(window, 0, 0, width, height, buffer),
      1,
      reason: bindings.lastError,
    );
    return List<int>.generate(width * height, (index) => buffer[index]);
  } finally {
    calloc.free(buffer);
  }
}

/// The difference of two drawings of a window.
///
/// The pixels of the window hold eight bits for every color, so the difference
/// of the colors is the difference of the biggest of their channels.
class _Difference {
  _Difference(
    this.differing,
    this.biggest,
    this.left,
    this.top,
    this.right,
    this.bottom,
  );

  /// The number of the pixels that differ.
  final int differing;

  /// The difference of the biggest channel of the colors that differ.
  final int biggest;

  /// The place of the pixels that differ, in the pixels of the window.
  final int left;
  final int top;
  final int right;
  final int bottom;
}

_Difference _compare(List<int> first, List<int> second, int width) {
  var differing = 0;
  var biggest = 0;
  var left = 1 << 30;
  var top = 1 << 30;
  var right = -1;
  var bottom = -1;
  for (var index = 0; index < first.length; index++) {
    if (first[index] == second[index]) continue;
    differing++;
    final x = index % width;
    final y = index ~/ width;
    if (x < left) left = x;
    if (x > right) right = x;
    if (y < top) top = y;
    if (y > bottom) bottom = y;
    for (final shift in [24, 16, 8, 0]) {
      final delta =
          ((first[index] >> shift) & 0xFF) - ((second[index] >> shift) & 0xFF);
      if (delta.abs() > biggest) biggest = delta.abs();
    }
  }
  return _Difference(differing, biggest, left, top, right, bottom);
}

/// The difference of two drawings of a window in a region of it.
///
/// The region stands in the pixels of the window.
_Difference _compareRegion(
  List<int> first,
  List<int> second,
  int width,
  int left,
  int top,
  int right,
  int bottom,
) {
  var differing = 0;
  var biggest = 0;
  var minX = 1 << 30;
  var minY = 1 << 30;
  var maxX = -1;
  var maxY = -1;
  for (var y = top; y < bottom; y++) {
    for (var x = left; x < right; x++) {
      final index = y * width + x;
      if (first[index] == second[index]) continue;
      differing++;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      for (final shift in [24, 16, 8, 0]) {
        final delta =
            ((first[index] >> shift) & 0xFF) -
            ((second[index] >> shift) & 0xFF);
        if (delta.abs() > biggest) biggest = delta.abs();
      }
    }
  }
  return _Difference(differing, biggest, minX, minY, maxX, maxY);
}

/// The color of the background of the window of the tests.
const _background = 0xFF808080;

/// The place of the shape of the tests, in the units of the window.
const _left = 20.0;
const _top = 10.0;
const _width = 120.0;
const _height = 50.0;

/// The other place of the shape of the tests, in the units of the window.
const _movedLeft = 60.0;
const _movedTop = 40.0;

/// The shadow of the paint of the tests.
///
/// The blur of the shadow is the standard deviation of the blur, and the
/// shadow stands beside the shape.
const _shadowSigma = 3;
const _shadowShiftX = 2.0;
const _shadowShiftY = 4.0;

/// Compares a shape that moved with the same shape drawn without the cache.
///
/// The first window keeps the cache of the drawings: it draws the shape at its
/// place and then at the new one. The second window draws the shape at the new
/// place without the cache. The difference of the pixels around the new place is
/// the difference of the two drawings.
_Difference _compareMovedShape(
  NativeBindings bindings,
  Pointer<DuiHostOpaque> host,
  double placeLeft,
  double placeTop, {
  double startLeft = _left,
  double startTop = _top,
  bool withGradient = false,
}) {
  var cached = nullptr.cast<DuiWindowOpaque>();
  var direct = nullptr.cast<DuiWindowOpaque>();
  final paint = calloc<DuiPaintStruct>();
  try {
    cached = bindings.windowCreate(
      host,
      'Shape moved'.toNativeUtf8(),
      200,
      120,
    );
    direct = bindings.windowCreate(
      host,
      'Shape direct'.toNativeUtf8(),
      200,
      120,
    );
    expect(cached, isNot(nullptr), reason: bindings.lastError);
    expect(direct, isNot(nullptr), reason: bindings.lastError);
    bindings.windowSetBackground(cached, _background);
    bindings.windowSetBackground(direct, _background);
    // The shape has a shadow and a glow, and a gradient only when the test
    // asks for it: the picture of the shape keeps the place of the gradient
    // beside the shape, so the picture does not depend on the place of the
    // shape.
    _fillPaint(paint, withGradient: withGradient);

    // The first window draws the shape at its place and then at another one.
    // The cache keeps the drawing of the shape and puts it back at the new
    // place of the shape.
    expect(bindings.windowBeginFrame(cached), 1, reason: bindings.lastError);
    bindings.drawRoundedRect(
      cached,
      startLeft,
      startTop,
      _width,
      _height,
      8,
      8,
      paint,
    );
    expect(bindings.windowBeginFrame(cached), 1, reason: bindings.lastError);
    bindings.drawRoundedRect(
      cached,
      placeLeft,
      placeTop,
      _width,
      _height,
      8,
      8,
      paint,
    );
    final withCache = _readPixels(bindings, cached);

    // The second window draws the shape at the same place without the cache.
    expect(bindings.windowSetCacheEnabled(direct, 0), 1);
    expect(bindings.windowBeginFrame(direct), 1, reason: bindings.lastError);
    bindings.drawRoundedRect(
      direct,
      placeLeft,
      placeTop,
      _width,
      _height,
      8,
      8,
      paint,
    );
    final withoutCache = _readPixels(bindings, direct);

    final metrics = using((arena) => bindings.windowMetrics(direct, arena));
    final scale = metrics.displayScale;
    return _compareRegion(
      withCache,
      withoutCache,
      metrics.physicalWidth,
      ((placeLeft - 20) * scale).floor(),
      ((placeTop - 20) * scale).floor(),
      ((placeLeft + _width + 20) * scale).ceil(),
      ((placeTop + _height + 20) * scale).ceil(),
    );
  } finally {
    calloc.free(paint);
    bindings.windowDestroy(host, cached);
    bindings.windowDestroy(host, direct);
  }
}

void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('the cached drawing of a shape holds the same pixels', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      window = bindings.windowCreate(
        host,
        'Shape cache'.toNativeUtf8(),
        200,
        120,
      );
      expect(window, isNot(nullptr), reason: bindings.lastError);
      bindings.windowSetBackground(window, _background);
      _fillPaint(paint, withGradient: false);
      final metrics = using((arena) => bindings.windowMetrics(window, arena));
      final scale = metrics.displayScale;

      // The first frame draws the shape and keeps its pixels.
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        _width,
        _height,
        8,
        8,
        paint,
      );
      final first = _readPixels(bindings, window);
      expect(first.any((color) => color != _background), isTrue);

      // The second frame puts the pixels of the first frame back at the place
      // of the shape, so the frame holds the same pixels.
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        _width,
        _height,
        8,
        8,
        paint,
      );
      final second = _readPixels(bindings, window);
      expect(second, equals(first));

      // The third frame draws the shape without the cache. The pixels of the
      // shape meet the pixels of the window in another order, so the cover of
      // the anti aliasing is rounded into the colors of the shape before the
      // colors meet the pixels of the window. The difference of the drawings is
      // two units of a color at the edges of the shape.
      expect(bindings.windowSetCacheEnabled(window, 0), 1);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        _width,
        _height,
        8,
        8,
        paint,
      );
      final third = _readPixels(bindings, window);
      final difference = _compare(first, third, metrics.physicalWidth);
      expect(difference.biggest, lessThanOrEqualTo(2));
      // The pixels that differ are the pixels of the outline of the shape and
      // the soft edge of the shadow around it. The shadow is drawn in a
      // quarter of the size and is stretched back, and the shadow of the
      // cached drawing is stretched back on the pixels of the image, so the
      // colors of the soft edge of the shadow are rounded once more.
      final outline = 2 * (_width + _height) * scale * 3;
      // The shadow spreads over three of its sigmas around the shape.
      final shadow = 2 * (_width + _height) * scale * 3 * 3;
      expect(difference.differing, lessThan((outline + shadow).floor()));
      // The pixels that differ stand around the shape, so they do not reach
      // beyond the shadow of the shape.
      final reach = 3 + 3 * _shadowSigma;
      expect(
        difference.left,
        greaterThanOrEqualTo((_left * scale - reach).floor()),
      );
      expect(
        difference.top,
        greaterThanOrEqualTo((_top * scale - reach).floor()),
      );
      expect(
        difference.right,
        lessThanOrEqualTo(
          ((_left + _width) * scale + reach + _shadowShiftX * scale).ceil(),
        ),
      );
      expect(
        difference.bottom,
        lessThanOrEqualTo(
          ((_top + _height) * scale + reach + _shadowShiftY * scale).ceil(),
        ),
      );

      // The middle of the shape is covered whole, so its pixels are the same.
      final middle =
          ((_top + _height / 2) * scale).floor() * metrics.physicalWidth +
          ((_left + _width / 2) * scale).floor();
      expect(first[middle], equals(third[middle]));

      // The background far from the shape is the same as well.
      final far = 4 * metrics.physicalWidth + 4;
      expect(first[far], equals(third[far]));
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('a shape that moves holds the same pixels', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    try {
      final difference = _compareMovedShape(
        bindings,
        host,
        _movedLeft,
        _movedTop,
      );
      // The pixels of the shape meet the pixels of the window in another order,
      // so the cover of the anti aliasing moves the colors of the shape by two
      // units at the edges of the shape.
      expect(difference.biggest, lessThanOrEqualTo(2));
    } finally {
      bindings.hostDestroy(host);
    }
  });

  test('a shape at a fractional place holds the same pixels', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    try {
      // The part of the place of the shape decides the pixels of its edges, so
      // the shape at the same part of its place takes the drawing of the cache.
      final same = _compareMovedShape(
        bindings,
        host,
        _movedLeft + 0.25,
        _movedTop + 0.25,
        startLeft: _left + 0.25,
        startTop: _top + 0.25,
      );
      expect(same.biggest, lessThanOrEqualTo(2));

      // The shape at another part of its place is drawn again, so the pixels
      // of its edges are the pixels of the window.
      final other = _compareMovedShape(
        bindings,
        host,
        _movedLeft + 0.5,
        _movedTop + 0.5,
        startLeft: _left + 0.25,
        startTop: _top + 0.25,
      );
      expect(other.biggest, lessThanOrEqualTo(2));
    } finally {
      bindings.hostDestroy(host);
    }
  });

  test('a shape with a gradient holds the same pixels', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      window = bindings.windowCreate(
        host,
        'Shape gradient'.toNativeUtf8(),
        200,
        120,
      );
      expect(window, isNot(nullptr), reason: bindings.lastError);
      bindings.windowSetBackground(window, _background);
      _fillPaint(paint);
      final metrics = using((arena) => bindings.windowMetrics(window, arena));
      final scale = metrics.displayScale;

      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        _width,
        _height,
        8,
        8,
        paint,
      );
      final first = _readPixels(bindings, window);

      expect(bindings.windowSetCacheEnabled(window, 0), 1);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        _width,
        _height,
        8,
        8,
        paint,
      );
      final second = _readPixels(bindings, window);
      // The gradient of the shape changes fast, so the cover of the anti
      // aliasing moves the colors of the gradient by two units at the edges of
      // the shape.
      final difference = _compare(first, second, metrics.physicalWidth);
      expect(difference.biggest, lessThanOrEqualTo(2));
      // The pixels that differ are the pixels of the outline of the shape and
      // the soft edge of the shadow around it, as in the test of the shape
      // without a gradient.
      final outline = 2 * (_width + _height) * scale * 3;
      final shadow = 2 * (_width + _height) * scale * 3 * 3;
      expect(difference.differing, lessThan((outline + shadow).floor()));
      final reach = 3 + 3 * _shadowSigma;
      expect(
        difference.left,
        greaterThanOrEqualTo((_left * scale - reach).floor()),
      );
      expect(
        difference.top,
        greaterThanOrEqualTo((_top * scale - reach).floor()),
      );
      expect(
        difference.right,
        lessThanOrEqualTo(
          ((_left + _width) * scale + reach + _shadowShiftX * scale).ceil(),
        ),
      );
      expect(
        difference.bottom,
        lessThanOrEqualTo(
          ((_top + _height) * scale + reach + _shadowShiftY * scale).ceil(),
        ),
      );
      final middle =
          ((_top + _height / 2) * scale).floor() * metrics.physicalWidth +
          ((_left + _width / 2) * scale).floor();
      expect(first[middle], equals(second[middle]));
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('a shape with a gradient that moves holds the same pixels', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    try {
      // The picture of the shape keeps the place of the gradient beside the
      // shape, so the shape takes the same picture from the cache wherever it
      // stands.
      final difference = _compareMovedShape(
        bindings,
        host,
        _movedLeft,
        _movedTop,
        withGradient: true,
      );
      // The pixels of the shape meet the pixels of the window in another order,
      // so the cover of the anti aliasing moves the colors of the shape by two
      // units at the edges of the shape.
      expect(difference.biggest, lessThanOrEqualTo(2));
    } finally {
      bindings.hostDestroy(host);
    }
  });

  test('a shape with a blend mode is drawn at once every time', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      window = bindings.windowCreate(
        host,
        'Shape blend'.toNativeUtf8(),
        200,
        120,
      );
      expect(window, isNot(nullptr), reason: bindings.lastError);
      bindings.windowSetBackground(window, _background);
      // The shape mixes itself with the pixels under it, so the window cannot
      // keep its pixels.
      _fillPaint(paint, blendMode: 2);

      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        _width,
        _height,
        8,
        8,
        paint,
      );
      final first = _readPixels(bindings, window);
      expect(first.any((color) => color != _background), isTrue);

      expect(bindings.windowSetCacheEnabled(window, 0), 1);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        _width,
        _height,
        8,
        8,
        paint,
      );
      final second = _readPixels(bindings, window);
      expect(second, equals(first));
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('a full cache drops the drawings that nobody needs', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      window = bindings.windowCreate(
        host,
        'Shape eviction'.toNativeUtf8(),
        200,
        120,
      );
      expect(window, isNot(nullptr), reason: bindings.lastError);
      bindings.windowSetBackground(window, _background);
      _fillPaint(paint, withGradient: true);
      // The shape keeps only its gradient: a shadow and a glow are blurred,
      // and the blur of every one of the shapes of the test would cost more
      // time than the test should take.
      paint.ref
        ..shadowRgba = 0
        ..glowRgba = 0;

      // Every shape has its own size, so every shape has its own drawing.
      for (var index = 0; index < 520; index++) {
        expect(
          bindings.windowBeginFrame(window),
          1,
          reason: bindings.lastError,
        );
        bindings.drawRoundedRect(
          window,
          _left,
          _top,
          10 + index * 0.1,
          10,
          4,
          4,
          paint,
        );
      }
      final full = using((arena) => bindings.shapeCacheStats(window, arena));
      expect(full.draws, 520);
      expect(full.entries, lessThanOrEqualTo(512));
      expect(full.evictions, greaterThan(0));

      // The cache keeps the drawings of the shapes of the last frames, and the
      // shape that stands at the same place takes the same drawing again.
      final before = using((arena) => bindings.shapeCacheStats(window, arena));
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRoundedRect(
        window,
        _left,
        _top,
        10 + 519 * 0.1,
        10,
        4,
        4,
        paint,
      );
      final after = using((arena) => bindings.shapeCacheStats(window, arena));
      expect(after.hits, before.hits + 1);
      expect(after.misses, before.misses);
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('the window reads its pixels and refuses a broken region', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final buffer = calloc<Uint32>(4);
    try {
      window = bindings.windowCreate(
        host,
        'Shape pixels'.toNativeUtf8(),
        80,
        60,
      );
      expect(window, isNot(nullptr), reason: bindings.lastError);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      expect(bindings.windowReadPixels(window, 0, 0, 2, 2, buffer), 1);
      expect(
        bindings.windowReadPixels(window, 0, 0, 0, 2, buffer),
        0,
        reason: bindings.lastError,
      );
      expect(bindings.lastError, contains('Invalid window pixel arguments'));
      expect(
        bindings.windowReadPixels(window, 0, 0, 2, 2, nullptr),
        0,
        reason: bindings.lastError,
      );
      expect(bindings.windowSetCacheEnabled(nullptr, 1), 0);
      expect(bindings.lastError, contains('Invalid window cache arguments'));
    } finally {
      calloc.free(buffer);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });
}
