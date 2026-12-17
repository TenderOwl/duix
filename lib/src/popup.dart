import 'dart:math' as math;

import 'animation.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
import 'transform.dart';
import 'ui_element.dart';

/// The surface of a popup that the layer of the popups paints the arrow for.
///
/// The content of a popup may stand on a surface of its own: the panel of the
/// field of a choice, the list of the choices, the list of the suggestions.
/// The arrow of the popup takes the colors of that surface, so the arrow looks
/// like a part of the popup and not like a piece that hangs on it.
abstract interface class PopupSurface {
  /// The fill of the surface.
  Color get surfaceColor;

  /// The color of the frame of the surface.
  Color get surfaceBorderColor;

  /// The width of the frame of the surface.
  double get surfaceBorderWidth;
}

/// Where a popup is placed relative to the area that opened it.
enum PopupPlacement {
  /// Below the owner area.
  below,

  /// Above the owner area.
  above,

  /// To the right of the owner area.
  right,

  /// To the left of the owner area.
  left,

  /// At the pointer.
  atPointer,

  /// At the top left corner of the owner area.
  atOwner,
}

/// Called when a popup closes.
typedef PopupClosedListener = void Function();

/// The layer of a window that holds the open popup.
///
/// The layer sits above the content of the window: it has its own layout, it
/// clips the popup to the window and it takes the clicks that fall outside of
/// the popup, so the content under the popup does not react to them.
///
/// The layer belongs to the window: [Window.overlay] is the layer of a window.
final class PopupLayer extends Control {
  PopupLayer() {
    // The layer only takes part in the layout and in the hit test while a
    // popup is open.
    isVisible = false;
    addHandler(UIElement.keyDown, _keyDown);
    addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// The size of the arrow of the popup.
  ///
  /// The size is the half of the width of the arrow and its height at the same
  /// time, so the arrow is a triangle with the slants of forty-five degrees.
  /// A size of zero means that the popup has no arrow.
  static const double defaultArrowSize = 0;

  /// The color of the arrow of the popup.
  static const Color defaultArrowColor = Color(0xFFFFFFFF);

  /// The color of the frame of the arrow of the popup.
  static const Color defaultArrowBorderColor = Color(0x33111418);

  /// The time the popup takes to come and to go.
  ///
  /// A time of zero means that the popup comes and goes at once.
  static const Duration defaultAnimationDuration = Duration.zero;

  /// The size of the arrow of the popup.
  static const arrowSizeProperty = DuiProperty<PopupLayer, double>(
    name: 'arrowSize',
    defaultValue: defaultArrowSize,
    affectsPaint: true,
  );

  /// The color of the arrow of the popup.
  static const arrowColorProperty = DuiProperty<PopupLayer, Color>(
    name: 'arrowColor',
    defaultValue: defaultArrowColor,
    affectsPaint: true,
  );

  /// The color of the frame of the arrow of the popup.
  static const arrowBorderColorProperty = DuiProperty<PopupLayer, Color>(
    name: 'arrowBorderColor',
    defaultValue: defaultArrowBorderColor,
    affectsPaint: true,
  );

  /// The time the popup takes to come and to go.
  static const animationDurationProperty = DuiProperty<PopupLayer, Duration>(
    name: 'animationDuration',
    defaultValue: defaultAnimationDuration,
    affectsPaint: true,
  );

  /// The size the popup has at the beginning of the animation.
  ///
  /// The popup grows from this size to its full size while it comes and it
  /// shrinks back to it while it goes. A size of one means that the popup does
  /// not change its size at all.
  static const double defaultAnimationScale = 1;

  /// The size the popup has at the beginning of the animation.
  static const animationScaleProperty = DuiProperty<PopupLayer, double>(
    name: 'animationScale',
    defaultValue: defaultAnimationScale,
    affectsPaint: true,
  );

  UIElement? _content;
  Rect _ownerArea = Rect.zero;
  Point _pointerPosition = const Point(0, 0);
  PopupPlacement _placement = PopupPlacement.below;
  bool _isOpen = false;
  Control? _focusBeforeOpen;
  final _closedListeners = <PopupClosedListener>[];
  ValueAnimation? _animation;
  double _progress = 1;
  bool _isClosing = false;
  Transform? _contentTransform;
  Point? _contentTransformOrigin;

  /// The content of the popup, if a popup is open.
  UIElement? get content => _content;

  /// Whether a popup is open.
  bool get isOpen => _isOpen;

  /// The area the popup was opened for, in the coordinates of the window.
  Rect get ownerArea => _ownerArea;

  /// The placement of the popup.
  PopupPlacement get placement => _placement;

  /// The rectangle the popup occupies.
  Rect get popupRect => _content?.bounds ?? Rect.zero;

  /// The size of the arrow of the popup.
  ///
  /// The arrow stands between the owner of the popup and the popup itself, so
  /// the popup is placed that much farther from its owner. A size of zero means
  /// that the popup has no arrow.
  double get arrowSize => getValue(arrowSizeProperty);
  set arrowSize(double value) {
    if (arrowSize == value) return;
    setValue(arrowSizeProperty, value);
    invalidateMeasure();
  }

  /// The color of the arrow of the popup.
  ///
  /// The color is the fill of the arrow. The content of the popup may hold a
  /// surface of its own, and then the arrow takes the color of that surface.
  Color get arrowColor => getValue(arrowColorProperty);
  set arrowColor(Color value) => setValue(arrowColorProperty, value);

  /// The color of the frame of the arrow of the popup.
  Color get arrowBorderColor => getValue(arrowBorderColorProperty);
  set arrowBorderColor(Color value) =>
      setValue(arrowBorderColorProperty, value);

  /// The time the popup takes to come and to go.
  ///
  /// The popup fades in when it opens and fades out when it closes, the way
  /// the popover of Blueprint does it. A time of zero means that the popup
  /// comes and goes at once.
  Duration get animationDuration => getValue(animationDurationProperty);
  set animationDuration(Duration value) =>
      setValue(animationDurationProperty, value);

  /// The size the popup has at the beginning of the animation.
  ///
  /// The popup grows from this size to its full size while it comes and it
  /// shrinks back to it while it goes, the way the popover of Blueprint does
  /// it. A size of one means that the popup does not change its size at all.
  double get animationScale => getValue(animationScaleProperty);
  set animationScale(double value) {
    if (animationScale == value) return;
    setValue(animationScaleProperty, value);
    _applyTransform();
  }

  /// The size of the popup that stands right now.
  ///
  /// The value is the size of the beginning of the animation while the popup
  /// comes and one while it stands.
  double get scale {
    final start = animationScale;
    if (start == 1) return 1;
    return start + (1 - start) * _progress;
  }

  /// The share of the animation that is over.
  ///
  /// The value is zero while the popup comes and one while it stands.
  double get animationProgress => _progress;

  /// The points of the arrow of the popup.
  ///
  /// The three points are the tip of the arrow and the ends of its base. The
  /// list is empty when the popup has no arrow or when it stands at the
  /// pointer, because there is nothing to point at then.
  ///
  /// The points are the points of the arrow as it is drawn: while the popup
  /// grows, the arrow grows with it.
  List<Point> get arrowPoints {
    final points = _arrowPointsInLayout;
    final factor = scale;
    if (factor == 1) return points;
    final anchor = _anchorPoint;
    return [
      for (final point in points)
        Point(
          anchor.x + (point.x - anchor.x) * factor,
          anchor.y + (point.y - anchor.y) * factor,
        ),
    ];
  }

  /// The points of the arrow of the popup in the place it takes in the layout.
  List<Point> get _arrowPointsInLayout {
    final size = arrowSize;
    final content = _content;
    if (size <= 0 || content == null) return const [];
    final owner = _ownerArea;
    if (owner.width <= 0 || owner.height <= 0) return const [];
    final rect = content.bounds;
    const tolerance = 0.5;
    if ((rect.top - owner.bottom - size).abs() <= tolerance) {
      // The popup stands below its owner, so the arrow points up.
      final x = _arrowX(owner, rect, size);
      return [
        Point(x, owner.bottom),
        Point(x - size, rect.top),
        Point(x + size, rect.top),
      ];
    }
    if ((owner.top - rect.bottom - size).abs() <= tolerance) {
      // The popup stands above its owner, so the arrow points down.
      final x = _arrowX(owner, rect, size);
      return [
        Point(x, owner.top),
        Point(x - size, rect.bottom),
        Point(x + size, rect.bottom),
      ];
    }
    if ((rect.left - owner.right - size).abs() <= tolerance) {
      // The popup stands at the right of its owner, so the arrow points left.
      final y = _arrowY(owner, rect, size);
      return [
        Point(owner.right, y),
        Point(rect.left, y - size),
        Point(rect.left, y + size),
      ];
    }
    if ((owner.left - rect.right - size).abs() <= tolerance) {
      // The popup stands at the left of its owner, so the arrow points right.
      final y = _arrowY(owner, rect, size);
      return [
        Point(owner.left, y),
        Point(rect.right, y - size),
        Point(rect.right, y + size),
      ];
    }
    return const [];
  }

  /// The point the popup grows from.
  ///
  /// The popup grows from the place where it meets its owner: the tip of the
  /// arrow, or the middle of the edge of the owner when the popup has no
  /// arrow.
  Point get _anchorPoint {
    final points = _arrowPointsInLayout;
    if (points.length == 3) return points[0];
    final owner = _ownerArea;
    final middleX = owner.left + owner.width / 2;
    final middleY = owner.top + owner.height / 2;
    switch (_placement) {
      case PopupPlacement.below:
        return Point(middleX, owner.bottom);
      case PopupPlacement.above:
        return Point(middleX, owner.top);
      case PopupPlacement.right:
        return Point(owner.right, middleY);
      case PopupPlacement.left:
        return Point(owner.left, middleY);
      case PopupPlacement.atPointer:
        return _pointerPosition;
      case PopupPlacement.atOwner:
        return Point(owner.left, owner.top);
    }
  }

  /// The place the content of the popup takes on the screen.
  ///
  /// While the popup grows, its drawing is smaller than the place it takes in
  /// the layout, and it may even reach out of it. The pointer looks at the
  /// place the popup is seen at.
  Rect get _visualBounds {
    final content = _content;
    if (content == null) return Rect.zero;
    final rect = content.bounds;
    final factor = scale;
    if (factor == 1) return rect;
    final anchor = _anchorPoint;
    return Rect.fromLTWH(
      anchor.x + (rect.left - anchor.x) * factor,
      anchor.y + (rect.top - anchor.y) * factor,
      rect.width * factor,
      rect.height * factor,
    );
  }

  /// Gives the content of the popup the size that the animation asks for.
  ///
  /// The change of the drawing does not move the content in the layout: the
  /// popup stands where it stands, and only its drawing grows and shrinks.
  /// The change of the drawing that the program gave to the content stays and
  /// the size of the animation is multiplied into it.
  void _applyTransform() {
    final content = _content;
    if (content == null) return;
    final factor = scale;
    final own = _contentTransform;
    if (factor == 1) {
      // The popup stands at its full size, and the change of the drawing of
      // the program is the only one that is left.
      content.renderTransform = own;
      content.renderTransformOrigin = _contentTransformOrigin;
      return;
    }
    content.renderTransform = Transform(
      offsetX: own?.offsetX ?? 0,
      offsetY: own?.offsetY ?? 0,
      scaleX: (own?.scaleX ?? 1) * factor,
      scaleY: (own?.scaleY ?? 1) * factor,
      rotation: own?.rotation ?? 0,
    );
    content.renderTransformOrigin = _anchorPoint;
  }

  /// The place of the arrow on the upper edge of the popup.
  ///
  /// The arrow points at the owner of the popup, so it stands at the middle of
  /// the part of the owner that the popup covers: the owner is often wider
  /// than the popup, and then the arrow stands at the middle of the popup.
  double _arrowX(Rect owner, Rect popup, double size) {
    final center = _middleOfOverlap(
      owner.left,
      owner.right,
      popup.left,
      popup.right,
    );
    final left = popup.left + size;
    final right = popup.right - size;
    if (center < left) return left;
    if (center > right) return right;
    return center;
  }

  /// The place of the arrow on the side edge of the popup.
  double _arrowY(Rect owner, Rect popup, double size) {
    final center = _middleOfOverlap(
      owner.top,
      owner.bottom,
      popup.top,
      popup.bottom,
    );
    final top = popup.top + size;
    final bottom = popup.bottom - size;
    if (center < top) return top;
    if (center > bottom) return bottom;
    return center;
  }

  /// The middle of the part of the owner that the popup covers.
  ///
  /// The owner and the popup lie one over another, and the arrow points at
  /// the middle of the part of the owner that lies under the popup.
  double _middleOfOverlap(
    double ownerStart,
    double ownerEnd,
    double popupStart,
    double popupEnd,
  ) {
    final start = math.max(ownerStart, popupStart);
    final end = math.min(ownerEnd, popupEnd);
    if (end <= start) return (ownerStart + ownerEnd) / 2;
    return (start + end) / 2;
  }

  /// Opens the popup with [content].
  ///
  /// The [ownerArea] is the area of the window the popup belongs to, in the
  /// coordinates of the window. The [pointerPosition] is used by the
  /// [PopupPlacement.atPointer] placement. The content is not disposed when
  /// the popup closes, so it can be opened again.
  void open(
    UIElement content, {
    Rect ownerArea = Rect.zero,
    Point? pointerPosition,
    PopupPlacement placement = PopupPlacement.below,
  }) {
    final wasOpen = _isOpen && identical(_content, content);
    var resumes = false;
    if (identical(_content, content)) {
      // The content stands already in the layer, so it goes out of it first.
      // The popup may be on its way out, and then it comes back.
      resumes = _isClosing;
      _isClosing = false;
      _animation?.stop();
      _content = null;
      // The content takes the change of the drawing of the program back, so
      // the animation that starts again does not multiply its size into the
      // size of the animation that was interrupted.
      content.renderTransform = _contentTransform;
      content.renderTransformOrigin = _contentTransformOrigin;
      content
        ..attachToParent(null)
        ..mountTo(null);
    }
    if (content.logicalParent != null) {
      throw StateError('The popup content already belongs to another parent.');
    }
    _content?.attachToParent(null);
    _content?.mountTo(null);
    _ownerArea = ownerArea;
    _pointerPosition = pointerPosition ?? const Point(0, 0);
    _placement = placement;
    _isOpen = true;
    _isClosing = false;
    _content = content;
    // The change of the drawing of the content belongs to the program, and the
    // animation multiplies its size into it.
    _contentTransform = content.renderTransform;
    _contentTransformOrigin = content.renderTransformOrigin;
    content
      ..attachToParent(this)
      ..mountTo(window);
    isVisible = true;
    invalidateMeasure();
    _focusBeforeOpen = window?.focusedElement;
    focus();
    // The popup comes with an animation, unless it stood already.
    if (wasOpen) return;
    _runAnimation(to: 1, from: resumes ? _progress : 0);
  }

  /// Closes the popup and detaches its content.
  ///
  /// The popup fades out before it goes: the content stays in the layer until
  /// the run of the animation is over, but the popup is closed at once, so the
  /// program does not wait for it.
  void close() {
    if (!_isOpen) return;
    _isOpen = false;
    final previous = _focusBeforeOpen;
    _focusBeforeOpen = null;
    if (previous != null && previous.isMounted) previous.focus();
    for (final listener in List<PopupClosedListener>.of(_closedListeners)) {
      listener();
    }
    _isClosing = true;
    if (animationDuration <= Duration.zero || _progress <= 0) {
      _finishClose();
      return;
    }
    _runAnimation(to: 0);
  }

  /// The popup is gone: the content leaves the layer.
  void _finishClose() {
    _isClosing = false;
    _animation?.stop();
    final content = _content;
    _content = null;
    if (content != null) {
      // The content takes the change of the drawing of the program back.
      content.renderTransform = _contentTransform;
      content.renderTransformOrigin = _contentTransformOrigin;
    }
    _contentTransform = null;
    _contentTransformOrigin = null;
    content
      ?..attachToParent(null)
      ..mountTo(null);
    isVisible = false;
    invalidateMeasure();
  }

  /// Runs the animation of the popup.
  void _runAnimation({required double to, double? from}) {
    final duration = animationDuration;
    if (duration <= Duration.zero) {
      _setProgress(to);
      return;
    }
    final animation = _animation ??= ValueAnimation(
      duration: duration,
      easing: easeOutCubic,
      onChanged: _setProgress,
    );
    animation.duration = duration;
    // The popup takes the share of the run at once, so it does not stand in
    // full for a frame before the animation moves it. The share may be the
    // same as the one the popup had, and then the size of the popup still
    // takes the size of the animation.
    if (from != null) {
      _progress = from;
      _applyTransform();
    }
    animation.animateTo(to, from: from);
  }

  /// The animation moved the popup.
  void _setProgress(double value) {
    if (_progress == value) {
      if (_isClosing && value <= 0) _finishClose();
      return;
    }
    _progress = value;
    _applyTransform();
    // The frame paints the region of the content of the popup, and the window
    // adds the region of the layer to every frame while the layer is open. The
    // layer itself stands over the whole window, so a damage of the layer
    // would ask for a frame of the whole window in every step of the
    // animation.
    final content = _content;
    if (content != null) {
      content.invalidatePaint();
    } else {
      invalidatePaint();
    }
    if (_isClosing && value <= 0) _finishClose();
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (!identical(property, animationDurationProperty)) return;
    if (newValue is Duration) _animation?.duration = newValue;
  }

  /// Adds a listener that hears about the closing of the popup.
  ///
  /// A control that opened the popup learns from the listener that the popup
  /// is closed, no matter what closed it: a click outside, the Escape key or
  /// the control itself.
  void addClosedListener(PopupClosedListener listener) {
    _closedListeners.add(listener);
  }

  /// Removes a listener that hears about the closing of the popup.
  void removeClosedListener(PopupClosedListener listener) {
    _closedListeners.remove(listener);
  }

  @override
  bool get isFocusable => true;

  @override
  Iterable<UIElement> get logicalChildren =>
      _content == null ? const [] : [_content!];

  @override
  Size measureCore(Size availableSize) {
    final content = _content;
    if (content == null) return Size.zero;
    return content.measure(availableSize);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final content = _content;
    if (content == null) return;
    content.arrange(_popupArea(content.desiredSize));
    // The place of the popup is known now, so the size of the animation can
    // grow the popup from the point where it meets its owner.
    _applyTransform();
  }

  Rect _popupArea(Size size) {
    final width = size.width;
    final height = size.height;
    // The arrow stands between the owner and the popup, so the popup is placed
    // that much farther from its owner.
    final space = _arrowSpace;
    switch (_placement) {
      case PopupPlacement.below:
        final below = _ownerArea.bottom + space;
        final fitsBelow = below + height <= bounds.bottom;
        return Rect.fromLTWH(
          _ownerArea.left,
          fitsBelow ? below : _ownerArea.top - height - space,
          width,
          height,
        );
      case PopupPlacement.above:
        return Rect.fromLTWH(
          _ownerArea.left,
          _ownerArea.top - height - space,
          width,
          height,
        );
      case PopupPlacement.right:
        return Rect.fromLTWH(
          _ownerArea.right + space,
          _ownerArea.top,
          width,
          height,
        );
      case PopupPlacement.left:
        return Rect.fromLTWH(
          _ownerArea.left - width - space,
          _ownerArea.top,
          width,
          height,
        );
      case PopupPlacement.atPointer:
        return Rect.fromLTWH(
          _pointerPosition.x,
          _pointerPosition.y,
          width,
          height,
        );
      case PopupPlacement.atOwner:
        return Rect.fromLTWH(_ownerArea.left, _ownerArea.top, width, height);
    }
  }

  /// The room the arrow of the popup takes.
  ///
  /// The popup at the pointer has no owner to point at, so the arrow of it
  /// takes no room.
  double get _arrowSpace {
    if (arrowSize <= 0) return 0;
    switch (_placement) {
      case PopupPlacement.below:
      case PopupPlacement.above:
      case PopupPlacement.right:
      case PopupPlacement.left:
        return arrowSize;
      case PopupPlacement.atPointer:
      case PopupPlacement.atOwner:
        return 0;
    }
  }

  @override
  void renderCore(DrawingContext context) {
    final content = _content;
    if (content == null) return;
    context.pushClipRect(bounds);
    try {
      final progress = _progress;
      if (progress < 1) context.pushOpacity(progress);
      try {
        // The content of the popup draws its surface, and the arrow stands on
        // top of it: the fill of the arrow hides the place where the frame of
        // the popup crosses the arrow, and the frame of the arrow goes on into
        // the slants of it, so the arrow looks like a part of the popup.
        content.render(context);
        _drawArrow(context);
      } finally {
        if (progress < 1) context.popOpacity();
      }
    } finally {
      context.popClip();
    }
  }

  /// Draws the arrow of the popup.
  ///
  /// The arrow is a triangle with the slants of forty-five degrees. Its fill
  /// is the color of the surface of the content of the popup, and its frame is
  /// the color of the frame of that surface. The arrow is drawn twice: the
  /// outline of it holds the frame of the arrow, and the fill of it stands
  /// inside the outline, so the frame of the arrow is the band between them.
  /// The frame of the popup goes on into the slants of the arrow, so the arrow
  /// looks like a part of the popup and not like a piece that hangs on it.
  void _drawArrow(DrawingContext context) {
    final points = _arrowPointsInLayout;
    if (points.length != 3) return;
    final factor = scale;
    if (factor == 1) {
      _drawArrowShape(context, points);
      return;
    }
    // The arrow is a part of the popup, so it grows and shrinks with it.
    context.pushTransform(
      Transform(scaleX: factor, scaleY: factor),
      origin: _anchorPoint,
    );
    try {
      _drawArrowShape(context, points);
    } finally {
      context.popTransform();
    }
  }

  /// Draws the shape of the arrow of the popup.
  void _drawArrowShape(DrawingContext context, List<Point> points) {
    var fill = arrowColor;
    var border = arrowBorderColor;
    var width = 1.0;
    final content = _content;
    if (content != null && content is PopupSurface) {
      final surface = content as PopupSurface;
      fill = surface.surfaceColor;
      border = surface.surfaceBorderColor;
      width = surface.surfaceBorderWidth;
    }
    final tip = points[0];
    final middle = Point(
      (points[1].x + points[2].x) / 2,
      (points[1].y + points[2].y) / 2,
    );
    // The direction from the tip into the popup and the direction along the
    // edge of the popup, where the base of the arrow stands.
    final into = _unitVector(middle.x - tip.x, middle.y - tip.y);
    final along = _unitVector(
      points[2].x - points[1].x,
      points[2].y - points[1].y,
    );
    if (into == null || along == null) return;
    final size = _distanceBetween(points[1], points[2]) / 2;
    final half = width / 2;
    // The outline of the arrow stands on the edge of the popup: its base is
    // half of the frame of the popup below the edge, so the frame of the popup
    // and the frame of the arrow are one frame.
    context.drawPath(
      _arrowPath(
        tip,
        _shift(middle, into, half, along, -(size + half)),
        _shift(middle, into, half, along, size + half),
      ),
      Paint(border),
    );
    if (width <= 0) return;
    // The fill of the arrow stands inside the outline, so the frame of the
    // arrow is the band between them. The slants of the fill run parallel to
    // the slants of the outline, and the distance between them is the width
    // of the frame.
    final inset = math.max(0.0, size + half - width * math.sqrt2);
    context.drawPath(
      _arrowPath(
        _shift(tip, into, width * math.sqrt2, along, 0),
        _shift(middle, into, half, along, -inset),
        _shift(middle, into, half, along, inset),
      ),
      Paint(fill),
    );
  }

  /// The path of the triangle of the arrow.
  Path _arrowPath(Point tip, Point left, Point right) => Path()
    ..moveTo(tip)
    ..lineTo(left)
    ..lineTo(right)
    ..close();

  /// The unit vector of a direction.
  Point? _unitVector(double x, double y) {
    final length = math.sqrt(x * x + y * y);
    if (length <= 0) return null;
    return Point(x / length, y / length);
  }

  /// The distance between two points.
  double _distanceBetween(Point first, Point second) {
    final dx = second.x - first.x;
    final dy = second.y - first.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// The point that stands from the point in two directions.
  ///
  /// The point moves [depth] along the direction [into] the popup and
  /// [across] along the direction [side] of the edge of the popup.
  Point _shift(
    Point point,
    Point into,
    double depth,
    Point side,
    double across,
  ) => Point(
    point.x + into.x * depth + side.x * across,
    point.y + into.y * depth + side.y * across,
  );

  @override
  UIElement? hitTestCore(Point position) {
    final content = _content;
    if (content == null || _isClosing) return null;
    if (_visualBounds.contains(position)) return content.hitTest(position);
    // The arrow is a part of the popup, so a click on it does not close it.
    if (_isInArrow(position)) return content;
    return null;
  }

  /// Whether the position stands on the arrow of the popup.
  bool _isInArrow(Point position) {
    final points = arrowPoints;
    if (points.length != 3) return false;
    return _isInTriangle(position, points[0], points[1], points[2]);
  }

  /// Whether the point stands inside of the triangle.
  bool _isInTriangle(Point point, Point first, Point second, Point third) {
    double sign(Point a, Point b) =>
        (point.x - b.x) * (a.y - b.y) - (a.x - b.x) * (point.y - b.y);
    final firstSign = sign(first, second);
    final secondSign = sign(second, third);
    final thirdSign = sign(third, first);
    final hasNegative = firstSign < 0 || secondSign < 0 || thirdSign < 0;
    final hasPositive = firstSign > 0 || secondSign > 0 || thirdSign > 0;
    return !(hasNegative && hasPositive);
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!_isOpen) return;
    if (args.key == 'escape') {
      close();
      args.handled = true;
    }
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!_isOpen) return;
    // A click outside of the popup closes it, and the click does not reach
    // the content under the popup. The arrow is a part of the popup, so a
    // click on it keeps the popup open.
    //
    // The place of the click is the place of the element that took it, and the
    // content of the popup is drawn through the change of the drawing of the
    // animation, so the place cannot be compared with the place of the popup.
    // The element that took the click tells whether the click stands on the
    // popup.
    if (_standsOnPopup(args.originalSource)) return;
    close();
    args.handled = true;
  }

  /// Whether the element that took the click stands on the popup.
  ///
  /// The content of the popup and everything in it belong to the popup, and so
  /// does the arrow: the layer takes the arrow for its own.
  bool _standsOnPopup(Object? source) {
    final content = _content;
    if (content == null) return false;
    var element = source is UIElement ? source : null;
    while (element != null) {
      if (identical(element, content)) return true;
      element = element.logicalParent;
    }
    return false;
  }
}
