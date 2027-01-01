import 'auto_complete_box.dart';
import 'badge.dart';
import 'border.dart';
import 'button.dart';
import 'button_variant.dart';
import 'checkbox.dart';
import 'color_space.dart';
import 'combo_box.dart';
import 'command_palette.dart';
import 'control_look.dart';
import 'css.dart';
import 'data_grid.dart';
import 'dialog.dart';
import 'expander.dart';
import 'geometry.dart';
import 'group_box.dart';
import 'header_bar.dart';
import 'hyperlink.dart';
import 'image.dart';
import 'label.dart';
import 'list_view.dart';
import 'menu.dart';
import 'menu_bar.dart';
import 'navigation_split_view.dart';
import 'number_field.dart';
import 'overlay_split_view.dart';
import 'picker_field.dart';
import 'popup.dart';
import 'progress_bar.dart';
import 'radio_button.dart';
import 'rich_text.dart';
import 'scale.dart';
import 'scroll_bar.dart';
import 'search_field.dart';
import 'selectable_label.dart';
import 'separator.dart';
import 'slider.dart';
import 'split_view_base.dart';
import 'state_value.dart';
import 'status_bar.dart';
import 'styles.dart';
import 'surface.dart';
import 'switch.dart';
import 'tab_control.dart';
import 'tabs.dart';
import 'text_area.dart';
import 'text_box.dart';
import 'text_view.dart';
import 'theme.dart';
import 'toast.dart';
import 'tooltip.dart';
import 'tree_view.dart';
import 'ui_element.dart';
import 'window.dart';

/// The accent color of the Tactile themes.
///
/// A program reads the accent of the theme it uses and paints its own accents
/// with it, so a custom control looks like the controls of the toolkit.
const tactileAccentToken = ThemeToken<Color>('tactile.accent');

/// The color of the base surface: the background of a window.
const tactileSurfaceBaseToken = ThemeToken<Color>('tactile.surfaceBase');

/// The color of the elevated surface: the fill of a panel, a card and a popup.
const tactileSurfaceElevatedToken = ThemeToken<Color>(
  'tactile.surfaceElevated',
);

/// The color of the interactive surface: the fill of a button and of a field.
const tactileSurfaceInteractiveToken = ThemeToken<Color>(
  'tactile.surfaceInteractive',
);

/// The color of the fill of the sidebar of a window.
///
/// The sidebar is the deepest layer of a window: it stands under the canvas
/// of the content, so it is a step darker than the base surface.
const tactileSidebarToken = ThemeToken<Color>('tactile.sidebar');

/// The color of the line that stands around every surface.
const tactileBorderToken = ThemeToken<Color>('tactile.border');

/// The color of the text of the theme.
const tactileTextToken = ThemeToken<Color>('tactile.text');

/// The color of the text that stands back from the main text.
const tactileMutedTextToken = ThemeToken<Color>('tactile.textMuted');

/// The color of the soft shadow under a surface.
const tactileShadowToken = ThemeToken<Color>('tactile.shadow');

/// The color of the base surface of the chrome of an application: the strip of
/// the tabs, the bar of the menu and the bar of the state.
const tactileCanvasBaseToken = ThemeToken<Color>('tactile.canvasBase');

/// The color of the line that tells the chrome of a window from the canvas of
/// a document.
const tactileHairlineDividerToken = ThemeToken<Color>(
  'tactile.hairlineDivider',
);

/// The color of the fill of a control of the chrome under the pointer.
const tactileControlHoverToken = ThemeToken<Color>('tactile.controlHover');

/// The color of the text of the chrome that stands back from the main text.
const tactileTextSecondaryToken = ThemeToken<Color>('tactile.textSecondary');

/// The size of the font of the captions of the chrome: the bar of the state.
const tactileCaptionSizeToken = ThemeToken<double>('tactile.captionSize');

/// The height of the strip of the tabs.
const tactileTabBarHeightToken = ThemeToken<double>('tactile.tabBarHeight');

/// The size of a button of a toolbar: a square of the side of this value.
const tactileToolbarButtonSizeToken = ThemeToken<double>(
  'tactile.toolbarButtonSize',
);

/// The height of the bar of the state.
const tactileStatusBarHeightToken = ThemeToken<double>(
  'tactile.statusBarHeight',
);

/// The color of the shadow under a popover: a menu and the card of a hint.
const tactilePopoverShadowColorToken = ThemeToken<Color>(
  'tactile.popoverShadowColor',
);

/// The softness of the shadow under a popover.
const tactilePopoverShadowBlurToken = ThemeToken<double>(
  'tactile.popoverShadowBlur',
);

/// The shift of the shadow under a popover.
const tactilePopoverShadowOffsetYToken = ThemeToken<double>(
  'tactile.popoverShadowOffsetY',
);

/// The palette of the Tactile themes.
///
/// The palette holds three surfaces and nothing else: the base surface of a
/// window, the elevated surface of a panel and the interactive surface of a
/// control that is touched. Every other color of the theme follows from these
/// three: the text stands on them, the line around them tells them apart and
/// the accent marks what is chosen.
final class TactilePalette {
  const TactilePalette({
    required this.surfaceBase,
    required this.sidebar,
    required this.surfaceElevated,
    required this.surfaceInteractive,
    required this.interactiveTop,
    required this.interactiveBottom,
    required this.interactiveHovered,
    required this.interactivePressed,
    required this.border,
    required this.borderStrong,
    required this.borderBottom,
    required this.cardBorder,
    required this.cardHighlight,
    required this.text,
    required this.mutedText,
    required this.destructive,
    required this.disabledText,
    required this.disabledFill,
    required this.disabledBorder,
    required this.accent,
    required this.accentHovered,
    required this.accentPressed,
    required this.accentDisabled,
    required this.onAccent,
    required this.defaultButtonTop,
    required this.defaultButtonBottom,
    required this.defaultButtonHovered,
    required this.defaultButtonPressed,
    required this.defaultButtonBorder,
    required this.defaultButtonBorderBottom,
    required this.defaultButtonHighlight,
    required this.focusRing,
    required this.shadow,
    required this.contactShadow,
    required this.selection,
    this.selectionMuted = const Color(0x14000000),
    required this.hover,
    required this.track,
    required this.thumb,
    required this.thumbFill,
    required this.thumbBorder,
    required this.thumbShadow,
    required this.hairlineDivider,
    required this.popoverShadow,
    required this.windowControlHover,
    required this.windowControlPressed,
    required this.windowControlCloseHover,
    required this.windowControlClosePressed,
  });

  /// The background of a window.
  final Color surfaceBase;

  /// The fill of the sidebar of a window.
  ///
  /// The sidebar is the deepest layer of the window: it stands under the
  /// canvas of the content, so it is a step darker than the base surface.
  final Color sidebar;

  /// The fill of a panel, a card, a dialog and a popup.
  final Color surfaceElevated;

  /// The fill of a button and of a field that rests.
  final Color surfaceInteractive;

  /// The color at the top of the fill of a button that rests.
  final Color interactiveTop;

  /// The color at the bottom of the fill of a button that rests.
  ///
  /// The fill of a white button on a white card is a gradient that is so light
  /// that the eye reads it as white: the top is the white itself and the
  /// bottom stands a step away from it.
  final Color interactiveBottom;

  /// The fill of a button and of a field under the pointer.
  final Color interactiveHovered;

  /// The fill of a button under a pressed pointer.
  final Color interactivePressed;

  /// The line around a surface that rests.
  final Color border;

  /// The line around a surface under the pointer.
  final Color borderStrong;

  /// The line along the lower edge of a control that is touched.
  ///
  /// The lower edge of a control is the edge that meets the surface under it,
  /// so it is darker than the upper one: the control reads as standing above
  /// the surface instead of lying on it.
  final Color borderBottom;

  /// The line around a card that stands above the content.
  ///
  /// A card is told apart from the background by its shadow, so its line is
  /// almost invisible: it only keeps the card readable on a screen that shows
  /// no soft shadow.
  final Color cardBorder;

  /// The light line along the top edge of a card.
  ///
  /// A card on a dark canvas has no shadow to lift it, so a thin line of
  /// light along its top edge tells the eye that the card stands above the
  /// canvas. A line of no color is no line at all.
  final Color cardHighlight;

  /// The color of the text.
  final Color text;

  /// The color of the text that stands back from the main text.
  final Color mutedText;

  /// The color of the text of an action that throws the work away.
  ///
  /// The color of the destructive actions is the red of the theme. A button
  /// that throws the work away is not painted red: only its text takes the
  /// color, so the refusal of the program is readable and the dialog keeps
  /// the calm of the theme.
  final Color destructive;

  /// The color of the text of a control that cannot be used.
  final Color disabledText;

  /// The fill of a control that cannot be used.
  ///
  /// The fill is almost transparent, so the surface under the control shows
  /// through it: a control that cannot be used has no volume of its own.
  final Color disabledFill;

  /// The line around a control that cannot be used.
  ///
  /// The line is barely there: it only keeps the shape of the control
  /// readable on a surface of the same color.
  final Color disabledBorder;

  /// The color of what is chosen or filled.
  final Color accent;

