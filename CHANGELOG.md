# Changelog

## 0.5.0

- The scroll of a window follows the scroll direction of the system. The
  desktop turns the wheel of the device the way the system asks, and it tells
  the program that the value of the wheel is opposite to the physical turn of
  the device. The native part took that notice for a sign that it had to turn
  the value back, so every window scrolled the traditional way and the
  setting of the system was ignored. The value of the wheel now comes as the
  platform gives it, so the scroll of a text view follows the natural or the
  reverse scroll of the system. This is ABI 26: the native library of every
  platform has to be built again.

- A window keeps the pixels that stand outside of the region that changed. The
  system takes the pixels of a window away when the window comes to the screen
  or when it stands under another window, and the native part took that as a
  sign that the window had to be painted whole: it cleared the whole surface
  and the frame painted only the region that changed, so the rest of the window
  was left with the color of the background. The surface of a window keeps its
  pixels, so a frame that follows an expose paints only the region that
  changed and the rest of the window stays as it was. A frame that has to paint
  the whole window says so now, and the layer above paints the whole window
  with it. This is ABI 25: the native library of every platform has to be built
  again.

- The text of a text view scrolls without the whole window being laid out
  again. A scroll marked the whole window as changed, so every step of a drag of
  the scroll bar measured the whole window and painted it whole again: the
  text lagged behind the mouse and the thumb of the bar followed the mouse
  late. A scroll lays the lines of the viewport out again and paints only the
  text that the viewport shows, so a scroll of a long document costs the work
  of the text that it shows.

- The windows draw their frames with Ganesh on Vulkan when the machine has a
  Vulkan driver, and with CPU Skia otherwise. A frame of a window of 1600×1200
  pixels takes 16.6 ms on the GPU instead of 61 ms on the CPU, which is the
  ceiling of the vertical sync. `DUIX_GPU=0` keeps every window on the CPU
  path, and a window goes back to it when the device is lost or when the
  swapchain of the window cannot be made. The native library of every platform
  has to be built again; the GPU path is verified on Windows and on a Linux
  machine with a GPU.

- A program can pick the path of the windows itself, and a window tells which
  path it draws with. `SdlSkiaHost.setGpuEnabled` answers for the windows that
  are made from now on, `SdlSkiaHost.isGpuWindow` tells whether a window draws
  with the GPU, and the diagnostics of a window carry the path. A frame with a
  damaged region stays inside the region on the GPU path, and a test of the
  native library checks it. This is ABI 22: the native library of every platform
  has to be built again.

- The windows come back to the GPU after the device of the GPU is lost. The
  device is shared by every window of the process, so the windows lose it
  together: every window drops what it holds on it, the device is thrown away
  and made anew, and every window binds to the new one. A window that cannot
  bind draws with the CPU path from then on, and a window that is made while
  the device is lost brings it back first. `DUIX_GPU_FAKE_LOSS=<frames>` loses
  the device on purpose after a number of frames, so a test can see what the
  windows do. Two windows of one host draw on one device, every window with
  its own surface and its own swapchain.

- A window can cover the display it stands on. `dui_window_set_fullscreen` and
  `dui_window_is_fullscreen` are ABI 23, and `SdlSkiaHost.setFullscreen` and
  `SdlSkiaHost.isFullscreen` speak for them in Dart. The size of the pixels of
  the window changes with the mode, so the next frame paints the whole window
  again, and the window keeps the path it was made with. The native library of
  every platform has to be built again.

- A window can move to another display, and it follows the display it stands
  on. `dui_host_display_count`, `dui_host_display_bounds`,
  `dui_window_set_position`, `dui_window_get_position` and
  `dui_window_get_display` are ABI 24, and `SdlSkiaHost.setPosition`,
  `positionOf`, `displayOf`, `displayCount` and `displayBounds` speak for them
  in Dart. The event `DUI_EVENT_DISPLAY_CHANGED` tells that a window came to
  another display or that a display of the system changed: the next frame
  makes the surface of the window again and paints the whole window. The window
  keeps the size of its content: the size of its pixels follows the scale of
  the new display, so the window looks the same size on both displays.
  A surface of Vulkan that the system lost is made again as well, and a window
  that cannot make it draws with the CPU path. Wayland lets the compositor
  place a window and not the program, so `SdlSkiaHost.setPosition` fails
  there and the window keeps the place the compositor gave it. The native
  library of every platform has to be built again.

- A window that is larger than a display no longer breaks its rendering when it
  comes to a display with another scale. The scale of a window that stands on two
  displays used to be a blend of the scales of both, and the window resized itself
  by that blend again and again, so a window that was dragged from a display with
  100 % to a display with 200 % grew and shrank, its swapchain was made again on
  every expose of the system, and the window showed black blocks and repainted all
  the time. The window now takes the scale of the display it belongs to, it does
  not chase its own resize, and a size that the system gave it stays. On the GPU
  path an expose no longer makes the swapchain and the surface of the window
  again, the swapchain takes the size the surface allows, and a swapchain that is
  out of date takes the surface of Skia with it.

- The clipboard of Linux keeps the formats that the program puts on it. The
  formats were gone when the program wrote to the clipboard a second time:
  the cleanup of the earlier data ran before the new formats were in place,
  so the buffer held nothing afterwards. A format with an empty payload was
  read as a missing format as well. The program holds the formats it wrote
  itself now, so a second write keeps them and an empty format stays an
  empty format.

## 0.4.0

- A document view composes a text with an input method. The text that the
  input method composes shows in the place of the choice and does not touch the
  document until it is committed; the keys belong to the input method while it
  composes, so a key that commits the text does not reach the document. The
  window of the candidates stands at the caret.

- A page of a tab control can be closed, and the strip of the headers can ask
  for a new page. A page that may be closed has a cross at the end of its
  header, a click on the cross closes the page and does not choose it, and the
  program is asked first, so a page that holds changes may stay. The control
  shows a button of a new page behind its headers when it is asked to, and the
  program hears about the press.

- A text with spans of their own colours fades with its layer now. The paint of
  a range of a paragraph does nothing in this build of Skia, and the colour of
  the text of a paragraph keeps no transparency, so such a text stayed opaque
  while the rest of a fading popup faded. A layout keeps a mask of the glyphs
  for every colour of its text and blends every mask with the colour of its
  span and the transparency of the layer, so a text of many colours fades the
  way a text of one colour does. The drawing of a text takes the transparency
  of the layer apart from its colour now, which is ABI 21: the native library
  of every platform has to be built again.

- A text of one colour is drawn through the mask of its glyphs now, and the
  rectangles of a choice fall on the pixels of the screen. The raster of the
  antialiased glyphs on the pixels of a window is slow, and a translucent
  rectangle whose edges stand between the pixels is blended by the same slow
  raster, so a page of text with a chosen block took tens of milliseconds in
  every frame. A layout keeps the coverage of its glyphs and blends it over the
  pixels of the window, and the text view puts the edges of its choice on the
  pixels. Scrolling a file of 100 KB with a chosen block took 49–188 ms a frame
  and takes 15–16 ms now, which is the ceiling of the vertical sync. A text with
  spans of their own colours keeps a mask for every colour.

- The veil of a dialog and the animations with shadows are drawn at once now.
  The raster fill of Skia is slow for a colour that is not opaque, so a
  translucent rectangle that covers the whole window is blended on the pixels
  of the window, and a picture of the cache that is drawn through a scale is
  put back with the nearest pixel. The picture of a shape is drawn at full
  strength and the transparency of the paint is taken when the picture is put
  back, so a popup that fades keeps one picture for the whole run of its
  animation. A window with an open dialog, popup or hint paints the region of
  the layer instead of the whole window. A frame with a dialog took 150 ms
  before and takes 18 ms now, and an animated shadow took 43 ms and takes
  16 ms.

- The scroll bars of the text view and of the text area take the pointer now.
  A bar is a part of its control that no template places, and the control
  looked for the element under the pointer among its own content only, so a
  press on the bar belonged to the control: the caret went to the place of the
  press, the control took the pointer, and the thumb could not be dragged. The
  controls look at their bar first, and they leave a press that comes from the
  bar to the bar.

- The dialogs follow the theme of the window and of its content. The layers of
  a window — the dialog, the popup and the hint — stand above the content and
  are not a part of its tree, so they took the theme of the window alone: a
  program that gave the theme to the root of its tree got dialogs in the look
  of the toolkit and not in its own. The layers take the theme of the window,
  and the theme of the root of the content when the window has none of its own,
  and they follow the change of that theme.

- The example of the text editor takes the theme of Blueprint now, so the
  controls of the editor and the dialogs of it — the question about the
  changes, the question about the program — look like one program.

- The tab view fills its container now. The view asked for nothing but the room
  of the content of its page, so a panel that shares its free space gave the
  page only the height that the page asked for, and a text view inside a page
  stood at its least height instead of the height of the tab. The view asks for
  the free space along both axes, the way a tab view of Adwaita does, and the
  page and its content stretch to the whole room of the view.

- The set of the tabs answers to the design of Adwaita now: `TabView` holds the
  pages of a program and shows one of them, `TabBar` shows the button of every
  page and keeps them in step with the view, `TabButton` is the button of one
  page in the bar, `TabPage` is a page of a view, and `TabOverview` is a page
  that shows all the pages at once. A page that may be closed has a cross at
  the end of its button, and the program is asked before the page goes away
  (`onClosePage`). The look of the buttons is the look of the tabs of
  Blueprint: the title of a page that rests is the muted text of the program,
  the title of the chosen page is the text of the program, and the line of the
  accent stands under the chosen page. The theme paints them through the
  properties of the button and through the rules of CSS.

- The window that the program closes goes away with the window of the system.
  The program closed the window of its own accord, the window of the system
  stayed, and the loop of the program spun on it forever: the program hung
  instead of quitting. Now the window of the system closes with the window of
  the program, so the loop ends and the program quits.

- The example of the text editor takes the set of the tabs now: every document
  has a page of its own, the tab of the document shows the name of it and the
  mark of the changes that are not saved, and the cross of the tab closes the
  document. The last document leaves an empty editor behind — the window stays
  open and waits for a new document, the way the editor of the system does.

