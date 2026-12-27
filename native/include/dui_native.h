#ifndef DUI_NATIVE_H_
#define DUI_NATIVE_H_

#include <stddef.h>
#include <stdint.h>

#if defined(_WIN32)
#define DUI_API __declspec(dllexport)
#else
#define DUI_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Threading contract:
 * - Create, use and destroy a DuiHost on the same OS thread.
 * - Call all functions for its DuiWindow objects on that same thread.
 * - Create, use and destroy each DuiTextLayout on that same thread.
 * - Do not call host, window or text layout functions concurrently; the API
 *   is not internally synchronized.
 * - The live resize callback runs synchronously on the host thread inside SDL
 *   event processing. It may render and present, but must not throw across ABI.
 * - dui_abi_version() may be called on any thread.
 * - dui_last_error_message() reads thread-local error state. The returned
 *   pointer remains valid until the next native call on that thread.
 */

typedef struct DuiHost DuiHost;
typedef struct DuiWindow DuiWindow;
typedef struct DuiTextLayout DuiTextLayout;
typedef struct DuiImage DuiImage;

enum DuiEventType {
  DUI_EVENT_NONE = 0,
  DUI_EVENT_QUIT = 1,
  DUI_EVENT_CLOSE = 2,
  DUI_EVENT_RESIZE = 3,
  DUI_EVENT_POINTER_DOWN = 4,
  DUI_EVENT_POINTER_UP = 5,
  DUI_EVENT_POINTER_MOVE = 6,
  DUI_EVENT_TEXT_INPUT = 7,
  DUI_EVENT_KEY_DOWN = 8,
  DUI_EVENT_TEXT_EDITING = 9,
  DUI_EVENT_MOUSE_WHEEL = 10,
  /* The window stands on another display, or the display it stands on
     changed. The event carries the size of the content of the window, and a
     window_id of zero means every window of the host. */
  DUI_EVENT_DISPLAY_CHANGED = 11
};

/* The shape of the pointer of the mouse. The values match the Dart Cursor, so
 * a shape goes to the system as it is. */
enum DuiCursor {
  DUI_CURSOR_ARROW = 0,
  DUI_CURSOR_TEXT = 1,
  DUI_CURSOR_WAIT = 2,
  DUI_CURSOR_PROGRESS = 3,
  DUI_CURSOR_CROSSHAIR = 4,
  DUI_CURSOR_MOVE = 5,
  DUI_CURSOR_RESIZE_HORIZONTAL = 6,
  DUI_CURSOR_RESIZE_VERTICAL = 7,
  DUI_CURSOR_RESIZE_TOP_LEFT = 8,
  DUI_CURSOR_RESIZE_TOP_RIGHT = 9,
  DUI_CURSOR_POINTER = 10,
  DUI_CURSOR_NOT_ALLOWED = 11,
  DUI_CURSOR_COUNT = 12
};

typedef struct DuiEvent {
  uint32_t struct_size;
  uint32_t type;
  uint64_t window_id;
  double x;
  double y;
  double width;
  double height;
  int32_t key_code;
  /* The state of the modifier keys: the bits of SDL_Keymod. The key events
     and the pointer events carry it, so a program can tell a click with Ctrl
     or Shift from a plain one. */
  uint16_t modifiers;
  const char* text_utf8;
  /* Composition selection offsets are UTF-16 code units; negative means unset. */
  int32_t composition_start;
  int32_t composition_length;
  /* SDL scancode for physical key position; key_code is layout-dependent. */
  int32_t scan_code;
} DuiEvent;

typedef void (*DuiLiveResizeCallback)(
    void* user_data,
    uint64_t window_id,
    double logical_width,
    double logical_height);

typedef struct DuiWindowMetrics {
  uint32_t struct_size;
  int32_t physical_width;
  int32_t physical_height;
  double display_scale;
  double pixel_density;
} DuiWindowMetrics;

