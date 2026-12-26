import 'dart:math' as math;

import 'control_look.dart';
import 'control_template.dart';
import 'controllers/drag_controller.dart';
import 'drawing.dart';
import 'events.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'observable.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'ui_element.dart';

/// A control that picks a number from a range.
///
/// The slider owns a track and a thumb. The thumb can be dragged, and a click
/// on the track moves it to the clicked place. The keyboard moves the thumb as
/// well: the arrows move it by a step, the page keys by a bigger one, and
/// Home and End take it to the ends of the range.
///
/// The value of the slider is a property, so it can be bound to a model: a
/// two-way binding keeps the value of the control and the value of the model
/// equal.
///
/// The template owns the look of the control: it draws the track and the thumb
/// in its own way and reacts to the value of the control.
final class Slider extends TemplatedControl with ControlLookMixin<Slider> {
  Slider({
    double minimum = 0,
    double maximum = 100,
    double value = 0,
    double step = 0,
    Orientation orientation = Orientation.horizontal,
    void Function(double value)? onChanged,
  }) : super(templateProperty: templateProperty) {
    setValue(minimumProperty, minimum);
    setValue(maximumProperty, maximum);
    setValue(stepProperty, step);
    setValue(orientationProperty, orientation);
    setValue(valueProperty, _clamp(_snap(value)));
    if (onChanged != null) addChangedHandler(onChanged);
    addPropertyListener(_propertyChanged);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
    _drag = DragController()..addDragListener(_dragged);
    addController(_drag);
  }

  /// The look of the thumb of the slider.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<Slider, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<Slider, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The size of the thumb of the slider.
  static const double thumbSize = 18;

  /// The thickness of the track of the slider.
  static const double trackThickness = 4;

  /// The room the focus ring takes around the thumb.
  static const double focusRingPadding = 3;

  /// The color of the track of a slider that cannot be used.
  static const Color disabledTrackColor = Color(0xFFE0E0E0);

  /// The color of the filled part of the track of a slider that cannot be
  /// used.
  static const Color disabledAccentColor = Color(0xFFC8C8C8);

  /// The color of the thumb of a slider that cannot be used.
  static const Color disabledThumbColor = Color(0xFFBDBDBD);

  /// The color of the empty part of the track.
  static const defaultTrackColor = StateValue<Color>(
    normal: Color(0xFFC4C4C4),
    disabled: disabledTrackColor,
  );

  /// The color of the filled part of the track.
  static const defaultAccentColor = StateValue<Color>(
    normal: Color(0xFF3584E4),
    disabled: disabledAccentColor,
  );

  /// The color of the thumb.
  static const defaultThumbColor = StateValue<Color>(
    normal: Color(0xFFFFFFFF),
    disabled: disabledThumbColor,
  );

  static const templateProperty = DuiProperty<Slider, ControlTemplate<Slider>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the empty part of the track.
  static const trackColorProperty = DuiProperty<Slider, StateValue<Color>>(
    name: 'trackColor',
    defaultValue: defaultTrackColor,
    affectsPaint: true,
  );

  /// The color of the filled part of the track.
  static const accentColorProperty = DuiProperty<Slider, StateValue<Color>>(
    name: 'accentColor',
    defaultValue: defaultAccentColor,
    affectsPaint: true,
  );

  /// The color of the thumb.
  static const thumbColorProperty = DuiProperty<Slider, StateValue<Color>>(
    name: 'thumbColor',
    defaultValue: defaultThumbColor,
    affectsPaint: true,
  );

  /// The color of the line around the thumb.
  ///
  /// The value holds the color in every state of the slider. A white thumb on
  /// a white surface keeps its shape with this line, and a theme that needs no
  /// line leaves the width at zero.
  static const thumbBorderColorProperty =
      DuiProperty<Slider, StateValue<Color>>(
        name: 'thumbBorderColor',
        defaultValue: StateValue.constant(Color.transparent),
        affectsPaint: true,
      );