  /// The accent under the pointer.
  final Color accentHovered;

  /// The accent under a pressed pointer.
  final Color accentPressed;

  /// The accent of a control that cannot be used.
  final Color accentDisabled;

  /// The color of the text that stands on the accent.
  final Color onAccent;

  /// The color at the top of the fill of the default button.
  final Color defaultButtonTop;

  /// The color at the bottom of the fill of the default button.
  final Color defaultButtonBottom;

  /// The fill of the default button under the pointer.
  final Color defaultButtonHovered;

  /// The fill of the default button under a pressed pointer.
  final Color defaultButtonPressed;

  /// The line around the default button.
  final Color defaultButtonBorder;

  /// The line along the lower edge of the default button.
  ///
  /// The lower edge of the default button is the darker blue: the button
  /// stands above the surface, and its lower edge is the one that meets it.
  final Color defaultButtonBorderBottom;

  /// The light line along the top edge of the default button.
  final Color defaultButtonHighlight;

  /// The color of the ring of the focus.
  ///
  /// The ring is a solid line without a blur, so it is drawn in the accent
  /// with a low transparency: it says where the keyboard is without covering
  /// what stands next to the control.
  final Color focusRing;

  /// The color of the shadow under a surface.
  final Color shadow;

  /// The color of the contact shadow under a control that is touched.
  ///
  /// The contact shadow is small and close: it is the thin dark line that
  /// falls right under the lower edge of a control and lifts it above the
  /// surface it stands on.
  final Color contactShadow;

  /// The fill of the chosen text and of the chosen row.
  final Color selection;

  /// The fill of a chosen row in a list that does not hold the focus.
  ///
  /// The choice stands back when the focus of the program stands
  /// somewhere else, so the screen does not show two accents at once.
  final Color selectionMuted;

  /// The fill of a row and of a flat item under the pointer.
  final Color hover;

  /// The fill of the track of a slider, a progress bar and a scroll bar.
  final Color track;

  /// The fill of the thumb of a scroll bar.
  final Color thumb;

  /// The fill of the thumb of a switch and of a slider.
  final Color thumbFill;

  /// The line around the thumb of a slider.
  ///
  /// A white thumb on a white card keeps its shape with this line: the thumb
  /// is the only part of the slider that stands above the surface.
  final Color thumbBorder;

  /// The shadow under the thumb of a slider.
  final Color thumbShadow;

  /// The line that tells the chrome of a window from the canvas of a document.
  ///
  /// The strip of the tabs, the bar of the menu and the bar of the state stand
  /// on the base surface, and a hairline tells them from the surface of the
  /// document above or under them.
  final Color hairlineDivider;

  /// The shadow under a popover: a menu and the card of a hint.
  ///
  /// A popover floats above the canvas of a document, so its shadow is wide
  /// and light: it lifts the popover without dirtying the canvas under it.
  final Color popoverShadow;

  /// The fill of a button of the window under the pointer.
  ///
  /// The button of the window stands at the edge of the window, so its fill
  /// is the black of the theme at six percent: it is there, but it does not
  /// shout.
  final Color windowControlHover;

  /// The fill of a button of the window that the pointer holds down.
  final Color windowControlPressed;

  /// The fill of the button that closes the window under the pointer.
  ///
  /// The red is the red of the system of Windows: it is the color of the
  /// button that closes the window everywhere on the system.
  final Color windowControlCloseHover;

  /// The fill of the button that closes the window that the pointer holds
  /// down.
  final Color windowControlClosePressed;

  /// The palette of the light theme.
  ///
  /// The palette is the palette of the light theme for the hue of the accent
  /// of the set.
  static final light = lightForHue(defaultHue);

  /// The palette of the dark theme.
  ///
  /// The palette is the palette of the dark theme for the hue of the accent
  /// of the set.
  static final dark = darkForHue(defaultHue);

  /// The hue of the accent of the themes of the set.
  ///
  /// The hue is in degrees: the blue of the set stands at 255.
  static const double defaultHue = 255;

  /// The palette of the light theme for the given hue of the accent.
  ///
  /// The layers of the light theme are steps of the lightness in Oklch, and
  /// every layer carries the tint of the accent: the canvas of the content
  /// stands at the lightness of 0.967, the card above it at 1 and the line
  /// around them at 0.912. The tint is small, so the light theme stays a
  /// light theme when the accent changes its hue.
  static TactilePalette lightForHue(double hue) {
    // The fill of the default button is a gradient, and the text on it has to
    // stand out on both of its ends.
    final top = oklch(0.629, 0.201, hue);
    final bottom = oklch(0.562, 0.197, hue);
    return TactilePalette(
      surfaceBase: oklch(0.967, 0.006, hue),
      // The sidebar is a step deeper than the canvas of the content, so the
      // line between them reads softly.
      sidebar: oklch(0.939, 0.006, hue),
      surfaceElevated: const Color(0xFFFFFFFF),
      surfaceInteractive: const Color(0xFFFFFFFF),
      interactiveTop: const Color(0xFFFFFFFF),
      interactiveBottom: oklch(0.979, 0.006, hue),
      interactiveHovered: oklch(0.982, 0.006, hue),
      interactivePressed: oklch(0.949, 0.006, hue),
      border: oklch(0.912, 0.007, hue),
      borderStrong: oklch(0.841, 0.012, hue),
      // The lower edge of a control is the black of the theme at 14 percent: it
      // is the edge that meets the surface, so it reads as the shadow under it.
      borderBottom: const Color(0x24000000),
      cardBorder: const Color(0x0F000000),
      // A white card on a light canvas needs no light along its top edge.
      cardHighlight: const Color(0x00000000),
      text: oklch(0.234, 0.006, hue),
      mutedText: oklch(0.491, 0.014, hue),
      // The red of the destructive actions: it is dark enough to be read on
      // the white of the theme.
      destructive: oklch(0.500, 0.190, 27),
      disabledText: oklch(0.720, 0.013, hue),
      // A control that cannot be used has no volume: the fill is the black of
      // the theme at 3 percent and the line around it at 6 percent.
      disabledFill: const Color(0x08000000),
      disabledBorder: const Color(0x0F000000),
      accent: oklch(0.614, 0.164, hue),
      accentHovered: oklch(0.656, 0.147, hue),
      accentPressed: oklch(0.548, 0.158, hue),
      accentDisabled: oklch(0.819, 0.065, hue),
      // The text on the accent of the theme takes the color that stands out on
      // the fill of the default button: the white of the theme is weak on a
      // bright accent, so the text takes the near black of the theme there.
      onAccent: _onAccentFor(top, bottom, hue),
      // The default button is the accent of the theme at full strength: the top
      // is Oklch(0.629, 0.201, 250), the bottom is Oklch(0.562, 0.197, 250).
      defaultButtonTop: top,
      defaultButtonBottom: bottom,
      defaultButtonHovered: oklch(0.658, 0.189, hue),
      defaultButtonPressed: oklch(0.513, 0.186, hue),
      defaultButtonBorder: oklch(0.482, 0.177, hue),
      defaultButtonBorderBottom: oklch(0.416, 0.152, hue),
      defaultButtonHighlight: const Color(0x59FFFFFF),
      focusRing: oklch(0.614, 0.164, hue).withAlpha(0x47),
      shadow: const Color(0x14000000),
      // The contact shadow is the black of the theme at 12 percent.
      contactShadow: const Color(0x1F000000),
      selection: oklch(0.614, 0.164, hue).withAlpha(0x2E),
      // The row under the pointer takes the black of the theme at four
      // percent, so the row is barely there.
      hover: const Color(0x0A111418),
      track: oklch(0.927, 0.007, hue),
      thumb: oklch(0.803, 0.014, hue),
      thumbFill: const Color(0xFFFFFFFF),
      // The thumb of a slider is white on a white card: the line around it is
      // the black of the theme at 18 percent and its shadow at 14 percent.
      thumbBorder: const Color(0x2E000000),
      thumbShadow: const Color(0x24000000),
      // The hairline of the chrome is the black of the theme at 12 percent, and
      // the shadow of a popover at 12 percent.
      hairlineDivider: const Color(0x1F000000),
      popoverShadow: const Color(0x1F000000),
      // The button of the window takes the black of the theme at six percent
      // under the pointer and at ten percent while the pointer holds it down.
      windowControlHover: const Color(0x0F000000),
      windowControlPressed: const Color(0x1A000000),
      windowControlCloseHover: const Color(0xFFC42B1C),
      windowControlClosePressed: const Color(0xFFB22417),
    );
  }