/* The counters of the cache of the drawings of a window. The counters tell how
 * the window keeps the drawings of the shapes: how many shapes it drew, how
 * many of them took their drawing from the cache and how many it had to draw
 * at once, because their drawing does not fit the cache. */
typedef struct DuiShapeCacheStats {
  uint32_t struct_size;
  /* The shapes with a shadow, a glow or a gradient that the window drew. */
  uint32_t draws;
  /* The shapes that took their drawing from the cache. */
  uint32_t hits;
  /* The shapes whose drawing was not in the cache. */
  uint32_t misses;
  /* The shapes that were drawn at once, because their drawing does not fit the
   * cache. */
  uint32_t direct;
  /* The times the cache was emptied, because it grew over its budget. */
  uint32_t evictions;
  /* The drawings that the cache holds. */
  uint32_t entries;
  /* The pixels that the cache holds. */
  uint32_t pixels;
} DuiShapeCacheStats;

/* The flags of the look of one span of a text. */
enum DuiTextSpanFlags {
  DUI_TEXT_SPAN_BOLD = 1 << 0,
  DUI_TEXT_SPAN_ITALIC = 1 << 1,
  DUI_TEXT_SPAN_UNDERLINE = 1 << 2,
  /* The span has a color of its own. The color of the span keeps its place
   * when the text is drawn in another color. */
  DUI_TEXT_SPAN_HAS_COLOR = 1 << 3,
  /* The text of the span is struck through. */
  DUI_TEXT_SPAN_STRIKETHROUGH = 1 << 4
};

/* One part of a text with a look of its own.
 *
 * The offsets of the span are the offsets of the text in UTF-16 code units.
 * The spans of a text may cover the text without a hole, and the parts of the
 * text without a span take the look of the text itself. */
typedef struct DuiTextSpan {
  uint32_t struct_size;
  /* The offset of the start of the span in the text. */
  uint32_t start_utf16;
  /* The offset behind the end of the span in the text. */
  uint32_t end_utf16;
  /* The color of the text of the span, 0xAARRGGBB. */
  uint32_t rgba;
  /* The flags of the look of the span: the bits of DuiTextSpanFlags. */
  uint32_t flags;
} DuiTextSpan;

/* One place of a text that holds an object instead of letters.
 *
 * The offsets of the place are the offsets of the text in UTF-16 code units.
 * The letters that stand for the object are not drawn: the backend puts a box
 * of the given size in their place, and the box keeps the place of the object
 * in the line of the text. */
typedef struct DuiTextPlaceholder {
  uint32_t struct_size;
  /* The offset of the start of the place in the text. */
  uint32_t start_utf16;
  /* The offset behind the end of the place in the text. */
  uint32_t end_utf16;
  /* The width of the box of the object. */
  double width;
  /* The height of the box of the object. */
  double height;
} DuiTextPlaceholder;

typedef struct DuiTextLayoutOptions {
  uint32_t struct_size;
  const char* text_utf8;
  size_t text_length;
  const char* font_family_utf8;
  size_t font_family_length;
  double font_size;
  double max_width;
  double scale;
  int32_t alignment;
  /* The direction of the paragraph: 0 is left to right, 1 is right to left.
   * The direction decides the order of the runs inside a line and the side the
   * text starts from. */
  int32_t direction;
  /* The way the text is cut when it does not fit the width: 0 is no cut, 1 is
   * the cut at the start, 2 is the cut in the middle and 3 is the cut at the
   * end. The cut text takes the ellipsis in place of the part it lost. */
  int32_t ellipsize;
  /* The spans of the text. Every span has a look of its own, and the parts of
   * the text without a span take the look of the text itself. */
  const DuiTextSpan* spans;
  uint32_t span_count;
  /* The places of the text that hold an object. The letters that stand for
   * the object are not drawn, and the backend puts a box in their place. */
  const DuiTextPlaceholder* placeholders;
  uint32_t placeholder_count;
  /* The weight of the font of the text, from 1 to 1000: 400 is the weight of a
   * text that rests, 500 the weight of a text that stands out a little and 700
   * the weight of a bold text. A font that has no face of the weight takes the
   * closest one it has. Since ABI 27. */
  int32_t font_weight;
} DuiTextLayoutOptions;

