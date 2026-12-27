import 'css.dart';
import 'geometry.dart';
import 'theme.dart';

/// The accent color of the Blueprint themes.
///
/// A program reads the accent of the theme it uses and paints its own accents
/// with it, so a custom control looks like the controls of the toolkit.
const blueprintAccentToken = ThemeToken<Color>('blueprint.accent');

/// The palette of Blueprint.
///
/// The theme paints the controls with the colors of the palette. A program
/// that draws a control of its own takes the colors of the palette, so the
/// control looks like the controls of the toolkit.
///
/// The palette is the palette of Blueprint 6.
abstract final class BlueprintPalette {
  /// The black of the palette.
  static const black = Color(0xFF111418);

  /// The white of the palette.
  static const white = Color(0xFFFFFFFF);

  /// The first dark gray of the palette.
  static const darkGray1 = Color(0xFF1C2127);

  /// The second dark gray of the palette.
  static const darkGray2 = Color(0xFF252A31);

  /// The third dark gray of the palette.
  static const darkGray3 = Color(0xFF2F343C);

  /// The fourth dark gray of the palette.
  static const darkGray4 = Color(0xFF383E47);

  /// The fifth dark gray of the palette.
  static const darkGray5 = Color(0xFF404854);

  /// The first gray of the palette.
  static const gray1 = Color(0xFF5F6B7C);

  /// The second gray of the palette.
  static const gray2 = Color(0xFF738091);

  /// The third gray of the palette.
  static const gray3 = Color(0xFF8F99A8);

  /// The fourth gray of the palette.
  static const gray4 = Color(0xFFABB3BF);

  /// The fifth gray of the palette.
  static const gray5 = Color(0xFFC5CBD3);

  /// The first light gray of the palette.
  static const lightGray1 = Color(0xFFD3D8DE);

  /// The second light gray of the palette.
  static const lightGray2 = Color(0xFFDCE0E5);

  /// The third light gray of the palette.
  static const lightGray3 = Color(0xFFE5E8EB);

  /// The fourth light gray of the palette.
  static const lightGray4 = Color(0xFFEDEFF2);

  /// The fifth light gray of the palette.
  static const lightGray5 = Color(0xFFF6F7F9);

  /// The first blue of the palette.
  static const blue1 = Color(0xFF184A90);

  /// The second blue of the palette.
  static const blue2 = Color(0xFF215DB0);

  /// The third blue of the palette.
  static const blue3 = Color(0xFF2D72D2);

  /// The fourth blue of the palette.
  static const blue4 = Color(0xFF4C90F0);

  /// The fifth blue of the palette.
  static const blue5 = Color(0xFF8ABBFF);

  /// The first green of the palette.
  static const green1 = Color(0xFF165A36);

  /// The second green of the palette.
  static const green2 = Color(0xFF1C6E42);

  /// The third green of the palette.
  static const green3 = Color(0xFF238551);

  /// The fourth green of the palette.
  static const green4 = Color(0xFF32A467);

  /// The first orange of the palette.
  static const orange1 = Color(0xFF77450D);

  /// The second orange of the palette.
  static const orange2 = Color(0xFF935610);

  /// The third orange of the palette.
  static const orange3 = Color(0xFFC87619);

  /// The fourth orange of the palette.
  static const orange4 = Color(0xFFEC9A3C);

  /// The fifth orange of the palette.
  static const orange5 = Color(0xFFFBB360);

  /// The first red of the palette.
  static const red1 = Color(0xFF8E292C);

  /// The second red of the palette.
  static const red2 = Color(0xFFAC2F33);

  /// The third red of the palette.
  static const red3 = Color(0xFFCD4246);

  /// The fourth red of the palette.
  static const red4 = Color(0xFFE76A6E);

  /// The fifth red of the palette.
  static const red5 = Color(0xFFFA999C);
}

