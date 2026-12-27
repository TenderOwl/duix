import 'border.dart';
import 'button.dart';
import 'checkbox.dart';
import 'combo_box.dart';
import 'css.dart';
import 'control_look.dart';
import 'data_grid.dart';
import 'dialog.dart';
import 'geometry.dart';
import 'group_box.dart';
import 'hyperlink.dart';
import 'image.dart';
import 'label.dart';
import 'list_view.dart';
import 'menu.dart';
import 'menu_bar.dart';
import 'progress_bar.dart';
import 'radio_button.dart';
import 'rich_text.dart';
import 'scale.dart';
import 'scroll_bar.dart';
import 'selectable_label.dart';
import 'separator.dart';
import 'slider.dart';
import 'state_value.dart';
import 'styles.dart';
import 'surface.dart';
import 'switch.dart';
import 'tab_control.dart';
import 'text_area.dart';
import 'text_box.dart';
import 'theme.dart';
import 'tree_view.dart';
import 'ui_element.dart';
import 'window.dart';

/// The accent color of the Aqua themes.
///
/// A program reads the accent of the theme it uses and paints its own accents
/// with it, so a custom control looks like the controls of the toolkit.
const aquaAccentToken = ThemeToken<Color>('aqua.accent');

/// The rules of CSS of the themes of the Aqua style.
///
/// The text of a chosen row of a list that holds the focus takes the color
/// of the text on the accent of the theme, the way the text of a chosen row
/// takes it in the modern Mac OS X. The choice of a list that does not hold
/// the focus stands back to a neutral color, and the text of the row keeps
/// the color of the text of the window.
const _aquaStylesheet =
    '''
.${ListView.selectedCssClass} {
  color: #ffffff;
}

.${ListView.selectedCssClass} label {
  color: #ffffff;
}
''';