typedef struct DuiTextMetrics {
  uint32_t struct_size;
  double width;
  double height;
  double baseline;
} DuiTextMetrics;

typedef struct DuiTextPosition {
  uint32_t struct_size;
  uint32_t offset_utf16;
} DuiTextPosition;

typedef struct DuiRect {
  uint32_t struct_size;
  double left;
  double top;
  double width;
  double height;
} DuiRect;

typedef struct DuiImageSize {
  uint32_t struct_size;
  double width;
  double height;
} DuiImageSize;

/* The role of an accessible node. The values match the Dart SemanticsRole. */
enum DuiAccessibleRole {
  DUI_ACCESSIBLE_ROLE_NONE = 0,
  DUI_ACCESSIBLE_ROLE_BUTTON = 1,
  DUI_ACCESSIBLE_ROLE_TEXT_BOX = 2,
  DUI_ACCESSIBLE_ROLE_LABEL = 3,
  DUI_ACCESSIBLE_ROLE_GROUP = 4,
  DUI_ACCESSIBLE_ROLE_LIST = 5,
  DUI_ACCESSIBLE_ROLE_IMAGE = 6,
  DUI_ACCESSIBLE_ROLE_WINDOW = 7
};

/* The state of an accessible node. */
enum DuiAccessibleFlags {
  DUI_ACCESSIBLE_FOCUSED = 1 << 0,
  DUI_ACCESSIBLE_DISABLED = 1 << 1,
  DUI_ACCESSIBLE_READ_ONLY = 1 << 2,
  DUI_ACCESSIBLE_EDITABLE = 1 << 3,
  DUI_ACCESSIBLE_MULTILINE = 1 << 4,
  DUI_ACCESSIBLE_SELECTED = 1 << 5,
  DUI_ACCESSIBLE_CHECKED = 1 << 6,
  DUI_ACCESSIBLE_INDETERMINATE = 1 << 7,
  DUI_ACCESSIBLE_EXPANDED = 1 << 8,
  DUI_ACCESSIBLE_PRESSED = 1 << 9
};

/* One node of the semantics tree of a window. The strings are UTF-8 and do
 * not need to be null-terminated. */
typedef struct DuiAccessibleNode {
  uint32_t struct_size;
  int32_t role;
  /* The index of the parent node, -1 for the root. */
  int32_t parent;
  uint32_t flags;
  double left;
  double top;
  double width;
  double height;
  const char* name_utf8;
  const char* value_utf8;
} DuiAccessibleNode;

typedef struct DuiAccessibleNodeInfo {
  uint32_t struct_size;
  int32_t role;
  int32_t parent;
  uint32_t flags;
  double left;
  double top;
  double width;
  double height;
  int32_t name_length;
  int32_t value_length;
} DuiAccessibleNodeInfo;

/* The paint of a shape.
 *
 * The color is 0xAARRGGBB. The stroke width of zero fills the shape, a
 * positive value strokes its outline. The opacity multiplies the alpha of the
 * color: one is opaque and zero is invisible. The blend mode is the index of
 * the list of the blend modes: zero is the ordinary blend over the pixels
 * under the shape, one is screen, two is multiply, three is plus, four is
 * difference, five is lighten, six is darken and seven is overlay. The shadow
 * is drawn as the silhouette of the shape, blurred and shifted; a shadow color
 * of zero means no shadow.
 *
 * Since ABI 8 the paint carries a linear gradient and an outer glow. A paint
 * with a stop count above zero fills or strokes the shape with the gradient
 * instead of its color: the gradient runs from (gradient_x0, gradient_y0) to
 * (gradient_x1, gradient_y1) in the coordinates of the window, and every stop
 * has a position between zero and one and a color of 0xAARRGGBB. The opacity
 * of the paint multiplies the alpha of the stops. The glow is drawn before the
 * shape as its outline, blurred; a glow color of zero means no glow. */