/// The table of styles of the light theme of the Blueprint style.
///
/// The table is the table of styles of Blueprint 6, written for the controls
/// of the toolkit. The colors that Blueprint mixes with `color-mix` and
/// `oklch` are written as the plain colors they come to.
const _lightStylesheet = '''
/* The page of the program is the lightest gray of the palette. */
window {
  background: #f6f7f9;
}

/* The ring of the focus is the blue of the primary intent. */
control {
  focus-ring-color: #215db0;
  focus-ring-width: 2px;
}

/* The text of the program. */
label {
  color: #1c2127;
  font-size: 14px;
}

/* The icon of the theme takes the color of the text of the program. */
icon {
  color: #1c2127;
}


/* The tabs: the titles of the headers take the color of the text of the
   program, and the line under the chosen header is the line of the accent. */
tab-control {
  label-color: #1c2127;
  selected-label-color: #1c2127;
  underline-color: #2d72d2;
  divider-color: rgba(17, 20, 24, 0.15);
  font-size: 14px;
}

/* The buttons of the pages: the title of a page that rests is the muted text
   of the program, the title of the chosen page is the text of the program,
   and the line of the accent stands under the chosen page. */
tab-button {
  label-color: #5c7080;
  selected-label-color: #1c2127;
  hover-color: rgba(17, 20, 24, 0.05);
  close-color: #5c7080;
  underline-color: #2d72d2;
  font-size: 14px;
}

tab-bar {
  divider-color: rgba(17, 20, 24, 0.15);
}

/* The table: the text of the cells takes the color of the text of the program,
   the header of the columns is a pale band, and the mark of the sort is the
   accent of the theme. */
data-grid {
  label-color: #1c2127;
  header-label-color: #1c2127;
  header-background-color: rgba(17, 20, 24, 0.05);
  divider-color: rgba(17, 20, 24, 0.15);
  selection-color: rgba(45, 114, 210, 0.15);
  hover-color: rgba(17, 20, 24, 0.05);
  sort-indicator-color: #2d72d2;
  font-size: 14px;
  row-height: 28px;
  header-height: 32px;
}

/* The button of the default intent: the fill of the palette, the frame of the
   button and the shadow under it. */
button {
  background: #f7f8f8;
  border-color: rgba(69, 78, 91, 0.326);
  border-width: 1px;
  border-radius: 4px;
  look: shadow(#0000001a, 2, 0, 1);
}

button:hover {
  background: #eeeff0;
  look: shadow(#00000033, 2, 0, 1);
}

button:active {
  background: #dfe0e2;
}

button:disabled {
  background: rgba(143, 153, 168, 0.2);
  look: shadow(transparent, 0, 0, 0);
}

/* The button of the primary intent. */
button.intent-primary {
  background: #2d72d2;
}

button.intent-primary:hover {
  background: #215db0;
}

button.intent-primary:active {
  background: #184a90;
}

button.intent-primary:disabled {
  background: rgba(45, 114, 210, 0.5);
}

/* The text of the button of the primary intent is white. */
button.intent-primary label {
  color: #ffffff;
}
button.intent-primary icon {
  color: #ffffff;
}

/* The button of the success intent. */
button.intent-success {
  background: #238551;
}

button.intent-success:hover {
  background: #1c6e42;
}

button.intent-success:active {
  background: #165a36;
}

button.intent-success:disabled {
  background: rgba(35, 133, 81, 0.5);
}

button.intent-success label {
  color: #ffffff;
}
button.intent-success icon {
  color: #ffffff;
}

/* The button of the warning intent. Its text is black, because the fill of
   the intent is light. */
button.intent-warning {
  background: #fbb360;
}

button.intent-warning:hover {
  background: #935610;
}

button.intent-warning:active {
  background: #77450d;
}

button.intent-warning:disabled {
  background: rgba(251, 179, 96, 0.5);
}

button.intent-warning label {
  color: #111418;
}
button.intent-warning icon {
  color: #111418;
}

/* The button of the danger intent. */
button.intent-danger {
  background: #cd4246;
}

button.intent-danger:hover {
  background: #ac2f33;
}

button.intent-danger:active {
  background: #8e292c;
}

button.intent-danger:disabled {
  background: rgba(205, 66, 70, 0.5);
}

button.intent-danger label {
  color: #ffffff;
}
button.intent-danger icon {
  color: #ffffff;
}

/* The outline button: no fill, the frame of the theme and no shadow under it.
   The button of the default intent keeps the frame of the theme. */
button.variant-outline {
  background: transparent;
  border-color: rgba(69, 78, 91, 0.326);
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.variant-outline:hover {
  background: rgba(28, 33, 39, 0.05);
}

button.variant-outline:active {
  background: rgba(28, 33, 39, 0.1);
}

button.variant-outline:disabled {
  background: transparent;
  border-color: rgba(69, 78, 91, 0.15);
}

/* The minimal button: neither the fill nor the frame of the theme. */
button.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.variant-minimal:hover {
  background: rgba(28, 33, 39, 0.05);
}

button.variant-minimal:active {
  background: rgba(28, 33, 39, 0.1);
}

button.variant-minimal:disabled {
  background: transparent;
}

/* The outline button of the primary intent: the blue frame of the intent and
   the blue text of the intent. */
button.intent-primary.variant-outline {
  background: transparent;
  border-color: #2d72d2;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-primary.variant-outline:hover {
  background: rgba(45, 114, 210, 0.1);
}

button.intent-primary.variant-outline:active {
  background: rgba(45, 114, 210, 0.2);
}

button.intent-primary.variant-outline:disabled {
  border-color: rgba(45, 114, 210, 0.5);
}

button.intent-primary.variant-outline label {
  color: #2d72d2;
}
button.intent-primary.variant-outline icon {
  color: #2d72d2;
}

/* The minimal button of the primary intent: the blue text of the intent. */
button.intent-primary.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-primary.variant-minimal:hover {
  background: rgba(45, 114, 210, 0.1);
}

button.intent-primary.variant-minimal:active {
  background: rgba(45, 114, 210, 0.2);
}

button.intent-primary.variant-minimal label {
  color: #2d72d2;
}
button.intent-primary.variant-minimal icon {
  color: #2d72d2;
}

/* The outline button of the success intent: the green frame of the intent and
   the green text of the intent. */
button.intent-success.variant-outline {
  background: transparent;
  border-color: #238551;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-success.variant-outline:hover {
  background: rgba(35, 133, 81, 0.1);
}

button.intent-success.variant-outline:active {
  background: rgba(35, 133, 81, 0.2);
}

button.intent-success.variant-outline:disabled {
  border-color: rgba(35, 133, 81, 0.5);
}

button.intent-success.variant-outline label {
  color: #238551;
}
button.intent-success.variant-outline icon {
  color: #238551;
}

/* The minimal button of the success intent: the green text of the intent. */
button.intent-success.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-success.variant-minimal:hover {
  background: rgba(35, 133, 81, 0.1);
}

button.intent-success.variant-minimal:active {
  background: rgba(35, 133, 81, 0.2);
}

button.intent-success.variant-minimal label {
  color: #238551;
}
button.intent-success.variant-minimal icon {
  color: #238551;
}

/* The outline button of the warning intent: the dark orange frame of the
   intent and the dark orange text of the intent. The text of the solid button
   of the intent is black, because the fill of the intent is light. */
button.intent-warning.variant-outline {
  background: transparent;
  border-color: #935610;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-warning.variant-outline:hover {
  background: rgba(147, 86, 16, 0.1);
}

button.intent-warning.variant-outline:active {
  background: rgba(147, 86, 16, 0.2);
}

button.intent-warning.variant-outline:disabled {
  border-color: rgba(147, 86, 16, 0.5);
}

button.intent-warning.variant-outline label {
  color: #935610;
}
button.intent-warning.variant-outline icon {
  color: #935610;
}

/* The minimal button of the warning intent: the dark orange text of the
   intent. */
button.intent-warning.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-warning.variant-minimal:hover {
  background: rgba(147, 86, 16, 0.1);
}

button.intent-warning.variant-minimal:active {
  background: rgba(147, 86, 16, 0.2);
}

button.intent-warning.variant-minimal label {
  color: #935610;
}
button.intent-warning.variant-minimal icon {
  color: #935610;
}

/* The outline button of the danger intent: the red frame of the intent and the
   red text of the intent. */
button.intent-danger.variant-outline {
  background: transparent;
  border-color: #cd4246;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-danger.variant-outline:hover {
  background: rgba(205, 66, 70, 0.1);
}

button.intent-danger.variant-outline:active {
  background: rgba(205, 66, 70, 0.2);
}

button.intent-danger.variant-outline:disabled {
  border-color: rgba(205, 66, 70, 0.5);
}

button.intent-danger.variant-outline label {
  color: #cd4246;
}
button.intent-danger.variant-outline icon {
  color: #cd4246;
}

/* The minimal button of the danger intent: the red text of the intent. */
button.intent-danger.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-danger.variant-minimal:hover {
  background: rgba(205, 66, 70, 0.1);
}

button.intent-danger.variant-minimal:active {
  background: rgba(205, 66, 70, 0.2);
}

button.intent-danger.variant-minimal label {
  color: #cd4246;
}
button.intent-danger.variant-minimal icon {
  color: #cd4246;
}

/* The check box: an empty box with a gray frame, and a blue box with a white
   mark when it is checked. */
check-box {
  color: #1c2127;
  font-size: 14px;
  box-fill-color: transparent;
  box-border-color: #738091;
  box-checked-fill-color: #2d72d2;
  check-mark-color: #ffffff;
  box-radius: 4px;
  box-border-width: 1px;
}

/* The radio button: an empty circle with a gray frame, and a blue circle with
   a white dot when it is checked. */
radio-button {
  color: #1c2127;
  font-size: 14px;
  circle-fill-color: transparent;
  circle-color: #738091;
  circle-checked-fill-color: #2d72d2;
  dot-color: #ffffff;
}

/* The switch: the gray track of the off state and the blue track of the on
   state. */
switch {
  color: #1c2127;
  font-size: 14px;
  track-off-color: rgba(143, 153, 168, 0.3);
  track-on-color: #2d72d2;
  thumb-color: #ffffff;
}

/* The slider: the gray bar of the filled part and the white handle. */
slider {
  track-color: transparent;
  accent-color: rgba(95, 107, 124, 0.2);
  thumb-color: #f7f8f8;
}

/* The progress bar: the gray track and the gray bar of the filled part. */
progress-bar {
  track-color: rgba(95, 107, 124, 0.2);
  accent-color: rgba(95, 107, 124, 0.8);
}

/* The progress bar of the primary intent. */
progress-bar.intent-primary {
  accent-color: #2d72d2;
}

/* The line between the parts of the program. */
separator {
  color: rgba(17, 20, 24, 0.15);
  thickness: 1px;
}

/* The sidebar of the window: the gray of the palette under the page, the
   thin border between it and the content and the shadow under the panel that
   steps over the content. */
navigation-split-view {
  background: #edeff2;
  handle-color: rgba(17, 20, 24, 0.15);
  shadow-color: rgba(17, 20, 24, 0.2);
  shadow-blur: 12px;
}

/* The panel that stands over the content: the white card with the shadow
   under it. */
overlay-split-view {
  background: #ffffff;
  handle-color: rgba(17, 20, 24, 0.15);
  shadow-color: rgba(17, 20, 24, 0.25);
  shadow-blur: 12px;
}

/* The card: the white body, the thin frame and the shadow under it. */
border {
  color: #ffffff;
  border-color: rgba(0, 0, 0, 0.1);
  border-width: 1px;
  border-radius: 4px;
  padding: 20px;
  look: shadow(#0000001a, 3, 0, 1);
}

/* The field of the text: the white body, the thin frame and the blue frame
   under the focus. */
text-box {
  color: #1c2127;
  background: #ffffff;
  caret-color: #1c2127;
  selection-color: rgba(125, 188, 255, 0.6);
  border-color: rgba(17, 20, 24, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
}

text-box:focus {
  border-color: #215db0;
}

/* The layer of the popups: the arrow that points at the owner of the popup
   and the time the popup takes to come and to go. */
popup-layer {
  arrow-size: 8px;
  arrow-color: #ffffff;
  arrow-border-color: rgba(17, 20, 24, 0.2);
  animation-duration: 150ms;
  animation-scale: 0.85;
}

/* The field of a choice: the value of it and the arrow that opens the
   popup. */
picker-field {
  color: #1c2127;
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
  popup-background: #ffffff;
  popup-border-color: rgba(17, 20, 24, 0.2);
  popup-border-width: 1px;
  popup-text-color: #1c2127;
  popup-muted-color: #abb3bf;
  popup-chosen-color: #ffffff;
  popup-chosen-background: #215db0;
}

/* The field of the search: the sign that takes the text away. */
search-field {
  clear-color: #5c6166;
}

/* The field of the number: the signs that change it. */
number-field {
  spin-color: #5c6166;
}

/* The field of the completion: the list of the suggestions under it. */
auto-complete {
  suggestion-color: #1c2127;
  chosen-suggestion-color: #ffffff;
  chosen-suggestion-background: #215db0;
  suggestion-background: #ffffff;
  suggestion-border-color: rgba(17, 20, 24, 0.2);
  suggestion-border-width: 1px;
}

text-area {
  color: #1c2127;
  background: #ffffff;
  caret-color: #1c2127;
  selection-color: rgba(125, 188, 255, 0.6);
  border-color: rgba(17, 20, 24, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
}

text-area:focus {
  border-color: #215db0;
}

/* The list of the choices. */
combo-box {
  color: #1c2127;
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
}

combo-box:focus {
  border-color: #215db0;
}

list-box {
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.2);
  border-width: 1px;
  border-radius: 12px;
  separator-color: rgba(17, 20, 24, 0.08);
}

/* The chosen item of a list and the row under the pointer. The choice of a
   list that does not hold the focus stands back to a neutral color, so the
   screen does not show two accents at once. */
list-view {
  selection-color: rgba(17, 20, 24, 0.08);
  hover-color: rgba(17, 20, 24, 0.04);
  row-height: 28px;
}

list-view:focus {
  selection-color: rgba(45, 114, 210, 0.25);
}

tree-view {
  selection-color: rgba(17, 20, 24, 0.08);
  hover-color: rgba(17, 20, 24, 0.04);
  marker-color: #5f6b7c;
  guide-color: rgba(17, 20, 24, 0.08);
  row-height: 28px;
}

tree-view:focus {
  selection-color: rgba(45, 114, 210, 0.25);
}

/* The menu: the white body, the thin frame and the shadow under it. */
menu {
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.1);
  border-width: 1px;
  border-radius: 4px;
  look: shadow(#0000001a, 15, 0, 10);
}

menu-item {
  color: #1c2127;
  font-size: 14px;
  highlight-color: rgba(143, 153, 168, 0.15);
  separator-color: rgba(17, 20, 24, 0.15);
}

/* The menu bar: the strip of the titles of the menus. */
menu-bar {
  background: #f6f5f4;
}

menu-bar-item {
  color: #1c2127;
  font-size: 14px;
  highlight-color: rgba(17, 20, 24, 0.08);
}

/* The toast: the white card with the thin frame and the shadow under it. The
   title stands above the description, and the sign at the end of the card
   closes the toast. */
toast {
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.1);
  border-width: 1px;
  border-radius: 12px;
  padding: 12px;
  look: shadow(#00000026, 8, 0, 2);
}

toast label.title {
  font-size: 15px;
}

toast label.description {
  color: #5f6b7c;
  font-size: 13px;
}

toast label.close {
  color: #5f6b7c;
}

/* The surface: the white card with the thin frame. The card is a surface that
   stands above the content and casts a shadow on it. */
surface {
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.1);
  border-width: 1px;
  border-radius: 12px;
  padding: 12px;
}

card {
  look: shadow(#00000026, 8, 0, 2);
}

/* The badge: the small red mark with the count in it. */
badge {
  background: #e5484d;
  color: #ffffff;
  font-size: 11px;
  border-radius: 9px;
  padding: 2px 6px;
}

/* The chip: the gray tag with the thin frame and the sign at its end. */
chip {
  background: #eff0f4;
  color: #2b2b2e;
  border-color: rgba(17, 20, 24, 0.1);
  border-width: 1px;
  border-radius: 16px;
  padding: 6px 12px;
  font-size: 13px;
}

/* The hint: the dark card that stands over the content of the window. */
tooltip-card {
  background: #2f343c;
  color: #f6f7f9;
  font-size: 13px;
  border-radius: 6px;
  padding: 6px 10px;
}

/* The dialog: the white card with the thin frame and the shadow under it. The
   dialog stands in the middle of the window over the dimmed content. */
dialog {
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.1);
  border-width: 1px;
  border-radius: 12px;
  padding: 16px;
  look: shadow(#00000026, 16, 0, 4);
}

dialog label.title {
  font-size: 16px;
  color: #1c2127;
}

/* The status bar: the gray strip at the bottom of the window. */
status-bar {
  background: #f6f5f4;
  color: #5f6b7c;
  font-size: 12px;
}

/* The expander: the gray title and the arrow beside it. */
expander {
  title-color: #5f6b7c;
  arrow-color: #5f6b7c;
  header-font-size: 14px;
}

/* The group of the controls: the gray title and the thin frame. */
group-box {
  header-color: #5f6b7c;
  header-font-size: 14px;
  border-color: rgba(17, 20, 24, 0.15);
  border-width: 1px;
  border-radius: 4px;
  padding: 12px;
}

/* The link: the blue text without a line under it. */
hyperlink {
  color: #215db0;
  font-size: 14px;
  is-underlined: false;
}

/* The scroll bar: the gray handle and the gray arrows. */
scroll-bar {
  track-color: transparent;
  thumb-color: #c5cbd3;
  arrow-color: #5f6b7c;
}
''';

