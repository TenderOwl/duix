import 'geometry.dart';
import 'properties.dart';

/// The kind of a condition of a breakpoint.
enum BreakpointConditionType {
  /// The condition is met when the width is at most the value of it.
  maxWidth,

  /// The condition is met when the width is at least the value of it.
  minWidth,

  /// The condition is met when the height is at most the value of it.
  maxHeight,

  /// The condition is met when the height is at least the value of it.
  minHeight,
}

/// A condition of a breakpoint.
///
/// The condition of a breakpoint tells when the breakpoint is applied: it is
/// met when the size of the window crosses the value of the condition. A
/// [BreakpointConditionType.maxWidth] condition is met when the width of the
/// window is at most the value, a [BreakpointConditionType.minWidth] condition
/// is met when the width of the window is at least the value, and the height
/// works the same way.
final class BreakpointCondition {
  /// The condition is met when the width of the window is at most [value].
  const BreakpointCondition.maxWidth(this.value)
    : type = BreakpointConditionType.maxWidth;

  /// The condition is met when the width of the window is at least [value].
  const BreakpointCondition.minWidth(this.value)
    : type = BreakpointConditionType.minWidth;

  /// The condition is met when the height of the window is at most [value].
  const BreakpointCondition.maxHeight(this.value)
    : type = BreakpointConditionType.maxHeight;

  /// The condition is met when the height of the window is at least [value].
  const BreakpointCondition.minHeight(this.value)
    : type = BreakpointConditionType.minHeight;

  /// The kind of the condition.
  final BreakpointConditionType type;

  /// The value of the condition.
  final double value;

  /// Whether the condition is met for the given size.
  bool isMet(Size size) => switch (type) {
    BreakpointConditionType.maxWidth => size.width <= value,
    BreakpointConditionType.minWidth => size.width >= value,
    BreakpointConditionType.maxHeight => size.height <= value,
    BreakpointConditionType.minHeight => size.height >= value,
  };
}

/// A setter of a breakpoint: it writes a property of a widget.
///
/// The setter writes its value into the property of its target when the
/// breakpoint is applied, and the value that the property had before goes back
/// when the breakpoint is not applied any more.
///
/// The value must have the type of the property: a setter that writes a word
/// into a property of a fraction is refused right away. A whole number fits
/// into a property of fractions, so a setter that writes `300` into a property
/// of fractions writes `300.0` into it.
final class BreakpointSetter<T> {
  /// The setter writes [value] into [property] of [target].
  factory BreakpointSetter(
    PropertyOwner target,
    DuiProperty<dynamic, T> property,
    T value,
  ) => BreakpointSetter._(target, property, _fit(property, value));

  const BreakpointSetter._(this.target, this.property, this.value);

  /// The widget whose property the setter writes.
  final PropertyOwner target;

  /// The property the setter writes.
  final DuiProperty<dynamic, T> property;

  /// The value the setter writes.
  final T value;

  /// The value that fits the property.
  static T _fit<T>(DuiProperty<dynamic, T> property, T value) {
    if (property.accepts(value)) return value;
    // A whole number fits into a property of fractions.
    if (value is int) {
      final fraction = value.toDouble();
      if (property.accepts(fraction)) return fraction as T;
    }
    throw ArgumentError.value(
      value,
      'value',
      'The value must have the type of the property ${property.name}.',
    );
  }
}

/// A breakpoint: a condition and the setters that it applies.
///
/// A breakpoint is applied when its condition is met: every setter of it writes
/// its value into the property of its target. When the condition is not met
/// any more, every setter gives the value that the property had before the
/// breakpoint was applied back.
final class Breakpoint {
  /// The breakpoint is applied while its condition is met.
  Breakpoint({required this.condition, this.setters = const []});

  /// The condition of the breakpoint.
  final BreakpointCondition condition;

  /// The setters of the breakpoint.
  final List<BreakpointSetter<dynamic>> setters;
}
