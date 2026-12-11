# Using the library

The toolkit is a tree of controls that a program builds once and keeps. The
tree is measured, arranged and drawn by the window, and the user works with it
through the keyboard and the pointer.

This page is the map of the library: what a control is, how a program sets its
values, how the user talks to it and where the pieces of a bigger program
live. The pages next to it go deeper: [controls.md](controls.md) lists every
widget of the set, [app.md](app.md) describes how an application is built,
[widgets.md](widgets.md) explains how to write a widget of your own and
[themes.md](themes.md) how to write a theme.

## The tree of controls

Every element of the tree is a `UIElement`. It knows its parent, its size
request, its place on the screen and the data that belongs to it. The classes
under it add the abilities a widget needs:

```text
UIElement            — the tree, the properties, the data context
└── Control          — the state, the focus, the pointer and the keyboard
    ├── TemplatedControl — a control that draws itself through a template
    │   ├── ContentControl — a control with one child
    │   └── Panel         — a control with many children
    └── Spacer, ItemsControl, TextEditor, ...
```

A program builds the tree by handing one element to another. The parent
measures the child, gives it a place and draws it:

```dart
final window = Window(
  content: StackPanel(
    spacing: 12,
    padding: const EdgeInsets.all(24),
    children: [
      Label(text: 'Hello', fontSize: 28),
      Button(content: Label(text: 'Go'), onClick: () => print('go')),
    ],
  ),
);
```

The coordinates of an element are the coordinates of the window, so a hit test
and a pointer event use the same numbers. `bounds` is the place of the element
on the screen, `allocatedSize` is the size it got, `desiredSize` is the size it
asked for.

## The place of a control

The parent measures the child and gives it a place. The alignment of the child
says where it stands in that place: `horizontalAlignment` and
`verticalAlignment` are `stretch` by default, so a control fills the place it
got, the way the `halign` and the `valign` of GTK fill it.

```dart
Label(text: 'Hello')
  ..horizontalAlignment = HorizontalAlignment.center
  ..verticalAlignment = VerticalAlignment.center;
```

A control that wants more room than it asks for says so to its parent:
`expandsHorizontally` and `expandsVertically` are the `hexpand` and the
`vexpand` of GTK. A panel that has free room gives it to the children that
ask for it along its own axis, so the child of a vertical box asks for it
with `expandsVertically`. `isExpanding` asks for both axes at once, and the
`Spacer` uses it to push the children that follow it to the far end of the
panel.

## Properties

A property is a piece of the state of a control that a program, a theme or a
style can set. Every control declares its properties as `DuiProperty`
constants, and the control reads and writes them through the property system:

```dart
final label = Label(text: 'Hello')
  ..fontSize = 20
  ..color = Colors.black;
```

The values of a property live in layers: the default of the property, the
value that the theme of the parent gives, the value of the style of the
control, the value that a binding brings and the value that the program set.
The value that the program set wins, and the theme of the window wins over
the theme of the application. `getValueSource` tells which layer a value
comes from.

A text that does not fit its room is cut when the control names the way of the
cut. `ellipsize` is `Ellipsize.none` (the default), `Ellipsize.start`,
`Ellipsize.middle` or `Ellipsize.end`, and the ellipsis takes the place of the
part that is lost:

```dart
Button(
  content: Label(text: 'A long text of the button'),
  ellipsize: Ellipsize.end,
);
```

The value is inherited: the mode of a button reaches the text of its label, and
a label with a mode of its own keeps it. A theme writes the same in its
stylesheet, with the property `ellipsize`: `label { ellipsize: end; }`.

### The states of a control

A control is in a state at every moment: it is enabled or not, the pointer is
over it or not, the pointer is pressed on it or not, it has the focus or not.
`WidgetState` gathers the flags into one value:

```dart
final state = WidgetState(
  enabled: isEnabled,
  hovered: isPointerOver,
  pressed: isPressed,
  focused: isFocused,
);
```

A visual property holds a `StateValue` — a value for every state of the
control. A state without a value of its own falls back to the resting one:

```dart
Button(
  background: StateValue(
    normal: const Color(0xFF3584E4),
    hovered: const Color(0xFF4A94E8),
    pressed: const Color(0xFF2A73C4),
  ),
);
```

`resolvedBackground` gives the color of the state the control is in right now.

### Themes

A theme paints a whole tree at once. It holds named tokens and styles, and a
style sets the properties of the controls of one kind:

```dart
const darkTheme = Theme(
  name: 'dark',
  styles: [
    Style<Button>(
      setters: [
        DuiSetter(Button.backgroundProperty, StateValue.constant(Color(0xFF1E1E1E))),
      ],
    ),
  ],
);
```

A theme of a window wins over a theme of the application, and a theme of an
element wins over a theme of its parent. `doc/themes.md` describes the whole
mechanism.

A theme may also hold a table of styles of CSS, and a class of CSS names a
group of controls: the class `intent-primary` names the intent of a button and
the class `variant-outline` names its variant. The button takes the class of
its own variant by itself, so a program writes `variant: ButtonVariant.outline`
and the theme paints the button the way it wants.

A change of the theme repaints the window at once: the theme paints the
background of the window and the look of every control, and the text of a
control takes the color of the theme in the same frame.

## Binding

A program keeps its state in an `ObservableValue` and binds a control to it.
The control follows the value without the program touching the control again:

```dart
final counter = ObservableValue<int>(0);
final label = Label()
  ..bind(Label.textProperty, counter.map((value) => 'Clicks: $value').asBinding());
```

`bind` takes a property and a binding. A binding reads the value and, when
the property may be written, writes it back:

```dart
counter.addListener(() {
  slider.value = counter.value.toDouble();
});
```

`BindingMode.oneWay` is the default. `BindingMode.twoWay` writes the value of
the control back into the binding when the program changes the control, and the
program changes the control when the user works with it:

```dart
searchBox.bind(TextBox.textProperty, search.asBinding(), mode: BindingMode.twoWay);
```

## Events

The user talks to the tree through routed events. A control subscribes to the
events it needs:

```dart
addHandler(UIElement.pointerDown, _pointerDown);
addHandler(UIElement.keyDown, _keyDown);
```

The events of the pointer are `previewPointerDown`, `pointerDown`,
`pointerMove`, `pointerUp`, `pointerEnter`, `pointerLeave` and `mouseWheel`.
The events of the keyboard are `keyDown`, `textInput` and `textEditing`. The
preview events run before the others and on the way down the tree, so a control
can take a look at an event before it reaches its target. A handler that took
the event sets `args.handled = true`.

Every event knows how it walks the tree. A bubble goes from the target up to
the root, a tunnel goes from the root down to the target, and a direct event
goes to the target alone. The events of the pointer that came over an element
and that left it are direct: the pointer came over the element and over the way
of that element to the root of the tree, so every element of the way says that
the pointer is over it, and each of them gets an event of its own.
The state of the pointer over the control (`isPointerOver`) is already true
when the event of the pointer that came over it comes, and it is already false
when the event of the pointer that left it comes.

```dart
button.addHandler(UIElement.pointerEnter, (_, args) => showTip(args.position));
button.addHandler(UIElement.pointerLeave, (_, __) => hideTip());
```

`PointerEventArgs` tells where the pointer is, which button it holds and how
many clicks in a row it made at that place:

```dart
void _pointerDown(Object sender, PointerEventArgs args) {
  if (args.button != PointerButton.primary) return;
  if (args.clickCount > 1) {
    // The second click of a pair.
  }
}
```

The window counts the clicks: `Window.doubleClickInterval` (400 ms) and
`Window.doubleClickDistance` (4 pixels) say what makes a pair.

### Event controllers

A handler belongs to the element it is written in. A controller is a separate
object: it is attached to an element or to a window and hears the events
wherever it is needed, so the behaviour is written once. The controller says
in which phase of the propagation it wants to hear the event:

```dart
final watch = EventController(phase: EventPhase.capture)
  ..addHandler(UIElement.pointerDown, _pointerDown);

button.addController(watch);
```

The phases are the phases of GTK: `EventPhase.capture` hears the event while
it comes down the tree, before the target gets it, `EventPhase.target` hears
the event of the element the controller is attached to and of nothing else,
and `EventPhase.bubble` hears the event while it goes up the tree, after the
target got it. The handlers of an element hear the event before the
controllers of the element, and a controller that took the event
(`args.handled = true`) stops the propagation. The same controller can be
attached to several elements at once.

The controller of a window hears the events of the whole tree of the window
and of the open popups. It follows the content, so it keeps hearing the
events when the content of the window is replaced:

```dart
window.addController(
  EventController(phase: EventPhase.capture)
    ..addHandler(UIElement.pointerDown, _pointerDown),
);
```

A direct event goes to the target alone, so the controllers of the parents and
the controller of the window do not hear it.