/// The table of styles of the dark theme of the Blueprint style.
///
/// The table is the table of styles of Blueprint 6 in the dark mode. The
/// colors that Blueprint mixes with `color-mix` and `oklch` are written as
/// the plain colors they come to.
const _darkStylesheet = '''
/* The page of the program is the black of the palette. */
window {
  background: #111418;
}

/* The ring of the focus is the light blue of the primary intent. */
control {
  focus-ring-color: rgba(138, 187, 255, 0.752);
  focus-ring-width: 2px;
}

/* The text of the program. */
label {
  color: #f6f7f9;
  font-size: 14px;
}

/* The icon of the theme takes the color of the text of the program. */
icon {
  color: #f6f7f9;
}


/* The tabs: the titles of the headers take the color of the text of the
   program, and the line under the chosen header is the line of the accent. */
tab-control {
  label-color: #f6f7f9;
  selected-label-color: #f6f7f9;
  underline-color: #8abbff;
  divider-color: rgba(255, 255, 255, 0.2);
  font-size: 14px;
}

/* The buttons of the pages: the title of a page that rests is the muted text
   of the program, the title of the chosen page is the text of the program,
   and the line of the accent stands under the chosen page. */
tab-button {
  label-color: #abb3bf;
  selected-label-color: #f6f7f9;
  hover-color: rgba(255, 255, 255, 0.06);
  close-color: #abb3bf;
  underline-color: #8abbff;
  font-size: 14px;
}

tab-bar {
  divider-color: rgba(255, 255, 255, 0.2);
}

/* The table: the text of the cells takes the color of the text of the program,
   the header of the columns is a pale band, and the mark of the sort is the
   accent of the theme. */
data-grid {
  label-color: #f6f7f9;
  header-label-color: #f6f7f9;
  header-background-color: rgba(255, 255, 255, 0.06);
  divider-color: rgba(255, 255, 255, 0.2);
  selection-color: rgba(138, 187, 255, 0.2);
  hover-color: rgba(255, 255, 255, 0.06);
  sort-indicator-color: #8abbff;
  font-size: 14px;
  row-height: 28px;
  header-height: 32px;
}

/* The button of the default intent: the fill of the palette, the frame of the
   button and the shadow under it. */
button {
  background: #303740;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  border-radius: 4px;
  look: shadow(#11141833, 2, 0, 1);
}

button:hover {
  background: #252a31;
  look: shadow(#11141866, 2, 0, 1);
}

button:active {
  background: #1d2126;
}

button:disabled {
  background: rgba(143, 153, 168, 0.04);
  look: shadow(transparent, 0, 0, 0);
}

/* The button of the primary intent. */
button.intent-primary {
  background: #2d72d2;
}

button.intent-primary:hover {
  background: #215db0;
}

button.intent-primary:active {
  background: #184a90;
}

button.intent-primary:disabled {
  background: rgba(45, 114, 210, 0.5);
}

button.intent-primary label {
  color: #ffffff;
}
button.intent-primary icon {
  color: #ffffff;
}

/* The button of the success intent. */
button.intent-success {
  background: #238551;
}

button.intent-success:hover {
  background: #1c6e42;
}

button.intent-success:active {
  background: #165a36;
}

button.intent-success:disabled {
  background: rgba(35, 133, 81, 0.5);
}

button.intent-success label {
  color: #ffffff;
}
button.intent-success icon {
  color: #ffffff;
}

/* The button of the warning intent. Its text is black, because the fill of
   the intent is light. */
button.intent-warning {
  background: #fbb360;
}

button.intent-warning:hover {
  background: #935610;
}

button.intent-warning:active {
  background: #77450d;
}

button.intent-warning:disabled {
  background: rgba(251, 179, 96, 0.5);
}

button.intent-warning label {
  color: #111418;
}
button.intent-warning icon {
  color: #111418;
}

/* The button of the danger intent. */
button.intent-danger {
  background: #cd4246;
}

button.intent-danger:hover {
  background: #ac2f33;
}

button.intent-danger:active {
  background: #8e292c;
}

button.intent-danger:disabled {
  background: rgba(205, 66, 70, 0.5);
}

button.intent-danger label {
  color: #ffffff;
}
button.intent-danger icon {
  color: #ffffff;
}

/* The outline button: no fill, the frame of the theme and no shadow under it.
   The button of the default intent keeps the frame of the theme. */
button.variant-outline {
  background: transparent;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.variant-outline:hover {
  background: rgba(255, 255, 255, 0.05);
}

button.variant-outline:active {
  background: rgba(255, 255, 255, 0.1);
}

button.variant-outline:disabled {
  background: transparent;
  border-color: rgba(255, 255, 255, 0.05);
}

/* The minimal button: neither the fill nor the frame of the theme. */
button.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.variant-minimal:hover {
  background: rgba(255, 255, 255, 0.05);
}

button.variant-minimal:active {
  background: rgba(255, 255, 255, 0.1);
}

button.variant-minimal:disabled {
  background: transparent;
}

/* The outline button of the primary intent: the light blue frame of the intent
   and the light blue text of the intent. */
button.intent-primary.variant-outline {
  background: transparent;
  border-color: #8abbff;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-primary.variant-outline:hover {
  background: rgba(138, 187, 255, 0.1);
}

button.intent-primary.variant-outline:active {
  background: rgba(138, 187, 255, 0.2);
}

button.intent-primary.variant-outline:disabled {
  border-color: rgba(138, 187, 255, 0.5);
}

button.intent-primary.variant-outline label {
  color: #8abbff;
}
button.intent-primary.variant-outline icon {
  color: #8abbff;
}

/* The minimal button of the primary intent: the light blue text of the
   intent. */
button.intent-primary.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-primary.variant-minimal:hover {
  background: rgba(138, 187, 255, 0.1);
}

button.intent-primary.variant-minimal:active {
  background: rgba(138, 187, 255, 0.2);
}

button.intent-primary.variant-minimal label {
  color: #8abbff;
}
button.intent-primary.variant-minimal icon {
  color: #8abbff;
}

/* The outline button of the success intent: the light green frame of the
   intent and the light green text of the intent. */
button.intent-success.variant-outline {
  background: transparent;
  border-color: #32a467;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-success.variant-outline:hover {
  background: rgba(50, 164, 103, 0.1);
}

button.intent-success.variant-outline:active {
  background: rgba(50, 164, 103, 0.2);
}

button.intent-success.variant-outline:disabled {
  border-color: rgba(50, 164, 103, 0.5);
}

button.intent-success.variant-outline label {
  color: #32a467;
}
button.intent-success.variant-outline icon {
  color: #32a467;
}

/* The minimal button of the success intent: the light green text of the
   intent. */
button.intent-success.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-success.variant-minimal:hover {
  background: rgba(50, 164, 103, 0.1);
}

button.intent-success.variant-minimal:active {
  background: rgba(50, 164, 103, 0.2);
}

button.intent-success.variant-minimal label {
  color: #32a467;
}
button.intent-success.variant-minimal icon {
  color: #32a467;
}

/* The outline button of the warning intent: the light orange frame of the
   intent and the light orange text of the intent. */
button.intent-warning.variant-outline {
  background: transparent;
  border-color: #ec9a3c;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-warning.variant-outline:hover {
  background: rgba(236, 154, 60, 0.1);
}

button.intent-warning.variant-outline:active {
  background: rgba(236, 154, 60, 0.2);
}

button.intent-warning.variant-outline:disabled {
  border-color: rgba(236, 154, 60, 0.5);
}

button.intent-warning.variant-outline label {
  color: #ec9a3c;
}
button.intent-warning.variant-outline icon {
  color: #ec9a3c;
}

/* The minimal button of the warning intent: the light orange text of the
   intent. */
button.intent-warning.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-warning.variant-minimal:hover {
  background: rgba(236, 154, 60, 0.1);
}

button.intent-warning.variant-minimal:active {
  background: rgba(236, 154, 60, 0.2);
}

button.intent-warning.variant-minimal label {
  color: #ec9a3c;
}
button.intent-warning.variant-minimal icon {
  color: #ec9a3c;
}

/* The outline button of the danger intent: the light red frame of the intent
   and the light red text of the intent. */
button.intent-danger.variant-outline {
  background: transparent;
  border-color: #e76a6e;
  border-width: 1px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-danger.variant-outline:hover {
  background: rgba(231, 106, 110, 0.1);
}

button.intent-danger.variant-outline:active {
  background: rgba(231, 106, 110, 0.2);
}

button.intent-danger.variant-outline:disabled {
  border-color: rgba(231, 106, 110, 0.5);
}

button.intent-danger.variant-outline label {
  color: #e76a6e;
}
button.intent-danger.variant-outline icon {
  color: #e76a6e;
}

/* The minimal button of the danger intent: the light red text of the
   intent. */
button.intent-danger.variant-minimal {
  background: transparent;
  border-width: 0px;
  look: shadow(transparent, 0, 0, 0);
}

button.intent-danger.variant-minimal:hover {
  background: rgba(231, 106, 110, 0.1);
}

button.intent-danger.variant-minimal:active {
  background: rgba(231, 106, 110, 0.2);
}

button.intent-danger.variant-minimal label {
  color: #e76a6e;
}
button.intent-danger.variant-minimal icon {
  color: #e76a6e;
}

/* The check box: an empty box with a thin frame, and a blue box with a white
   mark when it is checked. */
check-box {
  color: #f6f7f9;
  font-size: 14px;
  box-fill-color: transparent;
  box-border-color: rgba(255, 255, 255, 0.1);
  box-checked-fill-color: #2d72d2;
  check-mark-color: #ffffff;
  box-radius: 4px;
  box-border-width: 1px;
}

/* The radio button: an empty circle with a thin frame, and a blue circle with
   a white dot when it is checked. */
radio-button {
  color: #f6f7f9;
  font-size: 14px;
  circle-fill-color: transparent;
  circle-color: rgba(255, 255, 255, 0.1);
  circle-checked-fill-color: #2d72d2;
  dot-color: #ffffff;
}

/* The switch: the gray track of the off state and the blue track of the on
   state. */
switch {
  color: #f6f7f9;
  font-size: 14px;
  track-off-color: rgba(143, 153, 168, 0.3);
  track-on-color: #2d72d2;
  thumb-color: #ffffff;
}

/* The slider: the gray bar of the filled part and the gray handle. */
slider {
  track-color: transparent;
  accent-color: rgba(95, 107, 124, 0.2);
  thumb-color: #abb3bf;
}

/* The progress bar: the dark track and the gray bar of the filled part. */
progress-bar {
  track-color: rgba(17, 20, 24, 0.5);
  accent-color: #8f99a8;
}

/* The progress bar of the primary intent. */
progress-bar.intent-primary {
  accent-color: #2d72d2;
}

/* The line between the parts of the program. */
separator {
  color: rgba(255, 255, 255, 0.2);
  thickness: 1px;
}

/* The sidebar of the window: the dark gray of the palette over the page, the
   thin border between it and the content and the shadow under the panel that
   steps over the content. */
navigation-split-view {
  background: #1c2127;
  handle-color: rgba(255, 255, 255, 0.2);
  shadow-color: rgba(0, 0, 0, 0.5);
  shadow-blur: 12px;
}

/* The panel that stands over the content: the dark card with the shadow
   under it. */
overlay-split-view {
  background: #252a31;
  handle-color: rgba(255, 255, 255, 0.2);
  shadow-color: rgba(0, 0, 0, 0.6);
  shadow-blur: 12px;
}

/* The card: the dark body, the thin frame and the shadow under it. */
border {
  color: #252a31;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  border-radius: 4px;
  padding: 20px;
  look: shadow(#00000033, 10, 0, 0);
}

/* The field of the text: the dark body, the thin frame and the blue frame
   under the focus. */
text-box {
  color: #f6f7f9;
  background: rgba(17, 20, 24, 0.3);
  caret-color: #f6f7f9;
  selection-color: rgba(125, 188, 255, 0.6);
  border-color: rgba(255, 255, 255, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
}

text-box:focus {
  border-color: rgba(140, 187, 255, 0.752);
}

/* The layer of the popups: the arrow that points at the owner of the popup
   and the time the popup takes to come and to go. */
popup-layer {
  arrow-size: 8px;
  arrow-color: #2f343c;
  arrow-border-color: rgba(255, 255, 255, 0.1);
  animation-duration: 150ms;
  animation-scale: 0.85;
}

/* The field of a choice: the value of it and the arrow that opens the
   popup. */
picker-field {
  color: #f6f7f9;
  background: rgba(17, 20, 24, 0.3);
  border-color: rgba(255, 255, 255, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
  popup-background: #2f343c;
  popup-border-color: rgba(255, 255, 255, 0.1);
  popup-border-width: 1px;
  popup-text-color: #f6f7f9;
  popup-muted-color: #abb3bf;
  popup-chosen-color: #ffffff;
  popup-chosen-background: #3584e4;
}

/* The field of the search: the sign that takes the text away. */
search-field {
  clear-color: #b6bcc4;
}

/* The field of the number: the signs that change it. */
number-field {
  spin-color: #b6bcc4;
}

/* The field of the completion: the list of the suggestions under it. */
auto-complete {
  suggestion-color: #f6f7f9;
  chosen-suggestion-color: #ffffff;
  chosen-suggestion-background: #3584e4;
  suggestion-background: #2f343c;
  suggestion-border-color: rgba(255, 255, 255, 0.1);
  suggestion-border-width: 1px;
}

text-area {
  color: #f6f7f9;
  background: rgba(17, 20, 24, 0.3);
  caret-color: #f6f7f9;
  selection-color: rgba(125, 188, 255, 0.6);
  border-color: rgba(255, 255, 255, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
}

text-area:focus {
  border-color: rgba(140, 187, 255, 0.752);
}

/* The list of the choices. */
combo-box {
  color: #f6f7f9;
  background: rgba(17, 20, 24, 0.3);
  border-color: rgba(255, 255, 255, 0.2);
  border-width: 1px;
  border-radius: 4px;
  font-size: 14px;
}

combo-box:focus {
  border-color: rgba(140, 187, 255, 0.752);
}

list-box {
  background: rgba(17, 20, 24, 0.3);
  border-color: rgba(255, 255, 255, 0.2);
  border-width: 1px;
  border-radius: 12px;
  separator-color: rgba(255, 255, 255, 0.08);
}

/* The chosen item of a list and the row under the pointer. The choice of a
   list that does not hold the focus stands back to a neutral color, so the
   screen does not show two accents at once. */
list-view {
  selection-color: rgba(255, 255, 255, 0.08);
  hover-color: rgba(255, 255, 255, 0.06);
  row-height: 28px;
}

list-view:focus {
  selection-color: rgba(140, 187, 255, 0.25);
}

tree-view {
  selection-color: rgba(255, 255, 255, 0.08);
  hover-color: rgba(255, 255, 255, 0.06);
  marker-color: #abb3bf;
  guide-color: rgba(255, 255, 255, 0.08);
  row-height: 28px;
}

tree-view:focus {
  selection-color: rgba(140, 187, 255, 0.25);
}

/* The menu: the dark body, the thin frame and the shadow under it. */
menu {
  background: #2f343c;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  border-radius: 4px;
  look: shadow(#1114184d, 15, 0, 10);
}

menu-item {
  color: #f6f7f9;
  font-size: 14px;
  highlight-color: rgba(143, 153, 168, 0.15);
  separator-color: rgba(255, 255, 255, 0.2);
}

/* The menu bar: the strip of the titles of the menus. */
menu-bar {
  background: #2f343c;
}

menu-bar-item {
  color: #f6f7f9;
  font-size: 14px;
  highlight-color: rgba(255, 255, 255, 0.08);
}

/* The toast: the dark card with the thin frame and the shadow under it. The
   title stands above the description, and the sign at the end of the card
   closes the toast. */
toast {
  background: #2f343c;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  border-radius: 12px;
  padding: 12px;
  look: shadow(#00000066, 16, 0, 8);
}

toast label.title {
  font-size: 15px;
}

toast label.description {
  color: #abb3bf;
  font-size: 13px;
}

toast label.close {
  color: #abb3bf;
}

/* The surface: the dark card with the thin frame. The card is a surface that
   stands above the content and casts a shadow on it. */
surface {
  background: #2f343c;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  border-radius: 12px;
  padding: 12px;
}

card {
  look: shadow(#00000066, 16, 0, 8);
}

/* The badge: the small red mark with the count in it. */
badge {
  background: #e5484d;
  color: #ffffff;
  font-size: 11px;
  border-radius: 9px;
  padding: 2px 6px;
}

/* The chip: the gray tag with the thin frame and the sign at its end. */
chip {
  background: #383e47;
  color: #f6f7f9;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  border-radius: 16px;
  padding: 6px 12px;
  font-size: 13px;
}

/* The hint: the light card that stands over the content of the window. */
tooltip-card {
  background: #f6f7f9;
  color: #2f343c;
  font-size: 13px;
  border-radius: 6px;
  padding: 6px 10px;
}

/* The dialog: the dark card with the thin frame and the shadow under it. The
   dialog stands in the middle of the window over the dimmed content. */
dialog {
  background: #2f343c;
  border-color: rgba(255, 255, 255, 0.1);
  border-width: 1px;
  border-radius: 12px;
  padding: 16px;
  look: shadow(#00000066, 24, 0, 8);
}

dialog label.title {
  font-size: 16px;
  color: #f6f7f9;
}

/* The status bar: the dark strip at the bottom of the window. */
status-bar {
  background: #2f343c;
  color: #abb3bf;
  font-size: 12px;
}

/* The expander: the gray title and the arrow beside it. */
expander {
  title-color: #abb3bf;
  arrow-color: #abb3bf;
  header-font-size: 14px;
}

/* The group of the controls: the gray title and the thin frame. */
group-box {
  header-color: #abb3bf;
  header-font-size: 14px;
  border-color: rgba(255, 255, 255, 0.2);
  border-width: 1px;
  border-radius: 4px;
  padding: 12px;
}

/* The link: the light blue text without a line under it. */
hyperlink {
  color: #8abbff;
  font-size: 14px;
  is-underlined: false;
}

/* The scroll bar: the gray handle and the gray arrows. */
scroll-bar {
  track-color: transparent;
  thumb-color: #404854;
  arrow-color: #abb3bf;
}
''';

