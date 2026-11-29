import 'widget_state.dart';

/// A value that depends on the state of a control.
///
/// A theme describes a control in every state it can be in: the state the
/// control rests in, the state under the pointer, the state under a pressed
/// pointer, the state with the keyboard focus and the state of a control that
/// cannot be used. A [StateValue] holds the value of every one of them, so a
/// theme describes the whole life of a control with a single value.
///
/// The value that fits the state of the control is chosen by [resolve]: the
/// state of a disabled control wins over all the others, then the state under
/// a pressed pointer, then the state under the pointer, then the state with
/// the focus, and the resting state is the last one. A state that has no value
/// of its own falls back to the resting value.
final class StateValue<T> {
  const StateValue({
    this.normal,
    this.hovered,
    this.pressed,
    this.focused,
    this.disabled,
  });

  /// A value that is the same in every state.
  const StateValue.constant(T value)
      : normal = value,
        hovered = null,
        pressed = null,
        focused = null,
        disabled = null;

  /// The value of a control that rests.
  final T? normal;

  /// The value of a control under the pointer.
  final T? hovered;

  /// The value of a control under a pressed pointer.
  final T? pressed;

  /// The value of a control that holds the keyboard focus.
  final T? focused;

  /// The value of a control that cannot be used.
  final T? disabled;

  /// The value that fits the given state.
  T? resolve(WidgetState state) {
    if (!state.enabled) return disabled ?? normal;
    if (state.pressed) return pressed ?? normal;
    if (state.hovered) return hovered ?? normal;
    if (state.focused) return focused ?? normal;
    return normal;
  }

  /// Whether the value holds nothing at all.
  bool get isEmpty =>
      normal == null &&
      hovered == null &&
      pressed == null &&
      focused == null &&
      disabled == null;

  /// Whether the value holds the resting value only.
  bool get isConstant =>
      normal != null &&
      hovered == null &&
      pressed == null &&
      focused == null &&
      disabled == null;

  /// A value that takes the missing states from the given value.
  ///
  /// Every state that has no value of its own takes the value of the same
  /// state of the fallback.
  StateValue<T> withFallback(StateValue<T> fallback) => StateValue<T>(
        normal: normal ?? fallback.normal,
        hovered: hovered ?? fallback.hovered,
        pressed: pressed ?? fallback.pressed,
        focused: focused ?? fallback.focused,
        disabled: disabled ?? fallback.disabled,
      );

  /// The same value with the given states replaced.
  StateValue<T> copyWith({
    T? normal,
    T? hovered,
    T? pressed,
    T? focused,
    T? disabled,
  }) {
    return StateValue<T>(
      normal: normal ?? this.normal,
      hovered: hovered ?? this.hovered,
      pressed: pressed ?? this.pressed,
      focused: focused ?? this.focused,
      disabled: disabled ?? this.disabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StateValue<T> &&
      other.normal == normal &&
      other.hovered == hovered &&
      other.pressed == pressed &&
      other.focused == focused &&
      other.disabled == disabled;

  @override
  int get hashCode => Object.hash(normal, hovered, pressed, focused, disabled);

  @override
  String toString() => 'StateValue(normal: $normal, hovered: $hovered, '
      'pressed: $pressed, focused: $focused, disabled: $disabled)';
}
