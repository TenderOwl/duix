import 'border.dart';
import 'button.dart';
import 'checkbox.dart';
import 'combo_box.dart';
import 'geometry.dart';
import 'group_box.dart';
import 'hyperlink.dart';
import 'label.dart';
import 'list_view.dart';
import 'menu.dart';
import 'progress_bar.dart';
import 'radio_button.dart';
import 'scroll_bar.dart';
import 'separator.dart';
import 'slider.dart';
import 'state_value.dart';
import 'styles.dart';
import 'switch.dart';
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

/// The light theme of the Aqua style.
///
/// The theme paints the whole toolkit the way Mac OS X paints it in the light:
/// a light gray window, white fields, black text and the blue of the accent
/// for everything that is chosen or filled.
///
/// The theme paints the colors of the controls. The shapes of the controls
/// stay with the templates of the toolkit, so a program that wants rounded
/// corners gives the control a template of its own.
const aquaLightTheme = Theme(
  name: 'aqua-light',
  tokens: {
    aquaAccentToken: Color(0xFF007AFF),
  },
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
      ],
    ),
    Style<Control>(
      setters: [
        DuiSetter(
          Control.focusRingColorProperty,
          StateValue.constant(Color(0xFF007AFF)),
        ),
      ],
    ),
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: Color(0xFFE5E5E5),
            hovered: Color(0xFFDCDCDC),
            pressed: Color(0xFFCFCFCF),
            disabled: Color(0xFFEFEFEF),
          ),
        ),
        DuiSetter(
          Button.cornerRadiusProperty,
          6.0,
        ),
        DuiSetter(
          Button.borderColorProperty,
          StateValue(
            normal: Color(0xFFCFCFCF),
            disabled: Color(0xFFE0E0E0),
          ),
        ),
        DuiSetter(
          Button.borderWidthProperty,
          1.0,
        ),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
      ],
    ),
    Style<Hyperlink>(
      setters: [
        DuiSetter(
          Hyperlink.colorProperty,
          StateValue(
            normal: Color(0xFF007AFF),
            hovered: Color(0xFF0064D8),
            pressed: Color(0xFF005CC8),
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
        DuiSetter(
          GroupBox.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          GroupBox.cornerRadiusProperty,
          5.0,
        ),
      ],
    ),
    Style<ListView>(
      setters: [
        DuiSetter(
          ListView.selectionColorProperty,
          StateValue.constant(Color(0x33007AFF)),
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
        DuiSetter(
          ListBox.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          ListBox.cornerRadiusProperty,
          5.0,
        ),
      ],
    ),
    Style<ComboBox>(
      setters: [
        DuiSetter(
          ComboBox.backgroundProperty,
          StateValue(
            normal: Color(0xFFFFFFFF),
            hovered: Color(0xFFF3F3F7),
            pressed: Color(0xFFE8E8EE),
          ),
        ),
        DuiSetter(
          ComboBox.borderColorProperty,
          StateValue.constant(Color(0xFFC8C8CC)),
        ),
        DuiSetter(
          ComboBox.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          ComboBox.cornerRadiusProperty,
          5.0,
        ),
        DuiSetter(
          ComboBox.colorProperty,
          StateValue.constant(Color(0xFF000000)),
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
          StateValue.constant(Color(0xFFC8C8CC)),
        ),
        DuiSetter(
          Menu.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          Menu.cornerRadiusProperty,
          5.0,
        ),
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
          StateValue.constant(Color(0x33007AFF)),
        ),
        DuiSetter(
          MenuItem.separatorColorProperty,
          Color(0xFFC8C8CC),
        ),
      ],
    ),
    Style<TreeView>(
      setters: [
        DuiSetter(
          TreeView.selectionColorProperty,
          StateValue.constant(Color(0x33007AFF)),
        ),
        DuiSetter(
          TreeView.markerColorProperty,
          StateValue.constant(Color(0xFF000000)),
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
          StateValue(
            normal: Color(0xFFB0B0B5),
            disabled: Color(0xFFC8C8CC),
          ),
        ),
        DuiSetter(
          CheckBox.checkMarkColorProperty,
          StateValue(
            normal: Color(0xFF007AFF),
            disabled: Color(0xFFA3A3A8),
          ),
        ),
        DuiSetter(
          CheckBox.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          CheckBox.boxRadiusProperty,
          4.5,
        ),
        DuiSetter(
          CheckBox.boxBorderWidthProperty,
          1.0,
        ),
      ],
    ),
    Style<RadioButton<dynamic>>(
      setters: [
        DuiSetter(
          RadioButton.circleColorProperty,
          StateValue(
            normal: Color(0xFFB0B0B5),
            disabled: Color(0xFFC8C8CC),
          ),
        ),
        DuiSetter(
          RadioButton.dotColorProperty,
          StateValue(
            normal: Color(0xFF007AFF),
            disabled: Color(0xFFA3A3A8),
          ),
        ),
        DuiSetter(
          RadioButton.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
      ],
    ),
    Style<Switch>(
      setters: [
        DuiSetter(
          Switch.trackOnColorProperty,
          StateValue.constant(Color(0xFF007AFF)),
        ),
        DuiSetter(
          Switch.trackOffColorProperty,
          StateValue.constant(Color(0xFFE6E6E6)),
        ),
        DuiSetter(
          Switch.trackBorderColorProperty,
          StateValue.constant(Color(0xFFC7C7CC)),
        ),
        DuiSetter(
          Switch.thumbColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          Switch.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
      ],
    ),
    Style<Slider>(
      setters: [
        DuiSetter(
          Slider.trackColorProperty,
          StateValue.constant(Color(0xFFD8D8DC)),
        ),
        DuiSetter(
          Slider.accentColorProperty,
          StateValue.constant(Color(0xFF007AFF)),
        ),
        DuiSetter(
          Slider.thumbColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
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
          StateValue.constant(Color(0xFF007AFF)),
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
          StateValue(
            normal: Color(0xFFB4B4B8),
            hovered: Color(0xFF929296),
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
        DuiSetter(
          Border.colorProperty,
          StateValue.constant(Color(0xFFF5F5F5)),
        ),
        DuiSetter(
          Border.cornerRadiusProperty,
          8.0,
        ),
        DuiSetter(
          Border.borderColorProperty,
          StateValue.constant(Color(0xFFD0D0D0)),
        ),
        DuiSetter(
          Border.borderWidthProperty,
          1.0,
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
          StateValue.constant(Color(0x40007AFF)),
        ),
        DuiSetter(
          TextBox.caretColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          TextBox.compositionColorProperty,
          StateValue.constant(Color(0x59007AFF)),
        ),
        DuiSetter(
          TextBox.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF007AFF)),
        ),
        DuiSetter(
          TextBox.cornerRadiusProperty,
          5.0,
        ),
        DuiSetter(
          TextBox.borderColorProperty,
          StateValue.constant(Color(0xFFC7C7CC)),
        ),
        DuiSetter(
          TextBox.borderWidthProperty,
          1.0,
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
          StateValue.constant(Color(0x40007AFF)),
        ),
        DuiSetter(
          TextArea.caretColorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
        DuiSetter(
          TextArea.compositionColorProperty,
          StateValue.constant(Color(0x59007AFF)),
        ),
        DuiSetter(
          TextArea.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF007AFF)),
        ),
        DuiSetter(
          TextArea.cornerRadiusProperty,
          5.0,
        ),
        DuiSetter(
          TextArea.borderColorProperty,
          StateValue.constant(Color(0xFFC7C7CC)),
        ),
        DuiSetter(
          TextArea.borderWidthProperty,
          1.0,
        ),
      ],
    ),
  ],
);

/// The dark theme of the Aqua style.
///
/// The theme paints the whole toolkit the way Mac OS X paints it in the dark:
/// a dark window, dark fields, white text and the blue of the accent for
/// everything that is chosen or filled.
///
/// The theme paints the colors of the controls. The shapes of the controls
/// stay with the templates of the toolkit, so a program that wants rounded
/// corners gives the control a template of its own.
const aquaDarkTheme = Theme(
  name: 'aqua-dark',
  tokens: {
    aquaAccentToken: Color(0xFF0A84FF),
  },
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFF1E1E1E)),
        ),
      ],
    ),
    Style<Control>(
      setters: [
        DuiSetter(
          Control.focusRingColorProperty,
          StateValue.constant(Color(0xFF0A84FF)),
        ),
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
          Button.cornerRadiusProperty,
          6.0,
        ),
        DuiSetter(
          Button.borderColorProperty,
          StateValue(
            normal: Color(0xFF4A4A4E),
            disabled: Color(0xFF3C3C40),
          ),
        ),
        DuiSetter(
          Button.borderWidthProperty,
          1.0,
        ),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
      ],
    ),
    Style<Hyperlink>(
      setters: [
        DuiSetter(
          Hyperlink.colorProperty,
          StateValue(
            normal: Color(0xFF0A84FF),
            hovered: Color(0xFF49A2FF),
            pressed: Color(0xFF5CACFF),
            disabled: Color(0xFF8E8E93),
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
        DuiSetter(
          GroupBox.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          GroupBox.cornerRadiusProperty,
          5.0,
        ),
      ],
    ),
    Style<ListView>(
      setters: [
        DuiSetter(
          ListView.selectionColorProperty,
          StateValue.constant(Color(0x330A84FF)),
        ),
      ],
    ),
    Style<ListBox>(
      setters: [
        DuiSetter(
          ListBox.backgroundColorProperty,
          StateValue.constant(Color(0xFF1C1C1E)),
        ),
        DuiSetter(
          ListBox.borderColorProperty,
          StateValue.constant(Color(0xFF3E3E42)),
        ),
        DuiSetter(
          ListBox.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          ListBox.cornerRadiusProperty,
          5.0,
        ),
      ],
    ),
    Style<ComboBox>(
      setters: [
        DuiSetter(
          ComboBox.backgroundProperty,
          StateValue(
            normal: Color(0xFF1C1C1E),
            hovered: Color(0xFF2B2B2F),
            pressed: Color(0xFF232327),
          ),
        ),
        DuiSetter(
          ComboBox.borderColorProperty,
          StateValue.constant(Color(0xFF3E3E42)),
        ),
        DuiSetter(
          ComboBox.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          ComboBox.cornerRadiusProperty,
          5.0,
        ),
        DuiSetter(
          ComboBox.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
      ],
    ),
    Style<Menu>(
      setters: [
        DuiSetter(
          Menu.backgroundProperty,
          StateValue.constant(Color(0xFF1C1C1E)),
        ),
        DuiSetter(
          Menu.borderColorProperty,
          StateValue.constant(Color(0xFF3E3E42)),
        ),
        DuiSetter(
          Menu.borderWidthProperty,
          1.0,
        ),
        DuiSetter(
          Menu.cornerRadiusProperty,
          5.0,
        ),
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
          StateValue.constant(Color(0x330A84FF)),
        ),
        DuiSetter(
          MenuItem.separatorColorProperty,
          Color(0xFF3E3E42),
        ),
      ],
    ),
    Style<TreeView>(
      setters: [
        DuiSetter(
          TreeView.selectionColorProperty,
          StateValue.constant(Color(0x330A84FF)),
        ),
        DuiSetter(
          TreeView.markerColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
      ],
    ),
    Style<CheckBox>(
      setters: [
        DuiSetter(
          CheckBox.boxFillColorProperty,
          StateValue.constant(Color(0xFF1C1C1E)),
        ),
        DuiSetter(
          CheckBox.boxBorderColorProperty,
          StateValue(
            normal: Color(0xFF5E5E63),
            disabled: Color(0xFF48484C),
          ),
        ),
        DuiSetter(
          CheckBox.checkMarkColorProperty,
          StateValue(
            normal: Color(0xFF0A84FF),
            disabled: Color(0xFF6E6E73),
          ),
        ),
        DuiSetter(
          CheckBox.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          CheckBox.boxRadiusProperty,
          4.5,
        ),
        DuiSetter(
          CheckBox.boxBorderWidthProperty,
          1.0,
        ),
      ],
    ),
    Style<RadioButton<dynamic>>(
      setters: [
        DuiSetter(
          RadioButton.circleColorProperty,
          StateValue(
            normal: Color(0xFF5E5E63),
            disabled: Color(0xFF48484C),
          ),
        ),
        DuiSetter(
          RadioButton.dotColorProperty,
          StateValue(
            normal: Color(0xFF0A84FF),
            disabled: Color(0xFF6E6E73),
          ),
        ),
        DuiSetter(
          RadioButton.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
      ],
    ),
    Style<Switch>(
      setters: [
        DuiSetter(
          Switch.trackOnColorProperty,
          StateValue.constant(Color(0xFF0A84FF)),
        ),
        DuiSetter(
          Switch.trackOffColorProperty,
          StateValue.constant(Color(0xFF39393D)),
        ),
        DuiSetter(
          Switch.trackBorderColorProperty,
          StateValue.constant(Color(0xFF48484C)),
        ),
        DuiSetter(
          Switch.thumbColorProperty,
          StateValue.constant(Color(0xFFE5E5EA)),
        ),
        DuiSetter(
          Switch.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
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
          StateValue.constant(Color(0xFF0A84FF)),
        ),
        DuiSetter(
          Slider.thumbColorProperty,
          StateValue.constant(Color(0xFFE5E5EA)),
        ),
      ],
    ),
    Style<ProgressBar>(
      setters: [
        DuiSetter(
          ProgressBar.trackColorProperty,
          StateValue.constant(Color(0xFF3A3A3C)),
        ),
        DuiSetter(
          ProgressBar.accentColorProperty,
          StateValue.constant(Color(0xFF0A84FF)),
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
          StateValue(
            normal: Color(0xFF636366),
            hovered: Color(0xFF8E8E93),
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
        DuiSetter(
          Border.colorProperty,
          StateValue.constant(Color(0xFF2A2A2C)),
        ),
        DuiSetter(
          Border.cornerRadiusProperty,
          8.0,
        ),
        DuiSetter(
          Border.borderColorProperty,
          StateValue.constant(Color(0xFF3E3E42)),
        ),
        DuiSetter(
          Border.borderWidthProperty,
          1.0,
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
          StateValue.constant(Color(0xFF1C1C1E)),
        ),
        DuiSetter(
          TextBox.selectionColorProperty,
          StateValue.constant(Color(0x400A84FF)),
        ),
        DuiSetter(
          TextBox.caretColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextBox.compositionColorProperty,
          StateValue.constant(Color(0x590A84FF)),
        ),
        DuiSetter(
          TextBox.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF0A84FF)),
        ),
        DuiSetter(
          TextBox.cornerRadiusProperty,
          5.0,
        ),
        DuiSetter(
          TextBox.borderColorProperty,
          StateValue.constant(Color(0xFF48484C)),
        ),
        DuiSetter(
          TextBox.borderWidthProperty,
          1.0,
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
          StateValue.constant(Color(0xFF1C1C1E)),
        ),
        DuiSetter(
          TextArea.selectionColorProperty,
          StateValue.constant(Color(0x400A84FF)),
        ),
        DuiSetter(
          TextArea.caretColorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
        DuiSetter(
          TextArea.compositionColorProperty,
          StateValue.constant(Color(0x590A84FF)),
        ),
        DuiSetter(
          TextArea.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF0A84FF)),
        ),
        DuiSetter(
          TextArea.cornerRadiusProperty,
          5.0,
        ),
        DuiSetter(
          TextArea.borderColorProperty,
          StateValue.constant(Color(0xFF48484C)),
        ),
        DuiSetter(
          TextArea.borderWidthProperty,
          1.0,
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
