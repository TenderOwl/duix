import 'dart:math' as math;

import 'animation.dart';
import 'control_look.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'observable.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';

/// A control that shows how much of a task is done.
///
/// The bar owns a track and fills it as far as the value goes. A bar in the
/// indeterminate mode does not know how much is done: it shows a segment that
/// slides along the track until the task tells how far it is.
///
/// The value of the bar is a property, so it can be bound to a model: a
/// two-way binding keeps the value of the control and the value of the model
/// equal.
///
/// The template owns the look of the control: it draws the track and the
/// filled part in its own way and reacts to the value of the control.
final class ProgressBar extends TemplatedControl
    with ControlLookMixin<ProgressBar> {
  ProgressBar({
    double value = 0,
    bool isIndeterminate = false,
    Orientation orientation = Orientation.horizontal,
    Duration animationDuration = defaultAnimationDuration,
  }) : super(templateProperty: templateProperty) {
    setValue(valueProperty, value.clamp(0.0, 1.0).toDouble());
    setValue(isIndeterminateProperty, isIndeterminate);
    setValue(orientationProperty, orientation);
    _animation = ValueAnimation(
      duration: animationDuration,
      onChanged: _onPhase,
    );
    addPropertyListener(_propertyChanged);
    if (isIndeterminate) _startRun();
  }

  /// The look of the filled part of the indicator.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<ProgressBar, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<ProgressBar, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The time the segment of an indeterminate bar takes to cross the track.
  static const Duration defaultAnimationDuration = Duration(milliseconds: 1400);

  /// The thickness of the track of the bar.
  static const double trackThickness = 8;

  /// The smallest length of the segment of an indeterminate bar.
  static const double minimumSegmentLength = 40;

  /// The color of the track of a bar that cannot be used.
  static const Color disabledTrackColor = Color(0xFFECECEC);

  /// The color of the filled part of the track of a bar that cannot be used.
  static const Color disabledAccentColor = Color(0xFFC8C8C8);

  /// The color of the empty track.
  static const defaultTrackColor = StateValue<Color>(
    normal: Color(0xFFE0E0E0),
    disabled: disabledTrackColor,
  );

  /// The color of the filled part of the track.
  static const defaultAccentColor = StateValue<Color>(
    normal: Color(0xFF3584E4),
    disabled: disabledAccentColor,
  );

  /// The color of the empty track.
  static const trackColorProperty = DuiProperty<ProgressBar, StateValue<Color>>(
    name: 'trackColor',
    defaultValue: defaultTrackColor,
    affectsPaint: true,
  );

  /// The color of the filled part of the track.
  static const accentColorProperty =
      DuiProperty<ProgressBar, StateValue<Color>>(
        name: 'accentColor',
        defaultValue: defaultAccentColor,
        affectsPaint: true,
      );

  static const templateProperty =
      DuiProperty<ProgressBar, ControlTemplate<ProgressBar>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The share of the task that is done, from zero to one.
  static const valueProperty = DuiProperty<ProgressBar, double>(
    name: 'value',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// Whether the bar shows a task whose length is unknown.
  static const isIndeterminateProperty = DuiProperty<ProgressBar, bool>(
    name: 'isIndeterminate',
    defaultValue: false,
    affectsPaint: true,
  );

  /// The direction of the bar.
  static const orientationProperty = DuiProperty<ProgressBar, Orientation>(
    name: 'orientation',
    defaultValue: Orientation.horizontal,
    affectsMeasure: true,
    affectsPaint: true,
  );

  late final ValueAnimation _animation;
  double _phase = 0;

  /// The template of the bar.
  ///
  /// The template owns the look of the control: it draws the track and the
  /// filled part and reacts to the value of the control.
  @override
  ControlTemplate<ProgressBar>? get template =>
      super.template as ControlTemplate<ProgressBar>?;

  /// The share of the task that is done, from zero to one.
  double get value => getValue<double>(valueProperty);
  set value(double value) =>
      setValue(valueProperty, value.clamp(0.0, 1.0).toDouble());

  /// Whether the bar shows a task whose length is unknown.
  bool get isIndeterminate => getValue<bool>(isIndeterminateProperty);
  set isIndeterminate(bool value) => setValue(isIndeterminateProperty, value);

  /// The direction of the bar.
  Orientation get orientation => getValue<Orientation>(orientationProperty);
  set orientation(Orientation value) => setValue(orientationProperty, value);

  /// The color of the empty track.
  ///
  /// The value holds the color of the track in every state of the bar.
  StateValue<Color> get trackColor => getValue(trackColorProperty);
  set trackColor(StateValue<Color> value) =>
      setValue(trackColorProperty, value);

  /// The color of the filled part of the track.
  ///
  /// The value holds the color of the filled part in every state of the bar.
  StateValue<Color> get accentColor => getValue(accentColorProperty);
  set accentColor(StateValue<Color> value) =>
      setValue(accentColorProperty, value);

  /// The color of the track that fits the state of the bar right now.
  Color get resolvedTrackColor =>
      trackColor.resolve(state) ??
      defaultTrackColor.resolve(state) ??
      const Color(0xFFE0E0E0);

  /// The color of the filled part that fits the state of the bar right now.
  Color get resolvedAccentColor =>
      accentColor.resolve(state) ??
      defaultAccentColor.resolve(state) ??
      const Color(0xFF3584E4);

  /// The time the segment of an indeterminate bar takes to cross the track.
  Duration get animationDuration => _animation.duration;

  /// Whether the segment of an indeterminate bar is moving.
  bool get isAnimating => _animation.isRunning;

  /// The length of the track along the axis of the bar.
  double get trackLength =>
      orientation == Orientation.vertical ? bounds.height : bounds.width;

  /// The rectangle of the track of the bar.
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

  /// The rectangle of the filled part of the track.
  ///
  /// A horizontal bar fills from its start to the right, and a vertical one
  /// from the bottom up. In a tree that runs from right to left the start of
  /// a horizontal bar is its right edge.
  Rect get filledRect {
    final track = trackRect;
    if (orientation == Orientation.vertical) {
      final height = track.height * value;
      return Rect.fromLTWH(
        track.left,
        track.bottom - height,
        track.width,
        height,
      );
    }
    final width = track.width * value;
    if (isRightToLeft) {
      return Rect.fromLTWH(track.right - width, track.top, width, track.height);
    }
    return Rect.fromLTWH(track.left, track.top, width, track.height);
  }

  /// The rectangle of the sliding segment of an indeterminate bar.
  ///
  /// The segment slides along the track and starts its run again at the
  /// beginning of the track.
  Rect get segmentRect {
    final track = trackRect;
    final length = trackLength;
    final segment = math.min(_segmentLength(length), length);
    final way = math.max(0.0, length - segment);
    if (orientation == Orientation.vertical) {
      final offset = way * (1 - _phase);
      return Rect.fromLTWH(
        track.left,
        track.bottom - segment - offset,
        track.width,
        segment,
      );
    }
    final offset = way * (isRightToLeft ? 1 - _phase : _phase);
    final left = isRightToLeft
        ? track.right - segment - offset
        : track.left + offset;
    return Rect.fromLTWH(left, track.top, segment, track.height);
  }

  /// The length of the segment of an indeterminate bar.
  double _segmentLength(double length) =>
      math.min(length, math.max(minimumSegmentLength, length / 3));

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.progressBar;

  @override
  String get semanticsValue => '${(value * 100).round()}%';

  @override
  Size measureContentCore(Size availableSize) {
    if (orientation == Orientation.vertical) {
      final length = availableSize.height.isFinite
          ? availableSize.height
          : trackThickness;
      return Size(trackThickness, length);
    }
    final length = availableSize.width.isFinite
        ? availableSize.width
        : trackThickness;
    return Size(length, trackThickness);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final track = trackRect;
    final radius = track.height / 2;
    final look = resolvedLook;
    context.drawRoundedRect(track, radius, radius, Paint(resolvedTrackColor));

    if (isIndeterminate) {
      final segment = segmentRect;
      if (segment.width > 0 && segment.height > 0) {
        paintControlBody(
          context,
          segment,
          look,
          resolvedAccentColor,
          radiusX: radius,
          radiusY: radius,
        );
      }
      return;
    }

    final filled = filledRect;
    if (filled.width > 0 && filled.height > 0) {
      paintControlBody(
        context,
        filled,
        look,
        resolvedAccentColor,
        radiusX: radius,
        radiusY: radius,
      );
    }
  }

  /// Starts the run of the segment of an indeterminate bar.
  void _startRun() {
    _animation.animateTo(1);
  }

  void _onPhase(double value) {
    _phase = value;
    invalidatePaint();
    if (value < 1 || !isIndeterminate) return;
    // The segment reached the end of the track, so the run starts again.
    _animation.jumpTo(0);
    _startRun();
  }

  void _propertyChanged(PropertyChangedEvent event) {
    if (identical(event.property, isIndeterminateProperty)) {
      if (event.newValue == true) {
        _startRun();
      } else {
        _animation.stop();
        _phase = 0;
        invalidatePaint();
      }
      return;
    }
    if (!identical(event.property, valueProperty)) return;
    final current = event.newValue as double;
    final clamped = current.clamp(0.0, 1.0).toDouble();
    if (clamped != current) {
      value = clamped;
    }
  }

  @override
  void onUnmounted() {
    _animation.stop();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    _animation.dispose();
    super.onDisposed();
  }
}