#define DUI_GRADIENT_MAX_STOPS 4
typedef struct DuiPaint {
  uint32_t struct_size;
  uint32_t rgba;
  double stroke_width;
  double opacity;
  int32_t blend_mode;
  uint32_t shadow_rgba;
  double shadow_blur;
  double shadow_dx;
  double shadow_dy;
  uint32_t glow_rgba;
  double glow_blur;
  double glow_width;
  int32_t gradient_stop_count;
  double gradient_x0;
  double gradient_y0;
  double gradient_x1;
  double gradient_y1;
  double gradient_positions[DUI_GRADIENT_MAX_STOPS];
  uint32_t gradient_colors[DUI_GRADIENT_MAX_STOPS];
} DuiPaint;

/* One command of a path. The operation is zero for a move, one for a line, two
 * for a quadratic curve, three for a cubic curve and four for a close. */
typedef struct DuiPathCommand {
  int32_t operation;
  double x1;
  double y1;
  double x2;
  double y2;
  double x3;
  double y3;
} DuiPathCommand;

DUI_API uint32_t dui_abi_version(void);
DUI_API const char* dui_last_error_message(void);

/* Clipboard text is UTF-8. Returned strings must be freed with
 * dui_clipboard_free_text(). An empty clipboard returns NULL. */
DUI_API int32_t dui_clipboard_set_text(const char* text_utf8);
DUI_API char* dui_clipboard_get_text(void);
DUI_API void dui_clipboard_free_text(char* text);

/* Formatted clipboard data is copied on write. Returned read buffers belong to
 * SDL and must be freed with dui_clipboard_free_data(). Missing formats return
 * NULL with out_size set to zero. */
DUI_API int32_t dui_clipboard_set_data(
    const char* const* mime_types,
    const uint8_t* const* data,
    const size_t* sizes,
    size_t count);
DUI_API int32_t dui_clipboard_has_data(const char* mime_type);
DUI_API void* dui_clipboard_get_data(const char* mime_type, size_t* out_size);
DUI_API void dui_clipboard_free_data(void* data);
DUI_API int32_t dui_clipboard_clear(void);
/* Returned array and strings must be freed with
 * dui_clipboard_free_mime_types() using the returned count. */
DUI_API char** dui_clipboard_get_mime_types(size_t* out_count);
DUI_API void dui_clipboard_free_mime_types(char** mime_types, size_t count);

DUI_API DuiHost* dui_host_create(void);
DUI_API void dui_host_destroy(DuiHost* host);
DUI_API int32_t dui_host_next_event(DuiHost* host, DuiEvent* out_event);
DUI_API int32_t dui_host_wait_event(
    DuiHost* host, DuiEvent* out_event, int32_t timeout_ms);
DUI_API int32_t dui_host_wake_up(DuiHost* host);
/* Pass NULL to disable. The queued resize event is still delivered normally. */
DUI_API int32_t dui_host_set_live_resize_callback(
    DuiHost* host,
    DuiLiveResizeCallback callback,
    void* user_data);
/* Whether the windows that are made from now on may draw with the GPU. The
 * environment answers this question when the host is made (DUIX_GPU=0 asks
 * for the raster path), and a caller may replace the answer. The windows that
 * are already open keep the path they were made with. */
DUI_API int32_t dui_host_set_gpu_enabled(DuiHost* host, int32_t enabled);
/* The number of the displays of the system. */
DUI_API int32_t dui_host_display_count(DuiHost* host);
/* The bounds of a display in the coordinates of the desktop. The index stands
 * between zero and the number of the displays. */
DUI_API int32_t dui_host_display_bounds(
    DuiHost* host,
    int32_t index,
    DuiRect* out_bounds);