- The text view lays out the lines that are seen only now. A line outside the
  window takes the estimated height: the mean height of the lines of the same
  look (the size and the family of the font) that were laid out, and the height
  of the block when no line of that look was laid out yet. The estimate is
  learned once and stays until the width, the font or the zoom changes, the
  first line that is seen keeps its place when the heights become exact, and
  the layouts of the lines that the window left are released. The view follows
  the caret until the person scrolls the text himself. A document of 50 000
  lines opens in 11 ms, a change of the zoom takes 3 ms and a jump to the end of
  the text takes no time at all, where the field of text needed 8.6 s for the
  jump and 26 s for a key at the end of the text. The view knows `fontFamily`
  and the commands of the clipboard (`copySelection`, `cutSelection`, `paste`)
  now, and the notepad example uses the text view and its API.

- The field of text carries the styles of its text now. The field holds a
  document, and the document holds the look of the pieces of the text: the
  program makes the chosen text bold, slanted, underlined or struck through
  (`toggleBold`, `toggleItalic`, `toggleUnderline`, `toggleStrikethrough`),
  and the keys Ctrl+B, Ctrl+I, Ctrl+U and Ctrl+Shift+X do the same. The styles
  are taken back with the other changes of the text, and the file of the disk
  keeps the plain text.

- The native part draws the line through the text now: a span of a text has
  the flag `DUI_TEXT_SPAN_STRIKETHROUGH`, the C ABI grew to 20, and the
  libraries of the platforms are built again. The span of a text and the rich
  text know the strike through as well, so the set of the styles is the same
  everywhere.

- The notepad example keeps every document in its own tab now. The strip of
  the tabs opens a new document, shows the document in front and closes the
  one that is not needed, and the tab of a changed document carries the
  asterisk of the change. Every document keeps its own field of the text, so
  the caret, the choice and the history of the changes stay with it, and the
  window asks the user about every document that changed.
- The text of a field scrolls inside its panel now. A field that scrolls does
  not ask for the room of the whole text, so a panel that measures its
  children without a height does not push the text out of the window: the
  field takes the room it has and the least room it may have when it has none.
  The scroll bar of the field comes from the room the field really got, and
  the scroll viewer keeps the same rule.

- The wheel of the text field and of the text view goes the right way now: the
  wheel of a device gives a negative delta when it goes down, and the text
  went up instead of down.

- The example of a text editor is here now: `example/native_notepad.dart` is
  a program like the Notepad of Windows — a menu bar, a field of the text and a
  strip of the state. The commands of the menu work with the hotkeys of the
  application, the document keeps the encoding of the file, and the program
  asks the user before it throws the changes away.

- The program may keep its window open now: `Window.onCloseRequested` is the
  question of the program before the window goes away, and `close()` says
  whether the window closed. The strip of the state takes a part at its end now
  (`StatusBar.trailing`), and the fields of the text take the family of the
  font (`fontFamily`, and the property `font-family` of the stylesheet).

- The popups of a window grow now: the popup comes out of the thing that
  opened it and grows to its full size, the way the popover of Blueprint does
  it. The size of the beginning of the animation is `animationScale` of the
  layer of the popups, and a size of one means that the popup does not change
  its size at all. The theme sets the size: the property of CSS is
  `animation-scale` of the type `popup-layer`, and the theme of Blueprint gives
  the popup 0.85. The growth changes the drawing of the popup and not the place
  it takes in the layout, and the pointer follows the popup that grows.

- The native library builds on macOS again: the file dialog declared its panel as
  a panel of saving, but the properties that choose the files and the folders
  belong to the panel of opening, so the compiler refused the code. The panel of
  opening and the panel of saving are separate now, and the library of every
  platform is built again under the C ABI 19.

- The drawing of an element can be changed now: `Transform` holds a shift, a
  scale and a turn, and the property `renderTransform` of an element changes
  the drawing of the element and of its descendants — the layout of the
  element stays the same, the way the transform of a visual of WPF does it.
  The change stands around the middle of the element, and the pointer takes
  it back, so a button under a scale stays a button. The native part learned
  the change too: the C ABI grew to 19 and the libraries of every platform
  are built again.

- The region that opens is here now: `Expander` shows its content under a
  header and hides it again. The header is a button — a click on it opens the
  region or closes it, and the arrow of the header says which of the two it
  is — and the Enter and the Space keys do the same. The region opens and
  closes with an animation, so it grows and shrinks instead of appearing at
  once. The theme paints the expander: the type of CSS is `expander`, with
  `title-color`, `arrow-color`, `header-height` and `header-font-size`.

- The splitter is here now: `Splitter` divides its room between any number
  of panes, and the border between every two of them can be dragged, so
  the pane before the border grows and the pane after it shrinks. The
  panes share the room of the splitter, so a window that changes its size
  keeps their proportions. The program may set the size of a pane
  (`setPaneSize`) and hears about a pane that took another size
  (`addPaneResizedHandler`).

- The calendar of the field of a date is a calendar now: it shows the days,
  the months and the years. The name of the month in the head opens the
  months of the year, the year opens the years of a decade, and the arrows at
  the sides of the head change the month, the year or the decade. The
  keyboard walks through the grid of the view — a day and a week in the days,
  a month and a row in the months, a year and a row in the years — and the
  Enter key takes the choice: a day ends it, a month opens the days of it, and
  a year opens the months of it. The panel is as high as the view it shows, so
  the popup of the field changes its size with it.

- The arrow of a popup is a part of the popup now: it points at the thing that
  opened it — it stands at the middle of the part of the owner that the popup
  covers — and the frame of the popup goes on into the slants of the arrow, the
  way the popover of Blueprint does it. The list of the hours of the field of a
  time stands inside its popup now: it used to be drawn from the left edge of
  the window and went out of the popup.

- The popups of a window fade in and fade out now: the popup comes with an
  animation and goes with one, the way the popover of Blueprint does it. The
  time of the animation belongs to the theme — `animation-duration` of the type
  `popup-layer` — and the theme of Blueprint gives it a hundred and fifty
  milliseconds. The popup is closed at once, so the program does not wait for
  the animation, and the content of the popup leaves the layer when the
  animation is over.

- The popups of a window have an arrow now: the arrow stands between the popup
  and the thing that opened it and points at it, the way the popover of
  Blueprint does it. The size of the arrow and its colors belong to the theme —
  `arrow-size`, `arrow-color` and `arrow-border-color` of the type
  `popup-layer` — and the arrow takes the colors of the surface of the popup,
  so it looks like a part of it. The layers of the window follow the theme of
  the window now, so the popup, the hint and the dialog of the window are
  painted by the theme as well.

- The popups of the fields of a choice stand on a card now: the calendar of the
  date, the list of the hours and the minutes and the grid of the colors used
  to be drawn right on the content of the window, with nothing behind them.
  Every popup has a fill, a frame and a room around its content now, and the
  theme paints all of it — the colors of the popup belong to the field, so the
  rules of the field paint the popup as well: `popup-background`,
  `popup-border-color`, `popup-border-width`, `popup-text-color`,
  `popup-muted-color`, `popup-chosen-color` and `popup-chosen-background`.

- The field with the suggestions is here now: `AutoCompleteBox` shows the
  suggestions that fit the text of the field in a popup under it, the way the
  entry with a completion of GTK does it. The rule of the fit belongs to the
  program (`match`), and by default a suggestion fits when it begins with the
  text of the field. The list holds the first `visibleRows` suggestions, so a
  long list does not make the popup taller than the window. The arrow keys move
  the choice between the suggestions, the Enter key takes the chosen one and
  puts its text into the field, the Escape key closes the list, and the focus
  stays in the field while the list is open. The theme paints the list: the
  type of CSS is `auto-complete`.

- The fields of a choice are here now: `DatePicker` opens the calendar under
  the field, `TimePicker` opens the list of the hours and the minutes, and
  `ColorPicker` opens the grid of the colors. All of them stand on
  `PickerField`, the base of the fields of a choice: the field shows its value
  and opens a popup under itself, the Escape key closes the popup, and the
  value belongs to the program — the popup sets it too, but the program may set
  it at any time. The calendar moves between the months with its arrows, the
  list of the time keeps the step of the minutes that the program sets, and the
  grid of the colors holds the palette of the program.

- The fields of the input are here now: `SearchField` is the field of a search
  — the sign at its end takes the text away, the Escape key takes the text away
  too, and the program hears about every change of the text, so it searches
  while a person types. `NumberField` is the field of a number — the text of
  the field is the truth of the number, the signs at its end and the arrow keys
  change the number by the step, and the limits of the field hold it inside
  them. The file can be saved now as well as opened: `Window.showSaveFileDialog`
  and `FileDialog.showSave` ask the system for the name of a file and give the
  path of it back, so the native part grew to 18.

- A program may hold more than one window now: `Application.show` shows a window
  and gives it a parent, `Window.parent` is the window that owns it, and
  `Window.isModal` makes a child window take the input of its parent for itself.
  A child window stands above its parent and goes away with it, the loop of the
  program lives while any window of it stands open and it draws the frames of
  all of them. The native part creates the child window with the parent of it
  (`SDL_SetWindowParent`), so the C ABI grew to 17.

- The dialog and the status bar are here now: `Dialog` is a modal dialog
  inside the window of the program — it stands in the middle of the window over
  the dimmed content, the content under it does not react to the clicks, the
  Escape key closes it and it gives the answer of the question to the program
  through a `Future` of `DialogResult`. `MessageBox` is the ready-made dialog
  with a question and the buttons of the answers. `StatusBar` is the strip at
  the bottom of the window with the message of the state of the program, and the
  messages stand in a stack. The window keeps three layers above its content —
  the popup, the hint and the dialog — because the three of them behave
  differently: the popup closes itself, the hint takes no clicks, and the
  dialog takes the clicks that fall outside of it.

- The decorations of the controls are here now: `Tooltip` is a hint that
  belongs to an element and comes when the pointer rests on it, `Surface` is a
  round body with a fill and a frame, `Card` is a surface that stands above the
  content and casts a shadow on it, `Badge` is a small mark with a count, and
  `Chip` is a small tag with a sign that takes it away. The hint stands in its
  own layer of the window (`Window.tooltipLayer`): it covers the content of the
  window and takes no clicks, so the content under it stays alive. The theme
  paints all of them: the names of the types of CSS are `surface`, `card`,
  `badge`, `chip` and `tooltip-card`.

