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

  - `buildElementTree`, `buildElementNode`, `describeElement`, `findElementNode`
    and `pathToNode` build the tree of a window and describe its elements without
    the inspector, so a program may show the tree in a window of its own.
