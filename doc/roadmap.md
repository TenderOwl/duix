# Roadmap

The toolkit grows in layers: the subsystems come first, then the widgets that
stand on them. The order is not a list of widgets — it is a list of
subsystems, because a widget cannot be built before the subsystem under it
exists.

The detailed plan of the project, the journal of the work and the list of the
known technical debt live in `plan.md`, which is written in Russian. This page
is the short version of it for the reader of the package.

## Where the project is

Layers 0 and 1 are closed, and layer 2 is closed as well: the set has a list,
a tree, a menu, a field with a drop-down list, the pages of a notebook with
their headers and a table with its columns. Layer 3 is closed too — the box,
the two kinds of a split view, the panel that wraps its children, the canvas
and the grid of equal cells are all there — and layers 4, 5 and 6 grew the
text of a document, the look of the windows and the editor of a document. The
windows draw with the GPU of the machine when it has a Vulkan driver, and with
the CPU of Skia otherwise.

The set of widgets is in [controls.md](controls.md), the mechanics of the
library are in [usage.md](usage.md), and the project of the editor of a
document is in [editor.md](editor.md).

## What is done

### Layer 0 — the subsystems

- **Graphics.** The drawing context fills and strokes rectangles and rounded
  rectangles, draws lines and paths, draws text with a real shaped paragraph
  of Skia, draws pictures and clips. A paint holds the color, the width of the
  stroke, the transparency, the mode of blending and the shadow. The context
  holds a transparency of its own, so a whole tree fades at once.
- **The popup layer.** `PopupLayer` and `Window.overlay` — a layer above the
  content of the window with its own layout and its own clip. It takes the
  clicks outside of itself, closes on the Escape key and gives the focus back
  to its owner. The popup may have an arrow that points at the thing that
  opened it, and the arrow takes the colors of the surface of the popup. The
  popup fades in and fades out, the way the popover of Blueprint does it, and
  the time of the animation belongs to the theme.
- **Templates.** Every widget that draws its own look has a template
  property, and the template creates one persistent subtree for the control.
  A control may also offer named parts: the text of a text box, the scroll
  bars of a scrollable area. The content of a control never leaves it.
- **`ScrollBar` as a widget of its own.** The scroll viewer is built on two of
  them.
- **The model of the choice.** `SelectionModel` holds the chosen items, the
  current item and the anchor of a range, and it follows the model of the
  items.
- **The direction of the layout.** `FlowDirection` is an inherited property of
  the tree, the alignment is logical, and the native layer lays the paragraph
  out in the direction of the text.
- **The tree of semantics** and the bridge of Windows UI Automation.
- **The damaged region.** A frame repaints only the part of the window that
  changed: the toolkit keeps the region of the changed control, the pixels outside
  of it keep the values of the last frame, and the native layer clears and copies
  only that region.
- **The cache of the drawings.** A shape with a gradient, a shadow or a glow is
  drawn once and put back at its place on the next frames. The cache does not
  depend on the place of the shape, so a page that scrolls takes the pixels of
  its shapes from the cache instead of drawing them again, and the cache
  survives a new surface of the window, so a resize does not throw the pictures
  away. The drawing of a shape may be bigger than the window, so a card that
  spans the window keeps its drawing too, and a full cache drops the drawing
  that was used the longest time ago instead of starting over. The content of a
  scrollable area rests on the pixels of the screen, so the shapes of a page
  keep their drawings while the page moves. The counters of the cache are
  readable (`dui_window_shape_cache_stats`).
- **The shadow of a shape.** The shadow is drawn a quarter as big and stretched
  back: the blur of a shadow went over the whole area of the shape, although the
  shadow is seen only around it. The picture is stretched back only into the frame
  around the shape, because the shape covers the pixels under itself, and a shape
  that lets the pixels under it through keeps the shadow of the full size. The
  corners of a rounded shape get a part of their own, so the shadow reaches them
  too.
- **The native ABI**, the reproducible release bundle and the continuous
  integration on three systems.

### Theming

The theming took eight steps and is closed: a value that depends on the state
of a control, a theme of styles and tokens, the inheritance of themes along
the tree, the visual properties on the state of every widget, the shape of the
button, the fields, the frame and the check box, and two ready themes in the
style of Mac OS X.