  /// The palette of the dark theme for the given hue of the accent.
  ///
  /// The layers of the dark theme are steps of the lightness in Oklch, and
  /// every layer carries the tint of the accent: the sidebar of the window
  /// stands at the lightness of 0.152, the canvas of the content at 0.180,
  /// the card above it at 0.215 and the control above that at 0.254. The
  /// shadow of a card is not seen on a dark canvas, so the steps of the
  /// lightness carry the depth of the layers.
  static TactilePalette darkForHue(double hue) {
    // The default button of the dark theme stands a step deeper than the
    // accent of the theme: the white text on a bright fill is hard to read,
    // and the accent of a turquoise or a yellow hue is bright.
    final top = oklch(0.560, 0.148, hue);
    final bottom = oklch(0.500, 0.148, hue);
    return TactilePalette(
      // The layers of the dark theme are steps of lightness in Oklch: the
      // canvas of the content is Oklch(0.180, 0.012, 250), the card above it
      // is Oklch(0.215, 0.012, 250) and the control above that is
      // Oklch(0.254, 0.014, 250). The sidebar is the deepest layer of them
      // all: Oklch(0.152, 0.012, 250).
      surfaceBase: oklch(0.180, 0.012, hue),
      sidebar: oklch(0.152, 0.012, hue),
      surfaceElevated: oklch(0.215, 0.012, hue),
      surfaceInteractive: oklch(0.254, 0.014, hue),
      interactiveTop: oklch(0.275, 0.014, hue),
      interactiveBottom: oklch(0.254, 0.014, hue),
      interactiveHovered: oklch(0.291, 0.014, hue),
      interactivePressed: oklch(0.229, 0.012, hue),
      border: oklch(0.303, 0.011, hue),
      borderStrong: oklch(0.382, 0.013, hue),
      borderBottom: oklch(0.203, 0.012, hue),
      cardBorder: const Color(0x14FFFFFF),
      // The card of the dark theme has no shadow to lift it, so a thin line of
      // white along its top edge tells the eye that it stands above the canvas.
      cardHighlight: const Color(0x24FFFFFF),
      text: oklch(0.948, 0.005, hue),
      mutedText: oklch(0.739, 0.015, hue),
      // The red of the destructive actions: it is light enough to be read on
      // the dark surface of the theme.
      destructive: oklch(0.720, 0.150, 27),
      disabledText: oklch(0.547, 0.016, hue),
      disabledFill: const Color(0x0AFFFFFF),
      disabledBorder: const Color(0x14FFFFFF),
      accent: oklch(0.685, 0.143, hue),
      accentHovered: oklch(0.724, 0.125, hue),
      accentPressed: oklch(0.616, 0.147, hue),
      accentDisabled: oklch(0.469, 0.076, hue),
      // The text on the accent of the theme takes the color that stands out on
      // the fill of the default button.
      onAccent: _onAccentFor(top, bottom, hue),
      defaultButtonTop: top,
      defaultButtonBottom: bottom,
      defaultButtonHovered: oklch(0.585, 0.155, hue),
      defaultButtonPressed: oklch(0.455, 0.151, hue),
      defaultButtonBorder: oklch(0.515, 0.155, hue),
      defaultButtonBorderBottom: oklch(0.430, 0.140, hue),
      defaultButtonHighlight: const Color(0x40FFFFFF),
      focusRing: oklch(0.685, 0.143, hue).withAlpha(0x47),
      shadow: const Color(0x14000000),
      contactShadow: const Color(0x26000000),
      selection: oklch(0.685, 0.143, hue).withAlpha(0x3D),
      selectionMuted: const Color(0x14FFFFFF),
      // The row under the pointer takes the white of the theme at six percent,
      // so the row is barely there.
      hover: const Color(0x0FFFFFFF),
      track: oklch(0.287, 0.013, hue),
      thumb: oklch(0.382, 0.013, hue),
      thumbFill: const Color(0xFFFFFFFF),
      // The thumb of a slider stands on a dark card, so its line is the black of
      // the theme at 15 percent and its shadow at 25 percent.
      thumbBorder: const Color(0x26000000),
      thumbShadow: const Color(0x40000000),
      // The hairline of the chrome is the white of the theme at 12 percent, and
      // the shadow of a popover at 25 percent.
      hairlineDivider: const Color(0x1FFFFFFF),
      popoverShadow: const Color(0x40000000),
      // The button of the window takes the white of the theme at eight percent
      // under the pointer and at twelve percent while the pointer holds it
      // down.
      windowControlHover: const Color(0x14FFFFFF),
      windowControlPressed: const Color(0x1FFFFFFF),
      windowControlCloseHover: const Color(0xFFC42B1C),
      windowControlClosePressed: const Color(0xFFB22417),
    );
  }
}

/// The light theme of the Tactile style.
///
/// The theme paints the whole toolkit the way a modern desktop paints it: three
/// surfaces, a hairline around everything that can be touched and a soft shadow
/// under everything that stands above the content.
final Theme tactileLightTheme = _tactileTheme(
  'tactile-light',
  TactilePalette.light,
);

/// The dark theme of the Tactile style.
final Theme tactileDarkTheme = _tactileTheme(
  'tactile-dark',
  TactilePalette.dark,
);

/// The theme of a mode.
///
/// The light theme is the theme of the light mode, the dark theme is the theme
/// of the dark one. A program that follows the mode of the system takes the
/// theme of the mode with this function.
Theme tactileTheme({required bool isDark}) =>
    isDark ? tactileDarkTheme : tactileLightTheme;

/// The theme of a mode with the given hue of the accent.
///
/// The hue of the accent in degrees paints the whole theme: the accent itself
/// and every layer of gray around it carry the tint of the hue, so a program
/// that lets the user choose the hue of the accent repaints the theme at once.
///
/// The theme is a plain value, so a program that changes the hue builds a new
/// theme and gives it to its window. The tree of the controls stays the same:
/// the theme paints the controls that are already there.
Theme tactileThemeWithHue({required bool isDark, required double hue}) =>
    _tactileTheme(
      isDark ? 'tactile-dark' : 'tactile-light',
      isDark ? TactilePalette.darkForHue(hue) : TactilePalette.lightForHue(hue),
    );

/// The size of the font of the captions of the chrome: the bar of the state.
const double _captionSize = 11.5;

/// The height of the strip of the tabs.
const double _tabBarHeight = 30;

/// The height of the title bar of the window.
const double _headerBarHeight = 36;

/// The side of a button of a toolbar.
const double _toolbarButtonSize = 26;

/// The height of the bar of the state.
const double _statusBarHeight = 24;

/// The softness of the shadow under a popover.
const double _popoverShadowBlur = 24;

/// The shift of the shadow under a popover.
const double _popoverShadowOffsetY = 8;

/// Builds the theme of a palette.
Theme _tactileTheme(String name, TactilePalette palette) => Theme(
  name: name,
  scale: const ThemeScale(),
  tokens: {
    tactileAccentToken: palette.accent,
    tactileSurfaceBaseToken: palette.surfaceBase,
    tactileSurfaceElevatedToken: palette.surfaceElevated,
    tactileSurfaceInteractiveToken: palette.surfaceInteractive,
    tactileSidebarToken: palette.sidebar,
    tactileBorderToken: palette.border,
    tactileTextToken: palette.text,
    tactileMutedTextToken: palette.mutedText,
    tactileShadowToken: palette.shadow,
    // The chrome of an application: the strips of a window that stand around
    // the canvas of a document.
    tactileCanvasBaseToken: palette.surfaceBase,
    tactileHairlineDividerToken: palette.hairlineDivider,
    tactileControlHoverToken: palette.hover,
    tactileTextSecondaryToken: palette.mutedText,
    tactileCaptionSizeToken: _captionSize,
    tactileTabBarHeightToken: _tabBarHeight,
    tactileToolbarButtonSizeToken: _toolbarButtonSize,
    tactileStatusBarHeightToken: _statusBarHeight,
    tactilePopoverShadowColorToken: palette.popoverShadow,
    tactilePopoverShadowBlurToken: _popoverShadowBlur,
    tactilePopoverShadowOffsetYToken: _popoverShadowOffsetY,
  },
  styles: _styles(palette),
  css: CssStyleSheet.parse(_stylesheet(palette)),
);

/// The rules of CSS of the theme.
///
/// The styles of the theme reach every control of a type, and the rules of CSS
/// reach the controls that stand inside another one. The text and the icon of
/// the default button stand on the accent of the theme, so they take the color
/// of the text on the accent instead of the color of the text of the window.
/// The text and the icon of a control that cannot be used take the muted color
/// of the theme: the state of an element belongs to the element itself, so the
/// label inside a disabled button needs the class of the disabled control to
/// know that it is out of use.
String _stylesheet(TactilePalette palette) =>
    '''
/* The text of a button is the size and the weight of a desktop button. */
button label {
  font-size: 13px;
  font-weight: 500;
}

/* The text and the icon of the default button. */
button.${Button.defaultButtonCssClass} label {
  color: ${_cssColor(palette.onAccent)};
}

button.${Button.defaultButtonCssClass} icon {
  color: ${_cssColor(palette.onAccent)};
}

/* The text and the icon of a control that cannot be used. */
.${UIElement.disabledCssClass} label {
  color: ${_cssColor(palette.disabledText)};
}

.${UIElement.disabledCssClass} icon {
  color: ${_cssColor(palette.disabledText)};
}

/* A button that keeps neither the fill nor the frame of the theme: it takes
   a soft fill under the pointer, so it stands beside the other buttons
   without a plate of its own. */
button.${ButtonVariant.minimal.cssClass} {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.${ButtonVariant.minimal.cssClass}:hover {
  background: ${_cssColor(palette.hover)};
}

button.${ButtonVariant.minimal.cssClass}:active {
  background: ${_cssColor(_hoverStrong(palette))};
}

button.${ButtonVariant.minimal.cssClass}:disabled {
  background: transparent;
}

/* The text and the icon of a button that throws the work away. */
button.${Button.destructiveCssClass} label {
  color: ${_cssColor(palette.destructive)};
}

button.${Button.destructiveCssClass} icon {
  color: ${_cssColor(palette.destructive)};
}

/* The text of a chosen row of a list that holds the focus. The choice of a
   list that does not hold the focus stands back to a neutral color, so the
   text of the row keeps the color of the text of the window. */
.${ListView.selectedCssClass} {
  color: ${_cssColor(palette.accent)};
}

.${ListView.selectedCssClass} label {
  color: ${_cssColor(palette.accent)};
}
''';