- The file of Word is read and written now: `DocxCodec` takes the paragraphs,
  the headings, the lists, the quotes, the pieces of code, the bold, the
  slanted, the underlined, the struck through, the color of the text, the
  links and the pictures of a document of Word, and writes them back. The
  package of the file is a ZIP archive and the parts of it are XML, so the
  toolkit reads and writes both by itself. The picture of an object keeps its
  bytes in the attribute `data` of the object.

- The syntax of a text may be highlighted now: `SyntaxHighlighter` gives the
  look of the parts of a text of a program, `SyntaxRegistry` keeps the
  highlighters by the name of their language, and the `TextView` asks the
  registry for the highlighter of the language of a block of code. The
  highlight is a derived layer: it is computed from the text and thrown away,
  so it never reaches the file of the document and never goes to the stack of
  the undo. The markup of the document lies on top of the highlight.

- The objects of a document stand in the text as boxes now: a picture, a video,
  a formula or a widget of the program takes its place in the line of the text
  and the letters around it keep their place. The program draws an object with
  `embedPainter` or gives it a widget of its own with `embedBuilder`, and the
  control puts an object into the text with `insertEmbed` and takes it out
  with `removeEmbed`. The size of the box comes from the attributes `width`
  and `height` of the object. The native layout leaves the room for the box
  of the object, so the C ABI grew to 16.

- The commands of the writing are ready: `Document.toggleTag` adds a tag to the
  chosen text or takes it away, `setHeadingLevel`, `toggleQuote` and
  `toggleList` change the kind of the block, and `removeMarkup` takes the
  markup of the chosen text away. The tags of the toolkit come with their own
  look: `strong` is bold, `emphasis` is slanted, `code` is monospaced. A caret
  without a choice takes the tag for the text that comes after it, the way the
  mark waits in an editor of a code. The `TextView` holds the commands of the
  writing and the state of them, and the keys work: `Ctrl+B` is bold, `Ctrl+I`
  is slanted, `Ctrl+U` is underlined, `Ctrl+E` is monospaced, `Ctrl+Shift+X` is
  struck through, `Ctrl+Alt+1` to `Ctrl+Alt+6` are the headings, `Ctrl+Shift+7`
  is the numbered list and `Ctrl+Shift+8` is the list of dots.

- The new `TextView` shows a document and lets a person write it: the blocks of
  the document stand one under another, the markup of the document gives the
  parts of the text their look, and the caret, the choice, the keyboard, the
  clipboard and the undo work as they work in a field of text. The attributes
  of a block give its size of the font, its family of the font and its indent,
  so a heading is bigger than a paragraph and a piece of code is monospaced.

- The file of a document is JSON now: `DocumentFormat` keeps the text, the blocks,
  the ranges of the markup, the objects and the marks, and it keeps the parts
  that the toolkit does not know, so a file of a document does not lose anything
  on its way through the toolkit. `DocumentBuilder` is the way a program writes
  a document: it keeps the text, the blocks and the tags in step, so a reader
  of a foreign format does not count the places of the text by hand.
  `MarkdownCodec` and `HtmlCodec` read and write the headings, the paragraphs,
  the lists, the quotes, the pieces of code and the inline marks of a text.

- The model of a document with markup is ready: `Document` holds the text, the
  named styles (`TextTag` and `TextTagTable`), the named anchors (`TextMark`
  and `TextMarkTable`), the blocks (`DocumentBlock`) and the objects inside
  the text (`TextEmbed`), and the look of a piece of text (`TextStyle`). The
  text is the spine of the document and everything else is a range over it, so
  the ranges move with the text and the undo takes them back with it.

- The new `RichText` shows a text whose parts have a look of their own: the text
  is a tree of `TextSpan`, every span holds the text of its part and the look of
  that part, so a text may be bold in one place, colored in another and a link
  in a third. A span under another span takes the look of the span that holds
  it, so a span only tells what it changes. A span with a target is a link: a
  click on it calls `onLinkActivated` with the target, and the pointer stands
  over the link as the hand. The native ABI grew to 15 for this, so the library
  of every platform has to be built again.

- The new `PasswordBox` is a field of text that hides its text: the field shows
  a mask instead of the characters, the caret and the selection stand where the
  characters stand, and the text of the field never reaches the tree of the
  semantics.

- The new `SelectableLabel` shows a text that can be chosen with the pointer
  and copied into the clipboard: the choice stands under the text, the label
  takes the focus so the keyboard reaches it, `Ctrl+A` chooses the whole text
  and `Ctrl+C` puts the chosen text into the clipboard.

- The new `UniformGrid` divides its room into equal cells: `columns` and
  `rows` say how many cells there are, a count of zero means that the grid
  counts it from the children, `spacing` keeps the cells apart, and the
  children fill the cell they stand in.

- The new `Canvas` places its children by their own coordinates, the way the
  `Fixed` of GTK does: `Canvas.put` sets the point of a child,
  `Canvas.setLeft` and `Canvas.setTop` write a side of it, and
  `Canvas.setWidth` and `Canvas.setHeight` give the child its size. A child
  without a size keeps the size it asks for. A child that stands outside of
  the canvas is cut by its edge, the way the children of a container of GTK
  are.

- The new `WrapPanel` arranges its children into lines: the children stand in
  a row, and a new line starts when the next child does not fit into the line.
  The `orientation` picks the rows or the columns, the `spacing` is the space
  between the children of one line, and the `lineSpacing` is the space between
  the lines. The panel follows the `WrapBox` of libadwaita.

- The layout of the toolkit follows GTK closer now: a control asks for the
  free room of its parent along one axis with `expandsHorizontally` and
  `expandsVertically` — the `hexpand` and the `vexpand` of GTK — and the box
  and the stack panel give the free room to the children that ask for it
  along their own axis. `isExpanding` asks for both axes at once, so the old
  code keeps working.

- The ring of the focus of the table does not stand outside of the table
  anymore: the rows scroll under the strip of the headers, and the ring around
  the chosen row is cut by the body of the table now, the way the table of GTK
  draws it. A chosen row that is scrolled out of the table has no ring.

- The mouse chooses many rows of the table now: `Ctrl` with a click adds the
  row to the choice or takes it away, and `Shift` with a click extends the
  choice from the row that was chosen last, the way a table of GTK does it.

- The events of the pointer tell the state of the modifier keys now: a
  `PointerEventArgs` carries `shiftPressed`, `controlPressed`, `metaPressed`
  and `altPressed`, so a program can tell a click with Ctrl or Shift from a
  plain one. The native ABI grew to 14 for this, so the library of every
  platform has to be built again.

- The columns of the table change their width now: the user drags the border
  between the columns in the strip of the headers, and the column beside the
  border takes the new width. The program sets the width itself with
  `setColumnWidth` and reads it with `columnWidth`, and `canResizeColumns`
  tells the table whether the borders are there.

- The table chooses many rows now: the model of the choice of `DataGrid` keeps
  many rows by default, `Shift` with the arrows extends the choice, and
  `Ctrl+A` chooses every row. A plain click chooses one row and drops the
  others, the way a table of GTK does it. Every second row can take a stripe:
  `alternatingRowColor` is the color of the background of the odd rows, and
  the theme paints it through the type `data-grid` of the stylesheet.

- The table has a context menu now: `DataGrid` takes a builder that returns
  the menu of a row, and the secondary button of the pointer opens it at the
  place of the pointer. The row under the pointer is chosen first, the way a
  table of GTK does it, and the table tells whether its menu is open with
  `isContextMenuOpen`.

- The cells of the table hold widgets of their own now: a column of `DataGrid`
  takes a builder that returns the element of the cell, and the table builds
  the element for the rows that stand in the visible part of the table and
  releases it when the row goes away. The widget of a cell takes the row of
  the cell as its data, so it shows what it needs, and the value of the
  column is still needed for the sort.

- The table scrolls to the sides now: the columns of `DataGrid` stand one
  after another, and a column that does not fit the area of the table goes
  under the next one. The wheel scrolls the columns, a scroll bar stands
  under the rows while the columns are wider than the area of the table, and
  the titles of the columns scroll with them. The scroll to the sides does
  not change the order of the rows and does not take the choice away.

- The scroll of the table takes both directions now: `scrollTo` and `scrollBy`
  of `DataGrid` take `horizontal` and `vertical`, and the table tells where it
  stands with `horizontalOffset` and `maxHorizontalOffset` beside
  `verticalOffset` and `maxVerticalOffset`. The scroll bar of the rows is
  `verticalScrollBar` now, and the new one of the columns is
  `horizontalScrollBar`.

- The table scrolls now: the rows of `DataGrid` go under the strip of the
  headers, which stays where it is. The wheel scrolls the rows, a scroll bar
  stands at the right of the rows while the table has more rows than it can
  show, and `Page Up` and `Page Down` move the choice by a page. The scroll
  does not change the order of the rows and does not take the choice away: the
  chosen row stays chosen and stays in the visible part of the table. The area
  of the table is the area that the parent gives to it, so the program bounds
  it with `maxHeight`.

- The table is here now: `DataGrid` shows the rows of a model in the columns
  that the program gives, the way a table of GTK and a table of Blueprint are.
  The rows come from the chain of the models — the model, the filter model and
  the model of the choice — so the table sorts and chooses the same way a list
  does. A click on the header of a column stands the rows in the order of that
  column, and the next click on the same header turns the order around; the
  chosen rows stay chosen when the table is sorted, because the sort is only
  the order the rows stand in. A click on a row chooses it, the keyboard moves
  the choice, and the theme paints the table through the type `data-grid` of
  the stylesheet. The cells of the table hold a text.

- The icons are here now: `IconTheme` holds the named icons of a window and of
  a program, and the control asks for an icon by its name — `Icon(iconName:
  'plus')`. The icon takes the color of the control that holds it, so a theme
  paints the icons the way it paints the text, and the weight of the icon tells
  which picture of the set to take. A picture and an icon are two different
  things, the way they are two different things in GTK: `Image` shows a
  picture that the program has, `Icon` shows an icon of a theme. A button can
  show an icon instead of its text, and the icon stands in the middle of the
  button.