/// The light theme of the Aqua style — Mac OS X Jaguar.
///
/// The theme paints the whole toolkit the way Mac OS X Jaguar painted it in
/// the light: a light gray window, white fields, black text and the blue of
/// the accent for everything that is chosen or filled.
///
/// Every control that paints a body of its own takes the look of the theme:
/// the gradient of the fill, the shine on the upper half of the body and the
/// shadow under it. The ring of the focus is the halo of Mac OS X, and the
/// scroll bar shows the arrows of Mac OS X.
///
/// The theme paints the colors of the controls. The shapes of the controls
/// stay with the templates of the toolkit, so a program that wants rounded
/// corners gives the control a template of its own.
final aquaLightTheme = Theme(
  name: 'aqua-light',
  tokens: {aquaAccentToken: Color(0xFF3B7DD8)},
  css: CssStyleSheet.parse(_aquaStylesheet),
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
        // A window without the frame of the system rounds its corners, and the
        // corners are curves of their own, so the window looks soft.
        DuiSetter(Window.cornerRadiusProperty, Radii.r12),
        DuiSetter(Window.cornerSmoothingProperty, CornerSmoothing.squircle),
      ],
    ),
    Style<Control>(
      setters: [
        DuiSetter(
          Control.focusRingColorProperty,
          StateValue.constant(Color(0xFF3B7DD8)),
        ),
        DuiSetter(Control.focusRingGlowProperty, 4.0),
        DuiSetter(Control.focusRingWidthProperty, 2.0),
      ],
    ),
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: Color(0xFFE5E5E5),
            hovered: Color(0xFFEFEFEF),
            pressed: Color(0xFFD2D2D2),
            disabled: Color(0xFFEFEFEF),
          ),
        ),
        DuiSetter(
          Button.defaultButtonBackgroundProperty,
          StateValue(
            normal: Color(0xFF3B7DD8),
            hovered: Color(0xFF4C8ADF),
            pressed: Color(0xFF2E6DC4),
            disabled: Color(0xFFB4C4DE),
          ),
        ),
        DuiSetter(
          Button.lookProperty,
          StateValue(
            normal: ControlLook(
              gradientTop: Color(0xFFFDFDFD),
              gradientBottom: Color(0xFFE0E0E0),
              gloss: 0.45,
              shadowColor: Color(0x33000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
            hovered: ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFEAEAEA),
              gloss: 0.5,
              shadowColor: Color(0x33000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
            pressed: ControlLook(
              gradientTop: Color(0xFFDCDCDC),
              gradientBottom: Color(0xFFC8C8C8),
              gloss: 0.1,
              shadowColor: Color(0x1F000000),
              shadowBlur: 1,
            ),
            disabled: ControlLook(
              gradientTop: Color(0xFFF6F6F6),
              gradientBottom: Color(0xFFECECEC),
              gloss: 0.1,
            ),
          ),
        ),
        DuiSetter(Button.cornerRadiusProperty, 7.0),
        DuiSetter(
          Button.borderColorProperty,
          StateValue(normal: Color(0xFFB4B4B4), disabled: Color(0xFFD2D2D2)),
        ),
        DuiSetter(Button.borderWidthProperty, 1.0),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(Label.colorProperty, StateValue.constant(Color(0xFF000000))),
      ],
    ),
    Style<SelectableLabel>(
      setters: [
        DuiSetter(
          SelectableLabel.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
      ],
    ),
    Style<RichText>(
      setters: [
        DuiSetter(
          RichText.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
      ],
    ),
    Style<TabControl>(
      setters: [
        DuiSetter(
          TabControl.labelColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          TabControl.selectedLabelColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(TabControl.underlineColorProperty, Color(0xFF3B7DD8)),
        DuiSetter(TabControl.dividerColorProperty, Color(0x26000000)),
      ],
    ),
    Style<DataGrid<dynamic>>(
      setters: [
        DuiSetter(
          DataGrid.labelColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          DataGrid.headerLabelColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(DataGrid.headerBackgroundColorProperty, Color(0x14000000)),
        DuiSetter(DataGrid.dividerColorProperty, Color(0x26000000)),
        DuiSetter(DataGrid.sortIndicatorColorProperty, Color(0xFF3B7DD8)),
      ],
    ),
    Style<Icon>(
      setters: [
        DuiSetter(Icon.colorProperty, StateValue.constant(Color(0xFF000000))),
      ],
    ),
    Style<Hyperlink>(
      setters: [
        DuiSetter(
          Hyperlink.colorProperty,
          StateValue(
            normal: Color(0xFF3B7DD8),
            hovered: Color(0xFF2E6DC4),
            pressed: Color(0xFF2A62B4),
            disabled: Color(0xFF8E8E93),
          ),
        ),
      ],
    ),
    Style<GroupBox>(
      setters: [
        DuiSetter(
          GroupBox.headerColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          GroupBox.borderColorProperty,
          StateValue.constant(Color(0xFFC8C8CC)),
        ),
        DuiSetter(GroupBox.borderWidthProperty, 1.0),
        DuiSetter(GroupBox.cornerRadiusProperty, 5.0),
      ],
    ),
    Style<ListView>(
      setters: [
        DuiSetter(
          ListView.selectionColorProperty,
          StateValue(normal: Color(0x14000000), focused: Color(0xFF3B7DD8)),
        ),
        DuiSetter(ListView.rowHeightProperty, 28.0),
        // The row under the pointer takes a neutral color that is barely
        // there.
        DuiSetter(
          ListView.hoverColorProperty,
          StateValue.constant(Color(0x0A000000)),
        ),
      ],
    ),
    Style<ListBox>(
      setters: [
        DuiSetter(
          ListBox.backgroundColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          ListBox.borderColorProperty,
          StateValue.constant(Color(0xFFC8C8CC)),
        ),
        DuiSetter(ListBox.borderWidthProperty, 1.0),
        DuiSetter(ListBox.cornerRadiusProperty, 12.0),
        DuiSetter(
          ListBox.separatorColorProperty,
          StateValue.constant(Color(0xFFC8C8CC)),
        ),
        DuiSetter(
          ListBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFF4F4F4),
              gloss: 0.15,
            ),
          ),
        ),
      ],
    ),
    Style<ComboBox>(
      setters: [
        DuiSetter(
          ComboBox.backgroundProperty,
          StateValue(
            normal: Color(0xFFFFFFFF),
            hovered: Color(0xFFF7F7F7),
            pressed: Color(0xFFEFEFEF),
          ),
        ),
        DuiSetter(
          ComboBox.borderColorProperty,
          StateValue.constant(Color(0xFF9A9A9A)),
        ),
        DuiSetter(ComboBox.borderWidthProperty, 1.0),
        DuiSetter(ComboBox.cornerRadiusProperty, 4.0),
        DuiSetter(
          ComboBox.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          ComboBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFF2F2F2),
              gloss: 0.2,
            ),
          ),
        ),
      ],
    ),
    Style<Menu>(
      setters: [
        DuiSetter(
          Menu.backgroundProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          Menu.borderColorProperty,
          StateValue.constant(Color(0xFFB4B4B4)),
        ),
        DuiSetter(Menu.borderWidthProperty, 1.0),
        DuiSetter(Menu.cornerRadiusProperty, Radii.r12),
        DuiSetter(Menu.cornerSmoothingProperty, CornerSmoothing.squircle),
        DuiSetter(
          Menu.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFF0F0F0),
              gloss: 0.15,
              shadowColor: Color(0x40000000),
              shadowBlur: 6,
              shadowOffsetY: 2,
            ),
          ),
        ),
      ],
    ),
    // The card and the dialog are large shapes, so their corners are curves
    // of their own.
    Style<Surface>(
      setters: [
        DuiSetter(Surface.cornerRadiusProperty, Radii.r12),
        DuiSetter(Surface.cornerSmoothingProperty, CornerSmoothing.squircle),
      ],
    ),
    Style<Dialog>(
      setters: [
        DuiSetter(Dialog.cornerRadiusProperty, Radii.r12),
        DuiSetter(Dialog.cornerSmoothingProperty, CornerSmoothing.squircle),
      ],
    ),
    Style<MenuItem>(
      setters: [
        DuiSetter(
          MenuItem.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          MenuItem.highlightColorProperty,
          StateValue.constant(Color(0x4D3B7DD8)),
        ),
        DuiSetter(MenuItem.separatorColorProperty, Color(0xFFC8C8CC)),
      ],
    ),
    Style<MenuBar>(
      setters: [DuiSetter(MenuBar.backgroundProperty, Color(0xFFECECEC))],
    ),
    Style<MenuBarItem>(
      setters: [
        DuiSetter(
          MenuBarItem.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          MenuBarItem.highlightColorProperty,
          StateValue.constant(Color(0x4D3B7DD8)),
        ),
      ],
    ),
    Style<TreeView>(
      setters: [
        DuiSetter(
          TreeView.selectionColorProperty,
          StateValue(normal: Color(0x14000000), focused: Color(0xFF3B7DD8)),
        ),
        DuiSetter(
          TreeView.markerColorProperty,
          StateValue.constant(Color(0x99000000)),
        ),
        DuiSetter(
          TreeView.guideColorProperty,
          StateValue.constant(Color(0x14000000)),
        ),
        DuiSetter(TreeView.rowHeightProperty, 28.0),
        DuiSetter(
          TreeView.hoverColorProperty,
          StateValue.constant(Color(0x0A000000)),
        ),
      ],
    ),
    Style<CheckBox>(
      setters: [
        DuiSetter(
          CheckBox.boxFillColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          CheckBox.boxBorderColorProperty,
          StateValue(normal: Color(0xFF8A8A8A), disabled: Color(0xFFC8C8CC)),
        ),
        DuiSetter(
          CheckBox.checkMarkColorProperty,
          StateValue(normal: Color(0xFF3B7DD8), disabled: Color(0xFFA3A3A8)),
        ),
        DuiSetter(
          CheckBox.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(CheckBox.boxRadiusProperty, 3.0),
        DuiSetter(CheckBox.boxBorderWidthProperty, 1.0),
        DuiSetter(
          CheckBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFF4F4F4),
              gloss: 0.3,
            ),
          ),
        ),
      ],
    ),
    Style<RadioButton<dynamic>>(
      setters: [
        DuiSetter(
          RadioButton.circleFillColorProperty,
          StateValue(normal: Color(0xFFFFFFFF), disabled: Color(0xFFC8C8CC)),
        ),
        DuiSetter(
          RadioButton.circleColorProperty,
          StateValue(normal: Color(0xFF8A8A8A), disabled: Color(0xFFC8C8CC)),
        ),
        DuiSetter(
          RadioButton.dotColorProperty,
          StateValue(normal: Color(0xFF3B7DD8), disabled: Color(0xFFA3A3A8)),
        ),
        DuiSetter(
          RadioButton.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          RadioButton.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFF0F0F0),
              gloss: 0.3,
            ),
          ),
        ),
      ],
    ),
    Style<Switch>(
      setters: [
        DuiSetter(
          Switch.trackOnColorProperty,
          StateValue.constant(Color(0xFF3B7DD8)),
        ),
        DuiSetter(
          Switch.trackOffColorProperty,
          StateValue.constant(Color(0xFFCCCCCC)),
        ),
        DuiSetter(
          Switch.trackBorderColorProperty,
          StateValue.constant(Color(0xFF9A9A9A)),
        ),
        DuiSetter(
          Switch.thumbColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(Switch.colorProperty, StateValue.constant(Color(0xFF000000))),
        DuiSetter(
          Switch.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFE8E8E8),
              gloss: 0.4,
              shadowColor: Color(0x33000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
          ),
        ),
      ],
    ),
    Style<Slider>(
      setters: [
        DuiSetter(
          Slider.trackColorProperty,
          StateValue.constant(Color(0xFFC4C4C4)),
        ),
        DuiSetter(
          Slider.accentColorProperty,
          StateValue.constant(Color(0xFF3B7DD8)),
        ),
        DuiSetter(
          Slider.thumbColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          Slider.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFE8E8E8),
              gloss: 0.4,
              shadowColor: Color(0x33000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
          ),
        ),
      ],
    ),
    Style<ProgressBar>(
      setters: [
        DuiSetter(
          ProgressBar.trackColorProperty,
          StateValue.constant(Color(0xFFDCDCDC)),
        ),
        DuiSetter(
          ProgressBar.accentColorProperty,
          StateValue.constant(Color(0xFF3B7DD8)),
        ),
        DuiSetter(
          ProgressBar.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF7FB0F0),
              gradientBottom: Color(0xFF3B7DD8),
              gloss: 0.25,
            ),
          ),
        ),
      ],
    ),
    Style<ScrollBar>(
      setters: [
        DuiSetter(
          ScrollBar.trackColorProperty,
          StateValue.constant(Color(0xFFEFEFEF)),
        ),
        DuiSetter(
          ScrollBar.thumbColorProperty,
          StateValue(normal: Color(0xFF3B7DD8), hovered: Color(0xFF5D93DE)),
        ),
        DuiSetter(
          ScrollBar.arrowColorProperty,
          StateValue.constant(Color(0xFF4A4A4A)),
        ),
        DuiSetter(ScrollBar.showsArrowsProperty, true),
        DuiSetter(ScrollBar.thumbRadiusProperty, 6.0),
        DuiSetter(
          ScrollBar.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF7FB0F0),
              gradientBottom: Color(0xFF3B7DD8),
              gloss: 0.25,
            ),
          ),
        ),
      ],
    ),
    Style<Separator>(
      setters: [
        DuiSetter(
          Separator.colorProperty,
          StateValue.constant(Color(0xFFC8C8CC)),
        ),
      ],
    ),
    Style<Border>(
      setters: [
        DuiSetter(Border.colorProperty, StateValue.constant(Color(0xFFF5F5F5))),
        DuiSetter(Border.cornerRadiusProperty, 8.0),
        DuiSetter(
          Border.borderColorProperty,
          StateValue.constant(Color(0xFFC8C8CC)),
        ),
        DuiSetter(Border.borderWidthProperty, 1.0),
        DuiSetter(
          Border.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFF5F5F5),
              gradientBottom: Color(0xFFE8E8E8),
              gloss: 0.2,
            ),
          ),
        ),
      ],
    ),
    Style<TextBox>(
      setters: [
        DuiSetter(
          TextBox.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          TextBox.backgroundProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextBox.selectionColorProperty,
          StateValue.constant(Color(0x403B7DD8)),
        ),
        DuiSetter(
          TextBox.caretColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          TextBox.compositionColorProperty,
          StateValue.constant(Color(0x593B7DD8)),
        ),
        DuiSetter(
          TextBox.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF3B7DD8)),
        ),
        DuiSetter(TextBox.cornerRadiusProperty, 4.0),
        DuiSetter(
          TextBox.borderColorProperty,
          StateValue.constant(Color(0xFF9A9A9A)),
        ),
        DuiSetter(TextBox.borderWidthProperty, 1.0),
        DuiSetter(
          TextBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFF4F4F4),
              gloss: 0.15,
            ),
          ),
        ),
      ],
    ),
    Style<TextArea>(
      setters: [
        DuiSetter(
          TextArea.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          TextArea.backgroundProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextArea.selectionColorProperty,
          StateValue.constant(Color(0x403B7DD8)),
        ),
        DuiSetter(
          TextArea.caretColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          TextArea.compositionColorProperty,
          StateValue.constant(Color(0x593B7DD8)),
        ),
        DuiSetter(
          TextArea.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF3B7DD8)),
        ),
        DuiSetter(TextArea.cornerRadiusProperty, 4.0),
        DuiSetter(
          TextArea.borderColorProperty,
          StateValue.constant(Color(0xFF9A9A9A)),
        ),
        DuiSetter(TextArea.borderWidthProperty, 1.0),
        DuiSetter(
          TextArea.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFF4F4F4),
              gloss: 0.15,
            ),
          ),
        ),
      ],
    ),
  ],
);