/* Creates a window of the given size in the units of the content.
 *
 * A transparent window draws into a buffer that keeps the alpha of every
 * pixel, so the corners of the window can be round and smooth: the desktop
 * shows through the pixels that are clear. The system of the window needs to
 * know it when the window is made, so the answer cannot change later. */
DUI_API DuiWindow* dui_window_create(
    DuiHost* host,
    const char* title_utf8,
    int32_t width,
    int32_t height,
    int32_t transparent);
/* Creates a window that belongs to the parent window: the child stands above
 * its parent and goes away with it. A modal child takes the input of the
 * parent for itself. The parent must belong to the same host. The child is
 * transparent when the answer says so. */
DUI_API DuiWindow* dui_window_create_child(
    DuiHost* host,
    DuiWindow* parent,
    const char* title_utf8,
    int32_t width,
    int32_t height,
    int32_t modal,
    int32_t transparent);
DUI_API void dui_window_destroy(DuiHost* host, DuiWindow* window);
DUI_API int32_t dui_window_set_size(
    DuiWindow* window,
    int32_t logical_width,
    int32_t logical_height);
DUI_API uint64_t dui_window_get_id(const DuiWindow* window);
typedef struct DuiFileDialogFilter {
  const char* name_utf8;
  const char* spec_utf8;
} DuiFileDialogFilter;

/* Shows the platform open-file dialog. A NULL window creates an unowned dialog.
 * Filter specs use platform patterns such as "*.txt;*.md". A NULL result means
 * cancellation; errors are available through dui_last_error_message(). Free
 * paths with dui_file_dialog_free_path(). */
DUI_API char* dui_window_open_file_dialog(
    DuiWindow* window,
    const char* title_utf8,
    const char* initial_directory_utf8,
    const DuiFileDialogFilter* filters,
    size_t filter_count);
/* Shows the platform save-file dialog. The default name is the name of the
 * file that the dialog opens with. A NULL result means cancellation; errors
 * are available through dui_last_error_message(). Free paths with
 * dui_file_dialog_free_path(). */
DUI_API char* dui_window_save_file_dialog(
    DuiWindow* window,
    const char* title_utf8,
    const char* initial_directory_utf8,
    const DuiFileDialogFilter* filters,
    size_t filter_count,
    const char* default_name_utf8);
DUI_API void dui_file_dialog_free_path(char* path);
DUI_API double dui_window_get_content_scale(const DuiWindow* window);
/* Whether the window draws its frames with the GPU. The answer is 0 for a
 * window that draws on the raster path, and for a window that cannot draw
 * with the GPU at all. A window whose GPU device is lost goes back to the
 * raster path on its next frame, so the answer changes with that frame. */
DUI_API int32_t dui_window_is_gpu(const DuiWindow* window);
DUI_API int32_t dui_window_get_metrics(
    const DuiWindow* window,
    DuiWindowMetrics* out_metrics);
/* The counters of the cache of the drawings of the window. The counters are
 * kept since the window was made, so a caller can watch how the window keeps
 * the drawings of the shapes. */
DUI_API int32_t dui_window_shape_cache_stats(
    DuiWindow* window,
    DuiShapeCacheStats* out_stats);
DUI_API void dui_window_set_background(DuiWindow* window, uint32_t rgba);
/* Sets the shape of the pointer of the mouse over the window. The shape is one
 * of DuiCursor. The cursor of the system is made once and kept, so a change of
 * the shape costs nothing. The function returns 1 when the shape was set. */
DUI_API int32_t dui_window_set_cursor(DuiWindow* window, int32_t shape);
/* Sets the title that the system shows for the window while it is on the
 * screen. The title is UTF-8, as the title of a new window is. The function
 * returns 1 when the title was set. */
DUI_API int32_t dui_window_set_title(DuiWindow* window, const char* title_utf8);
/* Whether the window keeps the frame of the system. A window without the frame
 * draws its own header bar, so the program draws the buttons of the window and
 * the border that resizes it. The function returns 1 when the frame was set. */