### The stylesheet of CSS

A theme may hold a stylesheet of CSS as well. The rules of the stylesheet name
the controls that they reach by their type, by their id and by their classes,
and they give their values to the same properties that the styles of the theme
give. A control holds the id in `styleId` and the classes in `cssClasses`.

### Layer 1 — the widgets of input

`Label`, `TextBox`, `TextArea`, `CheckBox`, `RadioButton` with its group,
`Switch`, `Slider`, `ProgressBar`, `Separator`, `Spacer`, `Image` and `Icon`,
the vector picture of SVG, `Hyperlink` and `GroupBox`.

### Layer 2 — the lists and the choice

- `ListView` and `ListBox` — the chain of the models, the way a list of a
  desktop does it: the model of the items, the model of the filter and the
  model of the choice.
- `ComboBox` — a field that opens the list of the items in the popup layer.
- `Menu`, `PopupMenu` and `ContextMenu` — the menu of the window.
- `TreeView` — the nodes of a tree with the marker of a node that has
  children.
- `TabControl` — the pages of a notebook under their headers: the title and the
  icon of every page, the choice of the page by a click and by the keyboard,
  and the place of the headers at the top, at the bottom or at the side.
- `TabView`, `TabBar`, `TabButton`, `TabPage` and `TabOverview` — the tabs of a
  program, the way libadwaita does them: the view holds the pages and shows one
  of them, the bar shows the button of every page and keeps them in step with
  the view, a page that may be closed has a cross at the end of its button, and
  the overview is a page that shows all the pages at once. The look of the
  buttons is the look of the tabs of Blueprint.
- `DataGrid` — a table of rows and columns, the way a table of GTK and a table
  of Blueprint are: the rows come from the chain of the models, the columns are
  given by the program, a click on the header of a column stands the rows in
  the order of that column, and a click on a row chooses it. The rows scroll
  inside the area of the table, the strip of the headers stays where it is,
  and the chosen row stays in the visible part of the table.
- **The signals of the items.** The list and the tree stand on one contract:
  an item is clicked, double-clicked or chosen, and the tree tells apart when
  a node stands open and when it is closed. The models tell about their items
  one by one too.

### Layer 3 — the layout

- `Box` — a row or a column of children, the way `GtkBox` of GTK 4 does it:
  the orientation, the spacing, the same size for every child, the margins and
  the methods that add, insert, move and remove a child.
- `Overlay` — the container that puts its children on top of each other, the way
  `GtkOverlay` of GTK 4 does it: the main child takes the whole area, and the
  overlays above it keep their own size and stand where their alignment says.
- `WrapPanel` — the rows of a panel that wrap, the way `AdwWrapBox` of
  libadwaita does it: the children stand in a row, and a new line starts when
  the next child does not fit into the line. The orientation, the spacing
  between the children and the spacing between the lines are its own.
- `Canvas` — the absolute place of the children, the way `GtkFixed` of GTK
  does it: a child stands at the point the program gives it and keeps the size
  it asks for, unless the program gives it a size of its own.
- `UniformGrid` — the equal cells of a grid, the way `UniformGrid` of WPF does
  it: the room of the panel is divided into cells of the same size, and the
  children fill the cell they stand in.

### The split views

- `NavigationSplitView` — a window with a sidebar and a content area, the way
  `AdwNavigationSplitView` of libadwaita does it: the sidebar stands at the
  start of the window, the border between the parts is dragged, and a narrow
  window makes the sidebar step over the content and stand above it.
- `OverlaySplitView` — a content area with a panel that stands over it, the way
  `AdwOverlaySplitView` of libadwaita does it: the panel stands at the end of
  the window, and it steps over the content when the window is too narrow for
  both parts. The panel that has no room stands over its neighbour with a
  shadow under it, and it slides in and out.

### The breakpoints

- `BreakpointView` — a view that changes the state of other widgets when the
  window crosses a breakpoint, the way `AdwBreakpointView` of libadwaita does
  it: every breakpoint has a condition on the size of the window and a list of
  setters, and the setters write their values into the properties of the
  widgets while the condition is met. The value that a property had before
  comes back when the condition is not met any more.

