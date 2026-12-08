# Writing a new widget

The toolkit is retained: a program builds a tree of widgets once, and the
toolkit keeps that tree, measures it, arranges it and draws it. A widget is an
ordinary Dart object that knows how to look and how to behave.

This page describes what a widget consists of and how to add one to the
package. The page about themes describes how a theme paints the widgets that
already exist.

## The base classes

| Class | What it gives |
| --- | --- |
| `UIElement` | The property system, the theme, the layout hooks. |
| `Control` | The state of the widget (hover, press, focus, disabled), the ring of the focus, the pointer capture. |
| `ContentControl` | A single child: the `content` of the widget. |
| `TemplatedControl` | A look that a template can replace, and named parts that a template can place. |

A widget that only draws something extends `Control`. A widget with a child
extends `ContentControl`. A widget whose look a program may want to replace
extends `TemplatedControl` and declares a template property.

## Step 1: the class and its properties

Every value of a widget is a property. A property has a name, a default value
and a type, and it says what it affects:

```dart
static const backgroundProperty = DuiProperty<Badge, StateValue<Color>>(
  name: 'background',
  defaultValue: defaultBackground,
  affectsPaint: true,
);
```

`affectsMeasure` means that the widget has to be measured again when the value
changes, `affectsArrange` means that it has to be arranged again, and
`affectsPaint` means that the next frame has to draw it again.

The constructor takes a plain value, so that the program writes
`Badge(background: Colors.blue)` and not a `StateValue`. The property itself
holds a `StateValue`, so that a theme can tell how the widget looks in every
state:

```dart
Badge({Color background = defaultBackgroundColor})
    : super(templateProperty: templateProperty) {
  setValue(backgroundProperty, StateValue.constant(background));
}
```

A widget exposes its properties as getters and setters, and it offers a
`resolved...` getter for the value that fits the state of the widget right now:

```dart
StateValue<Color> get background => getValue(backgroundProperty);
set background(StateValue<Color> value) => setValue(backgroundProperty, value);

Color get resolvedBackground =>
    background.resolve(state) ?? defaultBackground.resolve(state) ??
    defaultBackgroundColor;
```

The `resolved...` getter is the one the drawing uses. A theme writes into the
property, and the widget picks the value of the state it is in.

## Step 2: measuring, arranging and drawing

A widget that extends `Control` implements three hooks:

```dart
@override
Size measureCore(Size availableSize) { ... }

@override
void arrangeCore(Rect finalRect) { ... }

@override
void renderCore(DrawingContext context) { ... }
```

`measureCore` returns the size the widget asks for, `arrangeCore` places the
children of the widget inside the rectangle the layout gave it, and
`renderCore` draws the widget.

A widget that extends `TemplatedControl` or `ContentControl` implements the
same three things with the names `measureContentCore`, `arrangeContentCore` and
`renderContentCore`. They draw the widget when it has no template, and the
template takes over when there is one.

The drawing context draws shapes, lines, paths, pictures and text:

```dart
context.drawRoundedRect(bounds, 8, 8, Paint(resolvedBackground));
context.drawLine(from, to, Paint(resolvedBorderColor, strokeWidth: 1));
```

A paint without a stroke width fills the shape, a paint with one strokes its
outline.

### Drawing text

A widget that draws a text of its own mixes `TextRendering` into itself. The
mixin keeps the layout of the text, hands it out again while the text, the
size of the font, the direction and the backend stay the same, and releases it
when the widget leaves the window:

```dart
final class Caption extends TemplatedControl with TextRendering {
  @override
  Size measureContentCore(Size availableSize) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: availableSize.width,
    );
    return Size(layout.width, layout.height);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: bounds.width,
    );
    layout.draw(context, Point(bounds.left, bounds.top), paint: Paint(color));
  }

  @override
  void onUnmounted() => releaseTextLayout();
}
```

`Label`, `Hyperlink` and the checkable controls draw their text this way.

### Items and models

A widget that shows a list of items takes them from a model. The model holds
the items and tells about their changes, so the widget redraws itself when
the items change:

```dart
final model = ListModel<String>(['one', 'two']);
model.add('three');
```

A model of a list can be wrapped in a filter model that hides the items
that do not pass a rule, and a selection model can follow the model of the
items. The chain is the one of a list of a desktop:

```text
ListView
 └── selectionModel — the chosen items
      └── filterModel — the visible items
           └── model — the items
```

`ListView` builds that chain for a program: it takes the model, the filter
model and the selection model and keeps them together. The selection follows
the items, so the chosen items move when the items of the model move.

### Signals

A widget with items tells about what happens with them, the way a desktop
toolkit does. The mixin `ItemSignals<T>` holds the signals of such a widget:
an item is clicked, double-clicked or chosen.

