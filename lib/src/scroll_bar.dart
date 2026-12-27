import 'dart:async';
import 'dart:math' as math;

import 'control_look.dart';
import 'control_template.dart';
import 'controllers/drag_controller.dart';
import 'controllers/event_controller.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'ui_element.dart';

/// When a scroll bar of a scrollable area is shown.
enum ScrollBarVisibility { disabled, hidden, auto, visible }

/// The way the triangle of an arrow points.
enum _ArrowPoint { up, down, left, right }

/// A scroll bar that shows a part of a scrollable range.
///
/// The bar owns the track and the thumb and reacts to the pointer: the thumb
/// can be dragged, and a click on the track scrolls by one page. The value of
/// the bar is a property, so a scrollable area binds it to its own offset.
///
/// The bar can show the arrows of Mac OS X: two arrows stand together at one
/// end of the bar, and a click on an arrow scrolls the bar by one line. The
/// arrows stand at the lower end of a vertical bar and at the right end of a
/// horizontal bar, the way Mac OS X draws them. A held arrow scrolls again and
/// again, the way the arrows of Mac OS X do.
///
/// The bar is not focusable: the keyboard belongs to the area that scrolls.
final class ScrollBar extends TemplatedControl
    with ControlLookMixin<ScrollBar> {
  ScrollBar({
    Orientation orientation = Orientation.vertical,
    double minimum = 0,
    double maximum = 0,
    double value = 0,
    double viewportSize = 0,
    double thickness = defaultThickness,
  }) : _orientation = orientation,
       super(templateProperty: templateProperty) {
    setValue(minimumProperty, minimum);
    setValue(maximumProperty, maximum);
    setValue(valueProperty, value);
    setValue(viewportSizeProperty, viewportSize);
    setValue(thicknessProperty, thickness);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
    // The press on the arrow or on the track belongs to the bar itself, so
    // the bar takes it before the controller of the drag sees it.
    addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, _pointerDown),
    );
    _drag = DragController()..addDragListener(_dragged);
    addController(_drag);
  }

  /// The look of the thumb of the scroll bar.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<ScrollBar, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<ScrollBar, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  static const templateProperty =
      DuiProperty<ScrollBar, ControlTemplate<ScrollBar>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The template of the scroll bar.
  ///
  /// The template owns the look of the bar: it draws the track and the thumb
  /// and reacts to the value and the orientation of the bar.
  @override
  ControlTemplate<ScrollBar>? get template =>
      super.template as ControlTemplate<ScrollBar>?;

  /// The thickness of a scroll bar.
  static const defaultThickness = 12.0;

  /// The smallest length of the thumb.
  static const minimumThumbSize = 20.0;

  /// Whether the bar shows the arrows of Mac OS X by default.
  ///
  /// The arrows stand out of the look of the plain bar, so a theme that wants
  /// them turns them on.
  static const bool defaultShowsArrows = false;

  /// The room an arrow takes along the bar.
  static const double defaultArrowSize = 15;

  /// The distance one click of an arrow scrolls the bar.
  static const double defaultLineStep = 16;

  /// The width of the triangle of an arrow.
  static const double arrowTriangleWidth = 6;

  /// The height of the triangle of an arrow.
  static const double arrowTriangleHeight = 4;

  /// The color of the arrows of the bar.
  static const defaultArrowColor = StateValue.constant(Color(0xFF5A5A5A));

  /// The radius of the corners of the thumb of the bar.
  static const double defaultThumbRadius = 0;

  /// The time a held arrow waits before it scrolls again.
  static const Duration arrowRepeatDelay = Duration(milliseconds: 400);

  /// The time between two scrolls of a held arrow.
  static const Duration arrowRepeatInterval = Duration(milliseconds: 60);

  static const orientationProperty = DuiProperty<ScrollBar, Orientation>(
    name: 'orientation',
    defaultValue: Orientation.vertical,
    affectsMeasure: true,
  );
  static const minimumProperty = DuiProperty<ScrollBar, double>(
    name: 'minimum',
    defaultValue: 0,
    affectsPaint: true,
  );
  static const maximumProperty = DuiProperty<ScrollBar, double>(
    name: 'maximum',
    defaultValue: 0,
    affectsPaint: true,
  );
  static const valueProperty = DuiProperty<ScrollBar, double>(
    name: 'value',
    defaultValue: 0,
    affectsPaint: true,
  );
  static const viewportSizeProperty = DuiProperty<ScrollBar, double>(
    name: 'viewportSize',
    defaultValue: 0,
    affectsPaint: true,
  );
  static const thicknessProperty = DuiProperty<ScrollBar, double>(
    name: 'thickness',
    defaultValue: defaultThickness,
    affectsMeasure: true,
  );

  /// The color of the track of the bar.
  static const defaultTrackColor = StateValue.constant(Color(0xFFF0F0F0));

  /// The color of the thumb of the bar.
  static const defaultThumbColor = StateValue.constant(Color(0xFFA0A0A0));

  /// Whether the bar shows the arrows of Mac OS X.
  static const showsArrowsProperty = DuiProperty<ScrollBar, bool>(
    name: 'showsArrows',
    defaultValue: defaultShowsArrows,
    affectsPaint: true,
  );

  /// The room an arrow takes along the bar.
  static const arrowSizeProperty = DuiProperty<ScrollBar, double>(
    name: 'arrowSize',
    defaultValue: defaultArrowSize,
    affectsPaint: true,
  );

  /// The distance one click of an arrow scrolls the bar.
  static const lineStepProperty = DuiProperty<ScrollBar, double>(
    name: 'lineStep',
    defaultValue: defaultLineStep,
    affectsPaint: true,
  );

  /// The color of the arrows of the bar.
  static const arrowColorProperty = DuiProperty<ScrollBar, StateValue<Color>>(
    name: 'arrowColor',
    defaultValue: defaultArrowColor,
    affectsPaint: true,
  );

  /// The radius of the corners of the thumb of the bar.
  static const thumbRadiusProperty = DuiProperty<ScrollBar, double>(
    name: 'thumbRadius',
    defaultValue: defaultThumbRadius,
    affectsPaint: true,
  );

  /// The color of the track of the bar.
  ///
  /// The value holds the color of the track in every state of the bar.
  static const trackColorProperty = DuiProperty<ScrollBar, StateValue<Color>>(
    name: 'trackColor',
    defaultValue: defaultTrackColor,
    affectsPaint: true,
  );

  /// The color of the thumb of the bar.
  ///
  /// The value holds the color of the thumb in every state of the bar.
  static const thumbColorProperty = DuiProperty<ScrollBar, StateValue<Color>>(
    name: 'thumbColor',
    defaultValue: defaultThumbColor,
    affectsPaint: true,
  );

  /// The width of the thumb of the bar across the scrolling direction.
  ///
  /// The value holds the width of the thumb in every state of the bar, so the
  /// thumb may grow under the pointer. A width of zero means that the thumb
  /// takes the room the bar leaves between its edges.
  static const thumbThicknessProperty =
      DuiProperty<ScrollBar, StateValue<double>>(
        name: 'thumbThickness',
        defaultValue: StateValue.constant(0.0),
        affectsPaint: true,
      );

  Orientation _orientation;
  late final DragController _drag;
  double _dragStartValue = 0;
  Timer? _repeatTimer;

  /// The direction the bar scrolls in.
  Orientation get orientation => _orientation;
  set orientation(Orientation value) {
    if (_orientation == value) return;
    final oldValue = _orientation;
    _orientation = value;
    invalidateMeasure();
    notifyPropertyChanged(orientationProperty, oldValue, value);
  }

  /// The smallest value of the bar.
  double get minimum => getValue(minimumProperty);
  set minimum(double value) => setValue(minimumProperty, value);

  /// The largest value of the bar.
  double get maximum => getValue(maximumProperty);
  set maximum(double value) => setValue(maximumProperty, value);

  /// The current value of the bar.
  double get value => getValue(valueProperty);
  set value(double value) => setValue(valueProperty, _clamp(value));

  /// The size of the visible part of the scrollable range.
  double get viewportSize => getValue(viewportSizeProperty);
  set viewportSize(double value) => setValue(viewportSizeProperty, value);

  /// The thickness of the bar across the scrolling direction.
  double get thickness => getValue(thicknessProperty);
  set thickness(double value) => setValue(thicknessProperty, value);

  /// Whether the bar shows the arrows of Mac OS X.
  bool get showsArrows => getValue(showsArrowsProperty);
  set showsArrows(bool value) => setValue(showsArrowsProperty, value);

  /// The room an arrow takes along the bar.
  double get arrowSize => getValue(arrowSizeProperty);
  set arrowSize(double value) => setValue(arrowSizeProperty, value);

  /// The distance one click of an arrow scrolls the bar.
  double get lineStep => getValue(lineStepProperty);
  set lineStep(double value) => setValue(lineStepProperty, value);

  /// The color of the arrows of the bar.
  StateValue<Color> get arrowColor => getValue(arrowColorProperty);
  set arrowColor(StateValue<Color> value) =>
      setValue(arrowColorProperty, value);

  /// The radius of the corners of the thumb of the bar.
  double get thumbRadius => getValue(thumbRadiusProperty);
  set thumbRadius(double value) => setValue(thumbRadiusProperty, value);

  /// The color of the track of the bar.
  StateValue<Color> get trackColor => getValue(trackColorProperty);
  set trackColor(StateValue<Color> value) =>
      setValue(trackColorProperty, value);

  /// The color of the thumb of the bar.
  StateValue<Color> get thumbColor => getValue(thumbColorProperty);
  set thumbColor(StateValue<Color> value) =>
      setValue(thumbColorProperty, value);

  /// The width of the thumb of the bar across the scrolling direction.
  StateValue<double> get thumbThickness => getValue(thumbThicknessProperty);
  set thumbThickness(StateValue<double> value) =>
      setValue(thumbThicknessProperty, value);

  /// The width of the thumb that fits the state of the bar right now.
  ///
  /// A width of zero means that the thumb takes the room the bar leaves
  /// between its edges.
  double get resolvedThumbThickness {
    final value = thumbThickness.resolve(state) ?? 0.0;
    return value <= 0 ? 0.0 : value;
  }

  /// The color of the track that fits the state of the bar right now.
  Color get resolvedTrackColor =>
      trackColor.resolve(state) ??
      defaultTrackColor.resolve(state) ??
      const Color(0xFFF0F0F0);

  /// The color of the thumb that fits the state of the bar right now.
  Color get resolvedThumbColor =>
      thumbColor.resolve(state) ??
      defaultThumbColor.resolve(state) ??
      const Color(0xFFA0A0A0);

  /// The color of the arrows that fits the state of the bar right now.
  Color get resolvedArrowColor =>
      arrowColor.resolve(state) ??
      defaultArrowColor.resolve(state) ??
      const Color(0xFF5A5A5A);

  /// Whether the bar has a range to scroll through.
  bool get isScrollable => maximum > minimum;

  /// The length of the track along the scrolling direction.
  double get trackLength =>
      orientation == Orientation.vertical ? bounds.height : bounds.width;

  /// The full length of the scrollable range, the visible part included.
  double get extent => (maximum - minimum) + viewportSize;

  /// The area that the arrows of the bar take.
  ///
  /// The arrows stand at the lower end of a vertical bar and at the right end
  /// of a horizontal bar. A bar of a tree that runs from right to left keeps
  /// its arrows at the left end, the way the whole bar is mirrored.
  Rect get arrowArea {
    final size = showsArrows ? arrowSize : 0.0;
    if (size <= 0) return Rect.zero;
    if (orientation == Orientation.vertical) {
      final height = math.min(2 * size, bounds.height);
      return Rect.fromLTWH(
        bounds.left,
        bounds.bottom - height,
        bounds.width,
        height,
      );
    }
    final width = math.min(2 * size, bounds.width);
    if (isRightToLeft) {
      return Rect.fromLTWH(bounds.left, bounds.top, width, bounds.height);
    }
    return Rect.fromLTWH(
      bounds.right - width,
      bounds.top,
      width,
      bounds.height,
    );
  }

  /// The rectangle of the arrow that scrolls the bar toward the start of the
  /// range.
  Rect get backArrowRect {
    final area = arrowArea;
    if (area == Rect.zero) return Rect.zero;
    if (orientation == Orientation.vertical) {
      return Rect.fromLTWH(area.left, area.top, area.width, area.height / 2);
    }
    final size = area.width / 2;
    if (isRightToLeft) {
      return Rect.fromLTWH(area.left + size, area.top, size, area.height);
    }
    return Rect.fromLTWH(area.left, area.top, size, area.height);
  }

  /// The rectangle of the arrow that scrolls the bar toward the end of the
  /// range.
  Rect get forwardArrowRect {
    final area = arrowArea;
    if (area == Rect.zero) return Rect.zero;
    if (orientation == Orientation.vertical) {
      return Rect.fromLTWH(
        area.left,
        area.top + area.height / 2,
        area.width,
        area.height / 2,
      );
    }
    final size = area.width / 2;
    if (isRightToLeft) {
      return Rect.fromLTWH(area.left, area.top, size, area.height);
    }
    return Rect.fromLTWH(area.left + size, area.top, size, area.height);
  }

  /// The part of the bar that the thumb travels along.
  ///
  /// The arrows stand outside of this part, so the thumb never reaches them.
  Rect get scrollTrackRect {
    final area = arrowArea;
    if (orientation == Orientation.vertical) {
      return Rect.fromLTWH(
        bounds.left,
        bounds.top,
        bounds.width,
        math.max(0.0, bounds.height - area.height),
      );
    }
    final width = math.max(0.0, bounds.width - area.width);
    if (isRightToLeft) {
      return Rect.fromLTWH(
        bounds.left + area.width,
        bounds.top,
        width,
        bounds.height,
      );
    }
    return Rect.fromLTWH(bounds.left, bounds.top, width, bounds.height);
  }

  /// The length of the part of the bar that the thumb travels along.
  double get scrollTrackLength {
    final track = scrollTrackRect;
    return orientation == Orientation.vertical ? track.height : track.width;
  }

  /// The rectangle of the thumb inside the track.
  Rect get thumbRect {
    if (!isScrollable) return Rect.zero;
    final track = scrollTrackRect;
    final length = orientation == Orientation.vertical
        ? track.height
        : track.width;
    if (length <= 0) return Rect.zero;
    final thumbLength = _thumbLength(length);
    final range = maximum - minimum;
    final scrollable = length - thumbLength;
    final offset = range <= 0 || scrollable <= 0
        ? 0.0
        : scrollable * (value - minimum).clamp(0.0, range) / range;
    if (orientation == Orientation.vertical) {
      final width = _thumbWidth(bounds.width);
      return Rect.fromLTWH(
        bounds.left + (bounds.width - width) / 2,
        track.top + offset,
        width,
        thumbLength,
      );
    }
    final height = _thumbWidth(bounds.height);
    return Rect.fromLTWH(
      // A horizontal bar of a right to left tree starts at its right
      // edge, so the thumb moves to the left with the growing value.
      isRightToLeft ? track.right - thumbLength - offset : track.left + offset,
      bounds.top + (bounds.height - height) / 2,
      thumbLength,
      height,
    );
  }

  /// The width of the thumb across the scrolling direction.
  ///
  /// The width that the theme names wins, and the thumb stands in the middle
  /// of the bar. A theme that names no width gets the thumb that leaves two
  /// pixels on each side of the bar.
  double _thumbWidth(double room) {
    final width = resolvedThumbThickness;
    if (width > 0) return math.min(width, room);
    return math.max(0, room - 4);
  }

  /// The radius of the corners of the thumb.
  ///
  /// The radius never exceeds the half of the smaller side of the thumb, so a
  /// radius of a thousand makes the thumb a capsule.
  double _thumbRadius(Rect thumb) {
    final radius = thumbRadius;
    if (radius <= 0) return 0;
    final limit = math.min(thumb.width, thumb.height) / 2;
    return math.min(radius, limit);
  }

  double _thumbLength(double length) {
    if (extent <= 0 || viewportSize <= 0) return length;
    final raw = length * viewportSize / extent;
    return raw.clamp(math.min(minimumThumbSize, length), length).toDouble();
  }

  double _clamp(double next) {
    final low = minimum;
    final high = maximum;
    if (high < low) return low;
    return next.clamp(low, high).toDouble();
  }

  @override
  bool get isFocusable => false;

  @override
  Size measureContentCore(Size availableSize) {
    final thickness = this.thickness;
    if (orientation == Orientation.vertical) {
      final length = availableSize.height.isFinite ? availableSize.height : 0.0;
      return Size(thickness, length);
    }
    final length = availableSize.width.isFinite ? availableSize.width : 0.0;
    return Size(length, thickness);
  }

  @override
  void renderContentCore(DrawingContext context) {
    context.drawRect(bounds, Paint(resolvedTrackColor));
    final thumb = thumbRect;
    if (thumb.width > 0 && thumb.height > 0) {
      final radius = _thumbRadius(thumb);
      final paint = controlBodyPaint(
        resolvedLook,
        resolvedThumbColor,
        bounds: thumb,
      );
      if (radius > 0) {
        context.drawRoundedRect(thumb, radius, radius, paint);
      } else {
        context.drawRect(thumb, paint);
      }
      paintControlGloss(
        context,
        thumb,
        resolvedLook,
        radiusX: radius,
        radiusY: radius,
      );
    }
    _renderArrows(context);
  }

  /// Draws the arrows of the bar.
  void _renderArrows(DrawingContext context) {
    final back = backArrowRect;
    if (back == Rect.zero) return;
    final paint = Paint(resolvedArrowColor);
    context.drawPath(_arrowPath(back, _backArrowPoint), paint);
    context.drawPath(_arrowPath(forwardArrowRect, _forwardArrowPoint), paint);
  }

  /// The way the triangle of the back arrow points.
  _ArrowPoint get _backArrowPoint {
    if (orientation == Orientation.vertical) return _ArrowPoint.up;
    return isRightToLeft ? _ArrowPoint.right : _ArrowPoint.left;
  }

  /// The way the triangle of the forward arrow points.
  _ArrowPoint get _forwardArrowPoint {
    if (orientation == Orientation.vertical) return _ArrowPoint.down;
    return isRightToLeft ? _ArrowPoint.left : _ArrowPoint.right;
  }

  /// The path of the triangle of an arrow.
  Path _arrowPath(Rect rect, _ArrowPoint point) {
    final center = Point(
      rect.left + rect.width / 2,
      rect.top + rect.height / 2,
    );
    final halfWidth = arrowTriangleWidth / 2;
    final halfHeight = arrowTriangleHeight / 2;
    return switch (point) {
      _ArrowPoint.up =>
        Path()
          ..moveTo(Point(center.x, center.y - halfHeight))
          ..lineTo(Point(center.x - halfWidth, center.y + halfHeight))
          ..lineTo(Point(center.x + halfWidth, center.y + halfHeight))
          ..close(),
      _ArrowPoint.down =>
        Path()
          ..moveTo(Point(center.x, center.y + halfHeight))
          ..lineTo(Point(center.x - halfWidth, center.y - halfHeight))
          ..lineTo(Point(center.x + halfWidth, center.y - halfHeight))
          ..close(),
      _ArrowPoint.left =>
        Path()
          ..moveTo(Point(center.x - halfWidth, center.y))
          ..lineTo(Point(center.x + halfWidth, center.y - halfHeight))
          ..lineTo(Point(center.x + halfWidth, center.y + halfHeight))
          ..close(),
      _ArrowPoint.right =>
        Path()
          ..moveTo(Point(center.x + halfWidth, center.y))
          ..lineTo(Point(center.x - halfWidth, center.y - halfHeight))
          ..lineTo(Point(center.x - halfWidth, center.y + halfHeight))
          ..close(),
    };
  }

  @override
  UIElement? hitTestContentCore(Point position) => null;

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled || !isScrollable) return;
    if (args.button != PointerButton.primary) return;
    final back = backArrowRect;
    if (back != Rect.zero && back.contains(args.position)) {
      _scrollByArrow(-1);
      _startArrowRepeat(-1);
      args.handled = true;
      return;
    }
    final forward = forwardArrowRect;
    if (forward != Rect.zero && forward.contains(args.position)) {
      _scrollByArrow(1);
      _startArrowRepeat(1);
      args.handled = true;
      return;
    }
    final thumb = thumbRect;
    if (thumb.contains(args.position)) {
      // The controller of the drag takes the press and drags the thumb.
      return;
    }
    final page = viewportSize > 0 ? viewportSize : 1;
    final isBefore = orientation == Orientation.vertical
        ? args.position.y < thumb.top
        : isRightToLeft
        ? args.position.x > thumb.right
        : args.position.x < thumb.left;
    _setValue(isBefore ? value - page : value + page);
    args.handled = true;
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (_repeatTimer != null && !bounds.contains(args.position)) {
      // The pointer left the bar, so the held arrow stops scrolling.
      _stopArrowRepeat();
    }
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    _stopArrowRepeat();
  }

  /// Drags the thumb of the bar with the pointer.
  void _dragged(DragEventArgs args) {
    switch (args.phase) {
      case DragPhase.begin:
        _dragStartValue = value;
        break;
      case DragPhase.update:
        final length = scrollTrackLength;
        final scrollable = length - _thumbLength(length);
        final range = maximum - minimum;
        if (scrollable > 0 && range > 0) {
          final delta = orientation == Orientation.vertical
              ? args.totalDelta.y
              : args.totalDelta.x;
          // The thumb of a horizontal bar of a right to left tree starts at the
          // right edge, so a drag to the right lowers the value.
          final signed = orientation == Orientation.horizontal && isRightToLeft
              ? -delta
              : delta;
          _setValue(_dragStartValue + signed * range / scrollable);
        }
        break;
      case DragPhase.end:
      case DragPhase.cancel:
        break;
    }
  }

  /// Scrolls the bar by one line toward the start or toward the end.
  ///
  /// The method reports whether the value of the bar moved.
  bool _scrollByArrow(int direction) {
    final before = value;
    _setValue(value + direction * lineStep);
    return value != before;
  }

  /// Starts the repeated scroll of a held arrow.
  void _startArrowRepeat(int direction) {
    _stopArrowRepeat();
    _repeatTimer = Timer(arrowRepeatDelay, () {
      _repeatTimer = Timer.periodic(arrowRepeatInterval, (_) {
        if (!_scrollByArrow(direction)) _stopArrowRepeat();
      });
    });
  }

  /// Stops the repeated scroll of a held arrow.
  void _stopArrowRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  void _setValue(double next) {
    final clamped = next.clamp(minimum, maximum).toDouble();
    if (clamped == value) return;
    value = clamped;
  }

  @override
  void onUnmounted() {
    _drag.cancel();
    _stopArrowRepeat();
  }

  @override
  void onDisposed() {
    _stopArrowRepeat();
  }
}