/// The color in the form of CSS.
String _cssColor(Color color) {
  final value = color.value;
  final alpha = (value >> 24) & 0xFF;
  final hex = (value & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  if (alpha == 0xFF) return '#$hex';
  final red = (value >> 16) & 0xFF;
  final green = (value >> 8) & 0xFF;
  final blue = value & 0xFF;
  final share = (alpha / 255).toStringAsFixed(3);
  return 'rgba($red, $green, $blue, $share)';
}

/// The fill of a control under the pointer that holds it down.
///
/// The fill under the pointer is doubled, so the control that is held down
/// stands out from the one that is only pointed at.
Color _hoverStrong(TactilePalette palette) {
  final alpha = (palette.hover.value >> 24) & 0xFF;
  return palette.hover.withAlpha(alpha * 2);
}

/// The least contrast of the text of the default button and the fill under it.
///
/// The white text of the theme is hard to read on a bright fill, so the text
/// takes the near black of the theme when the white does not stand out.
const double _minTextContrast = 3.0;

/// The color of the text that stands on the fill of the default button.
///
/// The fill of the button is a gradient, so the text has to stand out on both
/// of its ends. The white text of the theme is weak on a bright fill — the
/// turquoise and the yellow of a hue — so the text takes the near black of
/// the theme when the white does not stand out on the fill of the button.
Color _onAccentFor(Color top, Color bottom, double hue) {
  const white = Color(0xFFFFFFFF);
  final dark = oklch(0.15, 0.02, hue);
  final onWhite = _worstContrast(top, bottom, white);
  if (onWhite >= _minTextContrast) return white;
  return _worstContrast(top, bottom, dark) > onWhite ? dark : white;
}

/// The least contrast of a color and the two ends of a fill.
double _worstContrast(Color top, Color bottom, Color color) {
  final a = contrastRatio(top, color);
  final b = contrastRatio(bottom, color);
  return a < b ? a : b;
}

/// The look of a surface that stands above the content: a card, a dialog and a
/// toast.
///
/// The shadow is soft and wide, and the line around the surface keeps it
/// readable on a screen that shows no soft shadows.
ControlLook _elevatedLook(TactilePalette palette) => ControlLook(
  shadowColor: palette.shadow,
  shadowBlur: 24,
  shadowOffsetY: 8,
  // A card on a dark canvas has no shadow to lift it, so a thin line of light
  // along its top edge takes the place of the shadow.
  highlightWidth: palette.cardHighlight.alpha == 0 ? 0 : 1,
  highlightColor: palette.cardHighlight,
);

/// The look of a popup: a menu and the card of a hint.
///
/// A popup stands closer to the content than a card does, so its shadow is
/// smaller and it falls from less high.
ControlLook _popupLook(TactilePalette palette) =>
    ControlLook(shadowColor: palette.shadow, shadowBlur: 16, shadowOffsetY: 4);

/// The look of a popover that floats above the canvas of a document.
///
/// The shadow is wide and light: it lifts the popover above the white canvas
/// without dirtying it, and the hairline around the popover keeps its shape on
/// a screen that shows no soft shadow.
ControlLook _popoverLook(TactilePalette palette) => ControlLook(
  shadowColor: palette.popoverShadow,
  shadowBlur: _popoverShadowBlur,
  shadowOffsetY: _popoverShadowOffsetY,
);

/// The look of a control that is touched, in every state of it.
///
/// The control lifts under the pointer and goes down under a pressed pointer:
/// the shadow grows under the pointer and is gone while the control is pressed.
StateValue<ControlLook> _interactiveLook(TactilePalette palette) => StateValue(
  normal: ControlLook(
    gradientTop: palette.interactiveTop,
    gradientBottom: palette.surfaceInteractive,
    shadowColor: palette.shadow,
    shadowBlur: 16,
    shadowOffsetY: 2,
  ),
  hovered: ControlLook(
    gradientTop: palette.surfaceElevated,
    gradientBottom: palette.interactiveHovered,
    shadowColor: palette.shadow,
    shadowBlur: 16,
    shadowOffsetY: 4,
  ),
  pressed: ControlLook(
    gradientTop: palette.interactivePressed,
    gradientBottom: palette.interactivePressed,
  ),
  disabled: ControlLook(
    gradientTop: palette.surfaceInteractive,
    gradientBottom: palette.surfaceInteractive,
  ),
);

/// The look of the body of a button, in every state of it.
///
/// A button that rests keeps a gradient that is so light that the eye reads it
/// as one color, and a contact shadow right under its lower edge: the shadow
/// is small and close, so it lifts the button above the card without a halo
/// around it. The button lifts under the pointer and goes down under a pressed
/// pointer.
///
/// A button that cannot be used has no volume at all: the look draws no
/// gradient and no shadow, so the translucent fill of the button shows the
/// surface under it.
StateValue<ControlLook> _buttonLook(TactilePalette palette) => StateValue(
  normal: ControlLook(
    gradientTop: palette.interactiveTop,
    gradientBottom: palette.interactiveBottom,
    shadowColor: palette.contactShadow,
    shadowBlur: 1.5,
    shadowOffsetY: 1,
  ),
  hovered: ControlLook(
    gradientTop: palette.surfaceElevated,
    gradientBottom: palette.interactiveHovered,
    shadowColor: palette.shadow,
    shadowBlur: 16,
    shadowOffsetY: 4,
  ),
  pressed: ControlLook(
    gradientTop: palette.interactivePressed,
    gradientBottom: palette.interactivePressed,
  ),
  disabled: const ControlLook(),
);

/// The look of the ball of a switch and of a slider.
///
/// The ball rests on the track, so its shadow is small and close.
ControlLook _ballLook(TactilePalette palette) =>
    ControlLook(shadowColor: palette.shadow, shadowBlur: 8, shadowOffsetY: 2);

/// The look of the thumb of a slider.
///
/// The thumb of a slider is white on a white card, so it keeps its shape with
/// the line around it and with a shadow that is small and close: the thumb is
/// the only part of the slider that stands above the surface.
ControlLook _sliderThumbLook(TactilePalette palette) => ControlLook(
  shadowColor: palette.thumbShadow,
  shadowBlur: 3,
  shadowOffsetY: 1,
);

/// The look of the fill of a progress bar.
ControlLook _accentLook(TactilePalette palette) => ControlLook(
  gradientTop: palette.accentHovered,
  gradientBottom: palette.accent,
);

/// The look of the body of the default button, in every state of it.
///
/// The button is the accent of the theme at full strength: a gradient from the
/// lighter top to the darker bottom, with a light line of one pixel along its
/// top edge. The line stays inside the frame of the button, so the frame and
/// the light never draw over each other.
StateValue<ControlLook> _defaultButtonLook(TactilePalette palette) =>
    StateValue(
      normal: ControlLook(
        gradientTop: palette.defaultButtonTop,
        gradientBottom: palette.defaultButtonBottom,
        highlightWidth: 1,
        highlightColor: palette.defaultButtonHighlight,
        shadowColor: palette.shadow,
        shadowBlur: 16,
        shadowOffsetY: 2,
      ),
      hovered: ControlLook(
        gradientTop: palette.defaultButtonHovered,
        gradientBottom: palette.defaultButtonTop,
        highlightWidth: 1,
        highlightColor: palette.defaultButtonHighlight,
        shadowColor: palette.shadow,
        shadowBlur: 16,
        shadowOffsetY: 4,
      ),
      pressed: ControlLook(
        gradientTop: palette.defaultButtonPressed,
        gradientBottom: palette.defaultButtonPressed,
      ),
      disabled: ControlLook(
        gradientTop: palette.accentDisabled,
        gradientBottom: palette.accentDisabled,
      ),
    );

/// The line around a control that is touched, in every state of it.
///
/// A control that holds the focus takes the accent, so the place where the
/// keyboard works is seen at once, and the ring around the control tells it
/// apart from a control that was clicked. A control that cannot be used keeps
/// a line that is barely there.
StateValue<Color> _interactiveBorder(TactilePalette palette) => StateValue(
  normal: palette.border,
  hovered: palette.borderStrong,
  pressed: palette.borderStrong,
  focused: palette.accent,
  disabled: palette.disabledBorder,
);

/// The line along the lower edge of a control that is touched, in every state
/// of it.
///
/// The lower edge is darker than the upper one: it is the edge that meets the
/// surface, so it reads as the shadow under the control. A control that cannot
/// used keeps the faint line of its whole outline.
StateValue<Color> _interactiveBorderBottom(TactilePalette palette) =>
    StateValue(
      normal: palette.borderBottom,
      hovered: palette.borderBottom,
      pressed: palette.borderBottom,
      focused: palette.accentPressed,
      disabled: palette.disabledBorder,
    );

/// The line around a field, in every state of it.
///
/// A field that holds the focus takes the accent, so the place where the
/// keyboard works is seen at once.
StateValue<Color> _fieldBorder(TactilePalette palette) => StateValue(
  normal: palette.border,
  hovered: palette.borderStrong,
  pressed: palette.borderStrong,
  focused: palette.accent,
  disabled: palette.border,
);

/// The fill of a row and of a flat item, in every state of it.
StateValue<Color> _rowFill(TactilePalette palette) => StateValue(
  normal: const Color(0x00000000),
  hovered: palette.hover,
  pressed: palette.hover,
  disabled: const Color(0x00000000),
);

/// The styles of a palette.
List<Style<dynamic>> _styles(TactilePalette palette) => [
  Style<Window>(
    setters: [
      DuiSetter(
        Window.backgroundProperty,
        StateValue.constant(palette.surfaceBase),
      ),
      // A window without the frame of the system rounds its corners, and a
      // hairline tells it from the desktop under it. The corners are curves of
      // their own, so the window looks soft and whole.
      DuiSetter(Window.cornerRadiusProperty, Radii.r12),
      DuiSetter(Window.cornerSmoothingProperty, CornerSmoothing.squircle),
      DuiSetter(Window.borderColorProperty, const Color(0x26000000)),
    ],
  ),
  Style<Control>(
    setters: [
      DuiSetter(
        Control.focusRingColorProperty,
        StateValue.constant(palette.focusRing),
      ),
      // The ring of the focus is a solid line around the control and not a
      // halo: it stands 2.5 pixels away from the edge of the control, it is
      // 3 pixels wide and it comes only with the keyboard.
      DuiSetter(Control.focusRingGlowProperty, 0.0),
      DuiSetter(Control.focusRingWidthProperty, 3.0),
      DuiSetter(Control.focusRingOffsetProperty, 2.5),
      DuiSetter(Control.focusRingKeyboardOnlyProperty, true),
    ],
  ),

  // The text.
  Style<Label>(
    setters: [
      DuiSetter(Label.colorProperty, StateValue.constant(palette.text)),
    ],
  ),
  Style<SelectableLabel>(
    setters: [
      DuiSetter(
        SelectableLabel.colorProperty,
        StateValue.constant(palette.text),
      ),
      DuiSetter(
        SelectableLabel.selectionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(
        SelectableLabel.caretColorProperty,
        StateValue.constant(palette.text),
      ),
    ],
  ),
  Style<RichText>(
    setters: [
      DuiSetter(RichText.colorProperty, StateValue.constant(palette.text)),
    ],
  ),
  Style<TextView>(
    setters: [
      DuiSetter(TextView.colorProperty, StateValue.constant(palette.text)),
      DuiSetter(
        TextView.backgroundProperty,
        StateValue.constant(palette.surfaceElevated),
      ),
      DuiSetter(
        TextView.selectionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(TextView.caretColorProperty, StateValue.constant(palette.text)),
      DuiSetter(
        TextView.compositionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(
        TextView.compositionUnderlineColorProperty,
        StateValue.constant(palette.accent),
      ),
    ],
  ),
  Style<Icon>(
    setters: [DuiSetter(Icon.colorProperty, StateValue.constant(palette.text))],
  ),
  Style<Hyperlink>(
    setters: [
      DuiSetter(
        Hyperlink.colorProperty,
        StateValue(
          normal: palette.accent,
          hovered: palette.accentHovered,
          pressed: palette.accentPressed,
          disabled: palette.disabledText,
        ),
      ),
    ],
  ),

  // The controls that are touched.
  Style<Button>(
    setters: [
      DuiSetter(
        Button.backgroundProperty,
        StateValue(
          normal: palette.surfaceInteractive,
          hovered: palette.interactiveHovered,
          pressed: palette.interactivePressed,
          disabled: palette.disabledFill,
        ),
      ),
      DuiSetter(
        Button.defaultButtonBackgroundProperty,
        StateValue(
          normal: palette.defaultButtonBottom,
          hovered: palette.defaultButtonHovered,
          pressed: palette.defaultButtonPressed,
          disabled: palette.accentDisabled,
        ),
      ),
      DuiSetter(Button.defaultButtonLookProperty, _defaultButtonLook(palette)),
      DuiSetter(
        Button.defaultButtonBorderColorProperty,
        StateValue.constant(palette.defaultButtonBorder),
      ),
      DuiSetter(
        Button.defaultButtonBorderBottomColorProperty,
        StateValue.constant(palette.defaultButtonBorderBottom),
      ),
      // The default button rests: it keeps the colors of the theme instead of
      // pulsing, so the button that takes the Return key is the one the eye
      // finds first.
      DuiSetter(Button.pulseStrengthProperty, 0.0),
      DuiSetter(Button.lookProperty, _buttonLook(palette)),
      DuiSetter(Button.borderColorProperty, _interactiveBorder(palette)),
      DuiSetter(
        Button.borderBottomColorProperty,
        _interactiveBorderBottom(palette),
      ),
      DuiSetter(Button.borderWidthProperty, 1.0),
      DuiSetter(Button.cornerRadiusProperty, Radii.r8),
      // A button of a desktop is 28 pixels high whatever the height of its
      // text is, and its text stands 12 pixels away from the edges.
      DuiSetter(Button.minHeightProperty, 28.0),
      DuiSetter(
        Button.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s12,
          vertical: Spacing.s4,
        ),
      ),
    ],
  ),
  Style<CheckBox>(
    setters: [
      DuiSetter(
        CheckBox.boxFillColorProperty,
        StateValue.constant(palette.surfaceInteractive),
      ),
      DuiSetter(
        CheckBox.boxBorderColorProperty,
        StateValue(normal: palette.borderStrong, disabled: palette.border),
      ),
      DuiSetter(CheckBox.boxCheckedFillColorProperty, palette.accent),
      DuiSetter(
        CheckBox.checkMarkColorProperty,
        StateValue(normal: palette.onAccent, disabled: palette.disabledText),
      ),
      DuiSetter(
        CheckBox.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(CheckBox.boxRadiusProperty, Radii.r4),
      DuiSetter(CheckBox.boxBorderWidthProperty, 1.0),
    ],
  ),
  Style<RadioButton<dynamic>>(
    setters: [
      DuiSetter(
        RadioButton.circleFillColorProperty,
        StateValue.constant(palette.surfaceInteractive),
      ),
      DuiSetter(
        RadioButton.circleColorProperty,
        StateValue(normal: palette.borderStrong, disabled: palette.border),
      ),
      DuiSetter(
        RadioButton.dotColorProperty,
        StateValue(normal: palette.accent, disabled: palette.disabledText),
      ),
      DuiSetter(
        RadioButton.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
    ],
  ),
  Style<Switch>(
    setters: [
      DuiSetter(
        Switch.trackOnColorProperty,
        StateValue(normal: palette.accent, disabled: palette.track),
      ),
      DuiSetter(
        Switch.trackOffColorProperty,
        StateValue(normal: palette.track, disabled: palette.track),
      ),
      DuiSetter(
        Switch.trackBorderColorProperty,
        StateValue(normal: palette.border, disabled: palette.border),
      ),
      DuiSetter(
        Switch.thumbColorProperty,
        StateValue(normal: palette.thumbFill, disabled: palette.disabledText),
      ),
      DuiSetter(
        Switch.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(Switch.lookProperty, StateValue.constant(_ballLook(palette))),
    ],
  ),
  Style<Slider>(
    setters: [
      DuiSetter(Slider.trackColorProperty, StateValue.constant(palette.track)),
      DuiSetter(
        Slider.accentColorProperty,
        StateValue.constant(palette.accent),
      ),
      DuiSetter(
        Slider.thumbColorProperty,
        StateValue.constant(palette.thumbFill),
      ),
      DuiSetter(
        Slider.thumbBorderColorProperty,
        StateValue.constant(palette.thumbBorder),
      ),
      DuiSetter(Slider.thumbBorderWidthProperty, 1.0),
      DuiSetter(
        Slider.lookProperty,
        StateValue.constant(_sliderThumbLook(palette)),
      ),
    ],
  ),
  Style<ProgressBar>(
    setters: [
      DuiSetter(
        ProgressBar.trackColorProperty,
        StateValue.constant(palette.track),
      ),
      DuiSetter(
        ProgressBar.accentColorProperty,
        StateValue.constant(palette.accent),
      ),
      DuiSetter(
        ProgressBar.lookProperty,
        StateValue.constant(_accentLook(palette)),
      ),
    ],
  ),
  Style<ScrollBar>(
    setters: [
      // The bar of a scrollable area floats over the canvas: its track is
      // invisible, and its thumb is a thin capsule of the color of the text of
      // the theme, so it does not look like a black stripe at the edge of the
      // canvas.
      DuiSetter(
        ScrollBar.trackColorProperty,
        StateValue.constant(Color(0x00000000)),
      ),
      DuiSetter(
        ScrollBar.thumbColorProperty,
        StateValue(
          normal: palette.text.withAlpha(0x38),
          hovered: palette.text.withAlpha(0x61),
        ),
      ),
      // The thumb of the bar is a capsule: the radius is cut off by the half
      // of its width, so the radius of a thousand is enough.
      DuiSetter(ScrollBar.thumbRadiusProperty, 999.0),
      DuiSetter(
        ScrollBar.thumbThicknessProperty,
        StateValue(normal: 6.0, hovered: 8.0),
      ),
      DuiSetter(
        ScrollBar.arrowColorProperty,
        StateValue.constant(palette.mutedText),
      ),
      DuiSetter(ScrollBar.showsArrowsProperty, false),
    ],
  ),
  Style<Separator>(
    setters: [
      DuiSetter(
        Separator.colorProperty,
        StateValue.constant(palette.hairlineDivider),
      ),
    ],
  ),

  // The fields.
  Style<TextBox>(
    setters: [
      DuiSetter(
        TextBox.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(
        TextBox.backgroundProperty,
        StateValue.constant(palette.surfaceInteractive),
      ),
      DuiSetter(
        TextBox.selectionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(TextBox.caretColorProperty, StateValue.constant(palette.text)),
      DuiSetter(
        TextBox.compositionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(
        TextBox.compositionUnderlineColorProperty,
        StateValue.constant(palette.accent),
      ),
      DuiSetter(TextBox.cornerRadiusProperty, Radii.r8),
      DuiSetter(TextBox.borderColorProperty, _fieldBorder(palette)),
      DuiSetter(TextBox.borderWidthProperty, 1.0),
      DuiSetter(
        TextBox.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s8,
          vertical: Spacing.s4,
        ),
      ),
    ],
  ),
  Style<TextArea>(
    setters: [
      DuiSetter(
        TextArea.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(
        TextArea.backgroundProperty,
        StateValue.constant(palette.surfaceInteractive),
      ),
      DuiSetter(
        TextArea.selectionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(TextArea.caretColorProperty, StateValue.constant(palette.text)),
      DuiSetter(
        TextArea.compositionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(
        TextArea.compositionUnderlineColorProperty,
        StateValue.constant(palette.accent),
      ),
      DuiSetter(TextArea.cornerRadiusProperty, Radii.r8),
      DuiSetter(TextArea.borderColorProperty, _fieldBorder(palette)),
      DuiSetter(TextArea.borderWidthProperty, 1.0),
      DuiSetter(
        TextArea.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s8,
          vertical: Spacing.s4,
        ),
      ),
    ],
  ),
  Style<SearchField>(
    setters: [
      DuiSetter(
        SearchField.clearColorProperty,
        StateValue(normal: palette.mutedText, disabled: palette.disabledText),
      ),
    ],
  ),
  Style<NumberField>(
    setters: [
      DuiSetter(
        NumberField.spinColorProperty,
        StateValue(normal: palette.mutedText, disabled: palette.disabledText),
      ),
    ],
  ),
  Style<AutoCompleteBox>(
    setters: [
      DuiSetter(AutoCompleteBox.suggestionColorProperty, palette.text),
      DuiSetter(AutoCompleteBox.chosenSuggestionColorProperty, palette.text),
      DuiSetter(
        AutoCompleteBox.chosenSuggestionBackgroundProperty,
        palette.selection,
      ),
      DuiSetter(
        AutoCompleteBox.suggestionBackgroundProperty,
        palette.surfaceElevated,
      ),
      DuiSetter(AutoCompleteBox.suggestionBorderColorProperty, palette.border),
      DuiSetter(AutoCompleteBox.suggestionBorderWidthProperty, 1.0),
    ],
  ),
  Style<ComboBox>(
    setters: [
      DuiSetter(
        ComboBox.backgroundProperty,
        StateValue(
          normal: palette.surfaceInteractive,
          hovered: palette.interactiveHovered,
          pressed: palette.interactivePressed,
          disabled: palette.surfaceInteractive,
        ),
      ),
      DuiSetter(ComboBox.borderColorProperty, _interactiveBorder(palette)),
      DuiSetter(ComboBox.borderWidthProperty, 1.0),
      DuiSetter(ComboBox.cornerRadiusProperty, Radii.r8),
      DuiSetter(
        ComboBox.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(ComboBox.lookProperty, _interactiveLook(palette)),
      DuiSetter(
        ComboBox.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s12,
          vertical: Spacing.s4,
        ),
      ),
    ],
  ),
  Style<PickerField>(
    setters: [
      DuiSetter(
        PickerField.backgroundProperty,
        StateValue(
          normal: palette.surfaceInteractive,
          hovered: palette.interactiveHovered,
          pressed: palette.interactivePressed,
          disabled: palette.surfaceInteractive,
        ),
      ),
      DuiSetter(PickerField.borderColorProperty, _interactiveBorder(palette)),
      DuiSetter(PickerField.borderWidthProperty, 1.0),
      DuiSetter(PickerField.cornerRadiusProperty, Radii.r8),
      DuiSetter(
        PickerField.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(PickerField.lookProperty, _interactiveLook(palette)),
      DuiSetter(
        PickerField.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s12,
          vertical: Spacing.s4,
        ),
      ),
      DuiSetter(PickerField.popupBackgroundProperty, palette.surfaceElevated),
      DuiSetter(PickerField.popupBorderColorProperty, palette.border),
      DuiSetter(PickerField.popupBorderWidthProperty, 1.0),
      DuiSetter(PickerField.popupTextColorProperty, palette.text),
      DuiSetter(PickerField.popupMutedColorProperty, palette.mutedText),
      DuiSetter(PickerField.popupChosenColorProperty, palette.accent),
      DuiSetter(PickerField.popupChosenBackgroundProperty, palette.selection),
    ],
  ),

  // The surfaces.
  Style<Surface>(
    setters: [
      DuiSetter(
        Surface.backgroundProperty,
        StateValue.constant(palette.surfaceElevated),
      ),
      DuiSetter(
        Surface.lookProperty,
        StateValue.constant(_elevatedLook(palette)),
      ),
      DuiSetter(
        Surface.borderColorProperty,
        StateValue.constant(palette.cardBorder),
      ),
      DuiSetter(Surface.borderWidthProperty, 1.0),
      DuiSetter(Surface.cornerRadiusProperty, Radii.r12),
      DuiSetter(Surface.cornerSmoothingProperty, CornerSmoothing.squircle),
      DuiSetter(Surface.paddingProperty, const EdgeInsets.all(Spacing.s16)),
    ],
  ),

  // The palette of the commands.
  Style<CommandPalette>(
    setters: [
      // The veil that stands over the content of the window is the black of
      // the theme at forty-five percent: the content under it stands back and
      // the palette stands in front of it.
      DuiSetter(CommandPalette.scrimColorProperty, const Color(0x73000000)),
      // The row that stands out takes the accent of the theme.
      DuiSetter(
        CommandPalette.highlightColorProperty,
        StateValue.constant(palette.selection),
      ),
    ],
  ),
  Style<Border>(
    setters: [
      DuiSetter(
        Border.colorProperty,
        StateValue.constant(palette.surfaceElevated),
      ),
      DuiSetter(
        Border.borderColorProperty,
        StateValue.constant(palette.cardBorder),
      ),
      DuiSetter(Border.borderWidthProperty, 1.0),
      DuiSetter(Border.cornerRadiusProperty, Radii.r12),
      DuiSetter(Border.paddingProperty, EdgeInsets.zero),
      DuiSetter(
        Border.lookProperty,
        StateValue.constant(_elevatedLook(palette)),
      ),
    ],
  ),
  Style<GroupBox>(
    setters: [
      DuiSetter(
        GroupBox.headerColorProperty,
        StateValue.constant(palette.text),
      ),
      DuiSetter(
        GroupBox.borderColorProperty,
        StateValue.constant(palette.border),
      ),
      DuiSetter(GroupBox.borderWidthProperty, 1.0),
      DuiSetter(GroupBox.cornerRadiusProperty, Radii.r12),
      DuiSetter(GroupBox.paddingProperty, const EdgeInsets.all(Spacing.s8)),
    ],
  ),
  Style<Dialog>(
    setters: [
      DuiSetter(
        Dialog.backgroundProperty,
        StateValue.constant(palette.surfaceElevated),
      ),
      DuiSetter(
        Dialog.borderColorProperty,
        StateValue.constant(palette.border),
      ),
      DuiSetter(Dialog.borderWidthProperty, 1.0),
      DuiSetter(Dialog.cornerRadiusProperty, Radii.r12),
      DuiSetter(Dialog.cornerSmoothingProperty, CornerSmoothing.squircle),
      DuiSetter(Dialog.paddingProperty, const EdgeInsets.all(Spacing.s24)),
      DuiSetter(Dialog.titleFontSizeProperty, 16.0),
      DuiSetter(Dialog.titleFontWeightProperty, 600),
      // The title stands over the text that it names, and the buttons of the
      // answer are a group of their own.
      DuiSetter(Dialog.titleGapProperty, Spacing.s8),
      DuiSetter(Dialog.actionsGapProperty, Spacing.s24),
      DuiSetter(Dialog.groupGapProperty, Spacing.s24),
      // A sheet stands at the bottom of the window: only its upper corners
      // are round, the handle above them tells the user that the sheet can be
      // dragged away, and the shadow under it falls up.
      DuiSetter(Dialog.sheetCornerRadiusProperty, 16.0),
      DuiSetter(Dialog.handleColorProperty, palette.mutedText.withAlpha(0x59)),
      DuiSetter(Dialog.sheetShadowColorProperty, palette.popoverShadow),
      DuiSetter(
        Dialog.lookProperty,
        StateValue.constant(_elevatedLook(palette)),
      ),
    ],
  ),
  Style<Toast>(
    setters: [
      DuiSetter(Toast.backgroundProperty, palette.surfaceElevated),
      DuiSetter(Toast.borderColorProperty, palette.border),
      DuiSetter(Toast.borderWidthProperty, 1.0),
      DuiSetter(Toast.cornerRadiusProperty, Radii.r12),
      DuiSetter(Toast.cornerSmoothingProperty, CornerSmoothing.squircle),
      DuiSetter(Toast.paddingProperty, const EdgeInsets.all(Spacing.s12)),
      DuiSetter(
        Toast.lookProperty,
        StateValue.constant(_elevatedLook(palette)),
      ),
    ],
  ),
  Style<TooltipCard>(
    setters: [
      DuiSetter(
        TooltipCard.backgroundProperty,
        StateValue.constant(palette.surfaceElevated),
      ),
      DuiSetter(TooltipCard.colorProperty, StateValue.constant(palette.text)),
      DuiSetter(TooltipCard.cornerRadiusProperty, Radii.r8),
      DuiSetter(
        TooltipCard.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s8,
          vertical: Spacing.s4,
        ),
      ),
      DuiSetter(
        TooltipCard.lookProperty,
        StateValue.constant(_popupLook(palette)),
      ),
    ],
  ),
  Style<PopupLayer>(
    setters: [
      DuiSetter(PopupLayer.arrowColorProperty, palette.surfaceElevated),
      DuiSetter(PopupLayer.arrowBorderColorProperty, palette.border),
    ],
  ),
  Style<SplitViewBase>(
    setters: [
      // The line of the border is a hairline: the two parts of the window are
      // told apart by the step of the lightness under them, so the line only
      // has to mark the place of the border.
      DuiSetter(
        SplitViewBase.handleColorProperty,
        StateValue.constant(palette.hairlineDivider),
      ),
      // The band around the line takes the pointer, so the line stands out
      // under the pointer after it has rested over it for a moment.
      DuiSetter(SplitViewBase.handleWidthProperty, 6.0),
      DuiSetter(
        SplitViewBase.handleHoverColorProperty,
        palette.accent.withAlpha(0x99),
      ),
      DuiSetter(
        SplitViewBase.handleHoverDelayProperty,
        const Duration(milliseconds: 120),
      ),
      DuiSetter(SplitViewBase.shadowColorProperty, palette.shadow),
      DuiSetter(SplitViewBase.shadowBlurProperty, 16.0),
    ],
  ),
  Style<NavigationSplitView>(
    setters: [
      // The sidebar of the window is the deepest layer of it: it stands under
      // the canvas of the content.
      DuiSetter(NavigationSplitView.sidebarBackgroundProperty, palette.sidebar),
    ],
  ),
  Style<OverlaySplitView>(
    setters: [
      DuiSetter(
        OverlaySplitView.overlayBackgroundProperty,
        palette.surfaceElevated,
      ),
    ],
  ),

  // The lists.
  Style<ListView>(
    setters: [
      DuiSetter(
        ListView.selectionColorProperty,
        StateValue(normal: palette.selectionMuted, focused: palette.selection),
      ),
      DuiSetter(ListView.hoverColorProperty, _rowFill(palette)),
      DuiSetter(ListView.rowHeightProperty, 28.0),
    ],
  ),
  Style<ListBox>(
    setters: [
      DuiSetter(
        ListBox.backgroundColorProperty,
        StateValue.constant(palette.surfaceInteractive),
      ),
      DuiSetter(
        ListBox.borderColorProperty,
        StateValue.constant(palette.border),
      ),
      DuiSetter(ListBox.borderWidthProperty, 1.0),
      DuiSetter(ListBox.cornerRadiusProperty, Radii.r12),
      DuiSetter(
        ListBox.separatorColorProperty,
        StateValue.constant(palette.hairlineDivider),
      ),
    ],
  ),
  Style<TreeView>(
    setters: [
      DuiSetter(
        TreeView.selectionColorProperty,
        StateValue(normal: palette.selectionMuted, focused: palette.selection),
      ),
      DuiSetter(TreeView.hoverColorProperty, _rowFill(palette)),
      DuiSetter(
        TreeView.markerColorProperty,
        StateValue.constant(palette.mutedText),
      ),
      DuiSetter(
        TreeView.guideColorProperty,
        StateValue.constant(palette.hairlineDivider),
      ),
      DuiSetter(TreeView.rowHeightProperty, 28.0),
    ],
  ),
  Style<DataGrid<dynamic>>(
    setters: [
      DuiSetter(DataGrid.labelColorProperty, StateValue.constant(palette.text)),
      DuiSetter(
        DataGrid.headerLabelColorProperty,
        StateValue.constant(palette.mutedText),
      ),
      DuiSetter(DataGrid.headerBackgroundColorProperty, palette.track),
      DuiSetter(DataGrid.dividerColorProperty, palette.border),
      DuiSetter(
        DataGrid.selectionColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(DataGrid.hoverColorProperty, _rowFill(palette)),
      DuiSetter(DataGrid.sortIndicatorColorProperty, palette.mutedText),
      DuiSetter(DataGrid.cellPaddingProperty, Spacing.s8),
    ],
  ),

  // The menus.
  Style<Menu>(
    setters: [
      DuiSetter(
        Menu.backgroundProperty,
        StateValue.constant(palette.surfaceElevated),
      ),
      DuiSetter(
        Menu.borderColorProperty,
        StateValue.constant(palette.hairlineDivider),
      ),
      DuiSetter(Menu.borderWidthProperty, 1.0),
      DuiSetter(Menu.cornerRadiusProperty, Radii.r12),
      DuiSetter(Menu.cornerSmoothingProperty, CornerSmoothing.squircle),
      DuiSetter(Menu.lookProperty, StateValue.constant(_popoverLook(palette))),
    ],
  ),
  Style<MenuItem>(
    setters: [
      DuiSetter(
        MenuItem.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(
        MenuItem.highlightColorProperty,
        StateValue.constant(palette.selection),
      ),
      DuiSetter(MenuItem.separatorColorProperty, palette.border),
      // Every row keeps the column of the mark of its state while at least
      // one row of the menu shows a mark, so the text of every row stands on
      // one line, and the plate under the pointer stands 4 pixels inside the
      // row: the corners of the plate and the corners of the menu stay
      // concentric.
      DuiSetter(MenuItem.checkWidthProperty, 20.0),
      DuiSetter(MenuItem.checkGapProperty, Spacing.s8),
      DuiSetter(MenuItem.highlightRadiusProperty, Radii.r8),
      DuiSetter(MenuItem.highlightInsetProperty, Spacing.s4),
      // A menu without a mark keeps no column, so the text of its rows stands
      // 10 pixels from the edge of the row, and the line of a separator starts
      // where the text of the rows starts.
      DuiSetter(MenuItem.itemPaddingProperty, 10.0),
      DuiSetter(MenuItem.separatorInsetProperty, 10.0),
      // The widest text and the widest hotkey of a menu never come closer than
      // 24 pixels, whatever rows they stand in.
      DuiSetter(MenuItem.hotkeyGapProperty, Spacing.s24),
    ],
  ),
  Style<MenuBar>(
    setters: [
      DuiSetter(MenuBar.backgroundProperty, palette.surfaceBase),
      DuiSetter(MenuBar.lookProperty, StateValue.constant(const ControlLook())),
    ],
  ),
  Style<MenuBarItem>(
    setters: [
      DuiSetter(
        MenuBarItem.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(
        MenuBarItem.highlightColorProperty,
        StateValue.constant(palette.selection),
      ),
      // The plate of a title that stands out is a rounded plate, and it keeps
      // four pixels away from the edges of the strip that holds the bar.
      DuiSetter(MenuBarItem.highlightCornerRadiusProperty, 6.0),
      DuiSetter(
        MenuBarItem.highlightInsetProperty,
        const EdgeInsets.symmetric(vertical: 4),
      ),
      // The menu of a title opens four pixels below the strip, so the plate of
      // the title and the menu of it do not touch each other.
      DuiSetter(MenuBarItem.popupGapProperty, 4.0),
    ],
  ),

  // The tabs.
  Style<TabControl>(
    setters: [
      DuiSetter(
        TabControl.labelColorProperty,
        StateValue.constant(palette.mutedText),
      ),
      DuiSetter(
        TabControl.selectedLabelColorProperty,
        StateValue.constant(palette.text),
      ),
      DuiSetter(TabControl.underlineColorProperty, palette.accent),
      DuiSetter(TabControl.dividerColorProperty, palette.border),
      DuiSetter(
        TabControl.closeColorProperty,
        StateValue(normal: palette.mutedText, hovered: palette.text),
      ),
      DuiSetter(
        TabControl.newTabColorProperty,
        StateValue(normal: palette.mutedText, hovered: palette.text),
      ),
    ],
  ),
  Style<TabBar>(
    setters: [
      // The strip of the tabs is the chrome of the window: it stands on the
      // base surface, and a hairline tells it from the canvas under it.
      DuiSetter(TabBar.backgroundProperty, palette.surfaceBase),
      DuiSetter(TabBar.dividerColorProperty, palette.hairlineDivider),
      DuiSetter(TabBar.minHeightProperty, _tabBarHeight),
    ],
  ),
  Style<HeaderBar>(
    setters: [
      // The title bar of the window is the chrome of the window: it stands on
      // the base surface, and a hairline tells it from the canvas under it.
      DuiSetter(HeaderBar.backgroundProperty, palette.surfaceBase),
      DuiSetter(HeaderBar.bottomBorderColorProperty, palette.hairlineDivider),
      // The tools of the bar and the buttons of the window are two groups of
      // buttons, so a thin line tells them from each other.
      DuiSetter(
        HeaderBar.controlsDividerColorProperty,
        palette.hairlineDivider,
      ),
      DuiSetter(HeaderBar.heightProperty, _headerBarHeight),
      DuiSetter(HeaderBar.horizontalPaddingProperty, 10.0),
      DuiSetter(HeaderBar.itemSpacingProperty, 6.0),
      DuiSetter(HeaderBar.sectionGapProperty, 12.0),
      DuiSetter(HeaderBar.controlHeightProperty, 28.0),
      // The buttons of the window take the whole height of the bar and stand
      // at its edge, so they touch the frame of the window.
      DuiSetter(HeaderBar.controlsHeightProperty, _headerBarHeight),
      DuiSetter(HeaderBar.controlsButtonWidthProperty, 46.0),
      DuiSetter(HeaderBar.controlsGapProperty, 8.0),
      // The buttons of the window are the round buttons of GNOME: they
      // stand in the bar with a room around them.
      DuiSetter(HeaderBar.controlsButtonSizeProperty, 26.0),
      DuiSetter(HeaderBar.controlsButtonGapProperty, 2.0),
      DuiSetter(HeaderBar.controlsMarginProperty, 6.0),
      DuiSetter(HeaderBar.controlsIconSizeProperty, 10.0),
      DuiSetter(HeaderBar.controlsIconWidthProperty, 1.2),
      DuiSetter(HeaderBar.controlsIconColorProperty, palette.text),
      DuiSetter(
        HeaderBar.controlsHoverFillProperty,
        palette.windowControlHover,
      ),
      DuiSetter(
        HeaderBar.controlsPressedFillProperty,
        palette.windowControlPressed,
      ),
      DuiSetter(
        HeaderBar.controlsCloseHoverFillProperty,
        palette.windowControlCloseHover,
      ),
      DuiSetter(
        HeaderBar.controlsClosePressedFillProperty,
        palette.windowControlClosePressed,
      ),
      DuiSetter(
        HeaderBar.controlsCloseIconColorProperty,
        const Color(0xFFFFFFFF),
      ),
    ],
  ),
  Style<TabButton>(
    setters: [
      DuiSetter(
        TabButton.labelColorProperty,
        StateValue.constant(palette.mutedText),
      ),
      DuiSetter(
        TabButton.selectedLabelColorProperty,
        StateValue.constant(palette.text),
      ),
      DuiSetter(TabButton.hoverColorProperty, _rowFill(palette)),
      DuiSetter(
        TabButton.closeColorProperty,
        StateValue(normal: palette.mutedText, hovered: palette.text),
      ),
      // The tab is attached to the surface it opens: the upper corners are
      // round, the lower ones are square, and the chosen tab takes the color
      // of the canvas, so the tab and the canvas read as one piece.
      DuiSetter(TabButton.cornerRadiusProperty, Radii.r8),
      DuiSetter(TabButton.bottomCornerRadiusProperty, Radii.none),
      DuiSetter(
        TabButton.selectedFillProperty,
        StateValue.constant(palette.surfaceElevated),
      ),
      DuiSetter(
        TabButton.borderColorProperty,
        StateValue.constant(palette.hairlineDivider),
      ),
      DuiSetter(TabButton.borderWidthProperty, 1.0),
      // The line of the accent under the chosen page belongs to the tabs that
      // stand free; a tab that is attached to the canvas needs no line.
      DuiSetter(TabButton.underlineWidthProperty, 0.0),
      // The cross of a tab is small and thin, it stands 10 pixels after the
      // title, and a round plate of 16 pixels stands behind it while the
      // pointer is over the cross itself.
      DuiSetter(TabButton.closeSizeProperty, 9.0),
      DuiSetter(TabButton.closeStrokeWidthProperty, 1.2),
      DuiSetter(TabButton.closeGapProperty, 10.0),
      DuiSetter(TabButton.closeHoverSizeProperty, Spacing.s16),
      DuiSetter(
        TabButton.closeHoverColorProperty,
        StateValue.constant(palette.hover),
      ),
      // The room of a tab is 12 pixels before the title and 8 pixels after the
      // cross, so the cross stands the same way from the edge of the tab as
      // the title does.
      DuiSetter(
        TabButton.paddingProperty,
        const EdgeInsets.only(
          left: Spacing.s12,
          right: Spacing.s8,
          top: Spacing.s4,
          bottom: Spacing.s4,
        ),
      ),
      DuiSetter(TabButton.gapProperty, Spacing.s4),
      // A tab is never wider than 200 pixels and never narrower than 60, and
      // the chosen tab is never narrower than 96: a long name of a file is cut
      // with an ellipsis that ends 8 pixels before the cross, and the cross
      // keeps its place at the end of the tab. The hint of a tab that was cut
      // shows the whole title while the pointer rests on it.
      DuiSetter(TabButton.maxTabWidthProperty, 200.0),
      DuiSetter(TabButton.minTabWidthProperty, 60.0),
      DuiSetter(TabButton.selectedMinTabWidthProperty, 96.0),
      DuiSetter(TabButton.ellipsisGapProperty, 8.0),
    ],
  ),

  // The small parts.
  Style<Badge>(
    setters: [
      DuiSetter(Badge.backgroundProperty, StateValue.constant(palette.accent)),
      DuiSetter(Badge.colorProperty, StateValue.constant(palette.onAccent)),
      DuiSetter(Badge.cornerRadiusProperty, Radii.r8),
      DuiSetter(
        Badge.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s4,
          vertical: Spacing.s4,
        ),
      ),
    ],
  ),
  Style<Chip>(
    setters: [
      DuiSetter(
        Chip.backgroundProperty,
        StateValue(
          normal: palette.surfaceInteractive,
          hovered: palette.interactiveHovered,
          pressed: palette.interactivePressed,
          disabled: palette.surfaceInteractive,
        ),
      ),
      DuiSetter(
        Chip.colorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(Chip.borderColorProperty, _interactiveBorder(palette)),
      DuiSetter(Chip.borderWidthProperty, 1.0),
      DuiSetter(Chip.cornerRadiusProperty, Radii.r8),
      DuiSetter(
        Chip.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s12,
          vertical: Spacing.s4,
        ),
      ),
      DuiSetter(Chip.lookProperty, _interactiveLook(palette)),
    ],
  ),
  Style<StatusBar>(
    setters: [
      DuiSetter(
        StatusBar.colorProperty,
        StateValue.constant(palette.mutedText),
      ),
      DuiSetter(StatusBar.backgroundProperty, palette.surfaceBase),
      DuiSetter(
        StatusBar.lookProperty,
        StateValue.constant(const ControlLook()),
      ),
      // The bar of the state is the chrome of the window: it keeps its height,
      // takes the small font of a caption and is told from the canvas above it
      // with a hairline.
      DuiSetter(StatusBar.minHeightProperty, _statusBarHeight),
      DuiSetter(StatusBar.fontSizeProperty, _captionSize),
      DuiSetter(StatusBar.borderColorProperty, palette.hairlineDivider),
      DuiSetter(StatusBar.borderWidthProperty, 1.0),
      // The message and the part at the end of the bar keep 12 pixels from the
      // edges of the window, so the last word of the bar never comes close to
      // the round corner of the window.
      DuiSetter(
        StatusBar.paddingProperty,
        const EdgeInsets.symmetric(horizontal: Spacing.s12),
      ),
    ],
  ),
  Style<Expander>(
    setters: [
      DuiSetter(
        Expander.titleColorProperty,
        StateValue(normal: palette.text, disabled: palette.disabledText),
      ),
      DuiSetter(
        Expander.arrowColorProperty,
        StateValue(normal: palette.mutedText, disabled: palette.disabledText),
      ),
    ],
  ),
];