DUI_API int32_t dui_window_set_bordered(DuiWindow* window, int32_t bordered);
/* The regions of the window that the user may drag the window by. Every
 * region is four doubles in the units of the content of the window: the place
 * of the left edge, the place of the upper edge, the width and the height. The
 * regions of the window are replaced by the regions of the call. */
DUI_API int32_t dui_window_set_drag_regions(
    DuiWindow* window,
    const double* rects,
    int32_t count);
/* The width of the border of the window that the user may resize the window
 * by, in the units of the content of the window. The border lies at the edge
 * of the window and comes before the regions of the drag. */
DUI_API int32_t dui_window_set_resize_border(DuiWindow* window, double thickness);
/* Lets the system ask the window about every point of the pointer that stands
 * over it, so the window may be dragged by its regions and resized by its
 * border. The function returns 1 when the window took the question. */
DUI_API int32_t dui_window_start_drag(DuiWindow* window);
DUI_API int32_t dui_window_minimize(DuiWindow* window);
DUI_API int32_t dui_window_maximize(DuiWindow* window);
DUI_API int32_t dui_window_restore(DuiWindow* window);
/* Whether the window takes the whole screen of the display it stands on. */
DUI_API int32_t dui_window_is_maximized(const DuiWindow* window);
/* The radius of the corners of the window, in the units of the content of the
 * window. A radius above zero rounds the corners of the window: the pixels of
 * the frame outside of the rounded shape are clear, so the desktop shows
 * through the corners of the window. A window with the frame of the system
 * keeps the corners of the system, and a window that takes the whole screen of
 * the display keeps them as well. */
DUI_API int32_t dui_window_set_corner_radius(DuiWindow* window, double radius);
/* The smoothing of the corners of the window, from zero to one. A window
 * without the frame of the system draws the corners of itself, and the
 * smoothing tells how much of them is a curve of its own: zero is a quarter
 * of a circle, and one is a corner that is made of curves alone. The frame
 * paints the background of the window, so the next frame follows the new
 * smoothing of the corners. */
DUI_API int32_t dui_window_set_corner_smoothing(
    DuiWindow* window,
    double smoothing);
/* The platform the library runs on: 1 is macOS, 2 is Windows, 3 is the rest. */
DUI_API int32_t dui_platform(void);
/* Whether the window is on the screen. A window is created hidden and is
 * shown with its first frame, so a window is never visible without content. */
DUI_API int32_t dui_window_is_visible(const DuiWindow* window);
/* Makes the window cover the display it stands on, or brings it back to the
 * window with the size it had before. The size of the pixels of the window
 * changes with the mode, so the surface of the window is made again on the
 * next frame. */
DUI_API int32_t dui_window_set_fullscreen(DuiWindow* window, int32_t enabled);
/* Whether the window covers the display it stands on. */
DUI_API int32_t dui_window_is_fullscreen(const DuiWindow* window);
/* Moves the window to a place of the desktop. The place stands in the
 * coordinates of the desktop, as the bounds of a display do. The system
 * answers with an event of a changed display when the window comes to another
 * display, and the next frame paints the window for the scale of that
 * display. */
DUI_API int32_t dui_window_set_position(DuiWindow* window, int32_t x, int32_t y);
/* The place of the window in the coordinates of the desktop. */
DUI_API int32_t dui_window_get_position(
    const DuiWindow* window,
    int32_t* out_x,
    int32_t* out_y);
/* The index of the display the window stands on, or -1 when the window is not
 * on a display of the system. */
DUI_API int32_t dui_window_get_display(const DuiWindow* window);
DUI_API int32_t dui_window_start_text_input(DuiWindow* window);
DUI_API int32_t dui_window_stop_text_input(DuiWindow* window);
DUI_API int32_t dui_window_text_input_active(const DuiWindow* window);
/* Publishes the semantics tree of the window. The nodes and their strings are
 * copied, so the caller keeps no ownership of them. The nodes are stored in
 * the order they are given, and every node points at the index of its parent.
 * A count of zero clears the tree. */
