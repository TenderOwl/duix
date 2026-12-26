import 'dart:ffi';

import 'package:ffi/ffi.dart';

import '../drawing.dart';
import '../ellipsize.dart';
import '../geometry.dart';
import '../text_layout.dart';
import 'native_bindings.dart';

abstract interface class NativeTextDrawingContext implements DrawingContext {
  Pointer<DuiWindowOpaque> get window;

  /// The transparency that stands right now.
  ///
  /// The text of the native backend is drawn by the text layout of the system
  /// and not by the context, so the layout asks the context how transparent it
  /// has to draw the text.
  double get currentOpacity;
}

final class NativeTextLayoutFactory implements TextLayoutFactory {
  const NativeTextLayoutFactory(this.bindings);

  final NativeBindings bindings;

  @override
  TextLayout create(TextLayoutOptions options) {
    // The native part cannot build a layout without a width, so a text that has
    // no room gets an empty layout instead of a failure.
    if (options.maxWidth.isNaN || options.maxWidth <= 0) {
      return const EmptyTextLayout();
    }
    return using((arena) {
      // A layout without a width limit has no line to align the text in: the
      // text fills the whole line, so the alignment would move it away.
      final alignment = options.maxWidth.isFinite
          ? resolveTextAlignment(options.alignment, options.direction)
          : 0;
      final handle = bindings.textLayoutCreate(
        text: options.text,
        fontSize: options.fontSize,
        maxWidth: options.maxWidth,
        scale: options.scale,
        fontFamily: options.fontFamily,
        fontWeight: options.fontWeight,
        alignment: alignment,
        direction: options.direction == FlowDirection.rightToLeft ? 1 : 0,
        ellipsize: switch (options.ellipsize) {
          Ellipsize.none => 0,
          Ellipsize.start => 1,
          Ellipsize.middle => 2,
          Ellipsize.end => 3,
        },
        spans: options.spans,
        placeholders: options.placeholders,
        arena: arena,
      );
      final metrics = bindings.textLayoutMeasure(handle, arena);
      return NativeTextLayout._(
        bindings,
        handle,
        metrics.width,
        metrics.height,
        metrics.baseline,
      );
    });
  }
}

final class NativeTextLayout implements TextLayout {
  NativeTextLayout._(
    this.bindings,
    this.handle,
    this._width,
    this._height,
    this._baseline,
  );

  final NativeBindings bindings;
  final Pointer<DuiTextLayoutOpaque> handle;
  final double _width;
  final double _height;
  final double _baseline;
  bool _isDisposed = false;

  @override
  double get width {
    _checkNotDisposed();
    return _width;
  }

  @override
  double get height {
    _checkNotDisposed();
    return _height;
  }

  @override
  double get baseline {
    _checkNotDisposed();
    return _baseline;
  }

  @override
  bool get isDisposed => _isDisposed;

  @override
  void draw(
    DrawingContext context,
    Point position, {
    Paint paint = const Paint(Color(0xFF000000)),
  }) {
    _checkNotDisposed();
    if (context is! NativeTextDrawingContext) {
      throw ArgumentError.value(
        context,
        'context',
        'Native text layout requires NativeTextDrawingContext.',
      );
    }
    // The color of the text itself and the transparency of the layer go
    // apart, so the colors of the spans of the text fade with the layer too.
    bindings.textLayoutDraw(
      context.window,
      handle,
      position.x,
      position.y,
      paint.color.value,
      context.currentOpacity * paint.opacity,
    );
  }

  @override
  TextPosition hitTest(Point position) {
    _checkNotDisposed();
    return TextPosition(
      using(
        (arena) =>
            bindings.textLayoutHitTest(handle, position.x, position.y, arena),
      ),
    );
  }

  @override
  Rect caretRect(int offset) {
    _checkNotDisposed();
    final rect = using(
      (arena) => bindings.textLayoutCaretRect(handle, offset, arena),
    );
    return _rect(rect);
  }

  @override
  List<Rect> selectionRects(int start, int end) {
    _checkNotDisposed();
    final rects = using(
      (arena) => bindings.textLayoutSelectionRects(handle, start, end, arena),
    );
    return List<Rect>.unmodifiable(rects.map(_rect));
  }

  @override
  int spanAt(Point position) {
    _checkNotDisposed();
    return using(
      (arena) =>
          bindings.textLayoutSpanAt(handle, position.x, position.y, arena),
    );
  }

  @override
  List<Rect> placeholderRects() {
    _checkNotDisposed();
    final rects = using(
      (arena) => bindings.textLayoutPlaceholderRects(handle, arena),
    );
    return List<Rect>.unmodifiable(rects.map(_rect));
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    bindings.textLayoutDestroy(handle);
    _isDisposed = true;
  }

  static Rect _rect(NativeRect rect) =>
      Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height);

  void _checkNotDisposed() {
    if (_isDisposed) throw StateError('The text layout is disposed.');
  }
}