### The commands and the hotkeys

- `Command` and the registry of the hotkeys — the action of the program in one
  place: a button, a row of a menu and a hotkey of the window run the same
  command, and the command tells whether it can run, so the controls of it are
  disabled while it cannot. `Hotkey.parse('Ctrl+S')` names the keys, and a
  hotkey that is bound twice keeps the command that was bound last.

### The menu bar of the program

- `MenuBar` and `MenuBarItem` — the strip of the titles of the menus of the
  program: a press on a title opens its menu under the title, in the popup
  layer of the window, and only one menu of the bar stands open at a time. The
  commands of the rows live in the registry of the hotkeys of the application,
  so every window of the program runs them, and the rows show the hotkeys that
  really run their commands.

### The shape of the pointer

- `Cursor` — the shape of the pointer of the mouse: the I-beam over a field of
  text, the hand over a link, the arrows over the border of a split view. The
  shape is the inherited property `cursor` of an element, and the window
  follows the element under the pointer.

### The undo and the redo

- `UndoStack` and `UndoRecord` — the stack of the changes that can be taken
  back: a field of text keeps one, so `Ctrl+Z` takes the last change back and
  `Ctrl+Shift+Z` returns it, and the letters that come one after another are
  one step. The stack tells about its changes, so a program shows the state of
  the undo in a menu or in a button.

### The icons

- `IconTheme`, `IconData` and `IconWeight` — the theme of the named icons of a
  window and of a program: a control asks for an icon by its name, and the
  theme gives the picture of it. The icon takes the color of the control that
  holds it, so a theme paints the icons like it paints the text. The set of
  Phosphor comes with the toolkit (MIT): more than a thousand icons in the
  weight of `regular`, and the script `tool/generate_icons.py` builds the
  other weights of the set.

### Layer 4 — the text and the data entry

- `RichText` — a text whose parts have a look of their own: the text is a tree of
  `TextSpan`, every span keeps the text of its part and the look of that part, and
  a span under another span takes the look of the span that holds it. A span with
  a target is a link: a click on it calls `onLinkActivated`, and the pointer
  stands over the link as the hand. The layout of a text learned the spans, so
  the native ABI grew to 15.
- `SelectableLabel` — a label whose text can be chosen and copied, the way the
  selectable label of GTK does it: the pointer chooses a part of the text, the
  choice stands under the text, and the label takes the focus, so `Ctrl+A`
  chooses the whole text and `Ctrl+C` puts the chosen text into the clipboard.
- `PasswordBox` — a field that hides its text: the field shows a mask instead of
  the characters, the caret and the choice stand where the characters stand, and
  the text of the field never reaches the tree of the semantics.
- `SearchField` — the field of a search: the sign at its end takes the text
  away, the Escape key takes the text away too, and the program hears about
  every change of the text, so it searches while a person types.
- `NumberField` — the field of a number: the text of the field is the truth of
  the number, the signs at its end and the arrow keys change the number by the
  step, and the limits of the field hold the number inside them.
- The save dialog of the system — `Window.showSaveFileDialog` and
  `FileDialog.showSave` ask the system for the name of a file and give the path
  of it back, so the native part grew to 18.
- `RenderTransform` — the drawing of an element can be scaled, turned and
  moved: the property `renderTransform` changes the drawing of the element
  and of its descendants, but not the place they take in the layout.
- `Expander` — a region that opens and closes under a header: the header is a
  button, the arrow of it says whether the region is open, and the region
  grows and shrinks with an animation.
- `Splitter` — a container that divides its room between any number of panes:
  the panes stand side by side or one above another, and a border between
  every two of them can be dragged. The panes share the room, so the window
  keeps their proportions.
- `DatePicker`, `TimePicker` and `ColorPicker` — the fields of a choice: the
  field shows the value and opens a popup under itself, where the value is
  chosen — the calendar of the date, the list of the hours and the minutes, and
  the grid of the colors. The popup stands on a card of its own, and the theme
  paints the card, the frame of it and the text inside it. The calendar of the
  date shows the days, the months and the years: the name of the month opens
  the months of the year, the year opens the years of a decade, and the
  keyboard walks through the grid of the view and takes the choice.
