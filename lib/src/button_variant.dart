/// The variant of the body of a button.
///
/// The variant says how the theme paints the body of the button: a solid
/// button is filled with the color of the theme, an outline button keeps only
/// its frame and a minimal button keeps neither the fill nor the frame.
///
/// The variant is a class of CSS in the stylesheet of the theme, so the theme
/// decides how the variant looks. The button takes the class of its variant by
/// itself, and a theme that knows no variant paints every button the same way.
enum ButtonVariant {
  /// The button is filled with the color of the theme.
  solid,

  /// The button has no fill and keeps the frame of the theme.
  outline,

  /// The button has neither the fill nor the frame of the theme.
  minimal;

  /// The class of CSS that names the variant.
  ///
  /// The solid variant is the button of the theme itself, so it holds no class
  /// and the rules of the theme reach it as they reach every button.
  String? get cssClass => switch (this) {
    ButtonVariant.solid => null,
    ButtonVariant.outline => 'variant-outline',
    ButtonVariant.minimal => 'variant-minimal',
  };
}