A click that comes outside of an open popup is taken by the popup, so a
controller in the bubble phase does not hear that click, while a controller in
the capture phase hears it before the popup takes it.

### The controller of a drag

A drag is a gesture of its own: the pointer is pressed, it goes, and it is
released. The controller of a drag does that work, so a widget that drags
something does not write the same gesture again and again:

```dart
final drag = DragController()..addDragListener(_dragged);

slider.addController(drag);

void _dragged(DragEventArgs args) {
  switch (args.phase) {
    case DragPhase.begin:
      _startValue = value;
      break;
    case DragPhase.update:
      value = _valueAt(args.position);
      break;
    case DragPhase.end:
    case DragPhase.cancel:
      break;
  }
}
```

The controller hears the press in the capture phase, so the drag begins before
the widget takes the press for itself. The press belongs to the element that
holds the controller: the press on a child of the element does not start the
drag, and a disabled element does not drag at all.

While the drag goes, the controller holds the pointer, so the moves and the
release come to the element even when the pointer left it. `args.delta` is the
way the pointer went since the last report, and `args.totalDelta` is the whole
way since the drag began. A widget that leaves the tree cancels the drag with
`drag.cancel()`.

### The controller of the movement of the pointer

The controller of the movement of the pointer tells when the pointer comes over
an element and when it leaves it, and how the pointer goes while it is over
it. It works with any element, not only with a control:

```dart
final motion = MotionController()..addMotionListener(_moved);

chart.addController(motion);

void _moved(MotionEventArgs args) {
  switch (args.phase) {
    case MotionPhase.enter:
      _showTip(args.position);
      break;
    case MotionPhase.motion:
      _point = args.position;
      break;
    case MotionPhase.leave:
      _hideTip();
      break;
  }
}
```

The controller hears the pointer over the children of the element as well, so
a container knows where the pointer is inside it. `args.delta` is the way the
pointer went since the last report.

While a control holds the pointer (a drag), the movement comes to the control
that holds it, so a controller of an ancestor hears the movement of the drag
as well, even when the pointer went out of the ancestor.

### The gestures

A gesture recognizes a shape: a click, a drag, a swipe. The gesture watches the
press and takes the sequence of the pointer when it recognizes its shape, the
way `GtkGestureController` does it in GTK:

```dart
final group = GestureGroup();
final click = ClickGesture(group: group)..addGestureListener(_clicked);
final drag = DragGesture(group: group)..addGestureListener(_dragged);

panel.addController(click);
panel.addController(drag);

void _clicked(GestureEventArgs args) {
  switch (args.phase) {
    case GesturePhase.begin:
      _pressed = true;
      break;
    case GesturePhase.end:
      _open();
      break;
    case GesturePhase.cancel:
      _pressed = false;
      break;
    case GesturePhase.update:
      break;
  }
}
```

The gesture says about itself through one listener and four phases:
`GesturePhase.begin` (the gesture took the sequence of the pointer),
`GesturePhase.update` (the pointer went), `GesturePhase.end` (the sequence
ended) and `GesturePhase.cancel` (the gesture did not get the sequence).
`args.position` is where the pointer is, `args.delta` is the way the pointer
went since the last report, `args.totalDelta` is the whole way since the
gesture began, and `args.pressCount` is how many clicks in a row the pointer
made at that place.

The press belongs to the element that holds the gesture: the press on a child
of the element does not start the gesture, and a disabled element does not
gesture at all.

The gestures of one group compete for the pointer: the gesture that recognizes
its shape first takes the sequence, and the other gestures of the group are
denied it, so they hear `GesturePhase.cancel`. A gesture without a group
competes with nobody and always gets the sequence.

The ready gestures are `ClickGesture`, `DragGesture` and `SwipeGesture`. The
click recognizes its shape when the pointer is released near the place of the
press (`tolerance`, 4 points by default), the drag recognizes it when the
pointer goes further than the threshold (`threshold`, 4 points), and the swipe
wants the pointer to go far enough (`distance`, 40 points) and fast enough
(`speed`, 0.5 points a millisecond) — a slow drag is not a swipe. The click
knows its shape only at the release, so `begin` and `end` come together, and
a drag of the same group wins when the pointer goes far.

The pointer is taken only when the gesture recognizes its shape, so a gesture
that has to recognize its shape outside of the element cannot: if the pointer
left the element before the threshold, the shape is not recognized, and the
next press tells the gesture about the `cancel`.

## Focus and the keyboard