/// The light theme of the Blueprint style.
///
/// The theme paints the toolkit the way Blueprint 6 paints it: the light gray
/// page, the white cards and fields, the flat buttons with a thin frame and a
/// shadow under them, and the blue of the primary intent for everything that
/// is chosen or filled.
///
/// The theme is a table of styles of CSS, so a program that wants a look of
/// its own takes the rules it needs and adds them to the table of the theme.
final blueprintLightTheme = Theme(
  name: 'blueprint-light',
  tokens: {blueprintAccentToken: BlueprintPalette.blue3},
  css: CssStyleSheet.parse(_lightStylesheet),
);

/// The dark theme of the Blueprint style.
///
/// The theme paints the toolkit the way Blueprint 6 paints it in the dark
/// mode: the black page, the dark cards and fields, the flat buttons with a
/// thin frame and the blue of the primary intent for everything that is
/// chosen or filled.
final blueprintDarkTheme = Theme(
  name: 'blueprint-dark',
  tokens: {blueprintAccentToken: BlueprintPalette.blue5},
  css: CssStyleSheet.parse(_darkStylesheet),
);

/// The theme of the Blueprint style.
///
/// The function returns the light theme or the dark one, so a program that
/// follows the appearance of the system takes the theme it needs.
Theme blueprintTheme({bool isDark = false}) =>
    isDark ? blueprintDarkTheme : blueprintLightTheme;