```dart
final class PictureList extends ItemsControl<Picture>
    with ItemSignals<Picture> {
  @override
  bool get activateOnSingleClick => getValue(activateOnSingleClickProperty);
  @override
  set activateOnSingleClick(bool value) =>
      setValue(activateOnSingleClickProperty, value);

  void _pointerDown(Object sender, PointerEventArgs args) {
    final index = indexAt(args.position);
    if (index == null) return;
    emitItemPress(itemsSource.elementAt(index), args.clickCount);
  }
}
```

`emitItemPress` tells the click of the first press of a pair, the double click
of the second one and chooses the item by the press that completes the choice:
the first one when `activateOnSingleClick` is on and the second one when it is
off. The number of the clicks comes in `PointerEventArgs.clickCount` — the
window counts them, so the widget does not measure the time itself.

## Step 3: the state of the widget

The base class keeps the state up to date and hands it over as a whole:

```dart
final state = WidgetState(
  enabled: isEnabled,
  hovered: isPointerOver,
  pressed: isPressed,
  focused: isFocused,
);
```

The state is what `StateValue.resolve` reads. A widget that is not interactive
says so:

```dart
@override
bool get isFocusable => false;
```

## Step 4: input and focus

The input arrives as routed events. A widget subscribes to the events it
needs and unsubscribes when it is disposed:

```dart
Badge({void Function()? onClick}) : super(templateProperty: templateProperty) {
  if (onClick != null) addClickHandler(onClick);
  addHandler(UIElement.pointerDown, _pointerDown);
  addHandler(UIElement.keyDown, _keyDown);
}

void _pointerDown(Object sender, PointerEventArgs args) {
  if (!isEnabled) return;
  focus();
}

void _keyDown(Object sender, KeyEventArgs args) {
  if (!isEnabled || args.key != 'space') return;
  _activate();
  args.handled = true;
}
```

A widget that wants the press state says `handlesPointerPress => true` and
reacts to the release in `onReleased`:

```dart
@override
bool get handlesPointerPress => true;

@override
void onReleased(PointerEventArgs args) {
  _activate();
  args.handled = true;
}
```

A behaviour that does not belong to the widget itself is written as a
controller: it is a separate object that is attached to the widget or to the
window and hears the events in the phase it names. See the events in
`doc/usage.md`.

```dart
final watch = EventController(phase: EventPhase.capture)
  ..addHandler(UIElement.pointerMove, _pointerMove);

slider.addController(watch);
```

A widget that drags something takes the controller of a drag: it follows the
pointer while the button is held, even when the pointer leaves the widget, and
tells about the drag.

```dart
final drag = DragController()..addDragListener(_dragged);

slider.addController(drag);
```

`focus()` takes the keyboard focus, and the ring of the focus is drawn around
the whole widget. A widget that draws its ring around a part of itself says
where:

```dart
@override
Rect get focusRingBounds => bounds;
```

## Step 5: semantics

The tree of semantics is what the assistive technologies of the system read. A
widget that means something gives its role, its name and its state:

```dart
@override
SemanticsRole get semanticsRole => SemanticsRole.label;

@override
String get semanticsName => text;

@override
SemanticsState get semanticsState => SemanticsState(
      focused: state.focused,
      disabled: !state.enabled,
    );
```

A widget without a role is flattened away, so its children move up to its
parent.

## Step 6: a template

A template builds the look of a widget. The widget keeps its content and the
template decides where it sits:

```dart
static const templateProperty = DuiProperty<Badge, ControlTemplate<Badge>?>(
  name: 'template',
  defaultValue: null,
  affectsMeasure: true,
  affectsPaint: true,
);

@override
ControlTemplate<Badge>? get template =>
    super.template as ControlTemplate<Badge>?;
```

A program replaces the look of the widget like this:

```dart
badge.template = ControlTemplate<Badge>(
  (control) => StackPanel(
    children: [Label(text: control.text)],
  ),
  focusRingShape: FocusRingShape.rectangle,
);
```

A widget that shows a part of itself — the text of a field, the scroll bars of
a scrollable area — registers that part and lets the template place it:

```dart
_textPart = TemplatePart('text', this);
registerPart('text', _textPart);
```

A part that no template places stays with the widget, so the content of the
widget is never lost.

## Step 7: the widget in the package

A widget that goes into the package needs four things:

1. The class itself in `lib/src/<widget>.dart`, with a doc comment on every
   public member.
2. An export in `lib/dui.dart`, so that the program can reach the widget.
3. A test in `test/<widget>_test.dart`. The test draws the widget into a
   `RecordingDrawingContext` and checks the shapes and the colors of the frame.
4. An example in `example/native_<widget>.dart` with a `--smoke` mode, so that
   the widget can be seen and checked on a real screen.

A widget that the ready themes should paint gets a style in
`lib/src/aqua_theme.dart` as well. The page about themes describes that.

## The whole widget

The example above is a badge: a small rounded plate with a count on it. It is
a complete widget of the package.

