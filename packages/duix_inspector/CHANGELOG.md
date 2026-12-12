# Changelog

## 0.1.0

- The first version of the inspector of a window of duix.

  - `Inspector` shows the tree of the elements of a window in a window of its
    own, and the hotkey F12 opens that window and closes it again. The hotkey
    is bound to the registry of the target window and needs no modifier, so it
    reaches the window whatever holds the focus; a program may pass another
    hotkey.

  - The pick mode takes the pointer of the target window: the element under the
    pointer is marked while the pointer moves, a click chooses it and ends the
    mode, and the Escape key ends the mode without a choice. The press that
    chooses an element is marked as handled in the phase of capture, so the
    program under the pointer does not react to it.

  - The chosen element is marked in the window of the program with a translucent
    fill and a line around it, and the mark is drawn in the layer of the hints
    of the window, above the content, the overlay and the dialogs. The mark
    never takes the pointer.

  - The tree holds the content of the window, its overlay, the layer of the hints
    and the layer of the dialogs. A click on a node chooses its element, and an
    element that was picked with the pointer is found in the tree: the nodes that
    hold it open and its node is chosen.

  - The inspector looks at the tree of the window twice a second and builds it
    again when the elements change. The nodes that were open stay open, and the
    chosen element stays chosen while it lives in the tree.

  - The panel beside the tree shows the properties of the chosen element and
    edits them while the program runs. It holds the state of the element
    (`isVisible`, `isEnabled`), the properties of the content of the control —
    the text of a label, of a field and of a check box, the flag of a check
    box, of a switch and of a radio button, the value, the bounds and the step
    of a slider, of a bar of progress and of a field of a number — and every
    property of the look that the registry of CSS of the toolkit knows.

  - A value is written into the element at once, so the window of the program
    shows the change while it is typed. A flag is edited with a check box, a
    value of an enumeration with a list, and a number, a color or a text with a
    field of the text of CSS. A property that holds a value for every state of
    the control keeps the values of the other states when its resting value is
    edited. A text that is not a value of the property leaves the element alone
    and marks the row `invalid`.

  - The row of a property names the layer its value comes from — the local
    value, the binding, the style, the theme, the inherited value, the default
    or an animation — and its button takes the local value away, so the value
    that stood under it comes back. The values are read again twice a second,
    and a field that holds the focus keeps the text that is typed in it.

  - `propertiesOf`, `ElementProperty`, `readProperty`, `parseProperty`,
    `writeProperty`, `resetProperty`, `sourceOf`, `formatPropertyValue`,
    `describeValueSource`, `PropertyPanel`, `PropertyRow` and `ColorSwatch`
    build the panel of the properties, so a program may show the properties of
    an element in a window of its own.

  - The panel holds every property of the element, not only the ones that a
    list of the inspector names. `mirroredPropertiesOf` reads the static fields
    of the class of the element, of its mixins and of its ancestors with the
    mirrors of Dart, and the properties that duix attaches to an element as
    well, like the row of a `Grid` or the left of a `Canvas`. A control of a
    program that declares a property of its own shows it without a line of code
    in the inspector.

  - A value of such a property is edited when its type can be read from a text:
    a flag, a whole number, a number, a text, a color, a set of insets, a time,
    a list of texts, a value of an enumeration — `enumValuesOf` reads the values
    of any enumeration — and a value that holds a color or a look for every
    state of a control. A property that may hold nothing takes nothing when its
    field is empty. The write goes through the setter of the element when the
    element has one, and the local value is written anyway when the setter
    drops a value that equals the default.

  - The mirrors are not there in a program that was compiled ahead of time, so
    the inspector belongs to a program that runs from its sources.

  - `buildElementTree`, `buildElementNode`, `describeElement`, `findElementNode`
    and `pathToNode` build the tree of a window and describe its elements without
    the inspector, so a program may show the tree in a window of its own.