A control that can take the focus says so with `isFocusable`. The focus
manager of the window moves the focus with the Tab key and with the arrows,
when the control is a focus scope.

```dart
list.focus();
```

The focus ring of a control stands around the part of the control that takes
the focus — the chosen row of a list, the thumb of a slider. A control sets
`focusRingBounds` and `defaultFocusRingShape` to say where the ring stands. A
control that draws the ring inside its own area — the table draws the ring
around the chosen row, and the row can be scrolled out of the table — sets
`drawsOwnFocusRing` and draws the ring in its own render pass, so the ring is
cut by the area of the control.

## Items, models and the choice

A control that shows items takes them from a model. The model holds the data
and tells about its changes, so the control redraws itself when the data
changes:

```dart
final model = ListModel<String>(['one', 'two']);
final list = ListView<String>(model: model);
```

The chain of models is the one of a list of a desktop:

```text
ListView
└── selectionModel — the chosen items
    └── filterModel — the visible items
        └── model — the items
```

- `ListModel<T>` holds the items. It tells about a change of the whole list
  and, apart from that, about every item that comes into it and every item
  that leaves it.
- `FilterModel<T>` wraps a model and hides the items that do not pass its
  rule. It translates the number of a visible item into the number of the item
  of the model and back, and it tells which items became visible and which
  are hidden now.
- `SelectionModel` holds the chosen items. It follows the model of the items:
  when the items move, the chosen items move with them, and the items that
  are gone leave the choice.

The `ObservableCollection<T>` is a list that tells about its changes too, and
an items control takes it as the source of its items.

## The signals of the items

A control with items tells about what happens with them, the way a desktop
toolkit does. The mixin `ItemSignals<T>` holds the signals of such a control:
an item is clicked, double-clicked or chosen.

```dart
final list = ListView<String>(
  model: model,
  onItemClicked: (item) => print('clicked $item'),
  onItemDoubleClicked: (item) => print('double clicked $item'),
  onItemActivated: (item) => open(item),
);
```

A click chooses an item, the second click of a pair tells about the double
click and chooses the item, and a pair chooses the item once — with
`activateOnSingleClick` and without it alike. The property
`activateOnSingleClick` moves the choice to a single click:

```dart
list.activateOnSingleClick = true;
```

The tree stands on the same contract and tells apart when a node stands open
and when it is closed.

## The pointer of a control with items

The pointer of a list and of a tree belongs to them: the press chooses the row
under the pointer, the release tells the click, and the row under the pointer
stands out with the color of `hoverColor`.

```dart
list.hoverColor = StateValue.constant(const Color(0x14000000));
```

The click comes on the release, the way GTK tells it, while the choice of the
row stays on the press. The marker of the tree opens the node on the press and
does not choose it.

The gesture of the click belongs to the control itself, so the press on the
text of a row belongs to the control. A control that takes the press of its
children says so with `takesPressOfChildren`, and a row that answers the
press by itself — a button or a text box in a row — keeps the press to itself.

## Semantics

The tree of semantics describes the program for assistive technologies. A
control says what it is with `semanticsRole`, how it is called with
`semanticsName`, what its state is with `semanticsState` and where it stands
with the bounds of the element.

```dart
final tree = SemanticsTree.fromElement(element);
final node = tree.nodeFor(element);
```

The window sends the tree to the native layer, and the bridge of Windows UI
Automation reads it. The macOS and Linux bridges are not done yet — they need
machines of their own.

## Templates

A control that draws itself may draw through a template instead. The template
creates one persistent subtree for the control, so a program can change the
look of a control without changing its class:

```dart
final button = Button(content: Label(text: 'Go'))
  ..template = ControlTemplate<Button>((control) => _MyButtonTemplate());
```

A control without a template draws its own content. `templateRoot` is the
subtree the current template created, and `hasTemplate` tells whether there is
one at all.

A control may also offer named parts. A part is a piece of the control that
the template places: the text of a text box, the scroll bars of a scrollable
area. The control keeps the part and draws its content, so a template never
takes the content away — it only decides where the part sits. A part that no
template places stays with the control.

`doc/widgets.md` describes the whole mechanism of a template and of the named
parts of a control.

## The data context

Every element holds a `dataContext`. The child of an element inherits the data
context of its parent, so a part of the tree can be bound to the data of the
row it stands in:

```dart
row.dataContext = item;
```

`effectiveDataContext` gives the data that the element itself reads — its own
data context, or the one it inherits.
