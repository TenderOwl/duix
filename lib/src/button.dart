import 'animation.dart';
import 'button_variant.dart';
import 'command.dart';
import 'content_control.dart';
import 'control_look.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'events.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'image.dart';
import 'observable.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'ui_element.dart';

final class Button extends ContentControl with ControlLookMixin<Button> {
  Button({
    super.content,
    void Function()? onClick,
    Command? command,
    String? icon,
    double iconSize = defaultIconSize,
    StateValue<Color>? iconColor,
    double? cornerRadius,
    Color? borderColor,
    double? borderWidth,
    EdgeInsets? padding,
    bool isDefault = false,
    ButtonVariant variant = ButtonVariant.solid,
    Ellipsize ellipsize = Ellipsize.none,
    Duration pulseDuration = defaultPulseDuration,
  }) : super(templateProperty: templateProperty) {
    // The listener of the properties comes first, so the button hears about
    // the command that it takes right away.
    addPropertyListener(_propertyChanged);
    if (onClick != null) addClickHandler(onClick);
    if (command != null) setValue(commandProperty, command);
    setValue(iconProperty, icon);
    setValue(iconSizeProperty, iconSize);
    if (iconColor != null) setValue(iconColorProperty, iconColor);
    if (cornerRadius != null) setValue(cornerRadiusProperty, cornerRadius);
    if (borderColor != null) {
      setValue(borderColorProperty, StateValue.constant(borderColor));
    }
    if (borderWidth != null) setValue(borderWidthProperty, borderWidth);
    if (padding != null) setValue(paddingProperty, padding);
    setValue(isDefaultProperty, isDefault);
    setValue(pulseDurationProperty, pulseDuration);
    setValue(variantProperty, variant);
    setValue(UIElement.ellipsizeProperty, ellipsize);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The name of the icon of the theme that the button shows.
  ///
  /// A button with an icon shows the icon instead of its content, and the icon
  /// stands in the middle of the button. The content of the program waits for
  /// the icon: it comes back when the icon goes away.
  ///
  /// A button that shows an icon and a text at the same time is built by the
  /// program: the icon and the text are the children of a box.
  static const iconProperty = DuiProperty<Button, String?>(
    name: 'icon',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the icon of the button.
  static const iconSizeProperty = DuiProperty<Button, double>(
    name: 'iconSize',
    defaultValue: defaultIconSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the icon of the button.
  ///
  /// The value holds the color in every state of the button, so a theme can
  /// tell how the icon looks under the pointer and under a pressed pointer.
  ///
  /// The color is empty by default: then the icon takes the color of the
  /// theme, the way the text of the button takes it.
  static const iconColorProperty = DuiProperty<Button, StateValue<Color>?>(
    name: 'iconColor',
    defaultValue: null,
    affectsPaint: true,
  );

  /// The size of the icon of a button that rests.
  static const double defaultIconSize = 16;

  static const templateProperty = DuiProperty<Button, ControlTemplate<Button>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The background of a button that rests.
  static const defaultBackground = StateValue<Color>(
    normal: Color(0xFFE0E0E0),
    hovered: Color(0xFFD6D6D6),
    pressed: Color(0xFFB0B0B0),
    disabled: Color(0xFFECECEC),
  );

  /// The background of the button.
  ///
  /// The value holds the background of every state of the button, so a theme
  /// can tell how the button looks under the pointer and under a pressed
  /// pointer.
  static const backgroundProperty = DuiProperty<Button, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The radius of the corners of a button that rests.
  static const defaultCornerRadius = 0.0;

  /// The color of the outline of a button that rests.
  static const defaultBorderColor = StateValue.constant(Color.transparent);

  /// The width of the outline of a button that rests.
  static const defaultBorderWidth = 0.0;

  /// The radius of the corners of the button.
  ///
  /// The corners of the button are square without a radius, and a theme gives
  /// the button the rounded corners of its own style.
  static const cornerRadiusProperty = DuiProperty<Button, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The color of the outline of the button.
  ///
  /// The value holds the color of the outline in every state of the button, so
  /// a theme can tell how the frame of the button looks under the pointer and
  /// under a pressed pointer.
  static const borderColorProperty = DuiProperty<Button, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The color of the lower edge of the outline of the button.
  ///
  /// The value holds the color of the lower edge in every state of the button.
  /// A button that stands on a surface reads as standing above it when its
  /// lower edge is darker than its upper one: the lower edge is the one that
  /// meets the surface. The color is empty by default: then the outline keeps
  /// the color of [borderColorProperty] all the way around.
  static const borderBottomColorProperty =
      DuiProperty<Button, StateValue<Color>?>(
        name: 'borderBottomColor',
        defaultValue: null,
        affectsPaint: true,
      );

  /// The width of the outline of the button.
  ///
  /// The outline of the button is not seen without a width, and a theme gives
  /// the button the frame of its own style.
  static const borderWidthProperty = DuiProperty<Button, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsPaint: true,
  );

  /// The height the button never drops below.
  ///
  /// A theme that holds a scale gives the button the height of its own style
  /// here: a button of a desktop is as high as the style says whatever the
  /// height of its text is. The content stands in the middle of the button
  /// when the button is taller than its content and its padding.
  ///
  /// The value is empty by default: then the button takes the height of its
  /// content and of its padding.
  static const minHeightProperty = DuiProperty<Button, double?>(
    name: 'minHeight',
    defaultValue: null,
    affectsMeasure: true,
    affectsArrange: true,
  );

  /// The room around the content of a button that rests.
  static const defaultPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 6,
  );

  /// The room around the content of the button.
  ///
  /// The padding is the height of the button: a theme that holds a scale
  /// gives the button the steps of its own grid here.
  static const paddingProperty = DuiProperty<Button, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// Whether the button is the default button of its window.
  ///
  /// The default button of Mac OS X pulses, and the Return key of the
  /// keyboard takes it, even when the focus stands somewhere else.
  static const isDefaultProperty = DuiProperty<Button, bool>(
    name: 'isDefault',
    defaultValue: false,
    affectsPaint: true,
  );

  /// The class of CSS that names the default button of the solid variant.
  ///
  /// The class is the way a theme reaches the text and the icon of the default
  /// button: the rule `button.default-button label` gives the label inside the
  /// default button a color of its own, the way the rules of the intents of
  /// Blueprint do. A button that cannot be used holds no class, so the text of
  /// a disabled default button keeps the color of the theme.
  static const defaultButtonCssClass = 'default-button';

  /// The class of CSS of a button that refuses the action of the program.
  ///
  /// The class tells the theme that the button throws the work away, so the
  /// theme may paint the text and the icon of it in the color of the
  /// destructive actions.
  static const destructiveCssClass = 'destructive';

  /// The background of the default button.
  ///
  /// The value holds the background of the default button in every state of
  /// it, so a theme can tell how the default button looks under the pointer
  /// and under a pressed pointer.
  static const defaultButtonBackgroundProperty =
      DuiProperty<Button, StateValue<Color>>(
        name: 'defaultButtonBackground',
        defaultValue: StateValue.constant(Color(0xFF3584E4)),
        affectsPaint: true,
      );

  /// The time of one pulse of the default button.
  ///
  /// The pulse is a full run: the button lightens in the middle of the run
  /// and comes back to its color at the end of it.
  static const Duration defaultPulseDuration = Duration(milliseconds: 1200);

  /// The time of one pulse of the default button.
  ///
  /// The value is the time of a full run of the pulse, so a shorter time means
  /// a faster pulse.
  static const pulseDurationProperty = DuiProperty<Button, Duration>(
    name: 'pulseDuration',
    defaultValue: defaultPulseDuration,
    affectsPaint: true,
  );

  /// The share of the white that the pulse adds to the default button.
  static const double pulseStrength = 0.35;

  /// The share of the white that the pulse adds to the default button.
  ///
  /// The value is the share of the white that the pulse mixes into the fill of
  /// the default button at the top of the pulse. Zero takes the pulse away, so
  /// the default button keeps the colors of the theme and the window paints no
  /// frame for it.
  static const pulseStrengthProperty = DuiProperty<Button, double>(
    name: 'pulseStrength',
    defaultValue: pulseStrength,
    affectsPaint: true,
  );

  /// The look of the body of the default button.
  ///
  /// The look says how the theme paints the body of the default button: the
  /// gradient of its fill, the light line along its top edge and the shadow
  /// under it. The look is empty by default: then the default button paints the
  /// gradient of its own color, the way the button did before the look was
  /// there.
  static const defaultButtonLookProperty =
      DuiProperty<Button, StateValue<ControlLook>?>(
        name: 'defaultButtonLook',
        defaultValue: null,
        affectsPaint: true,
      );

  /// The color of the outline of the default button.
  ///
  /// The color is empty by default: then the default button takes the outline
  /// of every button. A theme that paints the default button with a fill of
  /// its own gives it an outline that fits that fill here.
  static const defaultButtonBorderColorProperty =
      DuiProperty<Button, StateValue<Color>?>(
        name: 'defaultButtonBorderColor',
        defaultValue: null,
        affectsPaint: true,
      );

  /// The color of the lower edge of the outline of the default button.
  ///
  /// The color is empty by default: then the default button takes the lower
  /// edge of every button.
  static const defaultButtonBorderBottomColorProperty =
      DuiProperty<Button, StateValue<Color>?>(
        name: 'defaultButtonBorderBottomColor',
        defaultValue: null,
        affectsPaint: true,
      );

  /// The time between two ticks of the pulse.
  ///
  /// The pulse is a slow glow, so it needs few frames. The window paints the
  /// part of itself that changed, but a frame is a frame all the same.
  static const Duration pulseTickInterval = Duration(milliseconds: 33);

  /// The look of the body of the button.
  ///
  /// The look says how the theme paints the body of the button: the gradient
  /// of the fill, the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<Button, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<Button, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The variant of the body of the button.
  ///
  /// The variant says how the theme paints the body of the button: a solid
  /// button is filled with the color of the theme, an outline button keeps only
  /// its frame and a minimal button keeps neither the fill nor the frame.
  ///
  /// The button takes the class of CSS of its variant by itself, so a theme
  /// that knows no variant paints every button the same way.
  static const variantProperty = DuiProperty<Button, ButtonVariant>(
    name: 'variant',
    defaultValue: ButtonVariant.solid,
    affectsPaint: true,
  );

  final _clickHandlers = <void Function()>[];
  Icon? _iconElement;
  UIElement? _programContent;
  ValueAnimation? _pulse;
  double _pulsePhase = 0;

  /// The template of the button.
  ///
  /// The template owns the look of the button: it presents the content of the
  /// button and reacts to the state of the control.
  @override
  ControlTemplate<Button>? get template =>
      super.template as ControlTemplate<Button>?;

  /// The background of the button.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The background that fits the state of the button right now.
  ///
  /// The default button takes the background of the default button of the
  /// theme, and the pulse of the button lightens it. A button of another
  /// variant has no fill of its own, so it keeps the background of the theme.
  Color get resolvedBackground {
    final normal =
        background.resolve(state) ??
        defaultBackground.resolve(state) ??
        const Color(0xFFE0E0E0);
    if (!isDefault || !state.enabled) return normal;
    if (variant != ButtonVariant.solid) return normal;
    final base = defaultButtonBackground.resolve(state) ?? normal;
    if (_pulsePhase <= 0) return base;
    return Color.lerp(
      base,
      const Color(0xFFFFFFFF),
      _pulsePhase * resolvedPulseStrength,
    );
  }

  /// The share of the white that the pulse adds to the default button.
  double get resolvedPulseStrength => getValue(pulseStrengthProperty);
  set resolvedPulseStrength(double value) =>
      setValue(pulseStrengthProperty, value);

  /// The look of the body of the default button, if the theme gave it one.
  StateValue<ControlLook>? get defaultButtonLook =>
      getValue(defaultButtonLookProperty);
  set defaultButtonLook(StateValue<ControlLook>? value) =>
      setValue(defaultButtonLookProperty, value);

  /// The color of the outline of the default button, if the theme gave it one.
  StateValue<Color>? get defaultButtonBorderColor =>
      getValue(defaultButtonBorderColorProperty);
  set defaultButtonBorderColor(StateValue<Color>? value) =>
      setValue(defaultButtonBorderColorProperty, value);

  /// Whether the button is the default button of its window.
  bool get isDefault => getValue(isDefaultProperty);
  set isDefault(bool value) => setValue(isDefaultProperty, value);

  /// The variant of the body of the button.
  ///
  /// The variant says how the theme paints the body of the button: a solid
  /// button is filled with the color of the theme, an outline button keeps only
  /// its frame and a minimal button keeps neither the fill nor the frame.
  ///
  /// The button takes the class of CSS of its variant by itself, so a theme
  /// that knows no variant paints every button the same way.
  ButtonVariant get variant => getValue(variantProperty);
  set variant(ButtonVariant value) => setValue(variantProperty, value);

  /// The command of the button.
  ///
  /// A button with a command runs the command when it is pressed, and it is
  /// disabled while the command cannot run. The command is the action of the
  /// button: the handlers of the click of the button do not run then.
  static const commandProperty = DuiProperty<Button, Command?>(
    name: 'command',
    defaultValue: null,
    affectsPaint: true,
  );

  /// The command of the button.
  ///
  /// A button with a command runs the command when it is pressed, and it is
  /// disabled while the command cannot run. The command is the action of the
  /// button: the handlers of the click of the button do not run then.
  Command? get command => getValue(commandProperty);
  set command(Command? value) => setValue(commandProperty, value);

  /// The name of the icon of the theme that the button shows.
  ///
  /// A button with an icon shows the icon instead of its content, and the icon
  /// stands in the middle of the button.
  String? get icon => getValue(iconProperty);
  set icon(String? value) => setValue(iconProperty, value);

  /// The size of the icon of the button.
  double get iconSize => getValue(iconSizeProperty);
  set iconSize(double value) => setValue(iconSizeProperty, value);

  /// The color of the icon of the button.
  ///
  /// The color is empty when the icon takes the color of the theme.
  StateValue<Color>? get iconColor => getValue(iconColorProperty);
  set iconColor(StateValue<Color>? value) => setValue(iconColorProperty, value);

  /// The content of the button.
  ///
  /// A button that shows an icon holds the icon as its content, and the content
  /// of the program waits for the icon in [programContent].
  @override
  UIElement? get content => super.content;

  @override
  set content(UIElement? value) {
    final element = _iconElement;
    if (element != null && !identical(value, element)) {
      // The button shows its icon, so the content of the program waits for
      // the icon to go away.
      _programContent = value;
      return;
    }
    super.content = value;
  }

  /// The content that the program gave the button.
  ///
  /// The content waits while the button shows its icon, and it comes back when
  /// the icon goes away.
  UIElement? get programContent =>
      _iconElement == null ? super.content : _programContent;

  /// The background of the default button.
  StateValue<Color> get defaultButtonBackground =>
      getValue(defaultButtonBackgroundProperty);
  set defaultButtonBackground(StateValue<Color> value) =>
      setValue(defaultButtonBackgroundProperty, value);

  /// The phase of the pulse of the default button, from zero to one.
  ///
  /// The phase is zero when the button rests and one when the pulse is at its
  /// top. A button that is not the default one never pulses.
  double get pulsePhase => _pulsePhase;

  /// The time of one pulse of the default button.
  Duration get pulseDuration => getValue(pulseDurationProperty);
  set pulseDuration(Duration value) => setValue(pulseDurationProperty, value);

  /// The look of the body of the button.
  ///
  /// The default button paints the color of the theme by itself. The gradient
  /// of the theme would hide the blue of the default button and the pulse
  /// with it, so the gradient of the default button is the one of its own
  /// color, or the look that the theme gave to the default button with
  /// [defaultButtonLook]. A button of another variant has no fill of its own,
  /// so it keeps the look of the theme.
  ///
  /// A button of another variant keeps no gradient either: the body of a
  /// button without a gradient is painted with the color of the button, and
  /// the theme decides what that color is.
  @override
  ControlLook get resolvedLook {
    final base = super.resolvedLook;
    if (variant != ButtonVariant.solid) return base.withoutGradient();
    if (!isDefault || !state.enabled) return base;
    final own = defaultButtonLook?.resolve(state);
    if (own == null) return base.withColor(resolvedBackground);
    return _pulsed(own);
  }

  /// The look of the default button with the pulse mixed into its fill.
  ///
  /// A look without a gradient keeps its fill: the pulse has nothing to
  /// lighten, so the look stays as the theme gave it.
  ControlLook _pulsed(ControlLook look) {
    final share = _pulsePhase * resolvedPulseStrength;
    final top = look.gradientTop;
    final bottom = look.gradientBottom;
    if (share <= 0 || top == null || bottom == null) return look;
    const white = Color(0xFFFFFFFF);
    return look.withGradient(
      Color.lerp(top, white, share),
      Color.lerp(bottom, white, share),
    );
  }

  /// The radius of the corners of the button.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  /// The room around the content of the button.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  @override
  EdgeInsets get contentInsets => padding;

  /// The radius of the corners of the button that is concentric with the
  /// surface the button stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The ring of the focus follows the rounded corners of the button.
  @override
  FocusRingShape get defaultFocusRingShape => FocusRingShape.rounded;

  @override
  double get focusRingRadius => resolvedCornerRadius;

  /// The color of the outline of the button.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the lower edge of the outline of the button, if the theme
  /// gave it one.
  StateValue<Color>? get borderBottomColor =>
      getValue(borderBottomColorProperty);
  set borderBottomColor(StateValue<Color>? value) =>
      setValue(borderBottomColorProperty, value);

  /// The color of the lower edge of the outline of the default button, if the
  /// theme gave it one.
  StateValue<Color>? get defaultButtonBorderBottomColor =>
      getValue(defaultButtonBorderBottomColorProperty);
  set defaultButtonBorderBottomColor(StateValue<Color>? value) =>
      setValue(defaultButtonBorderBottomColorProperty, value);

  /// The height the button never drops below, if the theme gave it one.
  double? get themeMinHeight => getValue(minHeightProperty);
  set themeMinHeight(double? value) => setValue(minHeightProperty, value);

  /// The height the button never drops below.
  ///
  /// The height of the theme wins over the one that the program gave the
  /// button when it is the greater of the two, and the most the program
  /// allows wins over both: a theme never stretches a button beyond the
  /// height the program capped it at.
  @override
  double get minHeight {
    final own = getValue(minHeightProperty);
    final base = super.minHeight;
    final wanted = own != null && own > base ? own : base;
    final most = super.maxHeight;
    return wanted > most ? most : wanted;
  }

  /// The width of the outline of the button.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The color of the outline that fits the state of the button right now.
  ///
  /// The default button takes the outline of its own when the theme gave it
  /// one.
  Color get resolvedBorderColor {
    if (isDefault && state.enabled && variant == ButtonVariant.solid) {
      final own = defaultButtonBorderColor?.resolve(state);
      if (own != null) return own;
    }
    return borderColor.resolve(state) ??
        defaultBorderColor.resolve(state) ??
        Color.transparent;
  }

  /// The color of the lower edge of the outline that fits the state of the
  /// button right now, if the theme gave the button one.
  ///
  /// The default button takes the lower edge of its own when the theme gave it
  /// one. A button without a lower edge keeps one color all the way around.
  Color? get resolvedBorderBottomColor {
    if (isDefault && state.enabled && variant == ButtonVariant.solid) {
      final own = defaultButtonBorderBottomColor?.resolve(state);
      if (own != null) return own;
    }
    return borderBottomColor?.resolve(state);
  }

  @override
  bool get handlesPointerPress => true;

  /// The button can be used while the command of it can run.
  ///
  /// A button without a command keeps the state that the program gave it.
  @override
  bool get isEnabled => super.isEnabled && (command?.canExecute ?? true);

  @override
  set isEnabled(bool value) {
    super.isEnabled = value;
    applyDisabledClass();
    _applyDefaultClass();
  }

  void addClickHandler(void Function() handler) => _clickHandlers.add(handler);
  void removeClickHandler(void Function() handler) =>
      _clickHandlers.remove(handler);

  /// Takes the button, the way the Return key of the keyboard takes it.
  ///
  /// The method calls the handlers of the button, so a program that wants to
  /// know about the default button of its window can ask the button itself.
  void activate() => _activate();

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    focus();
  }