- The pages of a notebook are here now: `TabControl` holds the pages, and
  every page (`Tab`) has a header with a title and an icon. A click on a
  header chooses its page, the arrows and the page up and the page down keys
  move the choice, and the headers can stand at the top, at the bottom or at
  the side of the control. The theme paints the headers the way it paints the
  text of the program, and the line under the chosen header is the line of the
  accent of the theme.

- The theme paints the icons now: the stylesheet knows the type `icon`, so a
  rule paints an icon the way it paints the text of the program, and a rule that
  names an ancestor paints the icon of a button by the intent of the button. The
  themes of Blueprint and of Aqua paint their icons, so the icons of the dark
  theme are light. The color of the icon of a button is empty by default: then
  the icon takes the color of the theme, and the color that the program sets is
  stronger than the color of the theme.

- The set of the icons of Phosphor comes with the toolkit: more than a
  thousand icons in the weight of `regular`, and the license of the set is MIT.
  The set lives in `package:duix/icons.dart`, so a program that does not show
  icons does not carry it. The other weights of the set are not bundled — the
  script `tool/generate_icons.py` builds a file of them from the SVG files of
  the set.

- The change of the text can be taken back now: `UndoStack` keeps the changes
  that a program can undo, and a field of text keeps one, so `Ctrl+Z` takes the
  last change back and `Ctrl+Shift+Z` returns it. The letters that come one
  after another are one step of the undo, and so are the letters that the
  Backspace key takes away; the text of a paste or of a cut is a step of its own,
  and the undo brings the caret back to the place where it stood. The stack
  tells about its changes, so a menu or a button shows whether the undo can run.
  A program keeps a stack of its own for its own changes: a record of
  `UndoRecord` tells how to take the change back and how to return it.

- The pointer of the mouse takes the shape of the place under it: `Cursor` names
  the shapes of the system — the I-beam over a field of text, the hand over a
  link, the arrows over the border of a split view. The shape is the inherited
  property `cursor` of an element, so it reaches the parts of the element, and
  the window follows the element under the pointer. The window tells the shape
  right now — `window.cursor` — so a program can show it. The native part grew
  to ABI 13 for the cursors of the system.

- The menu of the program is here now: `MenuBar` holds the titles of the menus,
  and a press on a title opens its menu under the title, in the popup layer of
  the window. Only one menu of the bar stands open at a time — a press on
  another title opens that menu and closes the one that stood open. A title can
  hold a hotkey of its own, so `Alt+F` opens the menu of the title "File".

- The commands of the program live in the registry of the hotkeys of the
  application now: `Application.hotkeys` keeps them, and every window of the
  program runs them, so the commands of the menus are bound once. The window
  looks at its own registry first, so the hotkey of a window wins over the
  hotkey of the program, and the row of a menu shows the hotkey that really
  runs its command.

- The action of the program lives in one place now: `Command` tells whether the
  action can run and runs it, and a button, a row of a menu and a hotkey of the
  window work with a command the same way — they run it when it can run, and
  they keep quiet when it cannot. The registry of the window keeps the
  commands of the hotkeys: `Hotkey.parse('Ctrl+S')` names the keys, and a
  hotkey that is bound twice keeps the command that was bound last. The row of
  a menu shows the hotkey that really runs its command, and the keys of the
  keyboard have their names now, so a hotkey finds the key of the letter.

- The window of the application can change the state of its widgets when it
  crosses a breakpoint: `BreakpointView` follows `AdwBreakpointView` of
  libadwaita — it holds the content of the window and watches the size of the
  window, every breakpoint of it has a condition on that size and a list of
  setters, and the setters write their values into the properties of the
  widgets while the condition is met. The value that a property had before
  comes back when the condition is not met any more.

- The panel that stands over the content of a split view closes when the mouse
  clicks outside of it, and the click does not reach the content under the
  panel, as it does not reach the content under a popup.

- The text of a control without a room for it does not break the window any
  more. The backend cannot build a text layout without a width, so a label that
  was squeezed to nothing asked for a layout it could not get, and the window
  fell during a live resize — when the panel of a split view was squeezed to a
  sliver and the text of its buttons had no room at all. A control without a
  room is measured as nothing and is not drawn.

- The window of the application and the panel over the content are here now:
  `NavigationSplitView` follows `AdwNavigationSplitView` of libadwaita — the
  sidebar stands at the start of the window, the border between the parts is
  dragged, and a narrow window makes the sidebar step over the content;
  `OverlaySplitView` follows `AdwOverlaySplitView` — the panel stands at the
  end of the window and steps over the content when the window is too narrow
  for both parts. A panel that has no room stands over its neighbour with a
  shadow under it, and it slides in and out. The theme paints the parts of a
  split view with the rules of CSS: `background`, `handle-color`,
  `shadow-color` and `shadow-blur`.

- The windows draw at the scale of the display they stand on. The toolkit took
  the scale of the output of the screen, and a compositor that scales an
  output in steps (Wayland at 150 % or 200 %) keeps the scale of the output at
  one and gives the program a buffer of twice the size instead. The window took
  that scale and drew its content at half the size, so a window of 320 logical
  pixels had 320 pixels on a screen that shows every logical pixel as two
  pixels, and the content of the window looked four times smaller. The window
  takes the scale of its own pixels now, so the content of a window covers the
  whole window on every display, and a test of the native library checks it.

## 0.3.0

- The shadow of a shape is drawn a quarter as big and stretched back now. The blur
  of a shadow went over the whole area of the shape, although the shadow is seen
  only around the shape: a card of 2464×300 pixels cost 30 ms. The silhouette of
  the shape lies on a surface a quarter as big, the blur is a quarter as weak, and
  the picture is stretched back with a smooth filter — and only into the frame
  around the shape, because the shape covers the pixels under itself. A card of
  that size costs 4 ms now, and the page of the settings without the cache of the
  drawings went from 140 ms to 24 ms a frame. The soft edge of the shadow is a
  couple of units of a color wider than before. A shape that lets the pixels
  under it through keeps the shadow of the full size, and so do the outline of a
  shape and its glow. The corners of a rounded shape get a part of their own,
  so the shadow reaches them too. The tool `tool/native_shadow_benchmark.dart`
  measures the cost of the shadow.

- The scroll of a page does not stutter any more in the native backend, and the
  themes of Blueprint and Aqua are the smoothest of all now. The window keeps
  the drawings of the shapes, and the drawing of a shape that spans the whole
  window stays in the cache too: before, a card as wide as the window was
  drawn with its shadow again in every frame, and the blur of a shadow is
  expensive. A full cache drops the drawing that was used the longest time ago
  instead of starting over, so a shape that moves does not push the drawings
  of the other shapes away. The content of a scrollable area rests on the
  pixels of the screen, so the shapes of a page keep their drawings while the
  page moves, even when the page moves by a fraction of a pixel. The native ABI
  grew to 12: `dui_window_shape_cache_stats` tells how the cache of a window
  works, and `SdlSkiaHost.shapeCacheStatsFor` reads the counters.

- The example of the settings page takes the theme of the command line now
  (`--blueprint`, `--aqua`), so the scroll of the page can be seen in the
  themes of the set.
- The toasts stand in a stack now, and the toast has a priority. `ToastOverlay`
  shows a few toasts at the same time: the newest toast stands at the bottom of
  the window and the older ones stand above it, with the room of the stack
  between them (`maxVisibleToasts` — three by default, `stackGap` — the room
  between the toasts). Every toast of the stack lives its own time. A toast that
  comes while the stack is full waits in the queue, and the queue moves on when
  a place frees up. A toast with the high priority (`ToastPriority.high`, the
  `priority` of the toast) comes at once even then: it takes the place of the
  oldest toast of the stack, and that toast waits in the queue. The Escape key
  takes the newest toast of the stack away.
- The container that puts its children on top of each other is there now:
  `Overlay` follows `GtkOverlay` of GTK 4 — the first child is the main child
  and it takes the whole area, and every other child is an overlay above it. An
  overlay keeps the size it asks for and stands where its alignment says, and
  the overlay that was added last stands on top of the others and takes the
  press under itself.
- The short notification is there now: `Toast` follows `AdwToast` of libadwaita
  — a card with a title, an optional description and an optional button with an
  action, painted by the theme like the other cards of the set. `ToastOverlay`
  holds the content of the window and shows the toasts over it: the toast comes
  up from the lower edge and is taken away by its own time, by the Escape key
  or by the sign at its end. The theme of Blueprint paints the toast as a white
  card with a thin frame and a shadow under it, and as a dark card in the dark
  mode.

- The list and the tree answer the pointer through the controllers now. The
  press chooses the row under the pointer, the release tells the click, and
  the row under the pointer stands out with the new `hoverColor` of the list
  and of the tree. The click comes on the release now, the way GTK tells it,
  while the choice of the row stays on the press. The marker of the tree still
  opens the node on the press and does not choose it.
- A container can say that it answers the press of its children: the new
  `UIElement.takesPressOfChildren` lets the gesture of a list or of a tree
  begin on a press on the text of a row. The press of a row that answers the
  press itself — a button, a text box or a combo box in a row — belongs to
  that row and not to the list.
- A text that does not fit its room can be cut now: `Ellipsize` is `none`,
  `start`, `middle` and `end`, the same modes as `GtkEllipsizeMode` of GTK, and
  the ellipsis takes the place of the part that is lost. The mode lives in the
  inherited property `UIElement.ellipsize`, so a button that names a mode cuts
  the text of its label, and a label with a mode of its own keeps it. The cut
  text stands on one line, so a long text does not grow the button. The theme
  writes the same in its stylesheet with the property `ellipsize`, the way GTK
  does it with the style classes `.start`, `.middle` and `.end`.
