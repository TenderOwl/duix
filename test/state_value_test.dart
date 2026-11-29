import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the resting value answers every state that has no value', () {
    const value = StateValue.constant(Color(0xFF123456));

    expect(value.resolve(const WidgetState()), const Color(0xFF123456));
    expect(
      value.resolve(const WidgetState(hovered: true)),
      const Color(0xFF123456),
    );
    expect(
      value.resolve(const WidgetState(pressed: true)),
      const Color(0xFF123456),
    );
    expect(
      value.resolve(const WidgetState(focused: true)),
      const Color(0xFF123456),
    );
    expect(
      value.resolve(const WidgetState(enabled: false)),
      const Color(0xFF123456),
    );
  });

  test('the state of the control picks the value', () {
    const value = StateValue<Color>(
      normal: Color(0xFF111111),
      hovered: Color(0xFF222222),
      pressed: Color(0xFF333333),
      focused: Color(0xFF444444),
      disabled: Color(0xFF555555),
    );

    expect(value.resolve(const WidgetState()), const Color(0xFF111111));
    expect(
      value.resolve(const WidgetState(hovered: true)),
      const Color(0xFF222222),
    );
    expect(
      value.resolve(const WidgetState(pressed: true)),
      const Color(0xFF333333),
    );
    expect(
      value.resolve(const WidgetState(focused: true)),
      const Color(0xFF444444),
    );
    expect(
      value.resolve(const WidgetState(enabled: false)),
      const Color(0xFF555555),
    );
  });

  test('a control that cannot be used wins over the other states', () {
    const value = StateValue<Color>(
      normal: Color(0xFF111111),
      hovered: Color(0xFF222222),
      pressed: Color(0xFF333333),
      disabled: Color(0xFF555555),
    );

    expect(
      value.resolve(
        const WidgetState(enabled: false, hovered: true, pressed: true),
      ),
      const Color(0xFF555555),
    );
  });

  test('a pressed control wins over a hovered one', () {
    const value = StateValue<Color>(
      normal: Color(0xFF111111),
      hovered: Color(0xFF222222),
      pressed: Color(0xFF333333),
    );

    expect(
      value.resolve(const WidgetState(hovered: true, pressed: true)),
      const Color(0xFF333333),
    );
  });

  test('a state without a value falls back to the resting value', () {
    const value = StateValue<Color>(
      normal: Color(0xFF111111),
      hovered: Color(0xFF222222),
    );

    expect(
      value.resolve(const WidgetState(pressed: true)),
      const Color(0xFF111111),
    );
    expect(
      value.resolve(const WidgetState(focused: true)),
      const Color(0xFF111111),
    );
  });

  test('a value without a resting value has nothing to answer', () {
    const value = StateValue<Color>(hovered: Color(0xFF222222));

    expect(value.resolve(const WidgetState()), isNull);
    expect(
      value.resolve(const WidgetState(hovered: true)),
      const Color(0xFF222222),
    );
  });

  test('the fallback fills the missing states', () {
    const fallback = StateValue<Color>(
      normal: Color(0xFF111111),
      hovered: Color(0xFF222222),
    );
    const value = StateValue<Color>(hovered: Color(0xFF999999));

    final merged = value.withFallback(fallback);

    expect(merged.normal, const Color(0xFF111111));
    expect(merged.hovered, const Color(0xFF999999));
    expect(merged.pressed, isNull);
    expect(
      merged.resolve(const WidgetState(pressed: true)),
      const Color(0xFF111111),
    );
  });

  test('an empty value knows that it is empty', () {
    expect(const StateValue<Color>().isEmpty, isTrue);
    expect(const StateValue.constant(Color(0xFF111111)).isEmpty, isFalse);
    expect(const StateValue.constant(Color(0xFF111111)).isConstant, isTrue);
    expect(
      const StateValue<Color>(hovered: Color(0xFF111111)).isConstant,
      isFalse,
    );
  });

  test('two values with the same states are the same value', () {
    expect(
      const StateValue<Color>(normal: Color(0xFF111111)),
      const StateValue<Color>(normal: Color(0xFF111111)),
    );
    expect(
      const StateValue<Color>(normal: Color(0xFF111111)),
      isNot(const StateValue<Color>(normal: Color(0xFF222222))),
    );
  });

  test('a copy keeps the states that are not given', () {
    const value = StateValue<Color>(
      normal: Color(0xFF111111),
      hovered: Color(0xFF222222),
    );

    final copy = value.copyWith(pressed: const Color(0xFF333333));

    expect(copy.normal, const Color(0xFF111111));
    expect(copy.hovered, const Color(0xFF222222));
    expect(copy.pressed, const Color(0xFF333333));
  });
}