/// The dark theme of the Aqua style — Mac OS X Graphite.
///
/// The theme paints the whole toolkit the way Mac OS X painted it in the
/// Graphite appearance: the accents of the controls are gray instead of blue,
/// and the window and the fields are dark.
///
/// The shapes of the controls are the shapes of the light theme: the gradient
/// of the fill, the shine on the body, the halo of the focus and the arrows
/// of the scroll bar.
final aquaDarkTheme = Theme(
  name: 'aqua-dark',
  tokens: {aquaAccentToken: Color(0xFF8E8E93)},
  css: CssStyleSheet.parse(_aquaStylesheet),
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFF1E1E1E)),
        ),
        // A window without the frame of the system rounds its corners, and the
        // corners are curves of their own, so the window looks soft.
        DuiSetter(Window.cornerRadiusProperty, Radii.r12),
        DuiSetter(Window.cornerSmoothingProperty, CornerSmoothing.squircle),
      ],
    ),
    Style<Control>(
      setters: [
        DuiSetter(
          Control.focusRingColorProperty,
          StateValue.constant(Color(0xFF9E9EA4)),
        ),
        DuiSetter(Control.focusRingGlowProperty, 4.0),
        DuiSetter(Control.focusRingWidthProperty, 2.0),
      ],
    ),
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: Color(0xFF3E3E42),
            hovered: Color(0xFF4A4A4E),
            pressed: Color(0xFF353538),
            disabled: Color(0xFF333336),
          ),
        ),
        DuiSetter(
          Button.defaultButtonBackgroundProperty,
          StateValue(
            normal: Color(0xFF8E8E93),
            hovered: Color(0xFFA0A0A5),
            pressed: Color(0xFF7C7C81),
            disabled: Color(0xFF5A5A5E),
          ),
        ),
        DuiSetter(
          Button.lookProperty,
          StateValue(
            normal: ControlLook(
              gradientTop: Color(0xFF6E6E72),
              gradientBottom: Color(0xFF454549),
              gloss: 0.45,
              shadowColor: Color(0x66000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
            hovered: ControlLook(
              gradientTop: Color(0xFF7A7A7E),
              gradientBottom: Color(0xFF505054),
              gloss: 0.5,
              shadowColor: Color(0x66000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
            pressed: ControlLook(
              gradientTop: Color(0xFF46464A),
              gradientBottom: Color(0xFF3A3A3E),
              gloss: 0.1,
              shadowColor: Color(0x33000000),
              shadowBlur: 1,
            ),
            disabled: ControlLook(
              gradientTop: Color(0xFF47474B),
              gradientBottom: Color(0xFF38383C),
              gloss: 0.1,
            ),
          ),
        ),
        DuiSetter(Button.cornerRadiusProperty, 7.0),
        DuiSetter(
          Button.borderColorProperty,
          StateValue(normal: Color(0xFF55555A), disabled: Color(0xFF3C3C40)),
        ),
        DuiSetter(Button.borderWidthProperty, 1.0),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(Label.colorProperty, StateValue.constant(Color(0xFFFFFFFF))),
      ],
    ),
    Style<SelectableLabel>(
      setters: [
        DuiSetter(
          SelectableLabel.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
      ],
    ),
    Style<RichText>(
      setters: [
        DuiSetter(
          RichText.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
      ],
    ),
    Style<TabControl>(
      setters: [
        DuiSetter(
          TabControl.labelColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TabControl.selectedLabelColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(TabControl.underlineColorProperty, Color(0xFF8E8E93)),
        DuiSetter(TabControl.dividerColorProperty, Color(0x40FFFFFF)),
      ],
    ),
    Style<DataGrid<dynamic>>(
      setters: [
        DuiSetter(
          DataGrid.labelColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          DataGrid.headerLabelColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(DataGrid.headerBackgroundColorProperty, Color(0x1AFFFFFF)),
        DuiSetter(DataGrid.dividerColorProperty, Color(0x40FFFFFF)),
        DuiSetter(DataGrid.sortIndicatorColorProperty, Color(0xFF8E8E93)),
      ],
    ),
    Style<Icon>(
      setters: [
        DuiSetter(Icon.colorProperty, StateValue.constant(Color(0xFFFFFFFF))),
      ],
    ),
    Style<Hyperlink>(
      setters: [
        DuiSetter(
          Hyperlink.colorProperty,
          StateValue(
            normal: Color(0xFF5D8FC9),
            hovered: Color(0xFF4C7CB4),
            pressed: Color(0xFF4474A8),
            disabled: Color(0xFF6E6E73),
          ),
        ),
      ],
    ),
    Style<GroupBox>(
      setters: [
        DuiSetter(
          GroupBox.headerColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          GroupBox.borderColorProperty,
          StateValue.constant(Color(0xFF3D3D3F)),
        ),
        DuiSetter(GroupBox.borderWidthProperty, 1.0),
        DuiSetter(GroupBox.cornerRadiusProperty, 5.0),
      ],
    ),
    Style<ListView>(
      setters: [
        DuiSetter(
          ListView.selectionColorProperty,
          StateValue(normal: Color(0x14FFFFFF), focused: Color(0xFF8E8E93)),
        ),
        DuiSetter(ListView.rowHeightProperty, 28.0),
        // The row under the pointer takes a neutral color that is barely
        // there.
        DuiSetter(
          ListView.hoverColorProperty,
          StateValue.constant(Color(0x0FFFFFFF)),
        ),
      ],
    ),
    Style<ListBox>(
      setters: [
        DuiSetter(
          ListBox.backgroundColorProperty,
          StateValue.constant(Color(0xFF2C2C2E)),
        ),
        DuiSetter(
          ListBox.borderColorProperty,
          StateValue.constant(Color(0xFF55555A)),
        ),
        DuiSetter(ListBox.borderWidthProperty, 1.0),
        DuiSetter(ListBox.cornerRadiusProperty, 12.0),
        DuiSetter(
          ListBox.separatorColorProperty,
          StateValue.constant(Color(0xFF3D3D3F)),
        ),
        DuiSetter(
          ListBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF3A3A3C),
              gradientBottom: Color(0xFF2C2C2E),
              gloss: 0.15,
            ),
          ),
        ),
      ],
    ),
    Style<ComboBox>(
      setters: [
        DuiSetter(
          ComboBox.backgroundProperty,
          StateValue(
            normal: Color(0xFF2C2C2E),
            hovered: Color(0xFF333336),
            pressed: Color(0xFF262629),
          ),
        ),
        DuiSetter(
          ComboBox.borderColorProperty,
          StateValue.constant(Color(0xFF55555A)),
        ),
        DuiSetter(ComboBox.borderWidthProperty, 1.0),
        DuiSetter(ComboBox.cornerRadiusProperty, 4.0),
        DuiSetter(
          ComboBox.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          ComboBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF3A3A3C),
              gradientBottom: Color(0xFF2C2C2E),
              gloss: 0.2,
            ),
          ),
        ),
      ],
    ),
    Style<Menu>(
      setters: [
        DuiSetter(
          Menu.backgroundProperty,
          StateValue.constant(Color(0xFF2C2C2E)),
        ),
        DuiSetter(
          Menu.borderColorProperty,
          StateValue.constant(Color(0xFF55555A)),
        ),
        DuiSetter(Menu.borderWidthProperty, 1.0),
        DuiSetter(Menu.cornerRadiusProperty, Radii.r12),
        DuiSetter(Menu.cornerSmoothingProperty, CornerSmoothing.squircle),
        DuiSetter(
          Menu.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF3A3A3C),
              gradientBottom: Color(0xFF2C2C2E),
              gloss: 0.15,
              shadowColor: Color(0x80000000),
              shadowBlur: 6,
              shadowOffsetY: 2,
            ),
          ),
        ),
      ],
    ),
    // The card and the dialog are large shapes, so their corners are curves
    // of their own.
    Style<Surface>(
      setters: [
        DuiSetter(Surface.cornerRadiusProperty, Radii.r12),
        DuiSetter(Surface.cornerSmoothingProperty, CornerSmoothing.squircle),
      ],
    ),
    Style<Dialog>(
      setters: [
        DuiSetter(Dialog.cornerRadiusProperty, Radii.r12),
        DuiSetter(Dialog.cornerSmoothingProperty, CornerSmoothing.squircle),
      ],
    ),
    Style<MenuItem>(
      setters: [
        DuiSetter(
          MenuItem.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          MenuItem.highlightColorProperty,
          StateValue.constant(Color(0x668E8E93)),
        ),
        DuiSetter(MenuItem.separatorColorProperty, Color(0xFF3D3D3F)),
      ],
    ),
    Style<MenuBar>(
      setters: [DuiSetter(MenuBar.backgroundProperty, Color(0xFF1E1E1E))],
    ),
    Style<MenuBarItem>(
      setters: [
        DuiSetter(
          MenuBarItem.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          MenuBarItem.highlightColorProperty,
          StateValue.constant(Color(0x668E8E93)),
        ),
      ],
    ),
    Style<TreeView>(
      setters: [
        DuiSetter(
          TreeView.selectionColorProperty,
          StateValue(normal: Color(0x14FFFFFF), focused: Color(0xFF8E8E93)),
        ),
        DuiSetter(
          TreeView.markerColorProperty,
          StateValue.constant(Color(0x99FFFFFF)),
        ),
        DuiSetter(
          TreeView.guideColorProperty,
          StateValue.constant(Color(0x14FFFFFF)),
        ),
        DuiSetter(TreeView.rowHeightProperty, 28.0),
        DuiSetter(
          TreeView.hoverColorProperty,
          StateValue.constant(Color(0x0FFFFFFF)),
        ),
      ],
    ),
    Style<CheckBox>(
      setters: [
        DuiSetter(
          CheckBox.boxFillColorProperty,
          StateValue.constant(Color(0xFF2C2C2E)),
        ),
        DuiSetter(
          CheckBox.boxBorderColorProperty,
          StateValue(normal: Color(0xFF6E6E73), disabled: Color(0xFF48484C)),
        ),
        DuiSetter(
          CheckBox.checkMarkColorProperty,
          StateValue(normal: Color(0xFF8E8E93), disabled: Color(0xFF5A5A5E)),
        ),
        DuiSetter(
          CheckBox.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(CheckBox.boxRadiusProperty, 3.0),
        DuiSetter(CheckBox.boxBorderWidthProperty, 1.0),
        DuiSetter(
          CheckBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF3A3A3C),
              gradientBottom: Color(0xFF2C2C2E),
              gloss: 0.3,
            ),
          ),
        ),
      ],
    ),
    Style<RadioButton<dynamic>>(
      setters: [
        DuiSetter(
          RadioButton.circleFillColorProperty,
          StateValue(normal: Color(0xFF2C2C2E), disabled: Color(0xFF3D3D3F)),
        ),
        DuiSetter(
          RadioButton.circleColorProperty,
          StateValue(normal: Color(0xFF6E6E73), disabled: Color(0xFF48484C)),
        ),
        DuiSetter(
          RadioButton.dotColorProperty,
          StateValue(normal: Color(0xFF8E8E93), disabled: Color(0xFF5A5A5E)),
        ),
        DuiSetter(
          RadioButton.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          RadioButton.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF3A3A3C),
              gradientBottom: Color(0xFF2C2C2E),
              gloss: 0.3,
            ),
          ),
        ),
      ],
    ),
    Style<Switch>(
      setters: [
        DuiSetter(
          Switch.trackOnColorProperty,
          StateValue.constant(Color(0xFF8E8E93)),
        ),
        DuiSetter(
          Switch.trackOffColorProperty,
          StateValue.constant(Color(0xFF4A4A4C)),
        ),
        DuiSetter(
          Switch.trackBorderColorProperty,
          StateValue.constant(Color(0xFF6E6E73)),
        ),
        DuiSetter(
          Switch.thumbColorProperty,
          StateValue.constant(Color(0xFFE5E5EA)),
        ),
        DuiSetter(Switch.colorProperty, StateValue.constant(Color(0xFFFFFFFF))),
        DuiSetter(
          Switch.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFC8C8CC),
              gloss: 0.4,
              shadowColor: Color(0x66000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
          ),
        ),
      ],
    ),
    Style<Slider>(
      setters: [
        DuiSetter(
          Slider.trackColorProperty,
          StateValue.constant(Color(0xFF3A3A3C)),
        ),
        DuiSetter(
          Slider.accentColorProperty,
          StateValue.constant(Color(0xFF8E8E93)),
        ),
        DuiSetter(
          Slider.thumbColorProperty,
          StateValue.constant(Color(0xFFE5E5EA)),
        ),
        DuiSetter(
          Slider.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFFFFFFF),
              gradientBottom: Color(0xFFC8C8CC),
              gloss: 0.4,
              shadowColor: Color(0x66000000),
              shadowBlur: 2,
              shadowOffsetY: 1,
            ),
          ),
        ),
      ],
    ),
    Style<ProgressBar>(
      setters: [
        DuiSetter(
          ProgressBar.trackColorProperty,
          StateValue.constant(Color(0xFF2C2C2E)),
        ),
        DuiSetter(
          ProgressBar.accentColorProperty,
          StateValue.constant(Color(0xFF8E8E93)),
        ),
        DuiSetter(
          ProgressBar.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFB0B0B5),
              gradientBottom: Color(0xFF7A7A7F),
              gloss: 0.25,
            ),
          ),
        ),
      ],
    ),
    Style<ScrollBar>(
      setters: [
        DuiSetter(
          ScrollBar.trackColorProperty,
          StateValue.constant(Color(0xFF2C2C2E)),
        ),
        DuiSetter(
          ScrollBar.thumbColorProperty,
          StateValue(normal: Color(0xFF8E8E93), hovered: Color(0xFFA5A5AA)),
        ),
        DuiSetter(
          ScrollBar.arrowColorProperty,
          StateValue.constant(Color(0xFFB0B0B5)),
        ),
        DuiSetter(ScrollBar.showsArrowsProperty, true),
        DuiSetter(ScrollBar.thumbRadiusProperty, 6.0),
        DuiSetter(
          ScrollBar.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFFB0B0B5),
              gradientBottom: Color(0xFF7A7A7F),
              gloss: 0.25,
            ),
          ),
        ),
      ],
    ),
    Style<Separator>(
      setters: [
        DuiSetter(
          Separator.colorProperty,
          StateValue.constant(Color(0xFF3D3D3F)),
        ),
      ],
    ),
    Style<Border>(
      setters: [
        DuiSetter(Border.colorProperty, StateValue.constant(Color(0xFF2A2A2C))),
        DuiSetter(Border.cornerRadiusProperty, 8.0),
        DuiSetter(
          Border.borderColorProperty,
          StateValue.constant(Color(0xFF3D3D3F)),
        ),
        DuiSetter(Border.borderWidthProperty, 1.0),
        DuiSetter(
          Border.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF333336),
              gradientBottom: Color(0xFF242426),
              gloss: 0.2,
            ),
          ),
        ),
      ],
    ),
    Style<TextBox>(
      setters: [
        DuiSetter(
          TextBox.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextBox.backgroundProperty,
          StateValue.constant(Color(0xFF2C2C2E)),
        ),
        DuiSetter(
          TextBox.selectionColorProperty,
          StateValue.constant(Color(0x408E8E93)),
        ),
        DuiSetter(
          TextBox.caretColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextBox.compositionColorProperty,
          StateValue.constant(Color(0x598E8E93)),
        ),
        DuiSetter(
          TextBox.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF8E8E93)),
        ),
        DuiSetter(TextBox.cornerRadiusProperty, 4.0),
        DuiSetter(
          TextBox.borderColorProperty,
          StateValue.constant(Color(0xFF55555A)),
        ),
        DuiSetter(TextBox.borderWidthProperty, 1.0),
        DuiSetter(
          TextBox.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF3A3A3C),
              gradientBottom: Color(0xFF2C2C2E),
              gloss: 0.15,
            ),
          ),
        ),
      ],
    ),
    Style<TextArea>(
      setters: [
        DuiSetter(
          TextArea.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextArea.backgroundProperty,
          StateValue.constant(Color(0xFF2C2C2E)),
        ),
        DuiSetter(
          TextArea.selectionColorProperty,
          StateValue.constant(Color(0x408E8E93)),
        ),
        DuiSetter(
          TextArea.caretColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextArea.compositionColorProperty,
          StateValue.constant(Color(0x598E8E93)),
        ),
        DuiSetter(
          TextArea.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF8E8E93)),
        ),
        DuiSetter(TextArea.cornerRadiusProperty, 4.0),
        DuiSetter(
          TextArea.borderColorProperty,
          StateValue.constant(Color(0xFF55555A)),
        ),
        DuiSetter(TextArea.borderWidthProperty, 1.0),
        DuiSetter(
          TextArea.lookProperty,
          StateValue.constant(
            ControlLook(
              gradientTop: Color(0xFF3A3A3C),
              gradientBottom: Color(0xFF2C2C2E),
              gloss: 0.15,
            ),
          ),
        ),
      ],
    ),
  ],
);

/// The Aqua theme of the given mode.
///
/// The light theme is the theme of the light mode, the dark theme is the
/// theme of the dark one. A program that follows the mode of the system takes
/// the theme of the mode with this function.
Theme aquaTheme({required bool isDark}) =>
    isDark ? aquaDarkTheme : aquaLightTheme;