- The variants of a button are there now: `ButtonVariant` is `solid`, `outline`
  and `minimal`, and the button holds one of them through `Button.variant`. The
  variant is a class of CSS in the stylesheet of the theme, so the theme
  decides how the variant looks, the way it decides the look of an intent. The
  button takes the class of its variant by itself (`variant-outline`,
  `variant-minimal`), and a rule of the theme may name an intent and a variant
  together (`button.intent-primary.variant-outline`), so the outline button of
  an intent takes the frame and the text of the intent. The theme of Blueprint
  paints the outline button without a fill and with the frame of the theme, and
  the minimal button without the fill and without the frame. A button of the
  window has no fill and no pulse without the solid variant, because the pulse
  paints the fill. The rule of a theme may name an intent and a variant
  together, and such a rule names the whole body of the button, so the order
  of the rules in the sheet does not matter.
- The class of an element takes the rules of its descendants again now. A rule
  of CSS may name an ancestor, so a change of the class of a button reached the
  text of the button only after the window was painted again. The descendants of
  the element take their rules again with it, and the same holds for the class
  of an intent.
- The change of the theme repaints the text of the window now. The text kept
  the color of the old theme until the window was moved or resized: the
  paragraph of a text remembers the color of its text blob, so the blob of the
  old color was painted again and again. The paragraph is built again when the
  text changes its color, and the metrics of the text stay the same.
- The gestures of GTK are there now: `GestureController` is the base of a
  gesture that watches the press and recognizes its shape, `GestureGroup`
  is a group of gestures that compete for the pointer, and the ready
  gestures are `ClickGesture`, `DragGesture` and `SwipeGesture`. The gesture
  that recognizes its shape first takes the sequence of the pointer, and
  the other gestures of the group are denied it and hear
  `GesturePhase.cancel`. The gesture says about itself through
  `GesturePhase.begin`, `GesturePhase.update`, `GesturePhase.end` and
  `GesturePhase.cancel`, and its state is `none`, `claimed` or `denied`.
  The press belongs to the element that holds the gesture, and the pointer
  is taken only when the gesture recognizes its shape, so the shape is
  recognized while the pointer is over the element.
- The controller of the movement of the pointer is there now: `MotionController`
  tells when the pointer comes over an element and when it leaves it, and how
  the pointer goes while it is over it. The pointer comes over any element
  now, not only over a control, so a panel and a chart hear about the pointer
  too. The controller of a phase may name the phase of every event on its own
  through `EventController.phaseOf()`.
- The controller of a drag is there now: `DragController` follows the pointer
  while the button is held, even when the pointer leaves the element, and tells
  about the drag through `DragPhase.begin`, `DragPhase.update`,
  `DragPhase.end` and `DragPhase.cancel`. The scroll bar and the slider drag
  their thumbs with it, so the gesture is written once.
- The pointer capture moved from `Control` to `UIElement`: any element can hold
  the pointer now, and a disabled element does not take it. An element that
  leaves the tree gives the pointer back, and the controllers of the element
  hear about it through `EventController.onElementUnmounted()`. The tree tells
  a controller which element is speaking through `EventController.currentHost`.
- The event controllers are there now: `EventController` is a separate object
  that is attached to an element or to a window and hears the events in the
  phase it names, the way `GtkEventController` does it in GTK. The phases are
  `capture` (the event comes down the tree), `target` (the event comes to the
  target alone) and `bubble` (the event goes up the tree). The handlers of an
  element hear the event before the controllers of the element, and a
  controller that took the event (`args.handled = true`) stops the
  propagation. The same controller works on several elements at once.
- The events of the pointer that came over a control and that left it are there
  now: `UIElement.pointerEnter` and `UIElement.pointerLeave`. The window tells
  a control that the pointer came over it and that it left, so a tooltip or a
  drop target does not have to watch the position of every move. The state of
  the pointer over the control (`isPointerOver`) changes with the event.
- A direct event goes to the element alone now. The strategy `direct` was
  declared, but every event that was not a tunnel went up the tree, so a
  direct event went the same way as a bubble.
- The window keeps the picture of a shape with a gradient now. The picture in
  the cache keeps the place of the gradient beside the shape, so a control with
  a gradient takes the same picture from the cache wherever it stands. A page
  of the theme of Aqua scrolls at 60 frames a second instead of 15: 16.5 ms a
  frame instead of 64.7 ms.
- The window paints once on a live resize now. The system sends the new size of
  a window twice — the size of the window and the size of its pixels — and both
  events painted the window, so a step of a resize cost 47 ms. The native layer
  remembers the size of the last live resize and skips the event that tells the
  same size, so a step of a resize costs 27 ms now and the window paints one
  frame on a resize.
- The host holds the method `resizeWindow` now: it changes the size of the
  window of the system in the units of the content of the window.
- The window does not draw the picture of a shape that does not fit the cache:
  the shape is drawn at once and the picture is not made. A page of the theme of
  Aqua scrolls five times faster: 71 ms a frame instead of 411 ms.
- The window keeps the pixels of a drawing that moves now. The place of a shape
  is not a part of the key of the cache any more: a shadow and a glow are drawn
  beside the shape, so the drawing of a shape does not depend on the place of
  the shape. A page that scrolls takes the pixels of its shapes from the cache
  instead of drawing them again, and the cache survives a new surface of the
  window, so a resize does not throw the pictures away. A page of the theme of
  Blueprint scrolls at 60 frames a second instead of 4.
- The window holds the flag `cacheEnabled` now: the window keeps the pixels of
  the drawings of its shapes, and a program that changes its theme often can
  turn the cache off.
- The package holds the theme of Blueprint now: `blueprintLightTheme` and
  `blueprintDarkTheme` paint the toolkit the way Blueprint 6 paints it — the
  light gray page, the white cards and fields, the flat buttons with a thin
  frame and a shadow under them, and the blue of the primary intent for
  everything that is chosen or filled. The theme is a table of styles of CSS,
  the palette of the theme is `BlueprintPalette`, and the class of a control
  names its intent: `intent-primary`, `intent-success`, `intent-warning` and
  `intent-danger`. The `blueprintTheme` function picks the theme of a mode.
- The stylesheet of CSS reaches the window now: the type `window` names it, so
  a theme paints the page of the program with the same table of styles that
  paints the controls.
- A rule of CSS may name the ancestors of its target now: the rule
  `button.intent-primary label` reaches the label that stands inside the button
  of the class `intent-primary`, so a theme paints the text of a button by the
  intent of the button. The state of an ancestor cannot be named, because the
  values of the rules are laid on the controls once.
- The check box and the radio button take the fill of the checked state now:
  `CheckBox.boxCheckedFillColor` and `RadioButton.circleCheckedFillColor` paint
  the box and the circle of the checked control, and the rules of CSS give them
  the color with `box-checked-fill-color` and `circle-checked-fill-color`.
- The window keeps the pixels of a shape now. A shape with a gradient, a shadow
  or a glow is expensive to draw, and the window draws it once and puts its
  pixels back at the place of the shape, so a frame does not draw it again.
  The key of the drawing holds the shape, its place in the window, its radii,
  every field of the paint and the scale of the content of the window, so a
  shape that moves or that changes its look is drawn again. Simple fills are
  not kept, and a shape with a blend mode that is not the ordinary one is
  drawn at once every frame, since such a shape mixes itself with the pixels
  under it. The native ABI grew to version 10 for the new calls
  `dui_window_read_pixels` and `dui_window_set_cache_enabled`.
- A theme may hold a stylesheet of CSS now. The rules of the stylesheet name
  the controls that they reach by their type, by their id and by their classes,
  and they give their values to the same properties that the styles of the
  theme give: `color`, `background`, `border-color`, `border-width`,
  `border-radius`, `font-size`, `look`, `padding`, `selection-color` and the
  properties of every control of its own. A rule may name the state of the
  control (`:hover`, `:pressed`, `:focus`, `:disabled`), and the rule with the
  greater weight has the last word. A control holds the id in `styleId` and
  the classes in `cssClasses`, and `addCssClass` and `removeCssClass` change
  them. The parser tells about a mistake of the stylesheet with a
  `CssException`.
- The window paints only the part of itself that changed now. A frame repaints
  the region of the changed control, the pixels outside of that region keep the
  values of the last frame, and the native backend clears and copies only that
  region. The whole window is painted when the layout, the theme or the content
  of the window changes, and while a popup stands open. `UIElement.paintMargin`
  says how far a control paints outside of its bounds, and the native ABI grew to
  version 9 for the new call.
- The pulse of the default button runs at 30 frames a second now
  (`Button.pulseTickInterval`), and an animation can hold its own step of the
  ticks (`ValueAnimation.tickInterval`).
- The native backend keeps a paragraph for every text of the window now, so a
  window with many texts does not shape them again on every frame.

- The ready themes are the themes of Mac OS X Jaguar now: `aquaLightTheme` paints
  the look of Jaguar and `aquaDarkTheme` the look of Graphite. Both paint the
  whole toolkit — the gradient of the body of a control and the shine on it, the
  halo of Mac OS X around the focused control, the arrows of the scroll bar at
  one end of the bar and the pulsing default button of the window.
- The default button paints the color of its own now: the gradient of a theme
  would have hidden it, so the look of the default button follows the color of
  `Button.defaultButtonBackground` and the pulse of the button is seen.
- The radio button fills its circle now: `RadioButton.circleFillColor` is the
  fill of the circle of the button, and the gradient of the theme covers it.
- A control can take the look of a theme now: `ControlLook` holds the gradient
  of the fill, the shine on the upper half of the body and the shadow under it.
  Every control that paints a body of its own holds the look in its own
  property (`Button.lookProperty`, `CheckBox.lookProperty`, `Slider.lookProperty`
  and so on), so a theme gives every control the look of its own. A gradient
  replaces the color of the body of the control, and a control without a
  gradient keeps its own color. `Color.withAlpha` sets the alpha of a color.
- The look of the theme reaches the switch, the slider, the indicator and the
  frame now: the switch and the slider take it on their thumb, the indicator on
  its filled part and the frame on its fill. The shadow of the look wins over
  the shadow of the control.
- A scroll bar can show the arrows of Mac OS X now: `ScrollBar.showsArrows`
  puts two arrows together at the lower end of a vertical bar and at the right
  end of a horizontal bar, the way Mac OS X draws them, and a click on an arrow
  scrolls the bar by one line (`ScrollBar.lineStep`). A held arrow scrolls
  again and again, and the thumb of the bar never reaches the arrows.
- The look of the theme reaches the fields and the lists now: the field of a
  text box and of a combo box takes it on its background, the menu on its panel
  and the list box on its frame.