- `AutoCompleteBox` — the field with the suggestions: the ones that fit the
  text of the field stand in a popup under it, the way the entry with a
  completion of GTK does it. The rule of the fit belongs to the program, the
  arrow keys move the choice between the suggestions and the Enter key takes
  the chosen one.

### Layer 5 — the look and the windows

- `Toast` and `ToastOverlay` — the short notification over the content of the
  window, the way `AdwToast` and `AdwToastOverlay` of libadwaita do it: a card
  with a title, an optional description and an optional button with an action,
  and the layer that shows the toasts over the content in a stack, with a
  priority for the toast.
- `Tooltip` — the hint that belongs to an element and comes when the pointer
  rests on it: it waits for its time, stands under the element in the layer of
  the hints of the window and takes no clicks, so the content under it stays
  alive.
- `Surface` and `Card` — the round body with a fill and a frame, and the same
  body that stands above the content and casts a shadow on it.
- `Badge` and `Chip` — the small mark with a count and the small tag with a
  sign that takes it away.
- `Dialog` and `MessageBox` — the modal dialog inside the window of the
  program: it stands in the middle of the window over the dimmed content, it
  takes the clicks that fall outside of it, it holds the focus inside itself and
  it gives the answer of the question to the program.
- `StatusBar` — the strip at the bottom of the window with the message of the
  state of the program; the messages stand in a stack.
- The child windows of the program — a window may have a parent: it is a window
  of the system that belongs to another one, stands above it and goes away with
  it. The program shows such a window with `Application.show` and the name of
  the parent, and the native part creates it with the parent of it, so the C ABI
  grew to 17.
- The GPU path — the frames of a window are drawn by Ganesh on Vulkan when the
  machine has a Vulkan driver, and by the CPU of Skia otherwise. A program can
  pick the path itself (`SdlSkiaHost.setGpuEnabled`), and a window tells which
  path it draws with (`SdlSkiaHost.isGpuWindow`). A frame with a damaged region
  stays inside the region on the GPU path.
- The scale of the display — a window draws at the scale of the display it
  stands on: a window of 320 logical pixels has 640 pixels on a display that
  shows every logical pixel as two, and the content of the window covers the
  whole window.
- The displays — a window may move to another display and follows the display
  it stands on, keeping the size of its content when the scale of that display
  differs. A window may also cover the display it stands on (fullscreen).
- The scroll of the system — the wheel of the mouse and the touchpad scroll the
  way the system asks: the natural or the reverse scroll of the desktop is
  kept, and the text of a text view scrolls as the setting of the system says.

### Layer 6 — the editor of a document

- `Document` — the model of a document with markup: the text, the named styles
  (`TextTag` and `TextTagTable`), the named anchors (`TextMark` and
  `TextMarkTable`), the blocks (`DocumentBlock`), the objects inside the text
  (`TextEmbed`) and the look of a piece of text (`TextStyle`). The text is the
  spine of the document and everything else is a range over it, so the ranges
  move with the text and the undo takes them back with it.
- The file of a document — JSON that keeps the text, the blocks, the ranges of
  the markup, the objects and the anchors, and keeps the parts it does not know.
  `DocumentFormat` reads and writes it.
- `DocumentBuilder` — the way a program writes a document: it keeps the text,
  the blocks and the tags in step, so a reader of Markdown or of HTML does not
  count the places of the text by hand.
- `MarkdownCodec` and `HtmlCodec` — the formats of Markdown and of HTML: they
  read and write the headings, the paragraphs, the lists, the quotes, the pieces
  of code and the inline marks of a text.
- `TextView` — the control that shows a document and lets a person write it: the
  blocks stand one under another, the markup gives the parts of the text their
  look, and the caret, the choice, the keyboard and the undo work as they work
  in a field of text. The commands of the writing — the bold, the heading, the
  list — are the commands of the document, and the keys call them.
- The highlight of the syntax — `SyntaxHighlighter` and `SyntaxRegistry`: the
  program registers its highlighter, and the control lays the text of a block
  of code out with the ranges of the highlighter under the markup of the
  document. The highlight is a derived layer, so it never reaches the file.