DUI_API int32_t dui_window_set_accessibility_tree(
    DuiWindow* window,
    const DuiAccessibleNode* nodes,
    size_t count);
/* The number of the published nodes. */
DUI_API int32_t dui_window_get_accessibility_node_count(
    const DuiWindow* window);
/* Reads the information of a published node. */
DUI_API int32_t dui_window_get_accessibility_node_info(
    const DuiWindow* window,
    int32_t index,
    DuiAccessibleNodeInfo* out_info);
/* The name and the value of a published node. The returned pointers stay
 * valid until the next call on the same thread. */
DUI_API const char* dui_window_get_accessibility_node_name(
    const DuiWindow* window,
    int32_t index);
DUI_API const char* dui_window_get_accessibility_node_value(
    const DuiWindow* window,
    int32_t index);
/* Area and cursor use logical UI units and are converted to SDL window units. */
DUI_API int32_t dui_window_set_text_input_area(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double cursor_x);

DUI_API int32_t dui_window_begin_frame(DuiWindow* window);

/* The region of the window that changed since the last frame. The region
   stands in the pixels of the window. An empty region paints the whole
   window. */
DUI_API int32_t dui_window_set_damage(
    DuiWindow* window,
    int32_t left,
    int32_t top,
    int32_t right,
    int32_t bottom);
/* Reads the pixels of the window into the buffer of the caller. The region
 * stands in the pixels of the window. Every pixel is a color of 0xAARRGGBB with
 * the alpha of the color multiplied into the colors of the pixel, and the
 * buffer holds width * height colors. */
DUI_API int32_t dui_window_read_pixels(
    DuiWindow* window,
    int32_t left,
    int32_t top,
    int32_t width,
    int32_t height,
    uint32_t* out_pixels);
/* Whether the window keeps the pixels of the drawings of its shapes. A shape
 * with a gradient, a shadow or a glow is drawn at once the second time, since
 * the window puts the pixels of the first drawing back at the place of the
 * shape. A window that does not keep them draws every shape at every frame. */
DUI_API int32_t dui_window_set_cache_enabled(DuiWindow* window, int32_t enabled);
DUI_API int32_t dui_window_push_clip_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height);
/* The clip with round corners: the drawing that follows stays inside the
 * rounded rectangle. The numbers stand in the units of the content of the
 * window, and the radii of the corners are the half of the sides they belong
 * to at most. */
DUI_API int32_t dui_window_push_clip_rrect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y);
/* The clip with the corners of a squircle: the drawing that follows stays
 * inside the shape whose corners are curves of their own. The smoothing is a
 * number from zero to one: zero cuts the corners with a quarter of a circle,
 * and one cuts them with a curve that is made of curves alone. */
DUI_API int32_t dui_window_push_clip_squircle(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y,
    double smoothing);
DUI_API int32_t dui_window_pop_clip(DuiWindow* window);
/* The change of the drawing of the window. The numbers stand the way
 * they stand in Skia: a point goes through the matrix as
 *   x' = a * x + b * y + c
 *   y' = d * x + e * y + f
 * The change holds until dui_window_pop_transform takes it back. */
DUI_API int32_t dui_window_push_transform(
    DuiWindow* window,
    double a,
    double b,
    double c,
    double d,
    double e,
    double f);
DUI_API int32_t dui_window_pop_transform(DuiWindow* window);
DUI_API void dui_draw_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    const DuiPaint* paint);
DUI_API void dui_draw_rounded_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y,
    const DuiPaint* paint);
/* Draws a rectangle whose corners are curves of their own. The smoothing is a
 * number from zero to one: zero cuts the corners with a quarter of a circle,
 * and one cuts them with a curve that is made of curves alone. */
DUI_API void dui_draw_squircle_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y,
    double smoothing,
    const DuiPaint* paint);