- A button can be the default button of its window now: `Button.isDefault`
  marks it, the button pulses the way the default button of Mac OS X does, and
  the Return key of the keyboard takes it even when the focus stands somewhere
  else. The background of the default button is
  `Button.defaultButtonBackground` and the time of the pulse is
  `Button.pulseDuration`.
- The ring of the focus follows the shape of the control now: a button, a
  field, a list and a check box draw a rounded ring, a radio button and a
  slider draw a round one, and a switch draws a capsule. A theme can also give
  the control the halo of Mac OS X: `Control.focusRingGlow` draws the blurred
  outline of the control around it, outside of its bounds, and
  `Control.focusRingWidth` sets the width of the line.
- The paint of a shape carries a gradient and a glow now. `Paint.gradient`
  fills a shape with a linear gradient instead of one color, and `Paint.glow`
  draws a soft halo around its outline, blurred. The native ABI grew to
  version 8 for the two effects, and the native library was built again.
- A box is a container now: `Box` arranges its children into a single row or
  a column, the way `GtkBox` of GTK 4 does. It holds `orientation`, `spacing`
  and `homogeneous`, which gives every child the same size along the axis,
  and its margins are the margins of the element: `margins` writes all four
  sides, while `marginTop`, `marginBottom`, `marginLeft` and `marginRight`
  write a single side. The children are added, inserted, moved and removed
  with `append`, `prepend`, `appendAfter`, `remove` and `reorderAfter`, and a
  null sibling puts a child at the beginning. A child that is moved keeps its
  state: it stays mounted and keeps the focus it holds.
- The list of the children of a panel can be changed in place:
  `ElementChildrenList.insert` puts a child at a place, and `moveTo` moves a
  child without taking it out of the tree.

- The package holds the documentation of the toolkit now: `doc/usage.md`
  describes how a program uses the library, `doc/app.md` describes how an
  application is built, `doc/controls.md` lists every widget of the set,
  `doc/deployment.md` describes where the native library comes from and how a
  release is put together, and `doc/roadmap.md` tells what is done and what is
  next.
- The list and the tree stand on a common contract of signals now: the mixin
  `ItemSignals<T>` holds the signals of a control with items — an item is
  clicked, double-clicked or chosen — and the property `activateOnSingleClick`,
  which moves the choice to a single click. The list and the tree use the same
  contract, so a program tunes the behavior of both in the same way.
- The window counts the clicks now: `Window.doubleClickInterval` (400 ms) and
  `Window.doubleClickDistance` (4 pixels) say what makes a pair, and the number
  of the clicks comes in `PointerEventArgs.clickCount`. A click chooses an item
  and tells about it, the second click of a pair tells about the double click
  and chooses the item, and a pair chooses the item once — with
  `activateOnSingleClick` and without it alike. The marker of a node opens the
  node and does not choose it.
- The tree tells when a node stands open and when it is closed.
- The models tell about their items one by one: `ListModel` tells the items
  that come into it and the items that leave it, and `FilterModel` tells the
  items that became visible and the ones that are hidden.
- A tree is a control now: `TreeView` shows the nodes of a tree and opens the
  nodes with children. A node of the tree (`TreeNode`) holds a value and its
  children and knows its own level, so the tree tells the level of every node
  without walking the tree again. A node with children stands out with a
  marker: the marker opens the node and closes it again. The tree keeps the
  focus: the arrows walk through the visible nodes, the right arrow opens a
  node, the left arrow closes it or goes to its parent, the space bar opens
  and closes the node that stands out, and Enter chooses it.
- The items of an items control can be built again:
  `ItemsControl.rebuildItems()` throws the items away and builds them anew,
  so a change of the template of the items reaches the tree of the control.
- A menu is a control now: `Menu` shows the items of a choice one under
  another. An item of the menu carries a text, the text of the hotkey and the
  mark of its state, and a separator tells the groups of the items apart. The
  menu keeps the focus: the arrows and the Home and End keys walk through the
  items and skip the separators and the items that cannot be used, and Enter
  and Space choose the item that stands out.
- The menu can be shown in the popup layer of the window: `PopupMenu` opens a
  menu under an element or at the point of the pointer, and `ContextMenu`
  belongs to an element and opens on the secondary button of the pointer. The
  menu closes when an item is chosen, when the pointer clicks outside of it
  and when the Escape key closes the popup.
- The mixin that lays out the text of a control got named layouts:
  `TextRendering.namedTextLayout()` keeps the layout of a text that stands
  beside the main text of the control apart from it, so a control that shows a
  label and a hotkey lays both of them out.
- The tree of the semantics knows a menu now: `SemanticsRole.menu` is the role
  of a menu and `SemanticsRole.menuItem` is the role of a row of a menu. Both
  roles were added at the end of the enumeration, so the roles that were there
  before kept their numbers.
- A field with a drop-down list is a control now: `ComboBox` shows the chosen
  item and opens the list of the items in the popup layer of the window. The
  field keeps the same chain of models as a list: the model holds the items,
  the filter model holds the visible items and the selection model holds the
  chosen one. A click, the Space and the Enter keys open the list, the arrows
  move the choice, a click on an item chooses it and closes the list, and the
  Escape key puts the choice back and closes the list.
- The popup layer tells about its closing now: `PopupLayer.addClosedListener()`
  tells the control that opened the popup that the popup is closed, no matter
  what closed it: a click outside, the Escape key or the control itself. The
  window gives its layer through `Window.overlay`.
- A list of items is a control now: `ListView` shows the items of a model
  and marks the chosen ones. The list keeps a chain of models, the way a
  list of a desktop does: the model holds the items, the filter model
  holds the items that pass the filter and the selection model holds the
  chosen items. The list takes the focus, the arrows and the Home and End
  keys walk through the items, Space and Enter activate the chosen one,
  and the ring of the focus stands around the chosen row.
- `ListModel<T>` holds the data of a list and tells about the changes of
  its items: an item is added, put in, replaced, taken out or its content
  changes. `FilterModel<T>` wraps a model and hides the items that do not
  pass its rule, and it translates the number of a visible item into the
  number of the item of the model and back.
- The selection model follows a model now: `SelectionModel.source` is the
  source of the items the selection works with. When the items change, the
  chosen items move with them and the ones that are gone leave the choice.
- `ListBox` is a list in a frame with a background of its own.
- A container with a title around its content is a control now: `GroupBox`
  draws a frame around the content and breaks the top edge of the frame
  under the title, the way a group of settings is drawn on Mac OS X. The
  color of the title and the color of the frame are properties that hold
  the color of every state of the control, and the ready Aqua themes give
  the frame the rounded corners of their own style.
- A link is a control now: `Hyperlink` shows a text that works as a link.
  It takes the focus, is activated by a click or by Space and Enter, and
  underlines its text below the baseline. The color of the text is a
  property that holds the color of every state of the control, so the ready
  Aqua themes paint the link with the accent color of their own and tell
  how the link looks under the pointer.
- The controls that draw a text of their own share one mixin now:
  `TextRendering` keeps the layout of the text, hands it out again while
  the text, the size of the font, the direction and the backend stay the
  same, and releases it when the control leaves the window. `Label`,
  `Hyperlink` and the checkable controls draw their text this way.
- The tree of the semantics knows a link now: `SemanticsRole.link` is the
  role of a link, and the name of the node is the text of the link. The
  role was added at the end of the enumeration, so the roles that were
  there before kept their numbers.

## 0.2.0

- The package holds the documentation of the toolkit now:
  `doc/widgets.md` describes how to write a new widget and
  `doc/themes.md` describes how to write a theme.
- The window does not blink anymore when the application starts: the
  native window is created hidden and is shown together with its first
  frame, so the empty window of the system with its own background and
  its own size never appears on the screen.
- The native ABI is version 7 now: `dui_window_is_visible()` tells
  whether the window is on the screen, and `SdlSkiaHost.isOnScreen()`
  asks the same about the window of the program.
- The shape of the frame and of the check box is a property now: the frame
  takes the radius of its corners, the color of the line around it and the
  width of that line, and the check box takes the radius of its square and
  the width of the line around it. The ready Aqua themes use them, so the
  whole set of controls looks like one style.
- The constant `CheckBox.boxRadius` is renamed: it is the value by default
  now, so it is `CheckBox.defaultBoxRadius`, and `CheckBox.boxRadius` is
  the radius that the program or the theme gave the check box.
- The shape of a control is a property now: the button, the text box and
  the text area take the radius of their corners, the color of their frame
  and the width of their frame, so a theme gives the controls the rounded
  corners of its own style. The ready Aqua themes use them: the button and
  the fields are rounded and framed.
- The package holds two ready themes in the style of Mac OS X now:
  `aquaLightTheme` and `aquaDarkTheme` paint the whole toolkit, the
  `aquaTheme` function picks the theme of a mode, and the `aquaAccentToken`
  token holds the accent color of the theme, so a program paints its own
  accents with it.
- The color of the ring of the focus is a property now: it was hardcoded
  in the drawing, and a theme could not change it.
  `Control.focusRingColorProperty` holds it, and the theme paints the ring
  with the accent color of its own. The default color is the same blue as
  before.
- The theme paints the window now: a style of a theme reaches the window
  itself, so `Style<Window>` sets the background of the window the same
  way the other styles set the colors of the controls. The window is a
  property owner now, so the value that the program set keeps its
  priority over the style of the theme.
- The background of a window is a property now: `Window.background` holds
  a `StateValue<Color>` instead of a `Color`, and `Window.backgroundProperty`
  is its place in the property system. The constructor of a window still
  takes a plain `Color`, so `Window(background: Colors.white)` works as
  before; a program that sets the background of a window that is already
  built needs `window.background = StateValue.constant(color)`.
- The theme reaches the text fields: a text box and a text area hold the
  color of their text, of their background, of their selection, of their
  caret and of the text an input method composes. Every one of them is a
  property that holds a `StateValue<Color>`, so a theme paints the fields
  like it paints the rest of the program.