  @override
  void onReleased(PointerEventArgs args) {
    _activate();
    args.handled = true;
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled ||
        args.primaryShortcutPressed ||
        (args.key != 'space' && args.key != 'enter')) {
      return;
    }
    _activate();
    args.handled = true;
  }

  void _activate() {
    final command = _command;
    if (command != null) {
      // The command is the action of the button, so the handlers of the click
      // of the button do not run.
      command.execute();
      return;
    }
    for (final handler in List<void Function()>.of(_clickHandlers)) {
      handler();
    }
  }

  /// The command of the button, if it has one.
  Command? get _command => getValue(commandProperty);

  /// The state of the button changed.
  void _propertyChanged(PropertyChangedEvent event) {
    if (identical(event.property, commandProperty)) {
      _commandChanged(event.oldValue as Command?, event.newValue as Command?);
    }
    if (identical(event.property, iconProperty)) {
      _applyIcon();
    }
    if (identical(event.property, iconSizeProperty) ||
        identical(event.property, iconColorProperty)) {
      _applyIconLook();
    }
    if (identical(event.property, variantProperty)) {
      _applyVariantClass();
    }
    if (identical(event.property, isDefaultProperty) ||
        identical(event.property, variantProperty)) {
      _applyDefaultClass();
    }
    if (!identical(event.property, isDefaultProperty) &&
        !identical(event.property, variantProperty) &&
        !identical(event.property, pulseStrengthProperty)) {
      return;
    }
    // The pulse paints the fill of the button, so a button without a fill of
    // its own does not pulse, and a theme that takes the pulse away leaves the
    // button alone.
    if (isDefault &&
        variant == ButtonVariant.solid &&
        resolvedPulseStrength > 0) {
      _startPulse();
    } else {
      _stopPulse();
    }
  }

  /// The icon of the button changed, so the button shows another icon.
  void _applyIcon() {
    final name = icon;
    final element = _iconElement;
    if (name == null || name.isEmpty) {
      if (element == null) return;
      _iconElement = null;
      // The content of the program comes back.
      super.content = _programContent;
      _programContent = null;
      return;
    }
    if (element == null) {
      // The content of the program waits for the icon.
      _programContent = super.content;
      final icon = Icon(iconName: name);
      _iconElement = icon;
      super.content = icon;
      _applyIconLook();
      return;
    }
    element.iconName = name;
  }

  /// The size or the color of the icon changed.
  void _applyIconLook() {
    final element = _iconElement;
    if (element == null) return;
    element.size = iconSize;
    final color = iconColor;
    if (color == null) {
      // The icon takes the color of the theme, so the color that the program
      // gave to the icon goes away.
      element.clearLocalValue(Icon.colorProperty);
      return;
    }
    element.setLocalValue(Icon.colorProperty, color);
  }

  /// The button took another command.
  void _commandChanged(Command? oldCommand, Command? newCommand) {
    oldCommand?.removeListener(_commandStateChanged);
    newCommand?.addListener(_commandStateChanged);
    _commandStateChanged();
  }

  /// The state of the command changed, so the button changes its state.
  void _commandStateChanged() {
    invalidatePaint();
    window?.validateFocus();
    applyDisabledClass();
    _applyDefaultClass();
  }

  /// Takes the class of CSS of the variant of the button.
  ///
  /// The class is the way the theme knows the variant of the button, so the
  /// button keeps the class of its own variant and takes the classes of the
  /// other variants away.
  void _applyVariantClass() {
    for (final variant in ButtonVariant.values) {
      final name = variant.cssClass;
      if (name == null) continue;
      if (variant == this.variant) {
        addCssClass(name);
      } else {
        removeCssClass(name);
      }
    }
  }

  /// Takes the class of CSS of the default button, or takes it away.
  ///
  /// The class belongs to the default button of the solid variant that can be
  /// used: another variant has no fill of its own, and a button that cannot be
  /// used keeps the text of the theme.
  void _applyDefaultClass() {
    if (isDefault && variant == ButtonVariant.solid && isEnabled) {
      addCssClass(defaultButtonCssClass);
    } else {
      removeCssClass(defaultButtonCssClass);
    }
  }

  /// Starts the pulse of the default button.
  void _startPulse() {
    _pulse?.stop();
    final pulse = ValueAnimation(
      duration: pulseDuration,
      easing: easeInOutPulse,
      tickInterval: pulseTickInterval,
      onChanged: _onPulse,
    );
    _pulse = pulse;
    pulse.animateTo(1, from: 0);
  }

  /// Stops the pulse of the default button.
  void _stopPulse() {
    _pulse?.stop();
    _pulsePhase = 0;
  }

  /// The pulse moved.
  void _onPulse(double value) {
    _pulsePhase = value;
    invalidatePaint();
    if (value >= 1 && isDefault) {
      // The pulse comes back to its start, so the button pulses as long as it
      // is the default one.
      _pulse?.animateTo(1, from: 0);
    }
  }

  @override
  void onMounted() {
    applyDisabledClass();
    _applyDefaultClass();
    if (isDefault &&
        variant == ButtonVariant.solid &&
        resolvedPulseStrength > 0) {
      _startPulse();
    }
    super.onMounted();
  }

  @override
  void onUnmounted() {
    _stopPulse();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    _pulse?.dispose();
    _pulse = null;
    super.onDisposed();
  }

  @override
  SemanticsRole get semanticsRole => SemanticsRole.button;

  @override
  SemanticsState get semanticsState => SemanticsState(
    focused: state.focused,
    disabled: !state.enabled,
    pressed: state.pressed,
  );

  @override
  Size measureContentCore(Size availableSize) {
    // The content is measured in the room it gets: the padding of the button
    // stands around it, so the text of the button is cut to the room that is
    // left, and the button never grows past the room of its parent.
    final room = padding;
    final inner = Size(
      (availableSize.width - room.horizontal).clamp(0, double.infinity),
      (availableSize.height - room.vertical).clamp(0, double.infinity),
    );
    final childSize = super.measureContentCore(inner);
    return Size(
      childSize.width + room.horizontal,
      childSize.height + room.vertical,
    );
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    final room = padding;
    final child = content;
    if (child == null) return;
    final freeWidth = finalRect.width - room.horizontal;
    final freeHeight = finalRect.height - room.vertical;
    final innerWidth = freeWidth < 0 ? 0.0 : freeWidth;
    final innerHeight = freeHeight < 0 ? 0.0 : freeHeight;
    // A theme that gives the button a height of its own stands the content in
    // the middle of the button: the button is taller than its content and its
    // padding, and the text has to stay in the middle of it. A button without
    // a height of the theme keeps the whole room around its content.
    final wanted = child.desiredSize.height;
    final keepsItsHeight = getValue(minHeightProperty) != null;
    final height = keepsItsHeight && wanted < innerHeight
        ? wanted
        : innerHeight;
    child.arrange(
      Rect.fromLTWH(
        finalRect.left + room.left,
        finalRect.top + room.top + (innerHeight - height) / 2,
        innerWidth,
        height,
      ),
    );
  }

  @override
  void renderContentCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlFrame(
      context,
      bounds,
      resolvedLook,
      resolvedBackground,
      borderColor: resolvedBorderColor,
      borderBottomColor: resolvedBorderBottomColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
    );
    super.renderContentCore(context);
  }
}