  /// The width of the line around the thumb.
  static const thumbBorderWidthProperty = DuiProperty<Slider, double>(
    name: 'thumbBorderWidth',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The smallest value of the slider.
  static const minimumProperty = DuiProperty<Slider, double>(
    name: 'minimum',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// The largest value of the slider.
  static const maximumProperty = DuiProperty<Slider, double>(
    name: 'maximum',
    defaultValue: 100,
    affectsPaint: true,
  );

  /// The current value of the slider.
  static const valueProperty = DuiProperty<Slider, double>(
    name: 'value',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// The step of the values of the slider.
  ///
  /// Zero means that the slider takes every value of its range.
  static const stepProperty = DuiProperty<Slider, double>(
    name: 'step',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// The direction of the slider.
  static const orientationProperty = DuiProperty<Slider, Orientation>(
    name: 'orientation',
    defaultValue: Orientation.horizontal,
    affectsMeasure: true,
    affectsPaint: true,
  );

  final _changedHandlers = <void Function(double value)>[];
  late final DragController _drag;

  /// The template of the slider.
  ///
  /// The template owns the look of the control: it draws the track and the
  /// thumb and reacts to the value of the control.
  @override
  ControlTemplate<Slider>? get template =>
      super.template as ControlTemplate<Slider>?;

  /// The smallest value of the slider.
  double get minimum => getValue<double>(minimumProperty);
  set minimum(double value) => setValue(minimumProperty, value);

  /// The largest value of the slider.
  double get maximum => getValue<double>(maximumProperty);
  set maximum(double value) => setValue(maximumProperty, value);

  /// The current value of the slider.
  ///
  /// The value stays inside the range of the slider and sits on the step of
  /// the slider, when the slider has one.
  double get value => getValue<double>(valueProperty);
  set value(double value) => setValue(valueProperty, _clamp(_snap(value)));

  /// The step of the values of the slider.
  ///
  /// Zero means that the slider takes every value of its range.
  double get step => getValue<double>(stepProperty);
  set step(double value) => setValue(stepProperty, value);

  /// The direction of the slider.
  Orientation get orientation => getValue<Orientation>(orientationProperty);
  set orientation(Orientation value) => setValue(orientationProperty, value);

  /// The color of the empty part of the track.
  ///
  /// The value holds the color of the track in every state of the slider.
  StateValue<Color> get trackColor => getValue(trackColorProperty);
  set trackColor(StateValue<Color> value) =>
      setValue(trackColorProperty, value);

  /// The color of the filled part of the track.
  ///
  /// The value holds the color of the filled part in every state of the
  /// slider.
  StateValue<Color> get accentColor => getValue(accentColorProperty);
  set accentColor(StateValue<Color> value) =>
      setValue(accentColorProperty, value);

  /// The color of the thumb.
  ///
  /// The value holds the color of the thumb in every state of the slider.
  StateValue<Color> get thumbColor => getValue(thumbColorProperty);
  set thumbColor(StateValue<Color> value) =>
      setValue(thumbColorProperty, value);

  /// The color of the line around the thumb.
  StateValue<Color> get thumbBorderColor => getValue(thumbBorderColorProperty);
  set thumbBorderColor(StateValue<Color> value) =>
      setValue(thumbBorderColorProperty, value);

  /// The width of the line around the thumb.
  double get thumbBorderWidth => getValue(thumbBorderWidthProperty);
  set thumbBorderWidth(double value) =>
      setValue(thumbBorderWidthProperty, value);

  /// The color of the track that fits the state of the slider right now.
  Color get resolvedTrackColor =>
      trackColor.resolve(state) ??
      defaultTrackColor.resolve(state) ??
      const Color(0xFFC4C4C4);

  /// The color of the filled part that fits the state of the slider right now.
  Color get resolvedAccentColor =>
      accentColor.resolve(state) ??
      defaultAccentColor.resolve(state) ??
      const Color(0xFF3584E4);

  /// The color of the thumb that fits the state of the slider right now.
  Color get resolvedThumbColor =>
      thumbColor.resolve(state) ??
      defaultThumbColor.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The color of the line around the thumb that fits the state of the slider
  /// right now.
  Color get resolvedThumbBorderColor =>
      thumbBorderColor.resolve(state) ?? Color.transparent;

  /// The length of the range of the slider.
  double get range => math.max(0.0, maximum - minimum);

  /// The share of the range the value of the slider stands at.
  double get ratio {
    final span = range;
    if (span <= 0) return 0;
    return ((value - minimum) / span).clamp(0.0, 1.0);
  }

  /// Adds a handler that is called when the value of the control changes.
  void addChangedHandler(void Function(double value) handler) =>
      _changedHandlers.add(handler);

  /// Removes a handler that is called when the value of the control changes.
  void removeChangedHandler(void Function(double value) handler) =>
      _changedHandlers.remove(handler);

  /// The length of the track along the axis of the slider.
  double get trackLength =>
      orientation == Orientation.vertical ? bounds.height : bounds.width;

  /// The rectangle of the track of the slider.
  Rect get trackRect {
    final thickness = math.min(
      trackThickness,
      math.min(bounds.width, bounds.height),
    );
    if (orientation == Orientation.vertical) {
      return Rect.fromLTWH(
        bounds.left + (bounds.width - thickness) / 2,
        bounds.top,
        thickness,
        bounds.height,
      );
    }
    return Rect.fromLTWH(
      bounds.left,
      bounds.top + (bounds.height - thickness) / 2,
      bounds.width,
      thickness,
    );
  }

  /// The rectangle of the thumb of the slider.
  ///
  /// The thumb stands at the start of the track at the smallest value and at
  /// its end at the largest one. In a tree that runs from right to left the
  /// ends of the track change places.
  Rect get thumbRect {
    final size = math.min(thumbSize, math.min(bounds.width, bounds.height));
    final travel = math.max(0.0, trackLength - size);
    final offset = travel * ratio;
    if (orientation == Orientation.vertical) {
      return Rect.fromLTWH(
        bounds.left + (bounds.width - size) / 2,
        bounds.top + offset,
        size,
        size,
      );
    }
    final left = isRightToLeft
        ? bounds.right - size - offset
        : bounds.left + offset;
    return Rect.fromLTWH(
      left,
      bounds.top + (bounds.height - size) / 2,
      size,
      size,
    );
  }

  /// The rectangle of the filled part of the track.
  Rect get filledTrackRect {
    final track = trackRect;
    final thumb = thumbRect;
    final center = orientation == Orientation.vertical
        ? thumb.top + thumb.height / 2
        : thumb.left + thumb.width / 2;
    if (orientation == Orientation.vertical) {
      return Rect.fromLTWH(
        track.left,
        track.top,
        track.width,
        math.max(0.0, center - track.top),
      );
    }
    if (isRightToLeft) {
      return Rect.fromLTWH(
        center,
        track.top,
        math.max(0.0, track.right - center),
        track.height,
      );
    }
    return Rect.fromLTWH(
      track.left,
      track.top,
      math.max(0.0, center - track.left),
      track.height,
    );
  }

  /// The ring of the focus stands around the thumb of the control.
  @override
  Rect get focusRingBounds {
    final thumb = thumbRect;
    return Rect.fromLTWH(
      thumb.left - focusRingPadding,
      thumb.top - focusRingPadding,
      thumb.width + 2 * focusRingPadding,
      thumb.height + 2 * focusRingPadding,
    );
  }

  @override
  bool get handlesPointerPress => true;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.slider;

  /// The ring of the focus of a slider is round, like its thumb.
  @override
  FocusRingShape get defaultFocusRingShape => FocusRingShape.ellipse;

  @override
  String get semanticsValue => _formatValue(value);

  @override
  Size measureContentCore(Size availableSize) {
    final size = thumbSize;
    if (orientation == Orientation.vertical) {
      final length = availableSize.height.isFinite
          ? availableSize.height
          : thumbSize;
      return Size(size, length);
    }
    final length = availableSize.width.isFinite
        ? availableSize.width
        : thumbSize;
    return Size(length, size);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final track = trackRect;
    final radius = track.height / 2;
    context.drawRoundedRect(track, radius, radius, Paint(resolvedTrackColor));

    final filled = filledTrackRect;
    if (filled.width > 0 && filled.height > 0) {
      context.drawRoundedRect(
        filled,
        radius,
        radius,
        Paint(resolvedAccentColor),
      );
    }

    final thumb = thumbRect;
    paintControlBall(
      context,
      thumb,
      resolvedLook,
      resolvedThumbColor,
      shadow: _thumbShadow,
      borderColor: resolvedThumbBorderColor,
      borderWidth: thumbBorderWidth,
    );
  }

  /// The shadow under the thumb of the slider.
  Shadow get _thumbShadow => Shadow(
    const Color(0x40000000),
    blurRadius: isPressed ? 4 : 2,
    offsetY: isPressed ? 2 : 1,
  );

  /// The thumb stands at the edge of the track, so its shadow may fall
  /// outside of the bounds of the slider.
  @override
  double get paintReach {
    final own = super.paintReach;
    final reach = shadowReach(_thumbShadow);
    return reach > own ? reach : own;
  }

  @override
  UIElement? hitTestContentCore(Point position) => null;

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    focus();
    // The thumb keeps its place when it is grabbed, and a click on the track
    // moves it to the clicked place.
    if (!thumbRect.contains(args.position)) {
      _setValue(_valueAt(args.position));
    }
    args.handled = true;
  }

  /// Moves the thumb of the slider with the pointer.
  void _dragged(DragEventArgs args) {
    if (args.phase != DragPhase.update) return;
    _setValue(_valueAt(args.position));
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled) return;
    if (handleKey(args)) args.handled = true;
  }

  /// Handles the keys that move the thumb of the control.
  ///
  /// The control that handles a key returns true.
  bool handleKey(KeyEventArgs args) {
    if (args.primaryShortcutPressed) return false;
    // The keys move the value the way it moves in a tree from left to right.
    final horizontal = isRightToLeft ? -1.0 : 1.0;
    final line = _lineStep;
    final page = _pageStep;
    final handled = switch (args.key) {
      'left' when orientation == Orientation.horizontal => _moveBy(
        -horizontal * line,
      ),
      'right' when orientation == Orientation.horizontal => _moveBy(
        horizontal * line,
      ),
      'up' when orientation == Orientation.vertical => _moveBy(-line),
      'down' when orientation == Orientation.vertical => _moveBy(line),
      'pageup' => _moveBy(-page),
      'pagedown' => _moveBy(page),
      'home' => _moveTo(minimum),
      'end' => _moveTo(maximum),
      _ => false,
    };
    return handled;
  }

  /// The step the arrow keys move the value by.
  double get _lineStep {
    final own = step;
    if (own > 0) return own;
    return range / 100;
  }

  /// The step the page keys move the value by.
  double get _pageStep {
    final own = step;
    if (own > 0) return own * 10;
    return range / 10;
  }

  bool _moveBy(double delta) {
    _setValue(value + delta);
    return true;
  }

  bool _moveTo(double target) {
    _setValue(target);
    return true;
  }

  /// The value that stands at the place of the pointer.
  double _valueAt(Point position) {
    final length = trackLength;
    final travel = math.max(0.0, length - thumbSize);
    if (travel <= 0) return minimum;
    final along = orientation == Orientation.vertical
        ? position.y - bounds.top
        : position.x - bounds.left;
    var share = (along - thumbSize / 2) / travel;
    if (orientation == Orientation.horizontal && isRightToLeft) {
      share = 1 - share;
    }
    share = share.clamp(0.0, 1.0);
    return minimum + share * range;
  }

  void _setValue(double next) {
    final snapped = _clamp(_snap(next));
    if (snapped == value) return;
    value = snapped;
  }

  /// The value inside the range of the slider.
  double _clamp(double next) {
    final low = minimum;
    final high = maximum;
    if (high < low) return low;
    return next.clamp(low, high).toDouble();
  }

  /// The value on the step of the slider.
  double _snap(double next) {
    final own = step;
    if (own <= 0) return next;
    final steps = ((next - minimum) / own).round();
    final snapped = minimum + steps * own;
    // The rounding of the step can leave a long tail of the fraction.
    return (snapped * 1000000000).round() / 1000000000;
  }

  void _propertyChanged(PropertyChangedEvent event) {
    if (identical(event.property, minimumProperty) ||
        identical(event.property, maximumProperty)) {
      // The ends of the range moved, so the value can leave the range.
      final snapped = _clamp(_snap(value));
      if (snapped != value) {
        value = snapped;
      }
      return;
    }
    if (!identical(event.property, valueProperty)) return;
    final current = event.newValue as double;
    final snapped = _clamp(_snap(current));
    if (snapped != current) {
      value = snapped;
      return;
    }
    for (final handler in List<void Function(double)>.of(_changedHandlers)) {
      handler(current);
    }
  }

  @override
  void onUnmounted() {
    _drag.cancel();
  }

  static String _formatValue(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }
}