- The colors of a text field are properties now: `TextBox.colorProperty`,
  `TextBox.backgroundProperty`, `TextBox.selectionColorProperty`,
  `TextBox.caretColorProperty`, `TextBox.compositionColorProperty`,
  `TextBox.compositionUnderlineColorProperty` and the same six properties
  of `TextArea` hold them. The constructor of a field still takes a plain
  `Color`, so `TextBox(color: Colors.black)` works as before.
- The theme reaches four more controls: the frame of a border, the line of a
  separator, the track and the filled part of a progress bar, and the track
  and the thumb of a scroll bar. Every color of a control is a property that
  holds a `StateValue<Color>` now, so a theme paints the whole program.
- The colors of a scroll bar are properties now: the track and the thumb were
  painted with colors that were hardcoded in the drawing, and nothing could
  reach them. `ScrollBar.trackColorProperty` and `ScrollBar.thumbColorProperty`
  hold them now, and the scroll bars of a scrollable area and of a text area
  take the colors of the theme with the rest of the program.
- The colors of a progress bar are properties now: the constants
  `ProgressBar.trackColor` and `ProgressBar.accentColor` are gone, and the
  properties hold the same colors.
- The fill of a border and the line of a separator are states now:
  `Border.color` and `Separator.color` hold a `StateValue<Color>`, and every
  control has a `resolvedColor` that gives the color of the state the control
  is in.
- The theme reaches three more controls: the text of a label, the circle and
  the dot of a radio button, and the track and the thumb of a slider. A theme
  paints the label, the radio button and the slider the same way it paints
  the button, the check box and the switch.
- The color of the text is a state now: `Label.color`, `CheckBox.color`,
  `Switch.color` and `RadioButton.color` hold a `StateValue<Color>`, so a
  theme can tell how the text looks under the pointer and under a pressed
  pointer. Every control has a `resolvedColor` that gives the color of the
  state the control is in. The constructor of a control still takes a plain
  `Color`, so `Label(color: Colors.black)` works as before.
- The colors of a radio button and of a slider are properties now: the
  constants `RadioButton.circleColor`, `RadioButton.dotColor`,
  `Slider.trackColor`, `Slider.accentColor` and `Slider.thumbColor` are gone,
  and the properties hold the same colors.
- A style checks the type of its value now: a value of another type than the
  property takes gives a clear error instead of a crash inside the property
  system.
- A program can be themed now: a theme describes the controls in every state
  they can be in, and the whole tree takes the look of the theme at once.
  `StateValue` holds the value of every state of a control, `Theme` holds the
  styles and the values of a program, and `ThemeToken` is a named value that a
  program and a theme package share.
- The styles of a theme reach the controls of their type: a style of a theme
  applies to every button, every check box and every switch that has no style
  of its own. The theme is inherited, so a window and a part of a tree can have
  a theme of their own, and the theme of the application is the theme of every
  window without a theme of its own.
- The first trio of controls can be painted by a theme: `Button.background`,
  `CheckBox.boxFillColor`, `CheckBox.boxBorderColor`, `CheckBox.checkMarkColor`,
  `Switch.trackOnColor`, `Switch.trackOffColor`, `Switch.trackBorderColor` and
  `Switch.thumbColor` hold the color of every state of the control.
- The colors of the button, the check box and the switch are properties now.
  The constants `CheckBox.boxBorderColor`, `CheckBox.boxFillColor`,
  `CheckBox.checkMarkColor`, `Switch.trackOffColor`, `Switch.trackOnColor`,
  `Switch.trackBorderColor` and `Switch.thumbColor` are gone: the properties
  hold the same colors.
- A vector picture can be shown now: the toolkit parses SVG itself, so
  no new dependency is needed. The parser understands the shapes, the
  paths, the groups, the transforms, the colors, the transparency and
  the viewBox, and the picture is drawn with the paths of the toolkit.
  A vector keeps its sharpness at every size of the screen, so an icon
  looks the same on every monitor. `SvgImageSource` holds the markup,
  and a file with markup is read like any other picture.
- The picture of a control has one kind now: `Picture` holds a picture of
  pixels and a picture of shapes, so both come to the control the same
  way.
- Colors compare by value now: `Color` has `==` and `hashCode`, so two
  colors with the same value are the same color.

- A picture can come from a file now: `FileImageSource` names a file,
  the window reads it and the control shows the picture as soon as the
  file is read. A file that cannot be read and a picture that cannot be
  decoded end up in the `error` of the control, so a broken picture
  never breaks the layout.
- The window has a file reader now: the native host gives the window its
  reader when the window is shown, and the public API stays free of
  `dart:io`.

- A picture can be shown now: the `Image` control shows a picture in
  its box. The picture comes either from a picture that is already
  decoded or from the bytes of a PNG that the backend of the window
  decodes. The fit of the control decides how the picture fills the
  box: `contain` and `cover` keep the proportions, `fill` stretches
  the picture, `none` keeps its size and `scaleDown` never makes it
  bigger. A picture that does not fit is cut off at the edges of the
  box.
- An icon is a small picture: `Icon` is the same control in a square
  of a given size, so an icon takes a fixed place in a layout.
- A window has an image factory now: the native host gives the window
  its decoder when the window is shown, so the bytes of a PNG become
  a picture without extra work.
- A spacer takes the space that is left over: `Spacer` takes no room of
  its own and asks the container for the free space, so the children
  that follow it stand at the far end of the panel. It draws nothing and
  takes no focus, so it is cheap in every sense.
- An element can ask for the free space now: the new flag `isExpanding`
  tells the container that the element takes the leftover space, and a
  stack panel shares that space between the children that ask for it.
  A panel without such children keeps the free space at the end, the way
  it did before.
- A separator tells two parts of a layout apart now: `Separator` draws a
  thin line between them. The line is horizontal or vertical, and its
  thickness and its color are properties of the control. The separator
  takes almost no room in a layout: it measures the available place along
  its direction and the thickness of the line across it.
- The semantics tree knows a separator: the new role `separator` stands for
  the line between two parts. The role stands at the end of the roles,
  because the index of a role crosses the native ABI.
- A progress bar shows how much of a task is done now: `ProgressBar`
  draws a track and fills it as far as the value goes. The value is a
  share from zero to one, so it can be bound: a two-way binding keeps the
  value of the control and the value of the model equal.
- A progress bar can be indeterminate: it does not know the length of the
  task, so a segment slides along the track until the task tells how far it
  is. The run starts again at the end of the track, and the animation stops
  when the bar turns back to the known mode.
- The geometry of a progress bar is open: `trackRect`, `filledRect` and
  `segmentRect` tell where the track stands, how much of it is filled and
  where the sliding segment is.
- The semantics tree knows a progress bar: the new role `progressBar`
  carries the value of the control as a percentage. The role stands at the
  end of the roles, because the index of a role crosses the native ABI.
- A slider picks a number from a range now: `Slider` draws a track and a
  thumb, the thumb follows the pointer, and a click on the track moves it
  to the clicked place. The keyboard moves the value as well: the arrows
  move it by a step, the page keys by ten steps, and Home and End take it
  to the ends of the range.
- The value of a slider is a property, so it can be bound: a two-way binding
  keeps the value of the control and the value of the model equal. The value
  stays inside the range of the slider and sits on its step, even when it
  comes from the model.
- A slider has a range (`minimum` and `maximum`), a step (`step`) and a
  direction (`orientation`, horizontal or vertical). The geometry of the
  control is open: `thumbRect`, `trackRect`, `filledTrackRect` and `ratio`
  tell where the thumb stands and how much of the track is filled.
- The semantics tree knows a slider: the new role `slider` carries the value
  of the control. The role stands at the end of the roles, because the
  index of a role crosses the native ABI.
- A switch is a control now: `Switch` has two states, draws a track and a
  thumb, and the thumb slides to the other end of the track when the state
  changes. The color of the track changes with it. The state is a property,
  so it can be bound: a two-way binding keeps the value of the control and
  the value of the model equal. A click and the space bar toggle the switch.
- The place of the thumb is a property now: `progress` stands between zero
  and one while the thumb slides, and `thumbRect` gives the rectangle of the
  thumb, so a template can draw its own thumb.
- A number can move to another value over time: the new `ValueAnimation`
  runs on the timer of the Dart event loop, so it moves in the native backend
  and in the tests alike. The easing of the run is a function, and the
  listener gets the new value on every tick.
- The core of the toggles knows the width and the height of the mark
  apart now: `markWidth` and `markHeight` can be answered by a control, so
  the track of a switch is wider than the box of a check box, and the
  measure, the text and the focus ring follow those sizes.
- The semantics tree knows a switch: the new role `toggleSwitch` carries the
  state of the switch and the name of the label. The role stands at the end
  of the roles, because the index of a role crosses the native ABI.
- `Color.lerp` mixes two colors, so a shape can change its color from one
  value to another.
- The focus ring of a check box and of a radio button no longer covers the
  control: the ring is drawn around the mark itself, the box with the check
  mark or the circle with the dot. A gap of one pixel stays between the ring
  and the mark, and the text of the label stays outside of the ring.
- The ring of a radio button is round, the ring of a check box is a
  rectangle. The shape that a template asks for still wins.
- A control can tell where its focus ring belongs now: the new hooks
  `Control.focusRingBounds` and `Control.defaultFocusRingShape` let any
  control choose the place and the shape of its own ring.
- A radio button is a control now: `RadioButton` belongs to a `RadioGroup`, and
  the group owns the selection. The value of the checked button lives in the
  property `selectedValue` of the group, so it can be bound to a model: a
  two-way binding keeps the group and the model equal. Only one button of a
  group is checked at a time, and a click on a checked button keeps it
  checked.
- A group of radio buttons is a focus scope, so the keyboard stays inside it.
  The arrows walk over the buttons of the group and move the focus with the
  selection: the vertical arrows in a vertical group, the horizontal arrows in
  a horizontal one, and the sides swap in a right-to-left tree. The buttons of
  a nested group belong to that group.
- The check box and the radio button share one core now: `CheckableControl`
  owns the state, the text of the label, the keyboard, the drawing of the mark
  and the semantics, and the two controls draw only their own mark.
- **Breaking:** the names of the `CheckBox` follow the shared core: `boxSize`
  is `markSize`, `boxRect` is `markRect` and `textRect` is `labelRect`. The
  control is not published yet, so nothing published breaks.