```dart
import 'package:duix/dui.dart';

/// A small rounded plate that shows a count.
final class Badge extends ContentControl {
  Badge({
    String text = '',
    Color background = defaultBackgroundColor,
    Color foreground = defaultForegroundColor,
    double cornerRadius = defaultCornerRadius,
    void Function()? onClick,
  }) : super(templateProperty: templateProperty) {
    _label = Label(fontSize: 12);
    content = _label;
    setValue(textProperty, text);
    setValue(backgroundProperty, StateValue.constant(background));
    setValue(foregroundProperty, StateValue.constant(foreground));
    setValue(cornerRadiusProperty, cornerRadius);
    if (onClick != null) addClickHandler(onClick);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The background of a badge that rests.
  static const defaultBackground = StateValue.constant(Color(0xFF3A3A3C));

  /// The color of the text of a badge that rests.
  static const defaultForeground = StateValue.constant(Color(0xFFFFFFFF));

  /// The radius of the corners of a badge that rests.
  static const defaultCornerRadius = 4.0;

  static const defaultBackgroundColor = Color(0xFF3A3A3C);
  static const defaultForegroundColor = Color(0xFFFFFFFF);

  static const templateProperty = DuiProperty<Badge, ControlTemplate<Badge>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  static const textProperty = DuiProperty<Badge, String>(
    name: 'text',
    defaultValue: '',
    affectsMeasure: true,
    affectsPaint: true,
  );

  static const backgroundProperty = DuiProperty<Badge, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  static const foregroundProperty = DuiProperty<Badge, StateValue<Color>>(
    name: 'foreground',
    defaultValue: defaultForeground,
    affectsPaint: true,
  );

  static const cornerRadiusProperty = DuiProperty<Badge, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsMeasure: true,
    affectsPaint: true,
  );

  late final Label _label;
  final _clickHandlers = <void Function()>[];

  String get text => getValue(textProperty);
  set text(String value) => setValue(textProperty, value);

  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  Color get resolvedBackground =>
      background.resolve(state) ?? defaultBackground.resolve(state) ??
      defaultBackgroundColor;

  StateValue<Color> get foreground => getValue(foregroundProperty);
  set foreground(StateValue<Color> value) =>
      setValue(foregroundProperty, value);

  Color get resolvedForeground =>
      foreground.resolve(state) ?? defaultForeground.resolve(state) ??
      defaultForegroundColor;

  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  /// The template of the badge.
  @override
  ControlTemplate<Badge>? get template =>
      super.template as ControlTemplate<Badge>?;

  void addClickHandler(void Function() handler) => _clickHandlers.add(handler);

  void removeClickHandler(void Function() handler) =>
      _clickHandlers.remove(handler);

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    focus();
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled || args.key != 'space') return;
    _activate();
    args.handled = true;
  }

  void _activate() {
    for (final handler in List<void Function()>.of(_clickHandlers)) {
      handler();
    }
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (identical(property, textProperty)) {
      _label.text = newValue as String;
    }
    if (identical(property, foregroundProperty)) {
      _label.color = newValue as StateValue<Color>;
    }
  }

  @override
  bool get isFocusable => true;

  @override
  bool get handlesPointerPress => true;

  @override
  void onReleased(PointerEventArgs args) {
    _activate();
    args.handled = true;
  }

  @override
  SemanticsRole get semanticsRole => SemanticsRole.label;

  @override
  String get semanticsName => text;

  @override
  Size measureContentCore(Size availableSize) {
    final size = super.measureContentCore(availableSize);
    return Size(size.width + 16, size.height + 8);
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    content?.arrange(Rect.fromLTWH(
      finalRect.left + 8,
      finalRect.top + 4,
      (finalRect.width - 16).clamp(0, double.infinity),
      (finalRect.height - 8).clamp(0, double.infinity),
    ));
  }

  @override
  void renderContentCore(DrawingContext context) {
    context.drawRoundedRect(
      bounds,
      cornerRadius,
      cornerRadius,
      Paint(resolvedBackground),
    );
    super.renderContentCore(context);
  }
}
```

## Checklist

- Every value of the widget is a property, and every color is a
  `StateValue<Color>`.
- The constructor takes plain values, so that the program writes
  `Badge(text: '3')` and not a `StateValue`.
- The drawing uses the `resolved...` getters, not the raw properties.
- The widget says whether it is focusable, and it draws the ring of the focus
  where it belongs.
- The widget gives its role and its name to the tree of semantics.
- The widget has a test that draws it and checks the result.

## Rules of the project

- A static member and an instance member of one class cannot have the same
  name. When the getter takes the name of the property, the constant with the
  default value is renamed: `CheckBox.boxRadius` became
  `CheckBox.defaultBoxRadius`.
- A new role of the semantics goes to the end of `SemanticsRole`, because the
  index of a role crosses the native ABI.
- The Dart files of the package use LF, the native sources use CRLF, and
  `plan.md` uses CRLF as well.
- `dart format` and `dart analyze` must be clean before a commit.