- The format of Word — `DocxCodec` reads and writes the file of Word: the
  paragraphs, the headings, the lists, the quotes, the bold, the slanted, the
  color, the links and the pictures. The package of the file is a ZIP
  archive, and the parts of it are XML.
- The objects of a document — a picture, a video, a formula, a widget of the
  program — stand in the text as boxes. The program draws them with
  `embedPainter` or gives them a widget of its own with `embedBuilder`, and the
  native layout leaves the room for the box of the object (the C ABI 16).

### The inspector

- `packages/duix_inspector` — the inspector of a window, the way the inspector
  of GTK works. A window of its own shows the tree of the elements of a program
  — the content of the window, its overlay, the layer of the hints and the layer
  of the dialogs — and the hotkey F12 opens it and closes it again.
  The pick mode marks the element under the pointer and chooses it with a click,
  and the chosen element is marked in the window of the program. The tree follows
  the window: it is built again when the elements change, and the open nodes and
  the choice stay. The panel beside the tree shows every property of the chosen
  element — the state of the element, the content of the control, every property
  of the look that the registry of CSS knows and every property that the classes
  of the element declare, which the mirrors of Dart read — names the layer every
  value comes from and writes a new value into the element at once, so the window
  of the program shows the change while it is typed; the button of a row takes
  the local value away. The inspector does not show the boxes of the layout and
  has no editor of styles. It is built on the public means of the toolkit — the
  registry of the hotkeys, the controllers of the events, the layer of the hints
  and the registry of CSS — so the toolkit did not change for it. The mirrors
  are not there in a program that was compiled ahead of time, so the inspector
  belongs to a program that runs from its sources.

## What is next

### Layer 3 — the layout

| Widget | What it is |
|---|---|
| `Splitter` | A border that is dragged. |
| `Expander` | An area that opens. |
| `RenderTransform` | The scale, the turn and the move of an element. It needs the transformation in the native drawing too. |

### Layer 6 — the editor of a document

| What | What it is |
|---|---|
| The highlight of the syntax | A layer that is computed from the text and thrown away: it never reaches the file. |

### The subsystems that are still missing

| Subsystem | What it is |
|---|---|
| Drag and drop | The moving of the data between the elements. The events are in the native part, the model of the source, the target and the format is not. |
| The bridges of macOS and Linux | NSAccessibility and AT-SPI. They need machines of their own. |

## The known limits

- The list in the popup layer does not scroll: a long list is cut by the edge
  of the window.
- The menu has no submenus, and the menu of the program does not exist yet.
- The tree does not move its nodes with the pointer and does not draw the
  lines of the levels; it does not scroll either.
- The free room is divided by `StackPanel` and `Box` alone: a grid gives the
  rest to its tracks, not to its children.
- The table does not edit cells in place: a cell holds a text or a widget of
  its own, but the program changes the value through its model. The width of a
  column does not follow the width of its content.
- The check box has two states; the third one — the indeterminate one — is
  not done.
- The focus of a group of radio buttons stands on the first button and not on
  the marked one.
- The undo of a field of text does not work yet, because the stack of undo is
  not done.
- The vector picture does not support the even-odd rule of the fill, the
  patterns of the stroke, the text, the gradients, the filters and the clip
  path.
- The toolkit has no resources of its own: the pictures and the styles lie
  next to the program.
- The bridges of accessibility are done for Windows only, and the Windows
  bridge does not yet give the state of a check box, of a radio button, of a
  switch and of a slider.
- The GPU path is verified on Windows: macOS needs MoltenVK and Linux needs a
  Vulkan driver of the distribution; where they are missing, the windows draw
  with the CPU path.

## The rules of the work

- One small vertical step per working session, and a separate commit for
  every step.
- The project stays compilable after every step.
- A change of the native ABI touches the header, the C++, the Dart types,
  the lookup and the call at once, and the native library is built again.
- Every new feature comes with a minimal test or a smoke example.
- A refactoring of the property system is not mixed with a new widget.

## The full plan

`plan.md` holds the plan of every layer with the state of every item, the
journal of the work and the known technical debt. It is written in Russian,
and it is the source of truth for the work on the toolkit.