- The semantics tree knows a radio button now: the new role `radioButton`
  carries the state of the button and the name of the label, and the group
  carries the role `group`. The roles stand at the end of the roles, because
  the index of a role crosses the native ABI.
- A check box is a control now: `CheckBox` has two states, draws a box with a
  check mark and the text of the label next to it. The state is a property, so
  it can be bound: a two-way binding keeps the value of the control and the
  value of the model equal. A click and the space bar toggle the box, and the
  box stands at the start of the control, so it moves to the right edge in a
  right-to-left tree.
- The layout of a text is cached in one place now: `CachedTextLayout` reuses
  the layout while the text, the size of the font, the scale, the direction and
  the backend stay the same. `Label`, `TextBox`, `TextArea` and `CheckBox` share
  it instead of keeping a copy each.
- The semantics tree knows a check box: the new role `checkBox` carries the
  state of the box and the name of the label. The role stands at the end of the
  roles, because the index of a role crosses the native ABI.
- A control can edit several lines now: `TextArea` is a field of its own. The text is
  wrapped into the width of the area, the area owns a vertical scroll bar, `Shift+Enter`
  starts a new line, the up and down arrows move the caret between the lines, `Home` and
  `End` work inside a line, and the wheel scrolls the text. The scroll follows the caret
  until the user scrolls the text away from it.
- `TextBox` and `TextArea` share one editing core now. `TextEditor` owns the buffer, the
  commands, the composition, the mouse and the IME, and the two controls only answer the
  questions of the axis of the text and of the scrolling. The headless layout wraps the
  text into words as well, so the wrapping can be checked without the native backend.
- The text of a field is wrapped into the width that the field really shows: the padding
  of the control and the thickness of the scroll bar are subtracted from the available
  width before the layout is made.
- The caret of the native backend stands in the box of the line and not in the box of a
  glyph: the height of the caret is the height of the line, and the vertical scroll of a
  `TextArea` lands on the border of the line. The ABI is unchanged.
- The layout of a tree can run from right to left. `FlowDirection` is an inherited
  property of the elements now: `UIElement.flowDirection` is left-to-right by default,
  a child follows its parent, an element with a direction of its own keeps it, and
  `Window.flowDirection` gives its direction to the content of the window.
- The alignment of an element can be logical: `HorizontalAlignment.start` and
  `HorizontalAlignment.end` follow the direction of the tree, while `left` and
  `right` stay absolute. The horizontal `StackPanel` starts at the right edge and
  the `DockPanel` swaps its left and right sides in a right-to-left tree.
- The text of a `TextBox` starts at the right edge of the field in a right-to-left
  tree, the horizontal scroll of the field is counted from the start of the text, and
  the caret, the mouse and the input area follow it. The thumb of a horizontal
  `ScrollBar` starts at the right edge, the vertical bar of a `ScrollViewer` stands
  on the left and the content of the viewer starts at the right edge.
- `TextLayoutOptions` carries the direction of the text, and `resolveTextAlignment`
  turns the logical alignment of a layout into the absolute one of the backend.
- The native ABI grew to version 6 with the direction of the paragraph. The options
  of a text layout carry the direction of the paragraph, so the native backend
  shapes the text with `SkParagraph::setTextDirection`. The direction of the
  paragraph is the base direction of the text: it decides where the runs of a
  line stand, while the runs themselves keep their own order, so a Hebrew run
  is read from right to left in every paragraph. The caret, the selection and
  the mouse hit testing are counted in the coordinates of the paragraph, so the
  field, the caret and the text agree with each other.
- A template does not have to replace the content of a control. A control can offer named
  parts now: `TemplatedControl.registerPart(name, element)` puts a part into the control,
  the template finds it with `control.part(name)` and places it where it belongs, and the
  control draws the content of the part. A part that no template places stays with the
  control, so the content is never lost, and the parts outlive the template that
  placed them.
- `TextBox` has a template and a part with the text now. The template draws the frame of
  the field and places the part, the control keeps the text, the selection, the
  composition and the caret.
- `ScrollViewer` has a template and three parts now: `content` with the scrolled and
  clipped content, `horizontalScrollBar` and `verticalScrollBar`. The template decides
  where the content and the bars sit, the viewer keeps the offset and the values of
  the bars.
- `TemplatePart` is the part of a control that draws its content: it is measured,
  arranged and rendered through the owner of the control.
- A template is not a thing of the button only. `Label`, `Border` and `ScrollBar` have
  their own template property now, so the look of any widget that draws itself can be
  replaced: a template of a label takes over its text, a template of a border presents
  its content through a `ContentPresenter` and a template of a scroll bar draws the
  track and the thumb.
- A text that is exactly as wide as its box does not push its last word onto the next
  line any more.
- A path is a list of commands: `Path` moves the pen, draws straight lines,
  quadratic and cubic curves and closes the contours, and it can add a
  rectangle or a rounded rectangle. `DrawingContext.drawPath(path, paint)`
  draws it, so a widget can draw an icon, a chart or a separator of its own.
- A paint carries more than a color now. `Paint.opacity` is the transparency
  of the shape, `Paint.blendMode` says how the shape is mixed with the pixels
  under it (`srcOver`, `screen`, `multiply`, `plus`, `difference`, `lighten`,
  `darken`, `overlay`) and `Paint.shadow` draws a soft shadow under the shape.
- The paint of a shape crosses the boundary as a struct and the path as a list of
  commands, so a widget can draw a contour with a transparency, a blend mode and a
  shadow.
- Windows UI Automation reads the widgets of a window. The native layer answers
  `WM_GETOBJECT` with a provider of the semantics tree, so the assistive
  technologies of the system see the same tree as the framework: the type of the
  control, its name, its value, its bounds on the screen and its state (enabled,
  focusable, focused, control and content element). A text field answers the value
  pattern, and the bridge reports a moved focus and a changed name or value to the
  system. The example `example/native_accessibility.dart` and the script
  `tool/verify_uia.ps1` show and check the tree.
- Templates work for any control, not only for a button. `TemplatedControl` holds
  the template mechanics: it creates, replaces and releases the persistent
  subtree of the control, exposes `templateRoot` and `hasTemplate` and draws the
  focus ring itself. `ContentControl` inherits it, so a control declares its own
  template property and gets the same behaviour.
- A widget implements its own content through `measureContentCore`,
  `arrangeContentCore`, `renderContentCore` and `hitTestContentCore`. When the
  control has a template, the template owns the layout, the rendering and the
  hit testing, so a subclass cannot accidentally override the template.
- A control without a template property does not support templates: its template
  is always null and setting it throws a `StateError`.
- The paint decides how a shape is drawn: `Paint` carries a `strokeWidth`, zero
  fills the shape and a positive value strokes its outline. `drawRect` and
  `drawRoundedRect` follow the paint, so the separate `strokeWidth` argument of
  `drawRoundedRect` is gone.
- `DrawingContext.drawLine(from, to, paint)` draws a straight line, so a widget
  can draw separators, underlines and borders without a bitmap.
- Images: `ImageFactory` decodes a PNG into a `DrawableImage`, and
  `DrawingContext.drawImage(image, rect, paint)` draws it. The native backend
  decodes the pixels with Skia, so `SdlSkiaHost.imageFactory` returns a factory
  that reads the file bytes of a PNG.
- `ScrollBar` is a control of its own: it draws the track and the thumb, the
  thumb can be dragged, a click on the track scrolls by one page, and the value
  is a property that a scrollable area binds to its offset. It is the base for
  the scroll bars of `ScrollViewer`, and it is ready for a combo box or a list.
- `ScrollViewer` is built on two `ScrollBar` controls now, available as
  `horizontalScrollBar` and `verticalScrollBar`.
- `SelectionModel` is the selection of a list of items: it keeps the selected
  indexes, the current item and the anchor of a range selection, reports every
  change to its listeners and walks through the items with `moveSelection`,
  `selectFirst` and `selectLast`. A list view, a tree view or a combo box can
  bind its state to it.
- `Window.overlay` is the layer of the window that holds an open popup. The
  popup is drawn above the content of the window, it is clipped to the window
  and it takes the clicks that fall outside of it, so a combo box, a menu or a
  tooltip can open above the content. The popup is placed below, above, left,
  right, at the pointer or at the owner area, Escape closes it, and the focus
  goes back to the control that opened it.
- The semantics tree of a window crosses the native ABI: the Dart layer
  publishes the roles, the names, the values, the states and the bounds of the
  accessible elements after every frame, and the native layer keeps them. The
  tree is the base of the platform bridges of the assistive technologies.
- **Breaking:** while a scroll bar thumb is dragged, the pointer capture belongs
  to the scroll bar and not to the viewer. The hit test on a scroll bar returns
  the scroll bar, and clicking a scroll bar does not move the focus: the bar is
  not focusable, the keyboard belongs to the area that scrolls.
- **Breaking:** the native ABI is now version 4: `dui_draw_rect` takes the
  stroke width, `dui_draw_line` and `dui_draw_image` are new and the image
  functions `dui_image_create_from_png`, `dui_image_destroy` and
  `dui_image_get_size` were added. The Dart side refuses a library with another
  ABI version.
- **Breaking:** the focus ring of a templated control is drawn on top of the
  content instead of under it.

## 0.1.0

- First public prototype: a retained-mode tree of controls, layout, real-time
  rendering through SDL3 and Skia, keyboard and mouse input, IME, clipboard
  access, system dialogs and semantics.
- The native library `dui_native` ships inside the package for the supported
  platforms (Windows x64, macOS arm64, Linux x64); users never have to build it
  themselves.
- `dart run duix:setup_native <dir>` copies the library next to the executable
  of a compiled application.
- `runApp(window)` shows the window, runs its event loop until the window is
  closed and releases the native host, so an application no longer needs the
  event loop and the cleanup in its own code.
- `WidgetState` gathers the state of a control into one value: enabled,
  hovered, pressed and focused. The base class keeps the pressed state up to
  date, so a control no longer has to maintain it on its own.
- The layout knows the three sizes of a widget: the minimum size it cannot
  work without, the natural size it would like to have and the size it was
  allocated. An element reports them through `SizeRequest`, and a widget that
  cannot work below a certain size keeps that space.
