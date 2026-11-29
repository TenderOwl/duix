import 'properties.dart';

/// A typed property assignment applied through the style value layer.
final class DuiSetter<TOwner, T> {
  const DuiSetter(this.property, this.value);

  final DuiProperty<TOwner, T> property;
  final T value;

  void applyTo(PropertyOwner target) {
    if (target is! TOwner) {
      throw StateError(
        'Setter for ${property.name} cannot be applied to '
        '${target.runtimeType}; expected $TOwner.',
      );
    }
    target.setStyleValue<T>(property, value);
  }

  void clearFrom(PropertyOwner target) {
    if (target is TOwner) target.clearStyleValue<T>(property);
  }

  /// Applies the setter through the implicit value layer.
  ///
  /// A style of a theme writes into the implicit layer, so a control that has
  /// a style of its own keeps its own value.
  void applyImplicitTo(PropertyOwner target) {
    if (target is! TOwner) {
      throw StateError(
        'Setter for ${property.name} cannot be applied to '
        '${target.runtimeType}; expected $TOwner.',
      );
    }
    target.setImplicitValue<T>(property, value);
  }

  void clearImplicitFrom(PropertyOwner target) {
    if (target is TOwner) target.clearImplicitValue<T>(property);
  }
}

/// A reusable collection of setters for a particular control type.
final class Style<TOwner> {
  const Style({this.name, this.setters = const []});

  final String? name;
  final List<DuiSetter<TOwner, dynamic>> setters;

  Type get targetType => TOwner;

  /// Whether the style applies to the given element.
  ///
  /// A style of a theme applies to every control of its type, so the style
  /// of a button reaches a button and not a label.
  bool appliesTo(Object element) => element is TOwner;

  @override
  String toString() => name ?? 'Style<$targetType>';
}