/* Draws a straight line. A stroke width of zero draws a hairline. */
DUI_API void dui_draw_line(
    DuiWindow* window,
    double x1,
    double y1,
    double x2,
    double y2,
    const DuiPaint* paint);
/* Decodes a PNG image from memory. The bytes are copied, so the caller keeps
 * no ownership of them. Returns NULL when the data is not a readable PNG; the
 * reason is available through dui_last_error_message(). */
DUI_API DuiImage* dui_image_create_from_png(const uint8_t* data, size_t size);
DUI_API void dui_image_destroy(DuiImage* image);
/* Writes the pixel size of the image. */
DUI_API int32_t dui_image_get_size(
    const DuiImage* image,
    DuiImageSize* out_size);
/* Draws the image into the destination rectangle. A width or height of zero
 * uses the natural size of the image. */
DUI_API void dui_draw_image(
    DuiWindow* window,
    const DuiImage* image,
    double x,
    double y,
    double width,
    double height,
    const DuiPaint* paint);
/* Draws a path. The commands are read in the order they are given. */
DUI_API void dui_draw_path(
    DuiWindow* window,
    const DuiPathCommand* commands,
    int32_t count,
    const DuiPaint* paint);
/* Draws shaped text through SkParagraph. The text is never wrapped.
 * The anchor point depends on the alignment: start uses the left edge of the
 * text, center its middle and end its right edge. The baseline is placed at
 * y + font_size. [out_width] receives the logical width of the drawn text. */
DUI_API int32_t dui_draw_text(
    DuiWindow* window,
    const char* text_utf8,
    double x,
    double y,
    double font_size,
    uint32_t rgba,
    int32_t alignment,
    double* out_width);

/* Text offsets are UTF-16 code units. All text buffers are UTF-8 with an
 * explicit byte length and need not be null-terminated. Output storage belongs
 * to the caller. Call selection_rects with out_rects == NULL to query count. */
DUI_API DuiTextLayout* dui_text_layout_create(
    const DuiTextLayoutOptions* options);
DUI_API void dui_text_layout_destroy(DuiTextLayout* layout);
DUI_API int32_t dui_text_layout_measure(
    DuiTextLayout* layout,
    DuiTextMetrics* out_metrics);
/* The color of the text itself comes in rgba, and the transparency of the
 * layer comes in opacity: the colors of the spans of the text fade with it. */
DUI_API int32_t dui_text_layout_draw(
    DuiWindow* window,
    DuiTextLayout* layout,
    double x,
    double y,
    uint32_t rgba,
    double opacity);
DUI_API int32_t dui_text_layout_hit_test(
    DuiTextLayout* layout,
    double x,
    double y,
    DuiTextPosition* out_position);
DUI_API int32_t dui_text_layout_caret_rect(
    DuiTextLayout* layout,
    uint32_t offset_utf16,
    DuiRect* out_rect);
DUI_API int32_t dui_text_layout_selection_rects(
    DuiTextLayout* layout,
    uint32_t start_utf16,
    uint32_t end_utf16,
    DuiRect* out_rects,
    uint32_t rect_capacity,
    uint32_t* out_count);
/* The index of the span of the text under the point. The index is the place of
 * the span in the list of the spans of the layout, and it is -1 when the point
 * stands outside of the spans of the text. */
DUI_API int32_t dui_text_layout_span_at(
    DuiTextLayout* layout,
    double x,
    double y,
    int32_t* out_span_index);
/* The boxes of the objects of the text. The boxes stand in the order of the
 * places of the objects in the text. Call with out_rects == NULL to query the
 * count of the boxes. */
DUI_API int32_t dui_text_layout_placeholder_rects(
    DuiTextLayout* layout,
    DuiRect* out_rects,
    uint32_t rect_capacity,
    uint32_t* out_count);
DUI_API int32_t dui_window_present(DuiWindow* window);

#ifdef __cplusplus
}
#endif

#endif
