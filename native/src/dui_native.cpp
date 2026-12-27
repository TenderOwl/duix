#include "dui_native.h"

#include "dui_gpu.h"
#include "dui_squircle.h"
#include "uia_windows.h"

#include <SDL3/SDL.h>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <shobjidl.h>
#elif defined(__linux__)
#include <gtk/gtk.h>
#endif

#include "include/core/SkBlurTypes.h"
#include "include/core/SkCanvas.h"
#include "include/core/SkColor.h"
#include "include/core/SkData.h"
#include "include/core/SkFont.h"
#include "include/core/SkImage.h"
#include "include/core/SkFontMgr.h"
#include "include/core/SkFontStyle.h"
#include "include/core/SkImageInfo.h"
#include "include/core/SkMaskFilter.h"
#include "include/core/SkMatrix.h"
#include "include/core/SkPaint.h"
#include "include/core/SkPathBuilder.h"
#include "include/core/SkPixmap.h"
#include "include/core/SkRRect.h"
#include "include/core/SkSurface.h"
#include "include/core/SkTypeface.h"
#include "include/core/SkSpan.h"
#include "include/effects/SkGradient.h"
#include "modules/skparagraph/include/FontCollection.h"
#include "modules/skparagraph/include/Paragraph.h"
#include "modules/skparagraph/include/ParagraphBuilder.h"
#include "modules/skparagraph/include/ParagraphStyle.h"
#include "modules/skparagraph/include/TextStyle.h"
#include "modules/skunicode/include/SkUnicode_icu.h"

#if defined(_WIN32)
#include "include/ports/SkTypeface_win.h"
#elif defined(__APPLE__)
#include "include/ports/SkFontMgr_mac_ct.h"
#else
#include "include/ports/SkFontMgr_fontconfig.h"
#include "include/ports/SkFontScanner_FreeType.h"
#endif

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <functional>
#include <limits>
#include <list>
#include <memory>
#include <mutex>
#include <new>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

// The color of a text that has not been drawn yet. The color of a text comes
// with the draw call, so a paragraph starts with this color and is built again
// when the text changes its color.
constexpr SkColor kDefaultTextColor = 0xFF000000;

// The shape of a figure that the toolkit draws.
//
// A plain rectangle has square corners, a rounded rectangle cuts its corners
// with a quarter of a circle, and a squircle cuts them with a curve whose
// curvature grows from nothing at the edge to the curvature of the circle.
enum class DuiShapeKind {
  kRect = 0,
  kRounded = 1,
  kSquircle = 2,
};

// The layout of the options of a text is a part of the ABI: the Dart side
// writes the same structure, and the test of the contract checks its size.
#if defined(_M_X64) || defined(__x86_64__)
static_assert(sizeof(DuiTextLayoutOptions) == 112,
              "The options of a text must match the layout of the Dart side.");
static_assert(sizeof(DuiTextSpan) == 20,
              "A span of a text must match the layout of the Dart side.");
static_assert(sizeof(DuiTextPlaceholder) == 32,
              "A place of a text must match the layout of the Dart side.");
#endif

// The look of one part of a text.
//
// The offsets of the span are the offsets of the bytes of the text. The index
// is the place of the span in the list of the spans of the caller, so a span
// that the cut of the text split into two parts keeps the index of the span it
// came from.
struct TextSpanStyle {
  size_t start = 0;
  size_t end = 0;
  uint32_t rgba = 0;
  uint32_t flags = 0;
  uint32_t index = 0;
};

// One place of a text that holds an object.
//
// The offsets of the place are the offsets of the bytes of the text. The size
// of the box of the object is in the pixels of the screen.
struct TextPlaceholderStyle {
  size_t start = 0;
  size_t end = 0;
  SkScalar width = 0;
  SkScalar height = 0;
};

struct DuiTextLayout {
  std::string text;
  std::unique_ptr<skia::textlayout::Paragraph> paragraph;
  double scale = 1.0;
  uint32_t utf16_length = 0;
  // The options of the paragraph. The paragraph is built again when the color
  // of the text changes, so the options are kept.
  std::string font_family;
  SkScalar font_size = 0;
  // The weight of the font of the text, from 1 to 1000. A font that has no
  // face of the weight takes the closest one it has.
  int32_t font_weight = 400;
  SkScalar max_width = 0;
  int32_t alignment = 0;
  int32_t direction = 0;
  // The color of the paragraph. The blob of a paragraph keeps the color it was
  // built with, so a new color needs a new paragraph.
  uint32_t color = 0;
  bool painted = false;
  // The spans of the text with their look. The offsets of the spans are the
  // offsets of the bytes of the text.
  std::vector<TextSpanStyle> spans;
  // The places of the text that hold an object. The offsets of the places are
  // the offsets of the bytes of the text.
  std::vector<TextPlaceholderStyle> placeholders;
  // Whether a span of the text has a color of its own. Such a text needs a
  // new paragraph when the color of the text changes.
  bool has_span_color = false;
  // The masks of the glyphs of the text: the coverage of the text at the size
  // of the pixels of the screen, one mask for every color of the text. The
  // masks are drawn once and blended again and again, so a text that is drawn
  // in every frame costs a blend and not the raster of the glyphs. The masks
  // go away with the paragraph they were made from.
  struct TextMaskPart {
    // Whether the part takes the color of the text itself, the color that
    // comes with the draw call.
    bool is_text_color = false;
    // The color of the part when the part is a span with a color of its own.
    uint32_t rgba = 0;
    sk_sp<SkImage> mask;
  };
  std::vector<TextMaskPart> mask_parts;
  int32_t mask_width = 0;
  int32_t mask_height = 0;
  // Whether the masks are built, and whether they cannot be built at all.
  bool masks_ready = false;
  bool masks_refused = false;
};

// Cached paragraph for the legacy text drawing path. The path is used for
// overlays and simple labels that are redrawn every frame, so the shaped
// paragraph is reused while the text, font size, scale, alignment and color
// stay the same.
struct DuiLegacyText {
  std::string text;
  double font_size = 0.0;
  double scale = 0.0;
  std::unique_ptr<skia::textlayout::Paragraph> paragraph;
};

// A decoded bitmap. The pixels stay in the CPU memory of Skia, so the image
// can be drawn on every surface of the backend.
struct DuiImage {
  sk_sp<SkImage> image;
};

// One node of the semantics tree of a window. The strings are owned by the
// window, so a platform bridge can read them without a copy.
struct DuiAccessibleNodeData {
  int32_t role = 0;
  int32_t parent = -1;
  uint32_t flags = 0;
  double left = 0.0;
  double top = 0.0;
  double width = 0.0;
  double height = 0.0;
  std::string name;
  std::string value;
};

// The key of a cached drawing.
//
// The key holds everything that decides the pixels of the drawing: the shape,
// the paint and the size of the shape. The drawing of a shape does not depend
// on the place of the shape: the shadow and the glow are drawn beside the
// shape, and the gradient of the shape keeps its place relative to the shape.
// So the key holds the size of the shape and the part of its place that
// decides the pixels of its edges: a shape that moves by a whole number of
// pixels draws the same pixels and takes the drawing of the cache.
struct DuiShapeKey {
  int32_t kind = 0;
  int32_t scale = 0;
  double width = 0;
  double height = 0;
  // The part of the place of the shape that decides the pixels of its edges.
  double frac_x = 0;
  double frac_y = 0;
  double radius_x = 0;
  double radius_y = 0;
  // The smoothing of the corners of a squircle.
  double smoothing = 0;
  uint32_t rgba = 0;
  double stroke_width = 0;
  double opacity = 1;
  int32_t blend_mode = 0;
  uint32_t shadow_rgba = 0;
  double shadow_blur = 0;
  double shadow_dx = 0;
  double shadow_dy = 0;
  uint32_t glow_rgba = 0;
  double glow_blur = 0;
  double glow_width = 0;
  int32_t gradient_stop_count = 0;
  double gradient_x0 = 0;
  double gradient_y0 = 0;
  double gradient_x1 = 0;
  double gradient_y1 = 0;
  double gradient_positions[DUI_GRADIENT_MAX_STOPS] = {0, 0, 0, 0};
  uint32_t gradient_colors[DUI_GRADIENT_MAX_STOPS] = {0, 0, 0, 0};

  bool operator==(const DuiShapeKey& other) const {
    return kind == other.kind && scale == other.scale &&
      width == other.width && height == other.height &&
      frac_x == other.frac_x && frac_y == other.frac_y &&
      radius_x == other.radius_x && radius_y == other.radius_y &&
      smoothing == other.smoothing &&
      rgba == other.rgba && stroke_width == other.stroke_width &&
      opacity == other.opacity && blend_mode == other.blend_mode &&
      shadow_rgba == other.shadow_rgba &&
      shadow_blur == other.shadow_blur && shadow_dx == other.shadow_dx &&
      shadow_dy == other.shadow_dy && glow_rgba == other.glow_rgba &&
      glow_blur == other.glow_blur && glow_width == other.glow_width &&
      gradient_stop_count == other.gradient_stop_count &&
      gradient_x0 == other.gradient_x0 && gradient_y0 == other.gradient_y0 &&
      gradient_x1 == other.gradient_x1 && gradient_y1 == other.gradient_y1 &&
      std::memcmp(
        gradient_positions,
        other.gradient_positions,
        sizeof(gradient_positions)) == 0 &&
      std::memcmp(
        gradient_colors,
        other.gradient_colors,
        sizeof(gradient_colors)) == 0;
  }
};

// The hash of the key of a cached drawing.
struct DuiShapeKeyHash {
  size_t operator()(const DuiShapeKey& key) const {
    size_t result = 1469598103934665603ULL;
    const auto add = [&result](size_t value) {
      result ^= value + 0x9e3779b9 + (result << 6) + (result >> 2);
    };
    add(static_cast<size_t>(key.kind));
    add(static_cast<size_t>(key.scale));
    add(std::hash<double>()(key.width));
    add(std::hash<double>()(key.height));
    add(std::hash<double>()(key.frac_x));
    add(std::hash<double>()(key.frac_y));
    add(std::hash<double>()(key.radius_x));
    add(std::hash<double>()(key.radius_y));
    add(std::hash<double>()(key.smoothing));
    add(static_cast<size_t>(key.rgba));
    add(std::hash<double>()(key.stroke_width));
    add(std::hash<double>()(key.opacity));
    add(static_cast<size_t>(key.blend_mode));
    add(static_cast<size_t>(key.shadow_rgba));
    add(std::hash<double>()(key.shadow_blur));
    add(std::hash<double>()(key.shadow_dx));
    add(std::hash<double>()(key.shadow_dy));
    add(static_cast<size_t>(key.glow_rgba));
    add(std::hash<double>()(key.glow_blur));
    add(std::hash<double>()(key.glow_width));
    add(static_cast<size_t>(key.gradient_stop_count));
    add(std::hash<double>()(key.gradient_x0));
    add(std::hash<double>()(key.gradient_y0));
    add(std::hash<double>()(key.gradient_x1));
    add(std::hash<double>()(key.gradient_y1));
    for (int index = 0; index < DUI_GRADIENT_MAX_STOPS; index++) {
      add(std::hash<double>()(key.gradient_positions[index]));
      add(static_cast<size_t>(key.gradient_colors[index]));
    }
    return result;
  }
};

// A cached drawing of a shape.
struct DuiCachedShape {
  sk_sp<SkImage> image;
  // The place of the image in the window, in the pixels of the window.
  int32_t left = 0;
  int32_t top = 0;
  // The number of the pixels that the image takes.
  size_t pixels = 0;
  // The place of the drawing in the order of the use of the drawings.
  std::list<DuiShapeKey>::iterator order;
};

// A region of a window that the user may drag the window by.
struct DuiDragRegion {
  double x = 0;
  double y = 0;
  double width = 0;
  double height = 0;
};

struct DuiWindow {
  explicit DuiWindow(DuiHost* owner) : host(owner) {}
  DuiHost* host = nullptr;
  SDL_Window* window = nullptr;
  SDL_Renderer* renderer = nullptr;
  SDL_Texture* texture = nullptr;
  sk_sp<SkSurface> surface;
  int pixel_width = 0;
  int pixel_height = 0;
  uint32_t background_rgba = 0xFFFFFFFF;
  bool frame_active = false;
  // The cursors of the system that the window used. Every shape is made once
  // and kept, so a change of the shape of the pointer costs nothing.
  SDL_Cursor* cursors[DUI_CURSOR_COUNT] = {};
  // The shaped paragraphs of the window. Every text of the window keeps its
  // own paragraph, so a frame that draws many texts does not shape them
  // again and again.
  std::unordered_map<std::string, DuiLegacyText> legacy_texts;
  // The semantics tree of the window, published by the Dart layer.
  std::vector<DuiAccessibleNodeData> accessible_nodes;
  // The region of the window that changed since the last frame. The frame
  // paints only this region, so an animation of a small control does not
  // repaint the whole window. The region stands in the pixels of the window.
  bool damage_full = true;
  int32_t damage_left = 0;
  int32_t damage_top = 0;
  int32_t damage_right = 0;
  int32_t damage_bottom = 0;
  // The scale of the content of the window, so the cache of the drawings knows
  // the size of the pixels.
  double content_scale = 1.0;
  // The cached drawings of the shapes of the window.
  std::unordered_map<DuiShapeKey, DuiCachedShape, DuiShapeKeyHash> shape_cache;
  // The order of the use of the cached drawings. The drawing that was used
  // last stands in front, and the drawing that was used the longest ago
  // stands at the back, so a full cache drops the drawing that nobody needs.
  std::list<DuiShapeKey> shape_cache_order;
  // The number of the pixels that the cache of the window holds.
  size_t shape_cache_pixels = 0;
  // Whether the window keeps the cached drawings.
  bool cache_enabled = true;
  // The counters of the cache of the drawings. They tell how the window keeps
  // the drawings of the shapes: how many shapes it drew, how many of them took
  // their picture from the cache and how many it had to draw at once.
  uint32_t shape_cache_draws = 0;
  uint32_t shape_cache_hits = 0;
  uint32_t shape_cache_misses = 0;
  uint32_t shape_cache_direct = 0;
  uint32_t shape_cache_evictions = 0;
  // The surface that draws the shadows of the shapes in a smaller size. The
  // surface grows with the shadow that needs it and is used again and again,
  // so a frame does not make a surface for every shadow.
  sk_sp<SkSurface> shadow_surface;
  // The state of the window on the GPU. The window draws with the GPU while
  // this stands, and with the raster path when it is empty.
  std::unique_ptr<dui_gpu::Window> gpu;
  // Whether the surface of the window has to be made again even when the
  // size of its pixels stays the same: the system took the pixels of the
  // window away, or the window stands on another display.
  bool surface_stale = false;
  // The size of the content of the window in the units of the content. The
  // window keeps it when the scale of the display under it changes, so the
  // window looks the same size on a display with another scale.
  double content_width = 0;
  double content_height = 0;
  // The size of the window of the last live resize.
  //
  // A resize comes as two events of the system, and the second one tells the
  // size that the first one told before, so the size of the last live resize
  // tells whether the event brings a new size or repeats the known one.
  double live_resize_content_width = 0;
  double live_resize_content_height = 0;
  int live_resize_pixel_width = 0;
  int live_resize_pixel_height = 0;
  // The place and the size of the window of the system right after the window
  // kept the size of its content.
  //
  // A window that is larger than a display may come to another display by
  // that resize alone, and the window must not take that for a move of the
  // user and resize itself again and again.
  bool kept_valid = false;
  int kept_x = 0;
  int kept_y = 0;
  int kept_width = 0;
  int kept_height = 0;
  // The regions of the window that the user may drag the window by. The
  // regions stand in the units of the content of the window, and the header
  // bar of the program tells the window which parts of itself the pointer
  // takes the window with.
  std::vector<DuiDragRegion> drag_regions;
  // The width of the border of the window that the user may resize the
  // window by, in the units of the content of the window. A window without a
  // frame of the system has no border of its own, so the program names the
  // width of the border that resizes it.
  double resize_border = 0;
  // The radius of the corners of the window, in the units of the content of
  // the window. A window that keeps the frame of the system has the corners
  // of the system, so the radius belongs to a window without that frame.
  double corner_radius = 0;
  // The smoothing of the corners of the window, in the units of the content of
  // the window. A window without the frame of the system draws its own corners,
  // and the smoothing says how much of them is a curve of its own: zero is a
  // quarter of a circle, and one is a corner that is made of curves alone.
  double corner_smoothing = 0;
  // Whether the window keeps the frame of the system.
  bool bordered = true;
  // Whether the window draws into a buffer that keeps the alpha of every
  // pixel. The system of the window has to know it when the window is made,
  // so it cannot change later.
  bool transparent = false;
};

struct DuiHost {
  std::vector<std::unique_ptr<DuiWindow>> windows;
  std::string text_storage;
  SDL_ThreadID thread_id = 0;
  DuiLiveResizeCallback live_resize_callback = nullptr;
  void* live_resize_user_data = nullptr;
  bool live_resize_active = false;
  // Whether the windows that are made from now on may draw with the GPU. The
  // environment answers this question when the host is made, and the caller
  // may replace the answer.
  bool gpu_enabled = true;
};

#if defined(__APPLE__)
char* dui_macos_file_dialog(
    SDL_Window* window,
    const char* title_utf8,
    const char* initial_directory_utf8,
    const DuiFileDialogFilter* filters,
    size_t filter_count,
    const char* default_name_utf8,
    bool save,
    std::string* error);
#endif

namespace {

thread_local std::string last_error;
std::unordered_map<std::string, std::vector<uint8_t>> clipboard_formats;

// Whether the program is publishing new clipboard data right now.
//
// SDL calls the cleanup of the earlier data inside SDL_SetClipboardData, and
// the Windows backend asks for the new data right away, inside the same call.
// The cleanup must not throw away the formats that are being published.
bool clipboard_publishing = false;

#if defined(__linux__)
struct GtkOpenDialogResult {
  GMainLoop* loop = nullptr;
  GFile* file = nullptr;
  GError* error = nullptr;
};

void gtk_open_dialog_ready(
    GObject* source_object,
    GAsyncResult* async_result,
    gpointer user_data) {
  auto* result = static_cast<GtkOpenDialogResult*>(user_data);
  result->file = gtk_file_dialog_open_finish(
      GTK_FILE_DIALOG(source_object), async_result, &result->error);
  g_main_loop_quit(result->loop);
}

void gtk_save_dialog_ready(
    GObject* source_object,
    GAsyncResult* async_result,
    gpointer user_data) {
  auto* result = static_cast<GtkOpenDialogResult*>(user_data);
  result->file = gtk_file_dialog_save_finish(
      GTK_FILE_DIALOG(source_object), async_result, &result->error);
  g_main_loop_quit(result->loop);
}
#endif

const void* SDLCALL clipboard_data_callback(
    void*,
    const char* mime_type,
    size_t* size) {
  const auto found = clipboard_formats.find(mime_type);
  if (found == clipboard_formats.end()) {
    *size = 0;
    return nullptr;
  }
  *size = found->second.size();
  return found->second.data();
}

void SDLCALL clipboard_cleanup_callback(void*) {
  // SDL calls this cleanup for the earlier data while the new data is being
  // published; the map already holds the new formats then.
  if (clipboard_publishing) return;
  clipboard_formats.clear();
}

// The payload of a format that the program put on the clipboard, or null
// when the clipboard holds no such format.
//
// The formats of the program are known even when their payload is empty: the
// X11 backend of SDL counts a format with an empty payload as a missing one,
// so the backends cannot tell the two apart on their own.
const std::vector<uint8_t>* clipboard_format(const char* mime_type) {
  if (!mime_type) return nullptr;
  const auto found = clipboard_formats.find(mime_type);
  if (found == clipboard_formats.end()) return nullptr;
  return &found->second;
}

template <typename Write>
bool retry_clipboard_write(Write&& write) {
#if defined(_WIN32)
  constexpr int max_attempts = 12;
#else
  constexpr int max_attempts = 1;
#endif
  for (int attempt = 0; attempt < max_attempts; ++attempt) {
    if (write()) return true;
    if (attempt + 1 < max_attempts) SDL_Delay(25);
  }
  return false;
}

void clear_error() { last_error.clear(); }

void set_error(const char* message) { last_error = message; }

void set_sdl_error() { last_error = SDL_GetError(); }

// SDL owns a single global event queue and a single video subsystem, and it
// is not thread safe. The Dart runtime can run several isolates, each with its
// own host, so every call that touches SDL is serialized with a process wide
// recursive mutex. The mutex is recursive because the live resize event watch
// calls back into Dart, which calls back into the native layer.
std::recursive_mutex& sdl_mutex() {
  static std::recursive_mutex mutex;
  return mutex;
}

class SdlScope {
 public:
  SdlScope() { sdl_mutex().lock(); }
  ~SdlScope() { sdl_mutex().unlock(); }

  SdlScope(const SdlScope&) = delete;
  SdlScope& operator=(const SdlScope&) = delete;
};

// The video subsystem stays initialized for the lifetime of the process.
// Quitting it while another isolate still owns a window would tear the
// subsystem down under it, and initializing it again afterwards is not
// reliable, so the process cleans SDL up when it exits.
bool ensure_sdl_initialized() {
  static bool initialized = false;
  if (initialized) return true;
  if (!SDL_Init(SDL_INIT_VIDEO | SDL_INIT_EVENTS)) {
    set_sdl_error();
    return false;
  }
  initialized = true;
  return true;
}

// Only one host may exist per process: SDL has one global event queue, so two
// hosts in two isolates would steal the events of each other. A window is
// created through the host, so a single host still serves many windows.
int& live_host_count() {
  static int count = 0;
  return count;
}

bool is_html_mime(const char* mime_type) {
  return mime_type && std::strcmp(mime_type, "text/html") == 0;
}

#if defined(_WIN32)
UINT html_clipboard_format() {
  static const UINT format = RegisterClipboardFormatA("HTML Format");
  return format;
}

bool open_clipboard_for_html() {
  return retry_clipboard_write([] { return OpenClipboard(nullptr) != 0; });
}

std::string make_cf_html(const std::vector<uint8_t>& fragment) {
  constexpr char prefix[] = "<html>\r\n<body>\r\n<!--StartFragment-->";
  constexpr char suffix[] = "<!--EndFragment-->\r\n</body>\r\n</html>\r\n";
  constexpr char format[] =
      "Version:0.9\r\n"
      "StartHTML:%010llu\r\n"
      "EndHTML:%010llu\r\n"
      "StartFragment:%010llu\r\n"
      "EndFragment:%010llu\r\n";
  const int header_size =
      std::snprintf(nullptr, 0, format, 0ULL, 0ULL, 0ULL, 0ULL);
  const unsigned long long start_html = static_cast<unsigned>(header_size);
  const unsigned long long start_fragment = start_html + sizeof(prefix) - 1;
  const unsigned long long end_fragment = start_fragment + fragment.size();
  const unsigned long long end_html = end_fragment + sizeof(suffix) - 1;
  char header[256];
  std::snprintf(
      header,
      sizeof(header),
      format,
      start_html,
      end_html,
      start_fragment,
      end_fragment);
  std::string result(header, static_cast<size_t>(header_size));
  result.append(prefix, sizeof(prefix) - 1);
  if (!fragment.empty()) {
    result.append(reinterpret_cast<const char*>(fragment.data()), fragment.size());
  }
  result.append(suffix, sizeof(suffix) - 1);
  return result;
}

bool clear_clipboard_for_html() {
  if (!open_clipboard_for_html()) {
    set_error("Couldn't open clipboard to write HTML data.");
    return false;
  }
  const bool cleared = EmptyClipboard() != 0;
  CloseClipboard();
  if (!cleared) set_error("Couldn't clear clipboard for HTML data.");
  return cleared;
}

bool write_html_clipboard(const std::vector<uint8_t>& fragment) {
  const UINT format = html_clipboard_format();
  const std::string html = make_cf_html(fragment);
  if (!format || !open_clipboard_for_html()) {
    set_error("Couldn't open clipboard to write HTML data.");
    return false;
  }
  HGLOBAL memory = GlobalAlloc(GMEM_MOVEABLE, html.size() + 1);
  if (!memory) {
    CloseClipboard();
    set_error("Couldn't allocate clipboard HTML data.");
    return false;
  }
  void* destination = GlobalLock(memory);
  if (!destination) {
    GlobalFree(memory);
    CloseClipboard();
    set_error("Couldn't lock clipboard HTML data.");
    return false;
  }
  std::memcpy(destination, html.data(), html.size());
  static_cast<char*>(destination)[html.size()] = '\0';
  GlobalUnlock(memory);
  if (!SetClipboardData(format, memory)) {
    GlobalFree(memory);
    CloseClipboard();
    set_error("Couldn't publish clipboard HTML data.");
    return false;
  }
  CloseClipboard();
  return true;
}

bool read_cf_html_offset(
    const std::string& html,
    const char* name,
    size_t* offset) {
  size_t current = html.find(name);
  if (current == std::string::npos) return false;
  current += std::strlen(name);
  while (current < html.size() && html[current] == ' ') ++current;
  if (current == html.size() || html[current] < '0' || html[current] > '9') {
    return false;
  }
  size_t value = 0;
  while (current < html.size() && html[current] >= '0' && html[current] <= '9') {
    const size_t digit = static_cast<size_t>(html[current] - '0');
    if (value > (std::numeric_limits<size_t>::max() - digit) / 10) return false;
    value = value * 10 + digit;
    ++current;
  }
  *offset = value;
  return true;
}

bool read_html_clipboard(std::vector<uint8_t>* fragment) {
  const UINT format = html_clipboard_format();
  if (!format || !open_clipboard_for_html()) {
    set_error("Couldn't open clipboard to read HTML data.");
    return false;
  }
  HGLOBAL memory = static_cast<HGLOBAL>(GetClipboardData(format));
  if (!memory) {
    CloseClipboard();
    set_error("Clipboard HTML data is unavailable.");
    return false;
  }
  const char* source = static_cast<const char*>(GlobalLock(memory));
  if (!source) {
    CloseClipboard();
    set_error("Couldn't lock clipboard HTML data.");
    return false;
  }
  const size_t allocated_size = GlobalSize(memory);
  const void* terminator = std::memchr(source, '\0', allocated_size);
  const size_t size = terminator
                          ? static_cast<const char*>(terminator) - source
                          : allocated_size;
  const std::string html(source, size);
  GlobalUnlock(memory);
  CloseClipboard();

  constexpr char start_marker[] = "<!--StartFragment-->";
  constexpr char end_marker[] = "<!--EndFragment-->";
  const size_t marked_start = html.find(start_marker);
  const size_t marked_end = html.find(end_marker);
  size_t start = 0;
  size_t end = html.size();
  if (marked_start != std::string::npos && marked_end != std::string::npos) {
    start = marked_start + sizeof(start_marker) - 1;
    end = marked_end;
  } else if (!read_cf_html_offset(html, "StartFragment:", &start) ||
             !read_cf_html_offset(html, "EndFragment:", &end)) {
    start = 0;
    end = html.size();
  }
  if (start > end || end > html.size()) {
    set_error("Clipboard HTML fragment offsets are invalid.");
    return false;
  }
  fragment->assign(html.begin() + start, html.begin() + end);
  return true;
}
#endif

bool decode_utf8(
    const std::string& text,
    size_t offset,
    uint32_t* code_point,
    size_t* next) {
  if (offset >= text.size()) return false;
  const auto* bytes = reinterpret_cast<const unsigned char*>(text.data());
  const unsigned char first = bytes[offset];
  size_t length = 0;
  uint32_t value = 0;
  uint32_t minimum = 0;
  if (first < 0x80) {
    length = 1;
    value = first;
  } else if (first >= 0xC2 && first <= 0xDF) {
    length = 2;
    value = first & 0x1F;
    minimum = 0x80;
  } else if (first >= 0xE0 && first <= 0xEF) {
    length = 3;
    value = first & 0x0F;
    minimum = 0x800;
  } else if (first >= 0xF0 && first <= 0xF4) {
    length = 4;
    value = first & 0x07;
    minimum = 0x10000;
  } else {
    return false;
  }
  if (offset + length > text.size()) return false;
  for (size_t index = 1; index < length; ++index) {
    const unsigned char continuation = bytes[offset + index];
    if ((continuation & 0xC0) != 0x80) return false;
    value = (value << 6) | (continuation & 0x3F);
  }
  if (value < minimum || value > 0x10FFFF ||
      (value >= 0xD800 && value <= 0xDFFF)) {
    return false;
  }
  *code_point = value;
  *next = offset + length;
  return true;
}

uint32_t utf8_prefix_utf16_length(const char* text, int32_t byte_count) {
  if (!text || byte_count <= 0) return 0;
  const std::string value(text);
  const size_t limit = std::min(value.size(), static_cast<size_t>(byte_count));
  size_t current = 0;
  uint32_t result = 0;
  while (current < limit) {
    uint32_t code_point = 0;
    size_t next = 0;
    if (!decode_utf8(value, current, &code_point, &next) || next > limit) break;
    result += code_point > 0xFFFF ? 2 : 1;
    current = next;
  }
  return result;
}

// Length of the whole string in UTF-16 code units, the unit used by the
// SkParagraph paint and editing APIs.
uint32_t utf16_length_of(const std::string& text) {
  size_t current = 0;
  uint64_t result = 0;
  while (current < text.size()) {
    uint32_t code_point = 0;
    size_t next = 0;
    if (!decode_utf8(text, current, &code_point, &next)) return 0;
    result += code_point > 0xFFFF ? 2 : 1;
    current = next;
  }
  return static_cast<uint32_t>(result);
}

bool utf16_to_utf8_offset(
    const DuiTextLayout& layout,
    uint32_t requested,
    size_t* byte_offset) {
  if (requested > layout.utf16_length) return false;
  size_t current = 0;
  uint32_t utf16_offset = 0;
  while (current < layout.text.size()) {
    if (utf16_offset == requested) {
      *byte_offset = current;
      return true;
    }
    uint32_t code_point = 0;
    size_t next = 0;
    if (!decode_utf8(layout.text, current, &code_point, &next)) return false;
    const uint32_t units = code_point > 0xFFFF ? 2 : 1;
    if (units == 2 && requested == utf16_offset + 1) return false;
    utf16_offset += units;
    current = next;
  }
  if (utf16_offset != requested) return false;
  *byte_offset = current;
  return true;
}

sk_sp<SkFontMgr> create_font_manager() {
#if defined(_WIN32)
  return SkFontMgr_New_DirectWrite();
#elif defined(__APPLE__)
  return SkFontMgr_New_CoreText(nullptr);
#else
  return SkFontMgr_New_FontConfig(nullptr, SkFontScanner_Make_FreeType());
#endif
}

// The font manager, the unicode implementation and the font collection are
// shared between all text operations. Creating them per call is expensive on
// Windows, and the legacy text drawing path runs on every rendered frame.
sk_sp<SkFontMgr> shared_font_manager() {
  static const sk_sp<SkFontMgr> manager = create_font_manager();
  return manager;
}

sk_sp<SkUnicode> shared_unicode() {
  static const sk_sp<SkUnicode> unicode = SkUnicodes::ICU::Make();
  return unicode;
}

sk_sp<skia::textlayout::FontCollection> shared_font_collection() {
  static const sk_sp<skia::textlayout::FontCollection> collection = [] {
    auto fonts = sk_make_sp<skia::textlayout::FontCollection>();
    fonts->setDefaultFontManager(shared_font_manager());
    return fonts;
  }();
  return collection;
}

// The style of a span: the style of the text with the look of the span added
// to it.
skia::textlayout::TextStyle span_style(
    const skia::textlayout::TextStyle& base,
    const TextSpanStyle& span) {
  skia::textlayout::TextStyle style = base;
  if (span.flags & DUI_TEXT_SPAN_HAS_COLOR) {
    style.setColor(static_cast<SkColor>(span.rgba));
  }
  const bool bold = (span.flags & DUI_TEXT_SPAN_BOLD) != 0;
  const bool italic = (span.flags & DUI_TEXT_SPAN_ITALIC) != 0;
  if (bold && italic) {
    style.setFontStyle(SkFontStyle::BoldItalic());
  } else if (bold) {
    style.setFontStyle(SkFontStyle::Bold());
  } else if (italic) {
    style.setFontStyle(SkFontStyle::Italic());
  }
  // The decorations are a mask, so the underline and the line through the
  // text may stand together.
  int decoration = skia::textlayout::TextDecoration::kNoDecoration;
  if (span.flags & DUI_TEXT_SPAN_UNDERLINE) {
    decoration |= skia::textlayout::TextDecoration::kUnderline;
  }
  if (span.flags & DUI_TEXT_SPAN_STRIKETHROUGH) {
    decoration |= skia::textlayout::TextDecoration::kLineThrough;
  }
  if (decoration != skia::textlayout::TextDecoration::kNoDecoration) {
    style.setDecoration(
        static_cast<skia::textlayout::TextDecoration>(decoration));
  }
  return style;
}

// Adds a part of the text to the builder.
//
// Every span of the text is added with the look of its own, and the parts of
// the text without a span are added with the look of the text itself. The
// part of the text is the piece between two places that hold an object.
void add_part(
    skia::textlayout::ParagraphBuilder* builder,
    const char* text,
    size_t from,
    size_t to,
    const std::vector<TextSpanStyle>& spans,
    const skia::textlayout::TextStyle& base_style) {
  size_t cursor = from;
  for (const auto& span : spans) {
    if (span.end <= from) continue;
    if (span.start >= to) break;
    if (span.start > cursor) {
      builder->addText(text + cursor, span.start - cursor);
    }
    const size_t start = std::max(span.start, from);
    const size_t end = std::min(span.end, to);
    if (end > start) {
      builder->pushStyle(span_style(base_style, span));
      builder->addText(text + start, end - start);
      builder->pop();
    }
    if (end > cursor) cursor = end;
  }
  if (cursor < to) {
    builder->addText(text + cursor, to - cursor);
  }
}

// Adds the text to the builder.
//
// The places that hold an object are not added as letters: the builder takes
// a box of the size of the object in their place, and the box stands where
// the letters of the object stood.
void add_text(
    skia::textlayout::ParagraphBuilder* builder,
    const char* text,
    size_t text_length,
    const std::vector<TextSpanStyle>& spans,
    const std::vector<TextPlaceholderStyle>& placeholders,
    const skia::textlayout::TextStyle& base_style) {
  size_t cursor = 0;
  for (const auto& placeholder : placeholders) {
    if (placeholder.start >= text_length) break;
    if (placeholder.start < cursor) continue;
    add_part(builder, text, cursor, placeholder.start, spans, base_style);
    builder->addPlaceholder(skia::textlayout::PlaceholderStyle(
        placeholder.width,
        placeholder.height,
        skia::textlayout::PlaceholderAlignment::kBaseline,
        skia::textlayout::TextBaseline::kAlphabetic,
        0));
    cursor = std::min(placeholder.end, text_length);
  }
  add_part(builder, text, cursor, text_length, spans, base_style);
}

// Builds a shaped SkParagraph. The paragraph is laid out with [max_width] in
// physical pixels; [font_size] is expected in physical pixels as well. The
// direction is 0 for left to right and 1 for right to left: it decides the
// order of the runs inside a line and the side the text starts from. The
// weight of the font is from 1 to 1000, and a font that has no face of the
// weight takes the closest one it has.
std::unique_ptr<skia::textlayout::Paragraph> create_paragraph(
    const char* text,
    size_t text_length,
    const char* font_family,
    size_t font_family_length,
    SkScalar font_size,
    int32_t alignment,
    int32_t direction,
    SkScalar max_width,
    SkColor color,
    const std::vector<TextSpanStyle>* spans = nullptr,
    const std::vector<TextPlaceholderStyle>* placeholders = nullptr,
    int32_t font_weight = 400) {
  auto unicode = shared_unicode();
  auto fonts = shared_font_collection();
  if (!unicode || !fonts->getFallbackManager()) return nullptr;

  skia::textlayout::TextStyle text_style;
  text_style.setFontSize(font_size);
  text_style.setFontStyle(SkFontStyle(
      font_weight,
      SkFontStyle::kNormal_Width,
      SkFontStyle::kUpright_Slant));
  // The color of the text belongs to the style of the paragraph: the blob of a
  // paragraph keeps the color it was built with, so the color cannot change
  // while the paragraph lives.
  text_style.setColor(color);
  if (font_family_length != 0) {
    text_style.setFontFamilies(
        {SkString(font_family, font_family_length)});
  }
  skia::textlayout::ParagraphStyle paragraph_style;
  paragraph_style.setTextStyle(text_style);
  switch (alignment) {
    case 1:
      paragraph_style.setTextAlign(skia::textlayout::TextAlign::kCenter);
      break;
    case 2:
      paragraph_style.setTextAlign(skia::textlayout::TextAlign::kRight);
      break;
    default:
      paragraph_style.setTextAlign(skia::textlayout::TextAlign::kLeft);
      break;
  }
  paragraph_style.setTextDirection(
      direction == 1 ? skia::textlayout::TextDirection::kRtl
                     : skia::textlayout::TextDirection::kLtr);

  auto builder = skia::textlayout::ParagraphBuilder::make(
      paragraph_style,
      fonts,
      unicode);
  if (!builder) return nullptr;
  const bool has_objects =
      placeholders != nullptr && !placeholders->empty();
  if (spans == nullptr || spans->empty()) {
    if (!has_objects) {
      builder->addText(text, text_length);
    } else {
      add_text(builder.get(), text, text_length, {}, *placeholders, text_style);
    }
  } else {
    add_text(
        builder.get(),
        text,
        text_length,
        *spans,
        has_objects ? *placeholders
                    : std::vector<TextPlaceholderStyle>(),
        text_style);
  }
  auto paragraph = builder->Build();
  if (!paragraph) return nullptr;
  // The paragraph is laid out with a hair more room than it gets. The width
  // of a line and the width of the box are the same number, so a text that is
  // exactly as wide as its box would push its last word onto the next line.
  paragraph->layout(max_width + 1.0f);
  return paragraph;
}

// The character that stands for the cut part of the text.
constexpr const char* kEllipsis = "\xE2\x80\xA6";

// The number of the bytes of the character that stands for the cut part of
// the text.
constexpr size_t kEllipsisLength = 3;

// The width of a paragraph without a limit: the text of such a paragraph takes
// as much room as it needs and stands on one line.
constexpr SkScalar kUnlimitedWidth = 1.0e6f;

// The ways a text can be cut: the ellipsis stands at the start of the text, in
// its middle or at its end.
enum DuiEllipsize {
  kEllipsizeNone = 0,
  kEllipsizeStart = 1,
  kEllipsizeMiddle = 2,
  kEllipsizeEnd = 3,
};

// The width of the part of the text between two offsets.
//
// The width is the width of the boxes of the glyphs of the part, so it is the
// same in both directions of the text.
SkScalar range_width(skia::textlayout::Paragraph* paragraph,
                     unsigned start,
                     unsigned end) {
  const auto boxes = paragraph->getRectsForRange(
      start,
      end,
      skia::textlayout::RectHeightStyle::kTight,
      skia::textlayout::RectWidthStyle::kTight);
  SkScalar width = 0;
  for (const auto& box : boxes) {
    width += box.rect.width();
  }
  return width;
}

// The offsets of the clusters of the text.
//
// The text may be cut only between the clusters, so a cut never breaks a
// letter or a symbol.
std::vector<size_t> cluster_offsets(skia::textlayout::Paragraph* paragraph) {
  std::vector<size_t> offsets;
  paragraph->visit(
      [&offsets](int, const skia::textlayout::Paragraph::VisitorInfo* info) {
        if (!info) return;
        for (int index = 0; index < info->count; index++) {
          offsets.push_back(info->utf8Starts[index]);
        }
        offsets.push_back(info->utf8Starts[info->count]);
      });
  std::sort(offsets.begin(), offsets.end());
  offsets.erase(std::unique(offsets.begin(), offsets.end()), offsets.end());
  return offsets;
}

// The offset of the cut of the head of the text.
//
// The cut is the last offset whose head of the text fits into the room, so the
// head that stays is as long as it may be.
size_t cut_head(skia::textlayout::Paragraph* paragraph,
                const std::vector<size_t>& offsets,
                SkScalar room) {
  size_t best = 0;
  size_t low = 0;
  size_t high = offsets.size();
  while (low < high) {
    const size_t middle = (low + high) / 2;
    const SkScalar width =
        range_width(paragraph, 0, static_cast<unsigned>(offsets[middle]));
    if (width <= room) {
      best = offsets[middle];
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return best;
}

// The offset of the cut of the tail of the text.
//
// The cut is the first offset whose tail of the text fits into the room, so the
// tail that stays is as long as it may be. The tail starts behind the given
// offset, so the tail and the head of the text never take the same part of
// the text twice.
size_t cut_tail(skia::textlayout::Paragraph* paragraph,
                const std::vector<size_t>& offsets,
                size_t length,
                SkScalar room,
                size_t from) {
  size_t low = 0;
  while (low < offsets.size() && offsets[low] < from) ++low;
  size_t best = length;
  size_t high = offsets.size();
  while (low < high) {
    const size_t middle = (low + high) / 2;
    const SkScalar width = range_width(
        paragraph,
        static_cast<unsigned>(offsets[middle]),
        static_cast<unsigned>(length));
    if (width <= room) {
      best = offsets[middle];
      high = middle;
    } else {
      low = middle + 1;
    }
  }
  return best;
}

// One piece of the text after the cut: a part of the text before the cut, or
// the ellipsis that stands in place of the part the text lost.
struct CutPiece {
  bool ellipsis = false;
  size_t start = 0;
  size_t end = 0;
};

// The text after the cut, with the pieces it is made of.
struct CutText {
  std::string text;
  std::vector<CutPiece> pieces;
};

// Cuts the text so it fits the width, and puts the ellipsis in place of the
// part it lost.
//
// The probe measures the text without a width limit, so the text of the probe
// stands on one line and its clusters are the places where the text may be
// cut.
CutText cut_text(skia::textlayout::Paragraph* probe,
                 const std::string& text,
                 int32_t ellipsize,
                 SkScalar max_width,
                 SkScalar ellipsis_width) {
  const auto length = static_cast<size_t>(text.size());
  const auto offsets = cluster_offsets(probe);
  CutText cut;
  // A text that fits the room stays as it is: the ellipsis stands for the
  // part that is lost, and nothing is lost here.
  if (offsets.empty() || probe->getLongestLine() <= max_width) {
    cut.pieces.push_back({false, 0, length});
    cut.text = text;
    return cut;
  }
  // The ellipsis takes a part of the room of the text.
  const SkScalar room = max_width - ellipsis_width;
  if (room <= 0) {
    cut.pieces.push_back({true, 0, 0});
    cut.text = kEllipsis;
    return cut;
  }
  switch (ellipsize) {
    case kEllipsizeEnd: {
      // The head of the text stays.
      const size_t cut_at = cut_head(probe, offsets, room);
      cut.pieces.push_back({false, 0, cut_at});
      cut.pieces.push_back({true, 0, 0});
      break;
    }
    case kEllipsizeStart: {
      // The tail of the text stays.
      const size_t cut_at = cut_tail(probe, offsets, length, room, 0);
      cut.pieces.push_back({true, 0, 0});
      cut.pieces.push_back({false, cut_at, length});
      break;
    }
    case kEllipsizeMiddle: {
      // The head and the tail of the text stay, and the tail starts behind the
      // head, so the part of the text between them is lost only once.
      const size_t head = cut_head(probe, offsets, room / 2);
      const SkScalar rest =
          room - range_width(probe, 0, static_cast<unsigned>(head));
      const size_t tail = cut_tail(probe, offsets, length, rest, head);
      cut.pieces.push_back({false, 0, head});
      cut.pieces.push_back({true, 0, 0});
      cut.pieces.push_back({false, tail, length});
      break;
    }
    default:
      cut.pieces.push_back({false, 0, length});
      break;
  }
  // The text of the cut is the text of its pieces.
  for (const auto& piece : cut.pieces) {
    if (piece.ellipsis) {
      cut.text += kEllipsis;
    } else {
      cut.text += text.substr(piece.start, piece.end - piece.start);
    }
  }
  return cut;
}

// The spans of the text after the cut.
//
// Every span is cut where the text is cut, so a span that lost a part of its
// text keeps the part that stayed. The index of a span stays the index it had
// in the list of the caller, so the caller knows the span of the text that
// stands under the pointer.
std::vector<TextSpanStyle> cut_spans(
    const std::vector<TextSpanStyle>& spans,
    const std::vector<CutPiece>& pieces) {
  std::vector<TextSpanStyle> cut;
  size_t cursor = 0;
  for (const auto& piece : pieces) {
    if (piece.ellipsis) {
      cursor += kEllipsisLength;
      continue;
    }
    const size_t part_start = cursor;
    cursor += piece.end - piece.start;
    for (const auto& span : spans) {
      const size_t start = std::max(span.start, piece.start);
      const size_t end = std::min(span.end, piece.end);
      if (start >= end) continue;
      TextSpanStyle part = span;
      part.start = part_start + (start - piece.start);
      part.end = part_start + (end - piece.start);
      cut.push_back(part);
    }
  }
  return cut;
}

// The places of the text after the cut.
//
// A place that lost its text to the cut is gone, and a place that kept a part
// of its text moves with the text that stayed.
std::vector<TextPlaceholderStyle> cut_placeholders(
    const std::vector<TextPlaceholderStyle>& placeholders,
    const std::vector<CutPiece>& pieces) {
  std::vector<TextPlaceholderStyle> cut;
  size_t cursor = 0;
  for (const auto& piece : pieces) {
    if (piece.ellipsis) {
      cursor += kEllipsisLength;
      continue;
    }
    const size_t part_start = cursor;
    cursor += piece.end - piece.start;
    for (const auto& placeholder : placeholders) {
      const size_t start = std::max(placeholder.start, piece.start);
      const size_t end = std::min(placeholder.end, piece.end);
      if (start >= end) continue;
      TextPlaceholderStyle part = placeholder;
      part.start = part_start + (start - piece.start);
      part.end = part_start + (end - piece.start);
      cut.push_back(part);
    }
  }
  return cut;
}

// Cuts the text of the layout so it fits the width.
//
// The text is cut at its first line break and then shortened, so the text of
// the layout is one line. The cut text takes the ellipsis in place of the part
// it lost.
CutText cut_layout_text(
    DuiTextLayout* layout,
    int32_t ellipsize,
    const std::vector<TextSpanStyle>& spans,
    const std::vector<TextPlaceholderStyle>& placeholders) {
  const std::string& original = layout->text;
  const auto newline = original.find('\n');
  const size_t head_end =
      newline == std::string::npos ? original.size() : newline;
  const std::string text = original.substr(0, head_end);
  // The probe measures the clusters of the text without a width limit.
  auto probe = create_paragraph(
      text.data(),
      text.size(),
      layout->font_family.data(),
      layout->font_family.size(),
      layout->font_size,
      layout->alignment,
      layout->direction,
      kUnlimitedWidth,
      kDefaultTextColor,
      &spans,
      &placeholders,
      layout->font_weight);
  if (!probe) return CutText();
  // The ellipsis takes a part of the room of the text.
  auto ellipsis = create_paragraph(
      kEllipsis,
      kEllipsisLength,
      layout->font_family.data(),
      layout->font_family.size(),
      layout->font_size,
      layout->alignment,
      layout->direction,
      kUnlimitedWidth,
      kDefaultTextColor,
      nullptr,
      nullptr,
      layout->font_weight);
  const SkScalar ellipsis_width = ellipsis ? ellipsis->getLongestLine() : 0;
  return cut_text(
      probe.get(), text, ellipsize, layout->max_width, ellipsis_width);
}

// Builds the paragraph of a layout again with another color.
//
// The blob of a paragraph keeps the color it was built with, and the paragraph
// paints that blob again and again, so a text that changes its color needs a
// new paragraph. The options of the paragraph stay the same, so the metrics of
// the text stay the same too.
bool rebuild_paragraph(DuiTextLayout* layout, uint32_t rgba) {
  auto paragraph = create_paragraph(
      layout->text.data(),
      layout->text.size(),
      layout->font_family.data(),
      layout->font_family.size(),
      layout->font_size,
      layout->alignment,
      layout->direction,
      layout->max_width,
      static_cast<SkColor>(rgba),
      &layout->spans,
      &layout->placeholders,
      layout->font_weight);
  if (!paragraph) {
    return false;
  }
  layout->paragraph = std::move(paragraph);
  layout->color = rgba;
  layout->mask_parts.clear();
  layout->masks_ready = false;
  layout->masks_refused = false;
  return true;
}

void write_rect(DuiRect* output, const SkRect& input, double scale) {
  std::memset(output, 0, sizeof(*output));
  output->struct_size = sizeof(*output);
  output->left = input.left() / scale;
  output->top = input.top() / scale;
  output->width = input.width() / scale;
  output->height = input.height() / scale;
}

// The ratio of the pixels of a window to the units of the system.
//
// The density that SDL tells blends the densities of the displays that a
// window covers, and a window that stands on two displays would get a size
// that belongs to neither of them. The ratio of the sizes that the window has
// now is the density that the window really has, and the scale of the content
// of the window follows it.
double window_pixel_density(SDL_Window* window) {
  if (window == nullptr) return 1.0;
  int width = 0;
  int height = 0;
  int pixel_width = 0;
  int pixel_height = 0;
  if (SDL_GetWindowSize(window, &width, &height) &&
      SDL_GetWindowSizeInPixels(window, &pixel_width, &pixel_height) &&
      width > 0 && height > 0 && pixel_width > 0 && pixel_height > 0) {
    return static_cast<double>(pixel_width) / width;
  }
  const float value = SDL_GetWindowPixelDensity(window);
  return value > 0 ? value : 1.0;
}

// The scale of the display the window stands on.
double window_display_scale(SDL_Window* window) {
  if (window == nullptr) return 1.0;
  const SDL_DisplayID display = SDL_GetDisplayForWindow(window);
  const float value = display != 0 ? SDL_GetDisplayContentScale(display) : 0.0f;
  return value > 0 ? value : 1.0;
}

// The scale of the content of a window: how many pixels of the screen one
// logical pixel of the content occupies.
//
// The systems tell the scale of a window in two ways, and each of them is
// right on its own systems. A compositor that scales an output in steps
// (Wayland at 150 % or 200 %) keeps the scale of the output at one and gives
// the program a buffer of twice the size instead, so the density of the
// pixels of the window is the scale that the window really draws with.
// Windows leaves the buffer of a window alone whatever the scale of the
// display is: the units of a window are its pixels, the density stays one,
// and the scale of the display tells how large the content has to be.
//
// The scale of the content is the larger of the two, so the content of a
// window is as large as the system asks on both kinds of systems.
double window_content_scale(SDL_Window* window) {
  if (window == nullptr) return 1.0;
  const double density = window_pixel_density(window);
  const double display_scale = window_display_scale(window);
  const double scale = density > display_scale ? density : display_scale;
  return scale > 0 ? scale : 1.0;
}

// The size of the content of a window from the size of the window of the
// system, and back. The units of the system and the logical pixels of the
// content differ when the system scales the buffer of the window itself.
double window_units_to_content(SDL_Window* window, double value) {
  return value * window_pixel_density(window) / window_content_scale(window);
}

double content_to_window_units(SDL_Window* window, double value) {
  return value * window_content_scale(window) / window_pixel_density(window);
}

// The window of the host that holds the window of the system.
DuiWindow* find_window(DuiHost* host, SDL_Window* window) {
  for (const auto& item : host->windows) {
    if (item->window == window) return item.get();
  }
  return nullptr;
}

// The hit test of the window of the system.
//
// The window asks the system about every point of the pointer that stands
// over it, and the answer tells the system what to do with the point: move
// the window, resize it or leave it alone. The regions of the drag and the
// border of the resize stand in the units of the content of the window, and
// the point of the system comes in the pixels of the window.
SDL_HitTestResult SDLCALL window_hit_test(
    SDL_Window* win,
    const SDL_Point* area,
    void* data) {
  (void)win;
  auto* window = static_cast<DuiWindow*>(data);
  if (!window || !window->window || !area) return SDL_HITTEST_NORMAL;

  const double unit = content_to_window_units(window->window, 1.0);
  if (unit <= 0) return SDL_HITTEST_NORMAL;
  const double x = area->x / unit;
  const double y = area->y / unit;

  // The border of the resize lies at the edge of the window and comes first:
  // the edge of the window resizes it even where the strip of the header bar
  // stands.
  const double border = window->resize_border;
  if (border > 0) {
    const double width = window->content_width;
    const double height = window->content_height;
    const bool left = x < border;
    const bool right = x > width - border;
    const bool top = y < border;
    const bool bottom = y > height - border;
    if (top && left) return SDL_HITTEST_RESIZE_TOPLEFT;
    if (top && right) return SDL_HITTEST_RESIZE_TOPRIGHT;
    if (bottom && left) return SDL_HITTEST_RESIZE_BOTTOMLEFT;
    if (bottom && right) return SDL_HITTEST_RESIZE_BOTTOMRIGHT;
    if (top) return SDL_HITTEST_RESIZE_TOP;
    if (bottom) return SDL_HITTEST_RESIZE_BOTTOM;
    if (left) return SDL_HITTEST_RESIZE_LEFT;
    if (right) return SDL_HITTEST_RESIZE_RIGHT;
  }

  // The regions of the drag move the window, so the pointer takes the window
  // with it.
  for (const auto& region : window->drag_regions) {
    if (x < region.x || x > region.x + region.width) continue;
    if (y < region.y || y > region.y + region.height) continue;
    return SDL_HITTEST_DRAGGABLE;
  }
  return SDL_HITTEST_NORMAL;
}

bool SDLCALL live_resize_event_watch(void* user_data, SDL_Event* event) {
  auto* host = static_cast<DuiHost*>(user_data);
  if (!host || !event || !host->live_resize_callback ||
      host->live_resize_active ||
      SDL_GetCurrentThreadID() != host->thread_id) {
    return true;
  }

  const bool resized = event->type == SDL_EVENT_WINDOW_RESIZED;
  const bool pixel_size_changed =
      event->type == SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED;
  const bool live_expose = event->type == SDL_EVENT_WINDOW_EXPOSED &&
                           event->window.data1 == 1;
  if (!resized && !pixel_size_changed && !live_expose) return true;

  auto* window = SDL_GetWindowFromID(event->window.windowID);
  if (!window) return true;
  int width = event->window.data1;
  int height = event->window.data2;
  if ((pixel_size_changed || live_expose) &&
      !SDL_GetWindowSize(window, &width, &height)) {
    return true;
  }
  if (width <= 0 || height <= 0) return true;

  const double content_width = window_units_to_content(window, width);
  const double content_height = window_units_to_content(window, height);
  int pixel_width = 0;
  int pixel_height = 0;
  SDL_GetWindowSizeInPixels(window, &pixel_width, &pixel_height);

  auto* owner = find_window(host, window);
  if (owner != nullptr) {
    // A resize of the window comes as two events of the system: the size of
    // the window and the size of its pixels. The second event tells the size
    // that the first event told before, so the window is painted once and not
    // twice. An expose of the window is always painted, because the system
    // may have taken the pixels of the window away.
    const bool same_size =
        std::abs(owner->live_resize_content_width - content_width) < 0.01 &&
        std::abs(owner->live_resize_content_height - content_height) < 0.01 &&
        owner->live_resize_pixel_width == pixel_width &&
        owner->live_resize_pixel_height == pixel_height;
    if (same_size && !live_expose) return true;
    owner->live_resize_content_width = content_width;
    owner->live_resize_content_height = content_height;
    owner->live_resize_pixel_width = pixel_width;
    owner->live_resize_pixel_height = pixel_height;
  }

  host->live_resize_active = true;
  host->live_resize_callback(
      host->live_resize_user_data,
      event->window.windowID,
      content_width,
      content_height);
  host->live_resize_active = false;
  return true;
}

bool ensure_surface(DuiWindow* window);

// Takes the window back to the raster path.
//
// The window goes back when the GPU cannot draw it any more: the device was
// lost, or the swapchain of the window cannot be made. The drawings that live
// on the GPU go away with the state of the GPU, so a frame draws them again.
bool fallback_to_raster(DuiWindow* window) {
  window->surface.reset();
  window->shape_cache.clear();
  window->shape_cache_order.clear();
  window->shape_cache_pixels = 0;
  window->shadow_surface.reset();
  window->gpu.reset();
  if (window->renderer == nullptr) {
    window->renderer = SDL_CreateRenderer(window->window, nullptr);
    if (!window->renderer) {
      set_sdl_error();
      return false;
    }
    if (!SDL_SetRenderVSync(window->renderer, 1)) {
      set_sdl_error();
      return false;
    }
  }
  // The size of the surface is unknown again, so the raster surface is made
  // for the size the window has now.
  window->pixel_width = 0;
  window->pixel_height = 0;
  return ensure_surface(window);
}

// Drops the drawings of a window that may live on the GPU.
//
// The surface of the window, the cached drawings of the shapes and the surface
// of the shadows go away before the state of the GPU does, because they cannot
// outlive the context they were made with.
void drop_gpu_drawings(DuiWindow* window) {
  window->surface.reset();
  window->shape_cache.clear();
  window->shape_cache_order.clear();
  window->shape_cache_pixels = 0;
  window->shadow_surface.reset();
  window->frame_active = false;
  window->pixel_width = 0;
  window->pixel_height = 0;
  window->damage_full = true;
}

// Brings the windows of the host back to the GPU after the device was lost.
//
// The device is shared by every window of the process, so the windows lose it
// together: every window drops what it holds on the lost device, the device is
// thrown away, and every window binds to the new one. A window that cannot
// bind goes back to the raster path. The pixels of every window are gone, so
// the next frame paints the whole window.
bool recover_gpu(DuiHost* host) {
  for (auto& window : host->windows) {
    if (!window->gpu) continue;
    drop_gpu_drawings(window.get());
    window->gpu->release_lost();
  }
  std::string reason;
  if (!dui_gpu::drop_lost_device(&reason)) {
    std::fprintf(stderr, "duix gpu: %s\n", reason.c_str());
  }
  bool recovered = true;
  for (auto& window : host->windows) {
    if (!window->gpu) continue;
    int width = 0;
    int height = 0;
    if (SDL_GetWindowSizeInPixels(window->window, &width, &height) &&
        width > 0 && height > 0 &&
        window->gpu->revive(width, height, &reason)) {
      continue;
    }
    std::fprintf(
        stderr,
        "duix gpu: %s The window goes back to the raster path.\n",
        reason.c_str());
    fallback_to_raster(window.get());
    recovered = false;
  }
  if (recovered) {
    std::fprintf(
        stderr, "duix gpu: the windows came back to the GPU.\n");
  }
  return recovered;
}

// Brings the size of the pixels of the window to the scale of the display
// it stands on now, so the content of the window keeps the size it had.
//
// A window that keeps its pixels on a display with a smaller scale shows
// twice the content on every side and looks twice as large. The window of the
// system is resized instead, so the window looks the same on both displays
// and only the size of its pixels changes. A window that covers its display
// keeps the size of the display.
void keep_content_size(DuiWindow* window) {
  if (window->content_width <= 0 || window->content_height <= 0) return;
  if (SDL_GetWindowFlags(window->window) & SDL_WINDOW_FULLSCREEN) return;
  const int wanted_width = static_cast<int>(
      std::lround(content_to_window_units(window->window, window->content_width)));
  const int wanted_height = static_cast<int>(
      std::lround(content_to_window_units(window->window, window->content_height)));
  int current_width = 0;
  int current_height = 0;
  if (!SDL_GetWindowSize(window->window, &current_width, &current_height)) {
    return;
  }
  if (wanted_width == current_width && wanted_height == current_height) return;
  if (wanted_width <= 0 || wanted_height <= 0) return;
  SDL_SetWindowSize(window->window, wanted_width, wanted_height);
  int x = 0;
  int y = 0;
  int width = 0;
  int height = 0;
  window->kept_valid = SDL_GetWindowPosition(window->window, &x, &y) &&
                       SDL_GetWindowSize(window->window, &width, &height);
  window->kept_x = x;
  window->kept_y = y;
  window->kept_width = width;
  window->kept_height = height;
}

// Whether the window still stands where it stood right after it kept the size
// of its content, so a scale that changed since then comes from that resize.
bool kept_by_us(const DuiWindow* window) {
  if (!window->kept_valid) return false;
  int x = 0;
  int y = 0;
  int width = 0;
  int height = 0;
  if (!SDL_GetWindowPosition(window->window, &x, &y) ||
      !SDL_GetWindowSize(window->window, &width, &height)) {
    return false;
  }
  return x == window->kept_x && y == window->kept_y &&
         width == window->kept_width && height == window->kept_height;
}

bool ensure_surface(DuiWindow* window) {
  int width = 0;
  int height = 0;
  if (!SDL_GetWindowSizeInPixels(window->window, &width, &height)) {
    set_sdl_error();
    return false;
  }
  if (width <= 0 || height <= 0) {
    set_error("The window has an empty pixel surface.");
    return false;
  }

  if (window->content_width > 0 && window->content_height > 0 &&
      window_content_scale(window->window) != window->content_scale) {
    // The scale of the window changed since the last frame, so the window of
    // the system takes the size that keeps the content of the window as it
    // was.
    //
    // The event of a changed display may come before or after the window
    // tells the new scale, so the window reads the scale itself instead of
    // waiting for the event.
    //
    // A window whose size changed since the last frame keeps the size it
    // has: the user stretched the window, or the window itself was resized a
    // moment ago, and the window must not take that size away. A window that
    // is larger than a display may also come to another display by its own
    // resize alone, and two resizes that follow each other would make the
    // window grow and shrink for as long as the user drags it.
    const bool resized_by_system =
        width != window->pixel_width || height != window->pixel_height;
    if (!resized_by_system && !kept_by_us(window)) {
      keep_content_size(window);
      window->surface_stale = true;
      if (!SDL_GetWindowSizeInPixels(window->window, &width, &height)) {
        set_sdl_error();
        return false;
      }
      if (width <= 0 || height <= 0) {
        set_error("The window has an empty pixel surface.");
        return false;
      }
    }
  }
  // The system may have taken the pixels of the window away, or the window
  // may stand on another display, so the next frame paints the whole window.
  // The pixels themselves are still in the surface of the window, so the
  // surface is made again only when the size of the pixels changes or when
  // the system lost the surface of the GPU.
  window->surface_stale = false;
  if (window->gpu) {
    if (window->gpu->lost()) {
      // The device of the GPU is gone, and it is shared by the windows of the
      // host, so the windows come back to the GPU together. A window that
      // cannot come back draws with the raster path from now on.
      recover_gpu(window->host);
      return ensure_surface(window);
    }
    if (window->gpu->surface_lost()) {
      // The system lost the surface of the window, which may happen while the
      // window moves to another display. The drawings that live on the GPU go
      // away with the old surface, and the window makes the surface again for
      // the display it stands on now.
      drop_gpu_drawings(window);
      std::string reason;
      if (!window->gpu->rebuild_surface(width, height, &reason) ||
          !window->gpu->surface()) {
        std::fprintf(
            stderr,
            "duix gpu: %s The window goes back to the raster path.\n",
            reason.c_str());
        return fallback_to_raster(window);
      }
      window->surface = window->gpu->surface();
      window->pixel_width = width;
      window->pixel_height = height;
      window->damage_full = true;
      return true;
    }
    if (window->surface && window->surface == window->gpu->surface() &&
        window->pixel_width == width && window->pixel_height == height) {
      // The pixels of the window are still in the surface of the GPU, but the
      // system may have taken what it showed away, so the next frame sends the
      // surface to the screen again. The surface keeps the pixels of the parts
      // of the window that the frame did not paint, and the whole surface
      // goes to the screen in every frame, so the frame paints only the
      // region that changed.
      return true;
    }
    window->frame_active = false;
    window->surface.reset();
    std::string reason;
    if (!window->gpu->resize(width, height, &reason) ||
        !window->gpu->surface()) {
      // The GPU cannot draw this window any more, so the window goes back to
      // the raster path.
      return fallback_to_raster(window);
    }
    window->surface = window->gpu->surface();
    window->pixel_width = width;
    window->pixel_height = height;
    // The surface is new, so the window holds no pixels of an earlier frame.
    window->damage_full = true;
    return true;
  }
  if (window->surface && window->pixel_width == width &&
      window->pixel_height == height) {
    // The pixels of the window are still in the surface, but the system may
    // have taken what it showed away, so the next frame sends the texture to
    // the screen again. The texture keeps the pixels of the parts of the
    // window that the frame did not paint, so the frame paints only the
    // region that changed.
    return true;
  }

  window->frame_active = false;
  window->surface.reset();
  if (window->texture) {
    SDL_DestroyTexture(window->texture);
    window->texture = nullptr;
  }

  // The pixels of the window are red, green, blue and alpha. Skia rasterizes
  // into RGBA about twice as fast as into BGRA, and SDL_PIXELFORMAT_RGBA32 is
  // the format of an array of RGBA bytes on every platform.
  window->texture = SDL_CreateTexture(
      window->renderer,
      SDL_PIXELFORMAT_RGBA32,
      SDL_TEXTUREACCESS_STREAMING,
      width,
      height);
  if (!window->texture) {
    set_sdl_error();
    return false;
  }
  if (window->transparent) {
    // The pixels of the window keep their alpha, so the corners of the window
    // can be clear. The texture goes to the screen as it is, without a blend,
    // or the alpha of the pixels would be mixed with the color of the screen.
    SDL_SetTextureBlendMode(window->texture, SDL_BLENDMODE_NONE);
  }

  const auto info = SkImageInfo::Make(
      width,
      height,
      kRGBA_8888_SkColorType,
      kPremul_SkAlphaType);
  window->surface = SkSurfaces::Raster(
      info,
      static_cast<size_t>(width) * 4,
      nullptr);
  if (!window->surface) {
    set_error("Skia could not allocate a raster surface.");
    return false;
  }

  window->pixel_width = width;
  window->pixel_height = height;
  // The surface is new, so the window holds no pixels of an earlier frame.
  window->damage_full = true;
  // The cached drawings are images of their own, so they stay valid when the
  // surface of the window is new, and the window keeps them while it lives.
  return true;
}

#if defined(_WIN32)
// The window handle of the platform, used by the accessibility bridge.
void* platform_window_handle(SDL_Window* window) {
  const SDL_PropertiesID properties = SDL_GetWindowProperties(window);
  return SDL_GetPointerProperty(properties, SDL_PROP_WINDOW_WIN32_HWND_POINTER, nullptr);
}
#endif

// Whether the window takes the whole screen of the display it stands on.
bool window_is_maximized(SDL_Window* window) {
  return (SDL_GetWindowFlags(window) & SDL_WINDOW_MAXIMIZED) != 0;
}

// Paints the background of the window.
//
// A window that draws into a buffer with an alpha channel keeps the pixels of
// its background inside the rounded shape of the window, and the pixels outside
// of the shape stay clear, so the desktop shows through the corners of the
// window. The shape is drawn with smoothing, so the corners of the window are
// smooth and not stepped.
//
// A window that draws into a buffer without an alpha channel keeps the
// background of the whole window, and the corners of such a window belong to
// the frame of the system.
void paint_background(DuiWindow* window, SkCanvas* canvas, double scale) {
  const auto background = static_cast<SkColor>(window->background_rgba);
  if (!window->transparent) {
    canvas->clear(background);
    return;
  }
  // The pixels of the window outside of the shape of the window are clear, so
  // the desktop shows through them.
  canvas->clear(SK_ColorTRANSPARENT);
  const bool rounded = !window->bordered && window->corner_radius > 0 &&
      !window_is_maximized(window->window);
  SkPaint paint;
  paint.setColor(background);
  paint.setAntiAlias(true);
  const SkRect bounds =
      SkRect::MakeWH(window->pixel_width, window->pixel_height);
  if (!rounded) {
    canvas->drawRect(bounds, paint);
    return;
  }
  const float radius = static_cast<float>(
      std::max(1.0, std::round(window->corner_radius * scale)));
  if (window->corner_smoothing > 0) {
    // The corners of the window are curves of their own, so the background of
    // the window is drawn with the same curve that the corners of the frame
    // have.
    SkPath path;
    dui::squircle_path(
        &path, bounds, radius, radius, window->corner_smoothing);
    canvas->drawPath(path, paint);
    return;
  }
  const SkRRect shape = SkRRect::MakeRectXY(bounds, radius, radius);
  canvas->drawRRect(shape, paint);
}

// The state of the accessibility bridge of the window.
DuiUiaSnapshot accessibility_snapshot(DuiWindow* window) {
  DuiUiaSnapshot snapshot;
  snapshot.nodes.reserve(window->accessible_nodes.size());
  for (const DuiAccessibleNodeData& node : window->accessible_nodes) {
    DuiUiaNode value;
    value.role = node.role;
    value.parent = node.parent;
    value.flags = node.flags;
    value.left = node.left;
    value.top = node.top;
    value.width = node.width;
    value.height = node.height;
    value.name = node.name;
    value.value = node.value;
    snapshot.nodes.push_back(std::move(value));
  }
  if (window->window) {
#if defined(_WIN32)
    void* handle = platform_window_handle(window->window);
    snapshot.hwnd = handle;
    if (handle != nullptr) {
      // The bounds of the nodes are relative to the client area of the
      // window, so the origin of the client area is needed.
      POINT origin{0, 0};
      ClientToScreen(static_cast<HWND>(handle), &origin);
      snapshot.window_x = origin.x;
      snapshot.window_y = origin.y;
    }
#endif
    const char* title = SDL_GetWindowTitle(window->window);
    if (title) snapshot.title = title;
    snapshot.scale = static_cast<float>(window_content_scale(window->window));
    int width = 0;
    int height = 0;
    SDL_GetWindowSizeInPixels(window->window, &width, &height);
    snapshot.window_width = width;
    snapshot.window_height = height;
  }
  return snapshot;
}

void destroy_window_resources(DuiWindow* window) {
  window->surface.reset();
  // The cached drawings and the surface of the shadows may live on the GPU, so
  // they go away before the state of the GPU does.
  window->shape_cache.clear();
  window->shape_cache_order.clear();
  window->shape_cache_pixels = 0;
  window->shadow_surface.reset();
  window->gpu.reset();
  for (auto& cursor : window->cursors) {
    if (cursor) SDL_DestroyCursor(cursor);
    cursor = nullptr;
  }
  if (window->window && SDL_TextInputActive(window->window)) {
    SDL_StopTextInput(window->window);
  }
#if defined(_WIN32)
  if (window->window) {
    dui_windows_remove_uia(platform_window_handle(window->window));
  }
#endif
  if (window->texture) SDL_DestroyTexture(window->texture);
  if (window->renderer) SDL_DestroyRenderer(window->renderer);
  if (window->window) SDL_DestroyWindow(window->window);
  window->texture = nullptr;
  window->renderer = nullptr;
  window->window = nullptr;
}

}  // namespace

uint32_t dui_abi_version(void) { return 32; }

const char* dui_last_error_message(void) { return last_error.c_str(); }

int32_t dui_clipboard_set_text(const char* text_utf8) {
SdlScope lock;
  clear_error();
  if (!text_utf8) {
    set_error("Clipboard text must not be null.");
    return 0;
  }
  if (!retry_clipboard_write(
          [&] { return SDL_SetClipboardText(text_utf8); })) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

char* dui_clipboard_get_text(void) {
  SdlScope lock;
  clear_error();
  if (!SDL_HasClipboardText()) return nullptr;
  char* text = SDL_GetClipboardText();
  if (!text) set_sdl_error();
  return text;
}

void dui_clipboard_free_text(char* text) { SDL_free(text); }

int32_t dui_clipboard_set_data(
    const char* const* mime_types,
    const uint8_t* const* data,
    const size_t* sizes,
    size_t count) {
    SdlScope lock;
  clear_error();
  if (!mime_types || !data || !sizes || count == 0) {
    set_error("Formatted clipboard requires at least one data entry.");
    return 0;
  }
  try {
    std::unordered_map<std::string, std::vector<uint8_t>> replacement;
    std::vector<const char*> mime_type_names;
    mime_type_names.reserve(count);
    for (size_t index = 0; index < count; ++index) {
      const char* mime_type = mime_types[index];
      if (!mime_type || !*mime_type || (sizes[index] > 0 && !data[index])) {
        set_error("Invalid formatted clipboard entry.");
        return 0;
      }
      std::vector<uint8_t> bytes;
      if (sizes[index] > 0) {
        bytes.assign(data[index], data[index] + sizes[index]);
      }
      replacement.emplace(mime_type, std::move(bytes));
#if defined(_WIN32)
      if (is_html_mime(mime_type)) continue;
#endif
      mime_type_names.push_back(mime_type);
    }
    // SDL asks for the data while it publishes it: the Windows backend takes
    // the text right away, inside SDL_SetClipboardData, and SDL calls the
    // cleanup of the earlier data before that. The new formats stand in the
    // map before SDL is called, and the cleanup leaves them alone while they
    // are published.
    clipboard_formats = replacement;
    clipboard_publishing = true;
    bool published = true;
    if (!mime_type_names.empty()) {
      published = retry_clipboard_write([&] {
        return SDL_SetClipboardData(
            clipboard_data_callback,
            clipboard_cleanup_callback,
            nullptr,
            mime_type_names.data(),
            mime_type_names.size());
      });
      if (!published) set_sdl_error();
    }
#if defined(_WIN32)
    else {
      published = clear_clipboard_for_html();
    }
#endif
    clipboard_publishing = false;
    if (!published) {
      clipboard_formats.clear();
      return 0;
    }
#if defined(_WIN32)
    const auto html = clipboard_formats.find("text/html");
    if (html != clipboard_formats.end() && !write_html_clipboard(html->second)) {
      clipboard_formats.clear();
      return 0;
    }
#endif
    return 1;
  } catch (const std::exception& error) {
    clipboard_formats.clear();
    set_error(error.what());
    return 0;
  }
}

int32_t dui_clipboard_has_data(const char* mime_type) {
SdlScope lock;
  clear_error();
  if (!mime_type || !*mime_type) {
    set_error("Clipboard MIME type must not be empty.");
    return 0;
  }
#if defined(_WIN32)
  if (is_html_mime(mime_type)) {
    const UINT format = html_clipboard_format();
    return format && IsClipboardFormatAvailable(format) ? 1 : 0;
  }
#endif
  // A format that the program put on the clipboard is there, even when its
  // payload is empty.
  if (clipboard_format(mime_type)) return 1;
  return SDL_HasClipboardData(mime_type) ? 1 : 0;
}

void* dui_clipboard_get_data(const char* mime_type, size_t* out_size) {
  SdlScope lock;
  clear_error();
  if (!mime_type || !*mime_type || !out_size) {
    set_error("Invalid formatted clipboard read arguments.");
    return nullptr;
  }
  *out_size = 0;
#if defined(_WIN32)
  if (is_html_mime(mime_type)) {
    const UINT format = html_clipboard_format();
    if (!format || !IsClipboardFormatAvailable(format)) return nullptr;
    try {
      std::vector<uint8_t> fragment;
      if (!read_html_clipboard(&fragment)) return nullptr;
      *out_size = fragment.size();
      void* result = SDL_malloc(fragment.empty() ? 1 : fragment.size());
      if (!result) {
        *out_size = 0;
        set_error("Couldn't allocate clipboard HTML result.");
        return nullptr;
      }
      if (!fragment.empty()) std::memcpy(result, fragment.data(), fragment.size());
      return result;
    } catch (const std::exception& error) {
      set_error(error.what());
      return nullptr;
    }
  }
#endif
  // The payload of a format that the program put on the clipboard comes
  // from the map of the formats: the backends of SDL cannot tell an empty
  // payload from a missing format.
  const auto* own = clipboard_format(mime_type);
  if (own) {
    *out_size = own->size();
    void* result = SDL_malloc(own->empty() ? 1 : own->size());
    if (!result) {
      *out_size = 0;
      set_error("Couldn't allocate clipboard result.");
      return nullptr;
    }
    if (!own->empty()) {
      std::memcpy(result, own->data(), own->size());
    }
    return result;
  }
  if (!SDL_HasClipboardData(mime_type)) return nullptr;
  SDL_ClearError();
  void* data = SDL_GetClipboardData(mime_type, out_size);
  if (!data && *out_size == 0 && !SDL_GetError()[0]) {
    /* SDL represents a present empty payload as NULL; preserve the distinction
     * between an empty format and a missing format at the C ABI boundary. */
    data = SDL_malloc(1);
  }
  if (!data) set_sdl_error();
  return data;
}

void dui_clipboard_free_data(void* data) { SDL_free(data); }

int32_t dui_clipboard_clear(void) {
SdlScope lock;
  clear_error();
  if (!retry_clipboard_write([] { return SDL_ClearClipboardData(); })) {
    set_sdl_error();
    return 0;
  }
  clipboard_formats.clear();
  return 1;
}

char** dui_clipboard_get_mime_types(size_t* out_count) {
  SdlScope lock;
  clear_error();
  if (!out_count) {
    set_error("Clipboard MIME type count must not be null.");
    return nullptr;
  }
  *out_count = 0;
  size_t sdl_count = 0;
  SDL_ClearError();
  char** sdl_types = SDL_GetClipboardMimeTypes(&sdl_count);
  if (!sdl_types && SDL_GetError()[0]) {
    set_sdl_error();
    return nullptr;
  }
  std::unique_ptr<void, void (*)(void*)> sdl_owner(sdl_types, &SDL_free);
  try {
    std::vector<std::string> names;
    for (size_t index = 0; index < sdl_count; ++index) {
      if (sdl_types[index] &&
          std::find(names.begin(), names.end(), sdl_types[index]) == names.end()) {
        names.emplace_back(sdl_types[index]);
      }
    }
#if defined(_WIN32)
    const UINT html_format = html_clipboard_format();
    if (html_format && IsClipboardFormatAvailable(html_format) &&
        std::find(names.begin(), names.end(), "text/html") == names.end()) {
      names.emplace_back("text/html");
    }
#endif
    char** result = static_cast<char**>(
        SDL_calloc(names.size() + 1, sizeof(char*)));
    if (!result) {
      set_error("Couldn't allocate clipboard MIME type list.");
      return nullptr;
    }
    for (size_t index = 0; index < names.size(); ++index) {
      const size_t size = names[index].size() + 1;
      result[index] = static_cast<char*>(SDL_malloc(size));
      if (!result[index]) {
        dui_clipboard_free_mime_types(result, index);
        set_error("Couldn't allocate clipboard MIME type.");
        return nullptr;
      }
      std::memcpy(result[index], names[index].c_str(), size);
    }
    *out_count = names.size();
    return result;
  } catch (const std::exception& error) {
    set_error(error.what());
    return nullptr;
  }
}

void dui_clipboard_free_mime_types(char** mime_types, size_t count) {
  if (!mime_types) return;
  for (size_t index = 0; index < count; ++index) SDL_free(mime_types[index]);
  SDL_free(mime_types);
}

DuiHost* dui_host_create(void) {
  SdlScope lock;
  clear_error();
  try {
    if (!ensure_sdl_initialized()) {
      return nullptr;
    }
    if (live_host_count() > 0) {
      set_error(
          "Only one native host per process is supported: SDL has a single "
          "global event queue, so a second host would steal the events of "
          "the first one.");
      return nullptr;
    }
    auto host = std::make_unique<DuiHost>();
    host->thread_id = SDL_GetCurrentThreadID();
    host->gpu_enabled = dui_gpu::allowed();
    if (!SDL_AddEventWatch(live_resize_event_watch, host.get())) {
      set_sdl_error();
      return nullptr;
    }
    live_host_count() = 1;
    return host.release();
  } catch (const std::exception& error) {
    set_error(error.what());
    return nullptr;
  } catch (...) {
    set_error("Unknown native host creation error.");
    return nullptr;
  }
}

void dui_host_destroy(DuiHost* host) {
  if (!host) return;
  SdlScope lock;
  SDL_RemoveEventWatch(live_resize_event_watch, host);
  for (auto& window : host->windows) destroy_window_resources(window.get());
  host->windows.clear();
  delete host;
  if (live_host_count() > 0) live_host_count() = 0;
}

int32_t dui_host_set_live_resize_callback(
    DuiHost* host,
    DuiLiveResizeCallback callback,
    void* user_data) {
    SdlScope lock;
  clear_error();
  if (!host) {
    set_error("Invalid host.");
    return 0;
  }
  host->live_resize_callback = callback;
  host->live_resize_user_data = callback ? user_data : nullptr;
  return 1;
}

int32_t dui_host_set_gpu_enabled(DuiHost* host, int32_t enabled) {
  SdlScope lock;
  clear_error();
  if (!host) {
    set_error("Invalid host.");
    return 0;
  }
  // The windows that are already open keep the path they were made with: the
  // window of the system was made for one path, and it cannot be made again
  // under the window that the caller holds.
  host->gpu_enabled = enabled != 0;
  return 1;
}

// Names the window that has to make its surface again and paint itself
// whole on the next frame.
void mark_surface_stale(DuiHost* host, SDL_WindowID window_id) {
  auto* sdl_window = SDL_GetWindowFromID(window_id);
  if (sdl_window == nullptr) return;
  auto* window = find_window(host, sdl_window);
  if (window != nullptr) window->surface_stale = true;
}

// Puts the size of the content of a window into an event, so the layer above
// knows the size of the window after it came to another display.
void fill_content_size(DuiEvent* out_event, SDL_WindowID window_id) {
  auto* sdl_window = SDL_GetWindowFromID(window_id);
  int width = 0;
  int height = 0;
  if (sdl_window == nullptr ||
      !SDL_GetWindowSize(sdl_window, &width, &height)) {
    return;
  }
  out_event->width = window_units_to_content(sdl_window, width);
  out_event->height = window_units_to_content(sdl_window, height);
}

static int32_t translate_event(
    DuiHost* host, DuiEvent* out_event, const SDL_Event& source) {

  out_event->window_id = 0;
  switch (source.type) {
    case SDL_EVENT_QUIT:
      out_event->type = DUI_EVENT_QUIT;
      break;
    case SDL_EVENT_WINDOW_CLOSE_REQUESTED:
      out_event->type = DUI_EVENT_CLOSE;
      out_event->window_id = source.window.windowID;
      break;
    case SDL_EVENT_WINDOW_RESIZED: {
      out_event->type = DUI_EVENT_RESIZE;
      out_event->window_id = source.window.windowID;
      auto* event_window = SDL_GetWindowFromID(source.window.windowID);
      out_event->width =
          window_units_to_content(event_window, source.window.data1);
      out_event->height =
          window_units_to_content(event_window, source.window.data2);
      break;
    }
    case SDL_EVENT_MOUSE_BUTTON_DOWN:
    case SDL_EVENT_MOUSE_BUTTON_UP: {
      out_event->type = source.type == SDL_EVENT_MOUSE_BUTTON_DOWN
                            ? DUI_EVENT_POINTER_DOWN
                            : DUI_EVENT_POINTER_UP;
      out_event->window_id = source.button.windowID;
      auto* event_window = SDL_GetWindowFromID(source.button.windowID);
      out_event->x = window_units_to_content(event_window, source.button.x);
      out_event->y = window_units_to_content(event_window, source.button.y);
      out_event->key_code = source.button.button;
      /* The state of the modifier keys tells the program whether the pointer
         was held with Ctrl or Shift, so a table can tell a click with them
         from a plain one. */
      out_event->modifiers = static_cast<uint16_t>(SDL_GetModState());
      break;
    }
    case SDL_EVENT_MOUSE_MOTION: {
      out_event->type = DUI_EVENT_POINTER_MOVE;
      out_event->window_id = source.motion.windowID;
      auto* event_window = SDL_GetWindowFromID(source.motion.windowID);
      out_event->x = window_units_to_content(event_window, source.motion.x);
      out_event->y = window_units_to_content(event_window, source.motion.y);
      break;
    }
    case SDL_EVENT_MOUSE_WHEEL: {
      out_event->type = DUI_EVENT_MOUSE_WHEEL;
      out_event->window_id = source.wheel.windowID;
      auto* event_window = SDL_GetWindowFromID(source.wheel.windowID);
      out_event->x = window_units_to_content(event_window, source.wheel.mouse_x);
      out_event->y = window_units_to_content(event_window, source.wheel.mouse_y);
      // The desktop turns the wheel of the device the way the system asks, so
      // the value that comes here already follows the scroll direction of the
      // system. SDL_MOUSEWHEEL_FLIPPED only tells that the value is opposite
      // to the physical turn of the device, and the sign of the value is kept
      // as it is: the scroll of a window has to follow the system.
      out_event->width = source.wheel.x;
      out_event->height = source.wheel.y;
      break;
    }
    case SDL_EVENT_TEXT_INPUT:
      out_event->type = DUI_EVENT_TEXT_INPUT;
      out_event->window_id = source.text.windowID;
      host->text_storage = source.text.text ? source.text.text : "";
      out_event->text_utf8 = host->text_storage.c_str();
      break;
    case SDL_EVENT_TEXT_EDITING:
      out_event->type = DUI_EVENT_TEXT_EDITING;
      out_event->window_id = source.edit.windowID;
      host->text_storage = source.edit.text ? source.edit.text : "";
      out_event->text_utf8 = host->text_storage.c_str();
      if (source.edit.start >= 0 && source.edit.length >= 0) {
        out_event->composition_start = static_cast<int32_t>(
            utf8_prefix_utf16_length(source.edit.text, source.edit.start));
        out_event->composition_length = static_cast<int32_t>(
            utf8_prefix_utf16_length(
                source.edit.text, source.edit.start + source.edit.length) -
            out_event->composition_start);
      } else {
        out_event->composition_start = -1;
        out_event->composition_length = -1;
      }
      break;
    case SDL_EVENT_WINDOW_EXPOSED: {
      // The system took the pixels of the window away, so the next frame
      // paints the whole window. The event asks for no frame of its own: the
      // callback of the live resize paints a live expose, and a resize already
      // brings a frame.
      mark_surface_stale(host, source.window.windowID);
      out_event->type = DUI_EVENT_NONE;
      break;
    }
    case SDL_EVENT_WINDOW_DISPLAY_CHANGED:
    case SDL_EVENT_WINDOW_DISPLAY_SCALE_CHANGED: {
      mark_surface_stale(host, source.window.windowID);
      out_event->type = DUI_EVENT_DISPLAY_CHANGED;
      out_event->window_id = source.window.windowID;
      auto* sdl_window = SDL_GetWindowFromID(source.window.windowID);
      auto* owner = sdl_window == nullptr ? nullptr : find_window(host, sdl_window);
      if (owner != nullptr && owner->content_width > 0 &&
          owner->content_height > 0) {
        // The window keeps the size of its content, so the event carries that
        // size and not the size the window has on the new display before the
        // next frame brings its pixels to the scale of that display.
        out_event->width = owner->content_width;
        out_event->height = owner->content_height;
      } else {
        fill_content_size(out_event, source.window.windowID);
      }
      break;
    }
    case SDL_EVENT_DISPLAY_ORIENTATION:
    case SDL_EVENT_DISPLAY_ADDED:
    case SDL_EVENT_DISPLAY_REMOVED:
    case SDL_EVENT_DISPLAY_MOVED:
    case SDL_EVENT_DISPLAY_DESKTOP_MODE_CHANGED:
    case SDL_EVENT_DISPLAY_CURRENT_MODE_CHANGED:
    case SDL_EVENT_DISPLAY_CONTENT_SCALE_CHANGED:
    case SDL_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED: {
      // A display of the system changed, so every window may stand on pixels
      // or a scale that are not there any more. Every window keeps the size
      // of its content, and the layer above paints every window again.
      for (auto& window : host->windows) window->surface_stale = true;
      out_event->type = DUI_EVENT_DISPLAY_CHANGED;
      break;
    }
    case SDL_EVENT_KEY_DOWN:
      out_event->type = DUI_EVENT_KEY_DOWN;
      out_event->window_id = source.key.windowID;
      out_event->key_code = static_cast<int32_t>(source.key.key);
      out_event->scan_code = static_cast<int32_t>(source.key.scancode);
      out_event->modifiers = static_cast<uint16_t>(source.key.mod);
      break;
    default:
      out_event->type = DUI_EVENT_NONE;
      break;
  }
  return 1;
}

int32_t dui_host_next_event(DuiHost* host, DuiEvent* out_event) {
SdlScope lock;
  clear_error();
  if (!host || !out_event) {
    set_error("Invalid event arguments.");
    return -1;
  }
  std::memset(out_event, 0, sizeof(*out_event));
  out_event->struct_size = sizeof(*out_event);
  SDL_Event source;
  // The sentinel of SDL marks the end of a cycle of polling. It is not an
  // event of the program, and the events that came after it belong to the
  // next cycle, so the poll goes past the sentinel instead of stopping at
  // it. The poll of SDL stops there, and every event that waited behind the
  // sentinel stayed in the queue until the next round of the program.
  SDL_PumpEvents();
  if (SDL_PeepEvents(
          &source, 1, SDL_GETEVENT, SDL_EVENT_FIRST, SDL_EVENT_LAST) <= 0) {
    return 0;
  }
  return translate_event(host, out_event, source);
}

int32_t dui_host_wait_event(
    DuiHost* host, DuiEvent* out_event, int32_t timeout_ms) {
    SdlScope lock;
  clear_error();
  if (!host || !out_event || timeout_ms < -1) {
    set_error("Invalid event arguments.");
    return -1;
  }
  std::memset(out_event, 0, sizeof(*out_event));
  out_event->struct_size = sizeof(*out_event);
  SDL_Event source;
  if (!SDL_WaitEventTimeout(&source, timeout_ms)) {
    if (timeout_ms >= 0) return 0;
    set_sdl_error();
    return -1;
  }
  return translate_event(host, out_event, source);
}

int32_t dui_host_wake_up(DuiHost* host) {
SdlScope lock;
  clear_error();
  if (!host) {
    set_error("Invalid host.");
    return 0;
  }
  SDL_Event event;
  std::memset(&event, 0, sizeof(event));
  event.type = SDL_EVENT_USER;
  if (!SDL_PushEvent(&event)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

namespace {

// Creates the window of the system and the renderer of it.
//
// The parent is the window that owns the new one: the child stands above its
// parent and goes away with it. A modal child takes the input of the parent
// for itself.
DuiWindow* create_window(
    DuiHost* host,
    DuiWindow* parent,
    const char* title_utf8,
    int32_t width,
    int32_t height,
    bool modal,
    bool transparent) {
  auto window = std::make_unique<DuiWindow>(host);
  window->transparent = transparent;
  // The window starts hidden and is shown with its first frame, so the
  // user never sees the empty window of the system.
  //
  // A window that draws with the GPU has to be made with the flag of Vulkan,
  // so the flag is set when the GPU path is allowed. When the GPU cannot draw
  // the window, the window of the system is made again without the flag and
  // draws with the raster path.
  const bool want_gpu = host->gpu_enabled;
  auto make_window = [&](bool vulkan) -> bool {
    Uint32 flags = SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY |
                   SDL_WINDOW_HIDDEN;
    if (vulkan) flags |= SDL_WINDOW_VULKAN;
    // A window with an alpha channel keeps the alpha of every pixel of its
    // frame, so the corners of the window can be round and smooth: the desktop
    // shows through the pixels that are clear. The system of the window needs
    // to know it when the window is made.
    if (transparent) flags |= SDL_WINDOW_TRANSPARENT;
    window->window = SDL_CreateWindow(
        title_utf8 ? title_utf8 : "DUI", width, height, flags);
    if (!window->window) {
      set_sdl_error();
      return false;
    }
    SDL_SetWindowSize(
        window->window,
        static_cast<int>(std::lround(content_to_window_units(window->window, width))),
        static_cast<int>(std::lround(content_to_window_units(window->window, height))));
    return true;
  };
  if (!make_window(want_gpu)) {
    // A machine without Vulkan may refuse a window that asks for it, so the
    // window is made again for the raster path.
    if (!want_gpu || !make_window(false)) return nullptr;
  }
  if (want_gpu) {
    // The device of the process may have been lost while no window of a host
    // was drawing, so no window brought it back. The windows of this host
    // come back first, and the device is made anew when no window is left.
    if (dui_gpu::device_lost()) recover_gpu(host);
    std::string reason;
    window->gpu = dui_gpu::Window::create(window->window, transparent, &reason);
    if (!window->gpu) {
      // The window of the system was made for Vulkan, so it is made again for
      // the raster path.
      SDL_DestroyWindow(window->window);
      window->window = nullptr;
      if (!make_window(false)) return nullptr;
    }
  }
  if (!window->gpu) {
    window->renderer = SDL_CreateRenderer(window->window, nullptr);
    if (!window->renderer) {
      destroy_window_resources(window.get());
      set_sdl_error();
      return nullptr;
    }
    if (!SDL_SetRenderVSync(window->renderer, 1)) {
      destroy_window_resources(window.get());
      set_sdl_error();
      return nullptr;
    }
  }
  if (parent && parent->window) {
    // The child belongs to the parent, so it stands above it and goes away
    // with it.
    SDL_SetWindowParent(window->window, parent->window);
    if (modal) {
      SDL_SetWindowModal(window->window, true);
    }
  }

#if defined(_WIN32)
  dui_windows_install_uia(platform_window_handle(window->window));
#endif

  DuiWindow* result = window.get();
  host->windows.push_back(std::move(window));
  return result;
}

}  // namespace

DuiWindow* dui_window_create(
    DuiHost* host,
    const char* title_utf8,
    int32_t width,
    int32_t height,
    int32_t transparent) {
    SdlScope lock;
  clear_error();
  if (!host || width <= 0 || height <= 0) {
    set_error("Invalid window creation arguments.");
    return nullptr;
  }
  try {
    return create_window(
        host, nullptr, title_utf8, width, height, false, transparent != 0);
  } catch (const std::exception& error) {
    set_error(error.what());
    return nullptr;
  } catch (...) {
    set_error("Unknown native window creation error.");
    return nullptr;
  }
}

DuiWindow* dui_window_create_child(
    DuiHost* host,
    DuiWindow* parent,
    const char* title_utf8,
    int32_t width,
    int32_t height,
    int32_t modal,
    int32_t transparent) {
    SdlScope lock;
  clear_error();
  if (!host || !parent || width <= 0 || height <= 0) {
    set_error("Invalid child window creation arguments.");
    return nullptr;
  }
  try {
    return create_window(
        host,
        parent,
        title_utf8,
        width,
        height,
        modal != 0,
        transparent != 0);
  } catch (const std::exception& error) {
    set_error(error.what());
    return nullptr;
  } catch (...) {
    set_error("Unknown native child window creation error.");
    return nullptr;
  }
}

void dui_window_destroy(DuiHost* host, DuiWindow* window) {
SdlScope lock;
  if (!host || !window) return;
  const auto found = std::find_if(
      host->windows.begin(),
      host->windows.end(),
      [window](const auto& item) { return item.get() == window; });
  if (found == host->windows.end()) return;
  destroy_window_resources(window);
  host->windows.erase(found);
}

int32_t dui_window_set_size(
    DuiWindow* window,
    int32_t logical_width,
    int32_t logical_height) {
    SdlScope lock;
  clear_error();
  if (!window || !window->window || logical_width <= 0 || logical_height <= 0) {
    set_error("Invalid window size arguments.");
    return 0;
  }
  if (!SDL_SetWindowSize(
          window->window,
          static_cast<int>(std::lround(
              content_to_window_units(window->window, logical_width))),
          static_cast<int>(std::lround(
              content_to_window_units(window->window, logical_height))))) {
    set_sdl_error();
    return 0;
  }
  window->content_width = logical_width;
  window->content_height = logical_height;
  return 1;
}

uint64_t dui_window_get_id(const DuiWindow* window) {
  SdlScope lock;
  return window && window->window ? SDL_GetWindowID(window->window) : 0;
}

namespace {

// Shows the file dialog of the system.
//
// The dialog opens the files that are already there, or asks for the name of
// a new one. The flag `save` tells the two apart: the open dialog of the
// system takes only the files that exist, and the save dialog asks for the
// name of one and for the permission to take a file that is there.
char* show_file_dialog(
    DuiWindow* window,
    const char* title_utf8,
    const char* initial_directory_utf8,
    const DuiFileDialogFilter* filters,
    size_t filter_count,
    const char* default_name_utf8,
    bool save) {
  clear_error();
#if defined(_WIN32)
  if ((filter_count > 0 && !filters) ||
      filter_count > std::numeric_limits<UINT>::max()) {
    set_error("Invalid file dialog filters.");
    return nullptr;
  }
  auto widen = [](const char* value, std::wstring* output) {
    const int size = MultiByteToWideChar(
        CP_UTF8, MB_ERR_INVALID_CHARS, value, -1, nullptr, 0);
    if (size <= 0) return false;
    output->assign(static_cast<size_t>(size), L'\0');
    return MultiByteToWideChar(
               CP_UTF8, MB_ERR_INVALID_CHARS, value, -1, output->data(), size) >
           0;
  };
  HRESULT initialized = CoInitializeEx(
      nullptr, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
  const bool uninitialize = SUCCEEDED(initialized);
  if (FAILED(initialized) && initialized != RPC_E_CHANGED_MODE) {
    set_error("Couldn't initialize COM for the file dialog.");
    return nullptr;
  }
  IFileDialog* dialog = nullptr;
  HRESULT result = CoCreateInstance(
      save ? CLSID_FileSaveDialog : CLSID_FileOpenDialog,
      nullptr,
      CLSCTX_INPROC_SERVER,
      IID_PPV_ARGS(&dialog));
  if (FAILED(result)) {
    if (uninitialize) CoUninitialize();
    set_error("Couldn't create the system file dialog.");
    return nullptr;
  }
  auto finish = [&] {
    dialog->Release();
    if (uninitialize) CoUninitialize();
  };
  if (title_utf8 && *title_utf8) {
    std::wstring title;
    if (!widen(title_utf8, &title) || FAILED(dialog->SetTitle(title.c_str()))) {
      finish();
      set_error("Couldn't set the file dialog title.");
      return nullptr;
    }
  }
  if (initial_directory_utf8 && *initial_directory_utf8) {
    std::wstring directory;
    if (!widen(initial_directory_utf8, &directory)) {
      finish();
      set_error("Invalid UTF-8 in the initial directory.");
      return nullptr;
    }
    IShellItem* folder = nullptr;
    result = SHCreateItemFromParsingName(
        directory.c_str(), nullptr, IID_PPV_ARGS(&folder));
    if (FAILED(result)) {
      finish();
      set_error("Couldn't resolve the initial directory.");
      return nullptr;
    }
    result = dialog->SetFolder(folder);
    folder->Release();
    if (FAILED(result)) {
      finish();
      set_error("Couldn't set the initial directory.");
      return nullptr;
    }
  }
  if (filter_count > 0) {
    std::vector<std::wstring> strings;
    strings.reserve(filter_count * 2);
    for (size_t index = 0; index < filter_count; ++index) {
      const auto& filter = filters[index];
      if (!filter.name_utf8 || !filter.spec_utf8) {
        finish();
        set_error("Invalid UTF-8 in the file dialog filters.");
        return nullptr;
      }
      std::wstring name;
      std::wstring spec;
      if (!widen(filter.name_utf8, &name) ||
          !widen(filter.spec_utf8, &spec)) {
        finish();
        set_error("Invalid UTF-8 in the file dialog filters.");
        return nullptr;
      }
      strings.push_back(std::move(name));
      strings.push_back(std::move(spec));
    }
    std::vector<COMDLG_FILTERSPEC> specs;
    specs.reserve(filter_count);
    for (size_t index = 0; index < filter_count; ++index) {
      specs.push_back(COMDLG_FILTERSPEC{
          strings[index * 2].c_str(), strings[index * 2 + 1].c_str()});
    }
    result = dialog->SetFileTypes(
        static_cast<UINT>(filter_count), specs.data());
    if (FAILED(result)) {
      finish();
      set_error("Couldn't set the file dialog filters.");
      return nullptr;
    }
  }
  DWORD options = 0;
  if (SUCCEEDED(dialog->GetOptions(&options))) {
    // The open dialog takes only the files that are there, and the save dialog
    // asks before it takes a file that is there.
    dialog->SetOptions(
        save ? (options | FOS_PATHMUSTEXIST | FOS_OVERWRITEPROMPT)
             : (options | FOS_FILEMUSTEXIST | FOS_PATHMUSTEXIST));
  }
  if (save && default_name_utf8 && *default_name_utf8) {
    IFileSaveDialog* save_dialog = nullptr;
    if (FAILED(dialog->QueryInterface(IID_PPV_ARGS(&save_dialog))) ||
        !save_dialog) {
      finish();
      set_error("The system save-file dialog is not available.");
      return nullptr;
    }
    std::wstring name;
    if (!widen(default_name_utf8, &name)) {
      save_dialog->Release();
      finish();
      set_error("Invalid UTF-8 in the default name of the file.");
      return nullptr;
    }
    const HRESULT named = save_dialog->SetFileName(name.c_str());
    save_dialog->Release();
    if (FAILED(named)) {
      finish();
      set_error("Couldn't set the default name of the file.");
      return nullptr;
    }
  }
  HWND owner = nullptr;
  if (window && window->window) {
    owner = static_cast<HWND>(SDL_GetPointerProperty(
        SDL_GetWindowProperties(window->window),
        SDL_PROP_WINDOW_WIN32_HWND_POINTER,
        nullptr));
  }
  result = dialog->Show(owner);
  if (result == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
    finish();
    return nullptr;
  }
  if (FAILED(result)) {
    finish();
    set_error("The system file dialog failed.");
    return nullptr;
  }
  IShellItem* item = nullptr;
  result = dialog->GetResult(&item);
  if (FAILED(result)) {
    finish();
    set_error("Couldn't read the selected file.");
    return nullptr;
  }
  PWSTR path = nullptr;
  result = item->GetDisplayName(SIGDN_FILESYSPATH, &path);
  item->Release();
  if (FAILED(result)) {
    finish();
    set_error("Couldn't read the selected file path.");
    return nullptr;
  }
  const int size = WideCharToMultiByte(
      CP_UTF8, 0, path, -1, nullptr, 0, nullptr, nullptr);
  char* utf8 = size > 0 ? static_cast<char*>(SDL_malloc(size)) : nullptr;
  if (utf8) {
    WideCharToMultiByte(CP_UTF8, 0, path, -1, utf8, size, nullptr, nullptr);
  }
  CoTaskMemFree(path);
  finish();
  if (!utf8) set_error("Couldn't allocate the selected file path.");
  return utf8;
#elif defined(__linux__)
  (void)window;  // SDL's X11/Wayland handles are not GtkWindow instances.
  if (filter_count > 0 && !filters) {
    set_error("Invalid file dialog filters.");
    return nullptr;
  }
  static bool gtk_initialized = false;
  if (!gtk_initialized) {
    if (!gtk_init_check()) {
      set_error("Couldn't initialize GTK for the file dialog.");
      return nullptr;
    }
    gtk_initialized = true;
  }

  GtkFileDialog* dialog = gtk_file_dialog_new();
  if (!dialog) {
    set_error("Couldn't create the system file dialog.");
    return nullptr;
  }
  if (title_utf8 && *title_utf8) {
    gtk_file_dialog_set_title(dialog, title_utf8);
  }
  if (initial_directory_utf8 && *initial_directory_utf8) {
    GFile* folder = g_file_new_for_path(initial_directory_utf8);
    gtk_file_dialog_set_initial_folder(dialog, folder);
    g_object_unref(folder);
  }
  if (save && default_name_utf8 && *default_name_utf8) {
    gtk_file_dialog_set_initial_name(dialog, default_name_utf8);
  }
  if (filter_count > 0) {
    GListStore* store = g_list_store_new(GTK_TYPE_FILE_FILTER);
    for (size_t index = 0; index < filter_count; ++index) {
      const auto& filter = filters[index];
      if (!filter.name_utf8 || !filter.spec_utf8) {
        g_object_unref(store);
        g_object_unref(dialog);
        set_error("Invalid UTF-8 in the file dialog filters.");
        return nullptr;
      }
      GtkFileFilter* file_filter = gtk_file_filter_new();
      gtk_file_filter_set_name(file_filter, filter.name_utf8);
      gchar** patterns = g_strsplit(filter.spec_utf8, ";", -1);
      bool has_pattern = false;
      for (gchar** pattern = patterns; *pattern; ++pattern) {
        g_strstrip(*pattern);
        if (!**pattern) continue;
        gtk_file_filter_add_pattern(
            file_filter, g_str_equal(*pattern, "*.*") ? "*" : *pattern);
        has_pattern = true;
      }
      g_strfreev(patterns);
      if (!has_pattern) {
        g_object_unref(file_filter);
        g_object_unref(store);
        g_object_unref(dialog);
        set_error("A file dialog filter has no patterns.");
        return nullptr;
      }
      g_list_store_append(store, file_filter);
      g_object_unref(file_filter);
    }
    gtk_file_dialog_set_filters(dialog, G_LIST_MODEL(store));
    g_object_unref(store);
  }

  GtkOpenDialogResult result = {};
  result.loop = g_main_loop_new(nullptr, FALSE);
  if (save) {
    gtk_file_dialog_save(
        dialog, nullptr, nullptr, gtk_save_dialog_ready, &result);
  } else {
    gtk_file_dialog_open(
        dialog, nullptr, nullptr, gtk_open_dialog_ready, &result);
  }
  g_main_loop_run(result.loop);
  g_main_loop_unref(result.loop);
  g_object_unref(dialog);

  if (result.error) {
    const bool dismissed = g_error_matches(
                               result.error,
                               GTK_DIALOG_ERROR,
                               GTK_DIALOG_ERROR_DISMISSED) ||
                           g_error_matches(
                               result.error,
                               GTK_DIALOG_ERROR,
                               GTK_DIALOG_ERROR_CANCELLED) ||
                           g_error_matches(
                               result.error, G_IO_ERROR, G_IO_ERROR_CANCELLED);
    if (!dismissed) {
      set_error(
          (std::string("The system file dialog failed: ") +
           result.error->message)
              .c_str());
    }
    g_error_free(result.error);
    return nullptr;
  }
  if (!result.file) {
    set_error("Couldn't read the selected file.");
    return nullptr;
  }
  gchar* path = g_file_get_path(result.file);
  g_object_unref(result.file);
  if (!path) {
    set_error("The selected file has no local filesystem path.");
    return nullptr;
  }
  const size_t size = std::strlen(path) + 1;
  char* utf8 = static_cast<char*>(SDL_malloc(size));
  if (utf8) {
    std::memcpy(utf8, path, size);
  } else {
    set_error("Couldn't allocate the selected file path.");
  }
  g_free(path);
  return utf8;
#elif defined(__APPLE__)
  return dui_macos_file_dialog(
      window ? window->window : nullptr,
      title_utf8,
      initial_directory_utf8,
      filters,
      filter_count,
      default_name_utf8,
      save,
      &last_error);
#else
  set_error("The system file dialog is not implemented on this platform.");
  return nullptr;
#endif
}

}  // namespace

char* dui_window_open_file_dialog(
    DuiWindow* window,
    const char* title_utf8,
    const char* initial_directory_utf8,
    const DuiFileDialogFilter* filters,
    size_t filter_count) {
  return show_file_dialog(
      window,
      title_utf8,
      initial_directory_utf8,
      filters,
      filter_count,
      nullptr,
      false);
}

char* dui_window_save_file_dialog(
    DuiWindow* window,
    const char* title_utf8,
    const char* initial_directory_utf8,
    const DuiFileDialogFilter* filters,
    size_t filter_count,
    const char* default_name_utf8) {
  return show_file_dialog(
      window,
      title_utf8,
      initial_directory_utf8,
      filters,
      filter_count,
      default_name_utf8,
      true);
}

void dui_file_dialog_free_path(char* path) { SDL_free(path); }

double dui_window_get_content_scale(const DuiWindow* window) {
  SdlScope lock;
  return window ? window_content_scale(window->window) : 1.0;
}

int32_t dui_window_is_gpu(const DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window) {
    set_error("Invalid window path query.");
    return 0;
  }
  return window->gpu ? 1 : 0;
}

int32_t dui_window_get_metrics(
    const DuiWindow* window,
    DuiWindowMetrics* out_metrics) {
    SdlScope lock;
  clear_error();
  if (!window || !window->window || !out_metrics) {
    set_error("Invalid window metrics arguments.");
    return 0;
  }

  int width = 0;
  int height = 0;
  if (!SDL_GetWindowSizeInPixels(window->window, &width, &height)) {
    set_sdl_error();
    return 0;
  }
  std::memset(out_metrics, 0, sizeof(*out_metrics));
  out_metrics->struct_size = sizeof(*out_metrics);
  out_metrics->physical_width = width;
  out_metrics->physical_height = height;
  out_metrics->display_scale = window_content_scale(window->window);
  out_metrics->pixel_density = window_pixel_density(window->window);
  return 1;
}

int32_t dui_window_shape_cache_stats(
    DuiWindow* window,
    DuiShapeCacheStats* out_stats) {
  SdlScope lock;
  clear_error();
  if (!window || !out_stats) {
    set_error("Invalid shape cache statistics arguments.");
    return 0;
  }
  std::memset(out_stats, 0, sizeof(*out_stats));
  out_stats->struct_size = sizeof(*out_stats);
  out_stats->draws = window->shape_cache_draws;
  out_stats->hits = window->shape_cache_hits;
  out_stats->misses = window->shape_cache_misses;
  out_stats->direct = window->shape_cache_direct;
  out_stats->evictions = window->shape_cache_evictions;
  out_stats->entries = static_cast<uint32_t>(window->shape_cache.size());
  out_stats->pixels = static_cast<uint32_t>(window->shape_cache_pixels);
  return 1;
}

int32_t dui_window_is_visible(const DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window visibility query.");
    return 0;
  }
  return (SDL_GetWindowFlags(window->window) & SDL_WINDOW_HIDDEN) ? 0 : 1;
}

int32_t dui_window_set_fullscreen(DuiWindow* window, int32_t enabled) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window fullscreen arguments.");
    return 0;
  }
  if (!SDL_SetWindowFullscreen(window->window, enabled != 0)) {
    set_sdl_error();
    return 0;
  }
  // The size of the pixels of the window changes with the mode, so the surface
  // of the window is made again when the next frame begins, and the frame
  // paints the whole window.
  window->pixel_width = 0;
  window->pixel_height = 0;
  window->damage_full = true;
  return 1;
}

int32_t dui_window_is_fullscreen(const DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window fullscreen query.");
    return 0;
  }
  return (SDL_GetWindowFlags(window->window) & SDL_WINDOW_FULLSCREEN) ? 1 : 0;
}

namespace {

// The displays of the system in the order SDL keeps them. The caller frees the
// array with SDL_free.
SDL_DisplayID* system_displays(int* out_count) {
  int count = 0;
  SDL_DisplayID* displays = SDL_GetDisplays(&count);
  if (displays == nullptr) count = 0;
  *out_count = count;
  return displays;
}

}  // namespace

int32_t dui_host_display_count(DuiHost* host) {
  SdlScope lock;
  clear_error();
  if (!host) {
    set_error("Invalid host.");
    return 0;
  }
  int count = 0;
  SDL_DisplayID* displays = system_displays(&count);
  if (displays != nullptr) SDL_free(displays);
  return count;
}

int32_t dui_host_display_bounds(
    DuiHost* host,
    int32_t index,
    DuiRect* out_bounds) {
  SdlScope lock;
  clear_error();
  if (!host || !out_bounds || index < 0) {
    set_error("Invalid display bounds arguments.");
    return 0;
  }
  int count = 0;
  SDL_DisplayID* displays = system_displays(&count);
  if (displays == nullptr || index >= count) {
    if (displays != nullptr) SDL_free(displays);
    set_error("The system has no display with this index.");
    return 0;
  }
  SDL_Rect bounds{};
  const bool read = SDL_GetDisplayBounds(displays[index], &bounds);
  SDL_free(displays);
  if (!read) {
    set_sdl_error();
    return 0;
  }
  std::memset(out_bounds, 0, sizeof(*out_bounds));
  out_bounds->struct_size = sizeof(*out_bounds);
  out_bounds->left = bounds.x;
  out_bounds->top = bounds.y;
  out_bounds->width = bounds.w;
  out_bounds->height = bounds.h;
  return 1;
}

int32_t dui_window_set_position(DuiWindow* window, int32_t x, int32_t y) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window position arguments.");
    return 0;
  }
  if (!SDL_SetWindowPosition(window->window, x, y)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_get_position(
    const DuiWindow* window,
    int32_t* out_x,
    int32_t* out_y) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window || !out_x || !out_y) {
    set_error("Invalid window position arguments.");
    return 0;
  }
  int x = 0;
  int y = 0;
  if (!SDL_GetWindowPosition(window->window, &x, &y)) {
    set_sdl_error();
    return 0;
  }
  *out_x = x;
  *out_y = y;
  return 1;
}

int32_t dui_window_get_display(const DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window display query.");
    return -1;
  }
  const SDL_DisplayID display = SDL_GetDisplayForWindow(window->window);
  if (display == 0) {
    set_sdl_error();
    return -1;
  }
  int count = 0;
  SDL_DisplayID* displays = system_displays(&count);
  int index = -1;
  if (displays != nullptr) {
    for (int item = 0; item < count; ++item) {
      if (displays[item] == display) {
        index = item;
        break;
      }
    }
    SDL_free(displays);
  }
  return index;
}

void dui_window_set_background(DuiWindow* window, uint32_t rgba) {
SdlScope lock;
  if (window) window->background_rgba = rgba;
}

namespace {

// The cursor of the system that fits the shape of the toolkit.
SDL_SystemCursor system_cursor_of(int32_t shape) {
  switch (shape) {
    case DUI_CURSOR_TEXT:
      return SDL_SYSTEM_CURSOR_TEXT;
    case DUI_CURSOR_WAIT:
      return SDL_SYSTEM_CURSOR_WAIT;
    case DUI_CURSOR_PROGRESS:
      return SDL_SYSTEM_CURSOR_PROGRESS;
    case DUI_CURSOR_CROSSHAIR:
      return SDL_SYSTEM_CURSOR_CROSSHAIR;
    case DUI_CURSOR_MOVE:
      return SDL_SYSTEM_CURSOR_MOVE;
    case DUI_CURSOR_RESIZE_HORIZONTAL:
      return SDL_SYSTEM_CURSOR_EW_RESIZE;
    case DUI_CURSOR_RESIZE_VERTICAL:
      return SDL_SYSTEM_CURSOR_NS_RESIZE;
    case DUI_CURSOR_RESIZE_TOP_LEFT:
      return SDL_SYSTEM_CURSOR_NWSE_RESIZE;
    case DUI_CURSOR_RESIZE_TOP_RIGHT:
      return SDL_SYSTEM_CURSOR_NESW_RESIZE;
    case DUI_CURSOR_POINTER:
      return SDL_SYSTEM_CURSOR_POINTER;
    case DUI_CURSOR_NOT_ALLOWED:
      return SDL_SYSTEM_CURSOR_NOT_ALLOWED;
    default:
      return SDL_SYSTEM_CURSOR_DEFAULT;
  }
}

}  // namespace

int32_t dui_window_set_cursor(DuiWindow* window, int32_t shape) {
  SdlScope lock;
  clear_error();
  if (!window) {
    set_error("Invalid window for the shape of the pointer.");
    return 0;
  }
  if (shape < 0 || shape >= DUI_CURSOR_COUNT) {
    set_error("Unknown shape of the pointer.");
    return 0;
  }
  SDL_Cursor* cursor = window->cursors[shape];
  if (!cursor) {
    cursor = SDL_CreateSystemCursor(system_cursor_of(shape));
    if (!cursor) {
      set_sdl_error();
      return 0;
    }
    window->cursors[shape] = cursor;
  }
  if (!SDL_SetCursor(cursor)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_set_title(DuiWindow* window, const char* title_utf8) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window for the title.");
    return 0;
  }
  if (!title_utf8) {
    set_error("Invalid title of the window.");
    return 0;
  }
  if (!SDL_SetWindowTitle(window->window, title_utf8)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_set_bordered(DuiWindow* window, int32_t bordered) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window for the frame of the system.");
    return 0;
  }
  if (!SDL_SetWindowBordered(window->window, bordered != 0)) {
    set_sdl_error();
    return 0;
  }
  window->bordered = bordered != 0;
  // A window with the frame of the system has the corners of the system, so
  // the corners of the window are round only while the frame is gone. The
  // frame paints the background of the window, so the next frame follows the
  // new shape of the window.
  return 1;
}

int32_t dui_window_set_drag_regions(
    DuiWindow* window,
    const double* rects,
    int32_t count) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window for the regions of the drag.");
    return 0;
  }
  if (count < 0 || (count > 0 && !rects)) {
    set_error("Invalid regions of the drag.");
    return 0;
  }
  window->drag_regions.clear();
  window->drag_regions.reserve(static_cast<size_t>(count));
  for (int32_t index = 0; index < count; index++) {
    const double* rect = rects + index * 4;
    if (rect[2] <= 0 || rect[3] <= 0) continue;
    window->drag_regions.push_back(
        DuiDragRegion{rect[0], rect[1], rect[2], rect[3]});
  }
  return 1;
}

int32_t dui_window_set_resize_border(DuiWindow* window, double thickness) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window for the border of the resize.");
    return 0;
  }
  if (!std::isfinite(thickness) || thickness < 0) {
    set_error("Invalid width of the border of the resize.");
    return 0;
  }
  window->resize_border = thickness;
  return 1;
}

int32_t dui_window_start_drag(DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window for the drag.");
    return 0;
  }
  if (!SDL_SetWindowHitTest(window->window, window_hit_test, window)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_minimize(DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window to minimize.");
    return 0;
  }
  if (!SDL_MinimizeWindow(window->window)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_maximize(DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window to maximize.");
    return 0;
  }
  if (!SDL_MaximizeWindow(window->window)) {
    set_sdl_error();
    return 0;
  }
  // A window that takes the whole screen of the display keeps the corners of
  // the system, so the rounding of the corners goes away with it. The frame
  // paints the background of the window, so the next frame follows the new
  // shape of the window.
  return 1;
}

int32_t dui_window_restore(DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid window to restore.");
    return 0;
  }
  if (!SDL_RestoreWindow(window->window)) {
    set_sdl_error();
    return 0;
  }
  // The window takes its own size again, so its corners are round again. The
  // frame paints the background of the window, so the next frame follows the
  // new shape of the window.
  return 1;
}

int32_t dui_window_is_maximized(const DuiWindow* window) {
  if (!window || !window->window) return 0;
  const SDL_WindowFlags flags = SDL_GetWindowFlags(window->window);
  return (flags & SDL_WINDOW_MAXIMIZED) ? 1 : 0;
}

int32_t dui_platform(void) {
#if defined(__APPLE__)
  return 1;
#elif defined(_WIN32)
  return 2;
#else
  return 3;
#endif
}

int32_t dui_window_start_text_input(DuiWindow* window) {
SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid text input window.");
    return 0;
  }
  if (!SDL_StartTextInput(window->window)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_stop_text_input(DuiWindow* window) {
SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid text input window.");
    return 0;
  }
  if (!SDL_StopTextInput(window->window)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_set_accessibility_tree(
    DuiWindow* window,
    const DuiAccessibleNode* nodes,
    size_t count) {
  SdlScope lock;
  clear_error();
  if (!window) {
    set_error("The window handle is not valid.");
    return 0;
  }
  std::vector<DuiAccessibleNodeData> tree;
  tree.reserve(count);
  for (size_t index = 0; index < count; index++) {
    const DuiAccessibleNode& node = nodes[index];
    DuiAccessibleNodeData data;
    data.role = node.role;
    data.parent = node.parent;
    data.flags = node.flags;
    data.left = node.left;
    data.top = node.top;
    data.width = node.width;
    data.height = node.height;
    if (node.name_utf8) {
      data.name.assign(node.name_utf8);
    }
    if (node.value_utf8) {
      data.value.assign(node.value_utf8);
    }
    tree.push_back(std::move(data));
  }
  window->accessible_nodes = std::move(tree);
#if defined(_WIN32)
  if (window->window) {
    dui_windows_update_uia(
        platform_window_handle(window->window),
        accessibility_snapshot(window));
  }
#endif
  return 1;
}

int32_t dui_window_get_accessibility_node_count(const DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window) {
    set_error("The window handle is not valid.");
    return 0;
  }
  return static_cast<int32_t>(window->accessible_nodes.size());
}

int32_t dui_window_get_accessibility_node_info(
    const DuiWindow* window,
    int32_t index,
    DuiAccessibleNodeInfo* out_info) {
  SdlScope lock;
  clear_error();
  if (!window || !out_info) {
    set_error("The window handle is not valid.");
    return 0;
  }
  if (index < 0 ||
      static_cast<size_t>(index) >= window->accessible_nodes.size()) {
    set_error("The accessible node index is out of range.");
    return 0;
  }
  const DuiAccessibleNodeData& node =
      window->accessible_nodes[static_cast<size_t>(index)];
  out_info->struct_size = sizeof(DuiAccessibleNodeInfo);
  out_info->role = node.role;
  out_info->parent = node.parent;
  out_info->flags = node.flags;
  out_info->left = node.left;
  out_info->top = node.top;
  out_info->width = node.width;
  out_info->height = node.height;
  out_info->name_length = static_cast<int32_t>(node.name.size());
  out_info->value_length = static_cast<int32_t>(node.value.size());
  return 1;
}

const char* dui_window_get_accessibility_node_name(
    const DuiWindow* window,
    int32_t index) {
  SdlScope lock;
  if (!window || index < 0 ||
      static_cast<size_t>(index) >= window->accessible_nodes.size()) {
    return nullptr;
  }
  return window->accessible_nodes[static_cast<size_t>(index)].name.c_str();
}

const char* dui_window_get_accessibility_node_value(
    const DuiWindow* window,
    int32_t index) {
  SdlScope lock;
  if (!window || index < 0 ||
      static_cast<size_t>(index) >= window->accessible_nodes.size()) {
    return nullptr;
  }
  return window->accessible_nodes[static_cast<size_t>(index)].value.c_str();
}

int32_t dui_window_text_input_active(const DuiWindow* window) {
SdlScope lock;
  clear_error();
  if (!window || !window->window) {
    set_error("Invalid text input window.");
    return -1;
  }
  return SDL_TextInputActive(window->window) ? 1 : 0;
}

int32_t dui_window_set_text_input_area(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double cursor_x) {
    SdlScope lock;
  clear_error();
  if (!window || !window->window || !std::isfinite(x) ||
      !std::isfinite(y) || !std::isfinite(width) ||
      !std::isfinite(height) || !std::isfinite(cursor_x) || width < 0 ||
      height < 0) {
    set_error("Invalid text input area arguments.");
    return 0;
  }
  SDL_Rect area{
      static_cast<int>(std::lround(content_to_window_units(window->window, x))),
      static_cast<int>(std::lround(content_to_window_units(window->window, y))),
      static_cast<int>(
          std::lround(content_to_window_units(window->window, width))),
      static_cast<int>(
          std::lround(content_to_window_units(window->window, height))),
  };
  const auto cursor = static_cast<int>(
      std::lround(content_to_window_units(window->window, cursor_x)));
  if (!SDL_SetTextInputArea(window->window, &area, cursor)) {
    set_sdl_error();
    return 0;
  }
  return 1;
}

int32_t dui_window_begin_frame(DuiWindow* window) {
SdlScope lock;
  clear_error();
  if (!window) {
    set_error("Invalid window frame arguments.");
    return 0;
  }
  // The caller names the region of the frame, and the frame paints only that
  // region. The pixels of the window may be gone, so the frame has to paint
  // the whole window, and the caller has to know that before it paints.
  const bool asked_whole = window->damage_full;
  if (!ensure_surface(window)) return 0;
  const bool whole = window->damage_full && !asked_whole;
  window->frame_active = true;
  auto* canvas = window->surface->getCanvas();
  canvas->resetMatrix();
  canvas->save();
  const auto scale = static_cast<SkScalar>(
      dui_window_get_content_scale(window));
  if (window->damage_full) {
    paint_background(window, canvas, static_cast<double>(scale));
  } else {
    // The frame paints only the region that changed, so the pixels of the
    // rest of the window stay as the last frame left them.
    const SkRect damage = SkRect::MakeLTRB(
        static_cast<SkScalar>(window->damage_left),
        static_cast<SkScalar>(window->damage_top),
        static_cast<SkScalar>(window->damage_right),
        static_cast<SkScalar>(window->damage_bottom));
    // The damaged region is cleared with a hard edge, so the pixels of the
    // region hold the background and nothing else. The frame paints the
    // controls that stand in the region, and a control that reaches over the
    // border of the region paints itself whole, so the border of the region
    // never shows up on the screen.
    canvas->save();
    canvas->clipRect(damage, SkClipOp::kIntersect, false);
    paint_background(window, canvas, static_cast<double>(scale));
    canvas->restore();
    // The raster path copies only the damaged region into the texture of the
    // window, so the drawings that leave the region are never seen. The GPU
    // path presents the whole surface of the window, so the frame itself has
    // to stay inside the region: a translucent shape that is drawn again over
    // the pixels of an earlier frame would only get lighter there.
    if (window->gpu) {
      canvas->clipRect(damage, SkClipOp::kIntersect, false);
    }
  }
  // The cache of the drawings holds the pixels of the old scale, so it starts
  // over when the window moves to a display with another scale.
  if (window->content_scale != static_cast<double>(scale)) {
    window->content_scale = static_cast<double>(scale);
    window->shape_cache.clear();
    window->shape_cache_order.clear();
    window->shape_cache_pixels = 0;
  }
  canvas->scale(scale, scale);
  // The size of the content of the window is kept, so a change of the scale
  // of the display under the window brings a new size of its pixels.
  window->content_width = window->pixel_width / static_cast<double>(scale);
  window->content_height = window->pixel_height / static_cast<double>(scale);
  // The answer tells the caller that the frame paints the whole window: the
  // number 1 means that the frame paints the region that the caller named.
  return whole ? 2 : 1;
}

int32_t dui_window_set_damage(
    DuiWindow* window,
    int32_t left,
    int32_t top,
    int32_t right,
    int32_t bottom) {
  SdlScope lock;
  clear_error();
  if (!window) {
    set_error("Invalid window damage arguments.");
    return 0;
  }
  if (left < 0) left = 0;
  if (top < 0) top = 0;
  if (right > window->pixel_width) right = window->pixel_width;
  if (bottom > window->pixel_height) bottom = window->pixel_height;
  if (right <= left || bottom <= top) {
    // An empty region means that the whole window is painted.
    window->damage_full = true;
    return 1;
  }
  window->damage_full = false;
  window->damage_left = left;
  window->damage_top = top;
  window->damage_right = right;
  window->damage_bottom = bottom;
  return 1;
}

// The place of the channels inside the 32 bits of a pixel of the window.
//
// The pixels of the window are four bytes, and the paths that blend on them
// read a pixel as one 32-bit value. The place of a channel depends on the color
// type of the surface, so every such path asks for the layout first. The
// platforms duix runs on keep the first byte of a pixel in the low bits.
struct PixelLayout {
  uint32_t red = 0;
  uint32_t green = 8;
  uint32_t blue = 16;
  uint32_t alpha = 24;
};

// Answers with false when the pixels are not four bytes that this code knows.
bool pixel_layout(SkColorType color_type, PixelLayout* layout) {
  if (layout == nullptr) return false;
  switch (color_type) {
    case kRGBA_8888_SkColorType:
      *layout = PixelLayout{0, 8, 16, 24};
      return true;
    case kBGRA_8888_SkColorType:
      *layout = PixelLayout{16, 8, 0, 24};
      return true;
    default:
      return false;
  }
}

int32_t dui_window_read_pixels(
    DuiWindow* window,
    int32_t left,
    int32_t top,
    int32_t width,
    int32_t height,
    uint32_t* out_pixels) {
  SdlScope lock;
  clear_error();
  if (!window || !window->surface || !out_pixels || width <= 0 || height <= 0) {
    set_error("Invalid window pixel arguments.");
    return 0;
  }
  if (left < 0) left = 0;
  if (top < 0) top = 0;
  if (left + width > window->pixel_width) width = window->pixel_width - left;
  if (top + height > window->pixel_height) height = window->pixel_height - top;
  if (width <= 0 || height <= 0) {
    set_error("The window has no pixels in the region.");
    return 0;
  }
  // The pixels of a window that draws with the GPU are not at hand, so Skia
  // copies them from the GPU into a buffer of this call.
  PixelLayout layout;
  const unsigned char* source = nullptr;
  size_t source_pitch = 0;
  std::vector<uint8_t> buffer;
  if (window->gpu) {
    const auto info = SkImageInfo::Make(
        width, height, kRGBA_8888_SkColorType, kPremul_SkAlphaType);
    source_pitch = static_cast<size_t>(width) * 4;
    buffer.resize(source_pitch * static_cast<size_t>(height));
    if (!window->surface->readPixels(
            info, buffer.data(), source_pitch, left, top)) {
      set_error("Skia could not read the pixels of the GPU.");
      return 0;
    }
    layout = PixelLayout{0, 8, 16, 24};
    source = buffer.data();
  } else {
    SkPixmap pixmap;
    if (!window->surface->peekPixels(&pixmap)) {
      set_error("Skia could not expose raster pixels.");
      return 0;
    }
    if (!pixel_layout(pixmap.colorType(), &layout)) {
      set_error("The window does not hold the expected pixels.");
      return 0;
    }
    source_pitch = pixmap.rowBytes();
    source = static_cast<const unsigned char*>(pixmap.addr()) +
      static_cast<size_t>(top) * source_pitch + static_cast<size_t>(left) * 4;
  }
  for (int row = 0; row < height; ++row) {
    const auto* line = source + static_cast<size_t>(row) * source_pitch;
    for (int column = 0; column < width; ++column) {
      // The pixels of the surface are four bytes in the order of its color
      // type, and the alpha is multiplied into the colors.
      const auto* pixel = line + static_cast<size_t>(column) * 4;
      const auto red = pixel[layout.red / 8];
      const auto green = pixel[layout.green / 8];
      const auto blue = pixel[layout.blue / 8];
      const auto alpha = pixel[layout.alpha / 8];
      out_pixels[static_cast<size_t>(row) * width + column] =
        (static_cast<uint32_t>(alpha) << 24) |
        (static_cast<uint32_t>(red) << 16) |
        (static_cast<uint32_t>(green) << 8) |
        static_cast<uint32_t>(blue);
    }
  }
  return 1;
}

int32_t dui_window_set_cache_enabled(DuiWindow* window, int32_t enabled) {
  SdlScope lock;
  clear_error();
  if (!window) {
    set_error("Invalid window cache arguments.");
    return 0;
  }
  window->cache_enabled = enabled != 0;
  if (!window->cache_enabled) {
    window->shape_cache.clear();
    window->shape_cache_order.clear();
    window->shape_cache_pixels = 0;
  }
  return 1;
}

int32_t dui_window_push_clip_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height) {
    SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface ||
      !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(width) ||
      !std::isfinite(height) || width < 0 || height < 0) {
    set_error("Invalid clip rectangle arguments or no active frame.");
    return 0;
  }
  auto* canvas = window->surface->getCanvas();
  canvas->save();
  canvas->clipRect(
      SkRect::MakeXYWH(x, y, width, height), SkClipOp::kIntersect, true);
  return 1;
}

int32_t dui_window_pop_clip(DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface) {
    set_error("Cannot restore clip without an active frame.");
    return 0;
  }
  window->surface->getCanvas()->restore();
  return 1;
}

int32_t dui_window_push_clip_rrect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y) {
  SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface ||
      !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(width) ||
      !std::isfinite(height) || !std::isfinite(radius_x) ||
      !std::isfinite(radius_y) || width < 0 || height < 0 || radius_x < 0 ||
      radius_y < 0) {
    set_error("Invalid clip rectangle arguments or no active frame.");
    return 0;
  }
  auto* canvas = window->surface->getCanvas();
  canvas->save();
  const SkRect rect = SkRect::MakeXYWH(x, y, width, height);
  // The radius of a corner cannot be greater than the half of the side it
  // belongs to, or the corners of the shape would meet each other.
  const SkRRect rrect = SkRRect::MakeRectXY(
      rect,
      std::min(radius_x, width / 2),
      std::min(radius_y, height / 2));
  canvas->clipRRect(rrect, SkClipOp::kIntersect, true);
  return 1;
}

int32_t dui_window_push_clip_squircle(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y,
    double smoothing) {
  SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface ||
      !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(width) ||
      !std::isfinite(height) || !std::isfinite(radius_x) ||
      !std::isfinite(radius_y) || !std::isfinite(smoothing) || width < 0 ||
      height < 0 || radius_x < 0 || radius_y < 0 || smoothing < 0 ||
      smoothing > 1) {
    set_error("Invalid clip rectangle arguments or no active frame.");
    return 0;
  }
  auto* canvas = window->surface->getCanvas();
  canvas->save();
  const SkRect rect = SkRect::MakeXYWH(x, y, width, height);
  SkPath path;
  dui::squircle_path(&path, rect, radius_x, radius_y, smoothing);
  canvas->clipPath(path, SkClipOp::kIntersect, true);
  return 1;
}

int32_t dui_window_set_corner_radius(DuiWindow* window, double radius) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window || !std::isfinite(radius) || radius < 0) {
    set_error("Invalid window or radius of the corners.");
    return 0;
  }
  window->corner_radius = radius;
  // The frame paints the background of the window, so the next frame follows
  // the new radius of the corners.
  return 1;
}

int32_t dui_window_set_corner_smoothing(DuiWindow* window, double smoothing) {
  SdlScope lock;
  clear_error();
  if (!window || !window->window || !std::isfinite(smoothing) || smoothing < 0 ||
      smoothing > 1) {
    set_error("Invalid window or smoothing of the corners.");
    return 0;
  }
  window->corner_smoothing = smoothing;
  // The frame paints the background of the window, so the next frame follows
  // the new smoothing of the corners.
  return 1;
}

int32_t dui_window_push_transform(
    DuiWindow* window,
    double a,
    double b,
    double c,
    double d,
    double e,
    double f) {
  SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface ||
      !std::isfinite(a) || !std::isfinite(b) || !std::isfinite(c) ||
      !std::isfinite(d) || !std::isfinite(e) || !std::isfinite(f)) {
    set_error("Invalid transform arguments or no active frame.");
    return 0;
  }
  auto* canvas = window->surface->getCanvas();
  canvas->save();
  SkMatrix matrix;
  matrix.setAll(
      static_cast<SkScalar>(a),
      static_cast<SkScalar>(b),
      static_cast<SkScalar>(c),
      static_cast<SkScalar>(d),
      static_cast<SkScalar>(e),
      static_cast<SkScalar>(f),
      0,
      0,
      1);
  canvas->concat(matrix);
  return 1;
}

int32_t dui_window_pop_transform(DuiWindow* window) {
  SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface) {
    set_error("Cannot restore transform without an active frame.");
    return 0;
  }
  window->surface->getCanvas()->restore();
  return 1;
}

// The blend mode of the paint.
SkBlendMode blend_mode_for(int32_t mode) {
  switch (mode) {
    case 1:
      return SkBlendMode::kScreen;
    case 2:
      return SkBlendMode::kMultiply;
    case 3:
      return SkBlendMode::kPlus;
    case 4:
      return SkBlendMode::kDifference;
    case 5:
      return SkBlendMode::kLighten;
    case 6:
      return SkBlendMode::kDarken;
    case 7:
      return SkBlendMode::kOverlay;
    default:
      return SkBlendMode::kSrcOver;
  }
}

// Whether the paint carries a linear gradient.
bool has_gradient(const DuiPaint* paint) {
  if (paint == nullptr || paint->gradient_stop_count <= 0) return false;
  return std::isfinite(paint->gradient_x0) && std::isfinite(paint->gradient_y0) &&
      std::isfinite(paint->gradient_x1) && std::isfinite(paint->gradient_y1);
}

// The opacity of the paint, kept inside zero and one.
double paint_opacity(const DuiPaint* paint) {
  double opacity = paint->opacity;
  if (!std::isfinite(opacity)) opacity = 1.0;
  return std::clamp(opacity, 0.0, 1.0);
}

// The paint of a shape: the color with its transparency, the stroke and the
// blend mode. A paint with a gradient is filled with the gradient instead of
// the color, and the opacity multiplies the alpha of the stops.
SkPaint make_paint(const DuiPaint* paint) {
  SkPaint result;
  result.setAntiAlias(true);
  if (paint == nullptr) return result;
  const double opacity = paint_opacity(paint);
  result.setBlendMode(blend_mode_for(paint->blend_mode));
  if (has_gradient(paint)) {
    const int count =
        std::min<int>(paint->gradient_stop_count, DUI_GRADIENT_MAX_STOPS);
    SkColor4f colors[DUI_GRADIENT_MAX_STOPS];
    SkScalar positions[DUI_GRADIENT_MAX_STOPS];
    for (int index = 0; index < count; index++) {
      const uint32_t rgba = paint->gradient_colors[index];
      colors[index] = SkColor4f::FromColor(SkColorSetARGB(
          SkColorGetA(rgba),
          SkColorGetR(rgba),
          SkColorGetG(rgba),
          SkColorGetB(rgba)));
      const double position = paint->gradient_positions[index];
      positions[index] = static_cast<SkScalar>(
          std::isfinite(position) ? std::clamp(position, 0.0, 1.0) : 0.0);
    }
    const SkPoint points[2] = {
        SkPoint::Make(
            static_cast<float>(paint->gradient_x0),
            static_cast<float>(paint->gradient_y0)),
        SkPoint::Make(
            static_cast<float>(paint->gradient_x1),
            static_cast<float>(paint->gradient_y1))};
    const SkGradient::Colors color_data(
        SkSpan<const SkColor4f>(colors, count),
        SkSpan<const SkScalar>(positions, count),
        SkTileMode::kClamp);
    const SkGradient gradient(color_data, SkGradient::Interpolation());
    result.setShader(SkShaders::LinearGradient(points, gradient));
    result.setAlphaf(static_cast<SkScalar>(opacity));
  } else {
    uint8_t alpha = SkColorGetA(paint->rgba);
    if (opacity < 1.0) {
      alpha = static_cast<uint8_t>(std::lround(alpha * opacity));
    }
    result.setColor(SkColorSetARGB(
        alpha,
        SkColorGetR(paint->rgba),
        SkColorGetG(paint->rgba),
        SkColorGetB(paint->rgba)));
  }
  if (std::isfinite(paint->stroke_width) && paint->stroke_width > 0) {
    result.setStyle(SkPaint::kStroke_Style);
    result.setStrokeWidth(static_cast<SkScalar>(paint->stroke_width));
    result.setStrokeJoin(SkPaint::kRound_Join);
    result.setStrokeCap(SkPaint::kRound_Cap);
  }
  return result;
}

// Whether the paint carries a shadow.
bool has_shadow(const DuiPaint* paint) {
  if (paint == nullptr || paint->shadow_rgba == 0) return false;
  return paint->shadow_blur > 0 || paint->shadow_dx != 0 ||
      paint->shadow_dy != 0;
}

// The paint of the shadow: the silhouette of the shape, blurred and shifted.
//
// The scale of the blur is the share of the blur that the painting keeps: a
// shadow that is drawn in a smaller size is blurred in a smaller size, so it
// is as soft as the shadow of the full size when it is stretched back.
SkPaint make_shadow_paint(const DuiPaint* paint, double blur_scale = 1.0) {
  SkPaint result = make_paint(paint);
  result.setStyle(SkPaint::kFill_Style);
  result.setShader(nullptr);
  // The shadow fades with the shape it falls from, the way the glow does.
  uint8_t alpha = SkColorGetA(paint->shadow_rgba);
  const double opacity = paint_opacity(paint);
  if (opacity < 1.0) {
    alpha = static_cast<uint8_t>(std::lround(alpha * opacity));
  }
  result.setColor(SkColorSetARGB(
      alpha,
      SkColorGetR(paint->shadow_rgba),
      SkColorGetG(paint->shadow_rgba),
      SkColorGetB(paint->shadow_rgba)));
  if (paint->shadow_blur > 0) {
    // The blur of Skia is the standard deviation, the radius of the shadow is
    // twice it.
    const auto sigma = static_cast<SkScalar>(paint->shadow_blur / 2 * blur_scale);
    result.setMaskFilter(SkMaskFilter::MakeBlur(
        kNormal_SkBlurStyle, sigma, false));
  }
  return result;
}

// Whether the paint carries an outer glow.
bool has_glow(const DuiPaint* paint) {
  if (paint == nullptr || paint->glow_rgba == 0) return false;
  return paint->glow_blur > 0 || paint->glow_width > 0;
}

// The width of the outline of the glow. A glow width of zero takes the stroke
// width of the paint, and a paint that fills takes a hairline.
double glow_stroke_width(const DuiPaint* paint) {
  double width = paint->glow_width;
  if (!std::isfinite(width) || width <= 0) {
    width = std::isfinite(paint->stroke_width) && paint->stroke_width > 0
        ? paint->stroke_width
        : 1.0;
  }
  return width;
}

// The paint of the glow: the outline of the shape, blurred. A glow width of
// zero takes the stroke width of the paint, and a paint that fills takes a
// hairline.
SkPaint make_glow_paint(const DuiPaint* paint) {
  SkPaint result;
  result.setAntiAlias(true);
  result.setStyle(SkPaint::kStroke_Style);
  result.setStrokeWidth(static_cast<SkScalar>(glow_stroke_width(paint)));
  result.setStrokeJoin(SkPaint::kRound_Join);
  result.setStrokeCap(SkPaint::kRound_Cap);
  uint8_t alpha = SkColorGetA(paint->glow_rgba);
  const double opacity = paint_opacity(paint);
  if (opacity < 1.0) {
    alpha = static_cast<uint8_t>(std::lround(alpha * opacity));
  }
  result.setColor(SkColorSetARGB(
      alpha,
      SkColorGetR(paint->glow_rgba),
      SkColorGetG(paint->glow_rgba),
      SkColorGetB(paint->glow_rgba)));
  if (std::isfinite(paint->glow_blur) && paint->glow_blur > 0) {
    const auto sigma = static_cast<SkScalar>(paint->glow_blur / 2);
    result.setMaskFilter(SkMaskFilter::MakeBlur(
        kNormal_SkBlurStyle, sigma, false));
  }
  return result;
}

// Draws the shape twice: the shadow under it and the shape itself.
template <typename Draw>
void draw_with_shadow(
    SkCanvas* canvas,
    const DuiPaint* paint,
    const Draw& draw) {
  if (has_shadow(paint)) {
    canvas->save();
    canvas->translate(
        static_cast<SkScalar>(paint->shadow_dx),
        static_cast<SkScalar>(paint->shadow_dy));
    draw(canvas, make_shadow_paint(paint));
    canvas->restore();
  }
  draw(canvas, make_paint(paint));
}

// The number of the times the shadow of a shape is drawn smaller than the
// shape and is stretched back afterwards.
constexpr int kShadowReduction = 4;

// The smallest size of a shape in the pixels of the window whose shadow is
// drawn in a smaller size. A shape that is smaller than that has no room for
// a shadow that keeps its shape.
constexpr SkScalar kShadowMinShapeSize = 16;

// Whether the paint of a shape covers the pixels under it whole.
//
// The shadow of a shape is only seen around the shape, because the shape
// covers the pixels under it. A shape that lets the pixels under it through
// needs the shadow under it, so the shadow of such a shape is stretched back
// over the whole shape. A shape that is stroked instead of filled does not
// cover the pixels under it either.
bool paint_covers_under(const DuiPaint* paint) {
  if (paint == nullptr) return false;
  if (paint_opacity(paint) < 1.0) return false;
  if (std::isfinite(paint->stroke_width) && paint->stroke_width > 0) {
    return false;
  }
  if (has_gradient(paint)) {
    const int count =
      std::min<int>(paint->gradient_stop_count, DUI_GRADIENT_MAX_STOPS);
    for (int index = 0; index < count; index++) {
      if (SkColorGetA(paint->gradient_colors[index]) != 0xFF) return false;
    }
    return true;
  }
  return SkColorGetA(paint->rgba) == 0xFF;
}

// The parts of the window that hold the shadow of a shape.
//
// The shadow of a shape is only seen around the shape, because the shape
// covers the pixels under it. The parts are the frame around the shape, and
// the shadow is stretched back only into the frame. The stretch of the shadow
// costs as much as the pixels of the frame, so the frame keeps the shadow
// cheap.
//
// The corners of a rounded shape stand apart from the frame: the shape curves
// away from the corner of its box, and the shadow is seen there too. The
// corners get a part of their own, and the cut of that part lies inside the
// shape, where the shape covers it.
struct DuiShadowParts {
  SkRect rects[8];
  int count = 0;
};

DuiShadowParts shadow_parts(
    const SkRect& bounds,
    double margin_x,
    double margin_y,
    double radius_x,
    double radius_y,
    bool around) {
  DuiShadowParts parts;
  if (!around) {
    auto whole = bounds;
    whole.outset(margin_x, margin_y);
    parts.rects[0] = whole;
    parts.count = 1;
    return parts;
  }
  // The frame is four parts that do not lie over each other: the upper and
  // the lower part reach over the corners, and the left and the right part
  // stand between them.
  parts.rects[0] = SkRect::MakeLTRB(
      bounds.left() - margin_x,
      bounds.top() - margin_y,
      bounds.right() + margin_x,
      bounds.top());
  parts.rects[1] = SkRect::MakeLTRB(
      bounds.left() - margin_x,
      bounds.bottom(),
      bounds.right() + margin_x,
      bounds.bottom() + margin_y);
  parts.rects[2] = SkRect::MakeLTRB(
      bounds.left() - margin_x,
      bounds.top(),
      bounds.left(),
      bounds.bottom());
  parts.rects[3] = SkRect::MakeLTRB(
      bounds.right(),
      bounds.top(),
      bounds.right() + margin_x,
      bounds.bottom());
  parts.count = 4;
  // The corners of a rounded shape: the shadow is seen between the curve and
  // the corner of the box of the shape.
  if (radius_x > 0 && radius_y > 0) {
    parts.rects[4] = SkRect::MakeLTRB(
        bounds.left(),
        bounds.top(),
        bounds.left() + radius_x,
        bounds.top() + radius_y);
    parts.rects[5] = SkRect::MakeLTRB(
        bounds.right() - radius_x,
        bounds.top(),
        bounds.right(),
        bounds.top() + radius_y);
    parts.rects[6] = SkRect::MakeLTRB(
        bounds.left(),
        bounds.bottom() - radius_y,
        bounds.left() + radius_x,
        bounds.bottom());
    parts.rects[7] = SkRect::MakeLTRB(
        bounds.right() - radius_x,
        bounds.bottom() - radius_y,
        bounds.right(),
        bounds.bottom());
    parts.count = 8;
  }
  return parts;
}

// Draws the shadow of a shape in a smaller size and stretches it back.
//
// The blur of the shadow is the most expensive part of the drawing of a
// shape, and the blur does not need the pixels of the full size of the shape:
// a shadow that is drawn a quarter as big and is stretched back looks the same
// and costs a sixteenth of the pixels.
//
// The shadow is only seen around the shape, because the shape covers the
// pixels under it, so the shadow is stretched back only into the frame around
// the shape. The frame keeps the stretch of the shadow cheap.
//
// The shadow is drawn on an empty surface and put back on the window, so a
// paint with a blend mode keeps its shadow in the full size of the shape: the
// blend mode mixes the shadow with the pixels under it.
//
// Returns false when the shadow cannot be drawn in a smaller size, and the
// caller draws the shadow in the full size of the shape then.
template <typename Draw>
bool draw_shadow_smaller(
    SkCanvas* canvas,
    DuiWindow* window,
    const DuiPaint* paint,
    const SkRect& bounds,
    double radius_x,
    double radius_y,
    const Draw& draw) {
  if (window == nullptr || paint == nullptr || window->surface == nullptr) {
    return false;
  }
  // The blur of a shadow costs a fraction of a millisecond on the GPU, so the
  // shadow is drawn at its own size there.
  if (window->gpu) return false;
  // The shadow is mixed with the pixels under it when the paint has a blend
  // mode, and a shadow that is drawn on an empty surface keeps no mix.
  if (paint->blend_mode != 0) return false;
  const double blur = paint->shadow_blur;
  if (!std::isfinite(blur) || blur <= 0) return false;
  if (!std::isfinite(paint->shadow_dx) ||
      !std::isfinite(paint->shadow_dy)) {
    return false;
  }
  // The matrix that maps the place of the shape to the pixels of the window.
  const auto matrix = canvas->getLocalToDeviceAs3x3();
  SkRect device_bounds;
  if (!matrix.mapRect(&device_bounds, bounds)) return false;
  // The shape keeps its shape in the smaller drawing, so a small shape keeps
  // its shadow in the full size.
  if (device_bounds.width() < kShadowMinShapeSize ||
      device_bounds.height() < kShadowMinShapeSize) {
    return false;
  }
  // The blur of Skia is the standard deviation, and the shadow spreads over
  // three of them. The blur is given in the units of the shape, so the room of
  // the blur in the pixels of the window follows the scale of the matrix: a
  // window that is drawn larger than its logical size has a larger shadow.
  const auto sigma = static_cast<SkScalar>(blur / 2);
  const auto spread_x = static_cast<SkScalar>(
      3 * sigma * std::hypot(matrix.getScaleX(), matrix.getSkewX()));
  const auto spread_y = static_cast<SkScalar>(
      3 * sigma * std::hypot(matrix.getScaleY(), matrix.getSkewY()));
  // The shadow stands beside the shape, so the shadow covers the place of the
  // shape, the place of the shift and the room of the blur.
  const auto offset = matrix.mapVector(
      static_cast<SkScalar>(paint->shadow_dx),
      static_cast<SkScalar>(paint->shadow_dy));
  const auto region = SkRect::MakeLTRB(
      device_bounds.left() + offset.x() - spread_x,
      device_bounds.top() + offset.y() - spread_y,
      device_bounds.right() + offset.x() + spread_x,
      device_bounds.bottom() + offset.y() + spread_y);
  const auto left = static_cast<int32_t>(std::floor(region.left()));
  const auto top = static_cast<int32_t>(std::floor(region.top()));
  const auto right = static_cast<int32_t>(std::ceil(region.right()));
  const auto bottom = static_cast<int32_t>(std::ceil(region.bottom()));
  const auto width = right - left;
  const auto height = bottom - top;
  if (width <= 0 || height <= 0) return false;
  const auto small_width =
    (width + kShadowReduction - 1) / kShadowReduction;
  const auto small_height =
    (height + kShadowReduction - 1) / kShadowReduction;
  // The surface of the smaller shadow grows with the shadow, so it is made
  // again only when a bigger shadow needs it.
  if (!window->shadow_surface ||
      window->shadow_surface->width() < small_width ||
      window->shadow_surface->height() < small_height) {
    const auto& info = window->surface->imageInfo();
    window->shadow_surface = SkSurfaces::Raster(SkImageInfo::Make(
        small_width,
        small_height,
        info.colorType(),
        info.alphaType()));
  }
  if (!window->shadow_surface) return false;
  auto* small_canvas = window->shadow_surface->getCanvas();
  // The smaller surface holds the part of the window that the shadow covers,
  // so the pixels of the smaller surface are the pixels of the window in a
  // quarter of their size.
  const auto small_matrix = SkMatrix::MakeAll(
      matrix.getScaleX() / kShadowReduction,
      matrix.getSkewX() / kShadowReduction,
      (matrix.getTranslateX() - left) / kShadowReduction,
      matrix.getSkewY() / kShadowReduction,
      matrix.getScaleY() / kShadowReduction,
      (matrix.getTranslateY() - top) / kShadowReduction,
      0,
      0,
      1);
  // The shadow is drawn on an empty surface.
  small_canvas->save();
  small_canvas->resetMatrix();
  small_canvas->clipRect(
      SkRect::MakeXYWH(0, 0, small_width, small_height),
      SkClipOp::kIntersect,
      false);
  small_canvas->clear(0x00000000);
  small_canvas->restore();
  // The shadow is blurred in the smaller size, so the shadow is as soft as the
  // shadow of the full size when it is stretched back.
  small_canvas->save();
  small_canvas->setMatrix(small_matrix);
  small_canvas->translate(
      static_cast<SkScalar>(paint->shadow_dx),
      static_cast<SkScalar>(paint->shadow_dy));
  draw(small_canvas, make_shadow_paint(paint, 1.0 / kShadowReduction));
  small_canvas->restore();
  auto image = window->shadow_surface->makeImageSnapshot(
      SkIRect::MakeXYWH(0, 0, small_width, small_height));
  if (!image) return false;
  // The smaller drawing is stretched back over the parts of the window that
  // hold the shadow.
  SkMatrix inverse;
  if (!matrix.invert(&inverse)) return false;
  const auto parts = shadow_parts(
      device_bounds,
      spread_x + std::abs(offset.x()),
      spread_y + std::abs(offset.y()),
      matrix.mapVector(static_cast<SkScalar>(radius_x), 0).x(),
      matrix.mapVector(0, static_cast<SkScalar>(radius_y)).y(),
      paint_covers_under(paint));
  for (int index = 0; index < parts.count; index++) {
    const auto device_rect = parts.rects[index];
    SkRect destination;
    if (!inverse.mapRect(&destination, device_rect)) continue;
    // The place of the part in the smaller drawing.
    const auto source = SkRect::MakeXYWH(
        (device_rect.left() - left) / kShadowReduction,
        (device_rect.top() - top) / kShadowReduction,
        device_rect.width() / kShadowReduction,
        device_rect.height() / kShadowReduction);
    canvas->drawImageRect(
        image,
        source,
        destination,
        SkSamplingOptions(SkFilterMode::kLinear, SkMipmapMode::kNone),
        nullptr,
        SkCanvas::kFast_SrcRectConstraint);
  }
  return true;
}

// Draws the shape three times: the shadow under it, the glow around its
// outline and the shape itself.
//
// The shadow of the shape is drawn in a smaller size and is stretched back,
// so the blur of the shadow costs a fraction of the pixels of the shape. The
// bounds are the place of the shape, so the shadow knows where it stands.
template <typename Draw>
void draw_shape_with_effects(
    SkCanvas* canvas,
    DuiWindow* window,
    const DuiPaint* paint,
    const SkRect& bounds,
    double radius_x,
    double radius_y,
    const Draw& draw) {
  if (has_shadow(paint) &&
      !draw_shadow_smaller(
          canvas,
          window,
          paint,
          bounds,
          radius_x,
          radius_y,
          draw)) {
    canvas->save();
    canvas->translate(
        static_cast<SkScalar>(paint->shadow_dx),
        static_cast<SkScalar>(paint->shadow_dy));
    draw(canvas, make_shadow_paint(paint));
    canvas->restore();
  }
  if (has_glow(paint)) {
    draw(canvas, make_glow_paint(paint));
  }
  draw(canvas, make_paint(paint));
}

// Draws the shape three times: the shadow under it, the glow around its
// outline and the shape itself.
template <typename Draw>
void draw_with_effects(
    SkCanvas* canvas,
    const DuiPaint* paint,
    const Draw& draw) {
  if (has_shadow(paint)) {
    canvas->save();
    canvas->translate(
        static_cast<SkScalar>(paint->shadow_dx),
        static_cast<SkScalar>(paint->shadow_dy));
    draw(canvas, make_shadow_paint(paint));
    canvas->restore();
  }
  if (has_glow(paint)) {
    draw(canvas, make_glow_paint(paint));
  }
  draw(canvas, make_paint(paint));
}

// The paint with the gradient at the origin of the shape.
//
// The gradient of a paint runs in the coordinates of the window, but the
// drawing of a shape keeps the place of the gradient relative to the shape:
// the shadow and the glow are drawn beside the shape, and the gradient of the
// shape keeps its place beside it. So the gradient is moved to the origin of
// the shape, and the picture of the shape holds the same pixels wherever the
// shape stands.
DuiPaint paint_at_origin(
    const DuiPaint* paint,
    double origin_x,
    double origin_y) {
  DuiPaint result = paint != nullptr ? *paint : DuiPaint();
  if (paint != nullptr && has_gradient(paint)) {
    result.gradient_x0 -= origin_x;
    result.gradient_y0 -= origin_y;
    result.gradient_x1 -= origin_x;
    result.gradient_y1 -= origin_y;
  }
  return result;
}

// The number of the drawings that the cache of a window holds.
constexpr size_t kShapeCacheEntryLimit = 512;
// The number of the pixels that the cache of a window may hold.
constexpr size_t kShapeCachePixelLimit = 4 * 1024 * 1024;

// The number of the pixels that the cache of a window may hold.
//
// The drawing of a shape that covers the whole window is as big as the window
// itself, so the budget of the cache grows with the window. The floor keeps
// the budget of a small window, where the drawings of the shapes are small.
size_t shape_cache_limit(const DuiWindow* window) {
  const auto pixels = static_cast<size_t>(window->pixel_width) *
    static_cast<size_t>(window->pixel_height);
  return std::max(kShapeCachePixelLimit, pixels * 2);
}

// Drops the drawings that the window does not need any more.
//
// The cache keeps the drawings in the order of their use, and a full cache
// drops the drawing that was used the longest time ago. A shape that moves,
// like the handle of a scroll bar, draws a new drawing in every frame, and
// the drawing it used before is of no use any more, so it does not push the
// drawings of the other shapes out of the cache.
void evict_shape_cache(DuiWindow* window, size_t wanted_pixels) {
  auto& cache = window->shape_cache;
  auto& order = window->shape_cache_order;
  const auto drop_the_last = [&cache, &order, window]() {
    const auto key = order.back();
    order.pop_back();
    const auto found = cache.find(key);
    if (found == cache.end()) return;
    window->shape_cache_pixels -= found->second.pixels;
    cache.erase(found);
    window->shape_cache_evictions++;
  };
  while (cache.size() >= kShapeCacheEntryLimit && !order.empty()) {
    drop_the_last();
  }
  while (window->shape_cache_pixels + wanted_pixels > shape_cache_limit(window) &&
      !order.empty()) {
    drop_the_last();
  }
}

// The space around the shape that the shadow, the glow and the stroke take.
double shape_margin(const DuiPaint* paint) {
  double margin = 0;
  if (has_shadow(paint)) {
    // The blur of Skia is the standard deviation, the radius of the shadow is
    // twice it, and the blur spreads over three of them.
    margin += 3 * (paint->shadow_blur / 2) +
      std::abs(paint->shadow_dx) + std::abs(paint->shadow_dy);
  }
  if (has_glow(paint)) {
    // The glow is the outline of the shape, blurred.
    margin += 3 * (paint->glow_blur / 2) + glow_stroke_width(paint) / 2;
  }
  if (std::isfinite(paint->stroke_width) && paint->stroke_width > 0) {
    // The stroke of the shape lies half of its width outside of the shape.
    margin += paint->stroke_width / 2;
  }
  return margin + 2;
}

// The key of the drawing of a shape.
DuiShapeKey make_shape_key(
    const DuiPaint* paint,
    const SkRect& rect,
    DuiShapeKind kind,
    double radius_x,
    double radius_y,
    double smoothing,
    double scale) {
  DuiShapeKey key;
  key.kind = static_cast<int32_t>(kind);
  key.scale = static_cast<int32_t>(std::lround(scale * 1000));
  // The drawing of a shape does not depend on the place of the shape, so the
  // key holds the size of the shape and the part of its place that decides the
  // pixels of its edges.
  key.width = rect.width();
  key.height = rect.height();
  const auto left_device = rect.left() * scale;
  const auto top_device = rect.top() * scale;
  key.frac_x = left_device - std::floor(left_device);
  key.frac_y = top_device - std::floor(top_device);
  key.radius_x = radius_x;
  key.radius_y = radius_y;
  key.smoothing = smoothing;
  if (paint != nullptr) {
    key.rgba = paint->rgba;
    key.stroke_width = paint->stroke_width;
    key.opacity = paint->opacity;
    key.blend_mode = paint->blend_mode;
    key.shadow_rgba = paint->shadow_rgba;
    key.shadow_blur = paint->shadow_blur;
    key.shadow_dx = paint->shadow_dx;
    key.shadow_dy = paint->shadow_dy;
    key.glow_rgba = paint->glow_rgba;
    key.glow_blur = paint->glow_blur;
    key.glow_width = paint->glow_width;
    key.gradient_stop_count = paint->gradient_stop_count;
    key.gradient_x0 = paint->gradient_x0;
    key.gradient_y0 = paint->gradient_y0;
    key.gradient_x1 = paint->gradient_x1;
    key.gradient_y1 = paint->gradient_y1;
    for (int index = 0; index < DUI_GRADIENT_MAX_STOPS; index++) {
      key.gradient_positions[index] = paint->gradient_positions[index];
      key.gradient_colors[index] = paint->gradient_colors[index];
    }
  }
  return key;
}

// The size of the drawing of a shape.
//
// The drawing holds the shape and the room that its shadow, its glow and its
// stroke take around it.
void shape_image_size(
    const SkRect& rect,
    double margin,
    double scale,
    int32_t* out_width,
    int32_t* out_height) {
  const auto margin_device =
    static_cast<int32_t>(std::ceil(margin * scale)) + 2;
  *out_width =
    static_cast<int32_t>(std::ceil(rect.width() * scale)) +
    2 * margin_device + 2;
  *out_height =
    static_cast<int32_t>(std::ceil(rect.height() * scale)) +
    2 * margin_device + 2;
}

// Renders a shape with its shadow and its glow into an image.
//
// The image holds the drawing of the shape, and the place of the image in the
// window is given back. The shape keeps the part of a pixel that it has in
// the window, so the drawing of the cache is the same drawing as the drawing
// of the window. The image may be larger than the window: a shape that spans
// the whole window draws the same pixels in every frame, so its drawing is
// worth keeping. The budget of the cache is the limit of the size of an image.
sk_sp<SkImage> render_shape_image(
    DuiWindow* window,
    const SkImageInfo& base_info,
    const DuiPaint* paint,
    const SkRect& rect,
    DuiShapeKind kind,
    double radius_x,
    double radius_y,
    double smoothing,
    double scale,
    double margin,
    double frac_x,
    double frac_y,
    int32_t* out_left,
    int32_t* out_top) {
  const auto margin_device =
    static_cast<int32_t>(std::ceil(margin * scale)) + 2;
  const auto width =
    static_cast<int32_t>(std::ceil(rect.width() * scale)) +
    2 * margin_device + 2;
  const auto height =
    static_cast<int32_t>(std::ceil(rect.height() * scale)) +
    2 * margin_device + 2;
  if (width <= 0 || height <= 0) return nullptr;
  // The surface of the window is made without a color space, so the drawing of
  // the cache uses the same color space as the surface of the window.
  const auto info = SkImageInfo::Make(
      width,
      height,
      base_info.colorType(),
      base_info.alphaType());
  auto surface = window->gpu ? window->gpu->make_target(info)
                            : SkSurfaces::Raster(info);
  if (!surface) return nullptr;
  auto canvas = surface->getCanvas();
  canvas->clear(0x00000000);
  // The shape is drawn at the origin of the image, so the image holds the same
  // pixels wherever the shape stands.
  const auto shape = SkRect::MakeXYWH(0, 0, rect.width(), rect.height());
  canvas->scale(static_cast<SkScalar>(scale), static_cast<SkScalar>(scale));
  canvas->translate(
      (margin_device + frac_x) / scale,
      (margin_device + frac_y) / scale);
  draw_shape_with_effects(
      canvas,
      window,
      paint,
      shape,
      radius_x,
      radius_y,
      [shape, kind, radius_x, radius_y, smoothing](
          SkCanvas* target, const SkPaint& v) {
        if (kind == DuiShapeKind::kSquircle) {
          SkPath path;
          dui::squircle_path(
              &path, shape, radius_x, radius_y, smoothing);
          target->drawPath(path, v);
          return;
        }
        if (kind == DuiShapeKind::kRounded) {
          const auto rrect = SkRRect::MakeRectXY(
            shape,
            static_cast<SkScalar>(radius_x),
            static_cast<SkScalar>(radius_y));
          target->drawRRect(rrect, v);
          return;
        }
        target->drawRect(shape, v);
      });
  // The image stands at the margin around the shape, so the place of the image
  // beside the shape is the margin itself.
  *out_left = -margin_device;
  *out_top = -margin_device;
  return surface->makeImageSnapshot();
}

// Fills a rectangle of the window with a translucent solid colour.
//
// The raster fill of Skia is slow for a colour that is not opaque: a rectangle
// that covers the whole window of a display with a scale of two takes more
// than a hundred milliseconds there, while an opaque rectangle takes a
// fraction of a millisecond. The veil of a dialog is such a rectangle, and it
// is drawn in every frame. The pixels of the window are at hand, so a
// translucent rectangle that falls on whole pixels is blended here.
//
// The method answers with false when the rectangle has to go through Skia: a
// paint with a gradient, a shadow, a glow, a stroke or a blend mode, a canvas
// with a turn or a skew, a clip that is not a rectangle, a rectangle whose
// edges do not fall on the pixels of the window, and a canvas that is not the
// canvas of the window.
bool fill_translucent_rect(
    SkCanvas* canvas,
    DuiWindow* window,
    const DuiPaint* paint,
    const SkRect& rect) {
  if (paint == nullptr || window == nullptr || window->surface == nullptr) {
    return false;
  }
  // The pixels of a window that draws with the GPU are not at hand.
  if (window->gpu) return false;
  if (canvas != window->surface->getCanvas()) return false;
  if (paint->blend_mode != 0) return false;
  if (has_gradient(paint) || has_shadow(paint) || has_glow(paint)) return false;
  if (std::isfinite(paint->stroke_width) && paint->stroke_width > 0) {
    return false;
  }
  uint32_t alpha = SkColorGetA(paint->rgba);
  const double opacity = paint_opacity(paint);
  if (opacity < 1.0) {
    alpha = static_cast<uint32_t>(std::lround(alpha * opacity));
  }
  // An opaque rectangle is a copy of the colour, and Skia does it at once.
  if (alpha >= 255) return false;
  // A fully transparent rectangle paints nothing.
  if (alpha == 0) return true;

  const auto matrix = canvas->getLocalToDeviceAs3x3();
  if (!matrix.isScaleTranslate()) return false;
  SkRect device;
  if (!matrix.mapRect(&device, rect)) return false;
  if (!device.isFinite()) return false;
  const auto left = std::floor(device.left());
  const auto top = std::floor(device.top());
  const auto right = std::floor(device.right());
  const auto bottom = std::floor(device.bottom());
  if (device.left() != left || device.top() != top ||
      device.right() != right || device.bottom() != bottom) {
    return false;
  }
  if (!canvas->isClipRect()) return false;

  SkPixmap pixmap;
  if (!window->surface->peekPixels(&pixmap)) return false;
  PixelLayout layout;
  if (!pixel_layout(pixmap.colorType(), &layout) ||
      pixmap.alphaType() != kPremul_SkAlphaType) {
    return false;
  }
  SkIRect bounds = SkIRect::MakeLTRB(
      static_cast<int32_t>(left),
      static_cast<int32_t>(top),
      static_cast<int32_t>(right),
      static_cast<int32_t>(bottom));
  // The intersect leaves a rectangle that has nothing in common with the
  // other one as it was, so the answer of the intersect tells whether there
  // is anything to draw. The clip of a canvas may reach past the edge of the
  // surface by a pixel that a rounded edge took, so the pixels that the
  // method writes are the pixels of the surface whatever the clip tells.
  if (!bounds.intersect(canvas->getDeviceClipBounds())) return true;
  if (!bounds.intersect(SkIRect::MakeWH(pixmap.width(), pixmap.height()))) {
    return true;
  }
  if (bounds.isEmpty()) return true;
  auto* pixels = static_cast<uint8_t*>(pixmap.writable_addr());
  if (pixels == nullptr) return false;
  const auto row_bytes = pixmap.rowBytes();
  // The colour is multiplied by the alpha, so the pixels of the window stay
  // premultiplied: the source stands over the target.
  const uint32_t source_blue = (SkColorGetB(paint->rgba) * alpha + 127) / 255;
  const uint32_t source_green = (SkColorGetG(paint->rgba) * alpha + 127) / 255;
  const uint32_t source_red = (SkColorGetR(paint->rgba) * alpha + 127) / 255;
  const uint32_t keep = 255 - alpha;
  for (int32_t y = bounds.top(); y < bounds.bottom(); y++) {
    auto* row = reinterpret_cast<uint32_t*>(
        pixels + static_cast<size_t>(y) * row_bytes);
    for (int32_t x = bounds.left(); x < bounds.right(); x++) {
      const uint32_t target = row[x];
      const uint32_t blue = ((target >> layout.blue) & 0xFFu) * keep;
      const uint32_t green = ((target >> layout.green) & 0xFFu) * keep;
      const uint32_t red = ((target >> layout.red) & 0xFFu) * keep;
      const uint32_t opaque = ((target >> layout.alpha) & 0xFFu) * keep;
      row[x] = ((alpha + (opaque + 127) / 255) << layout.alpha) |
          ((source_red + (red + 127) / 255) << layout.red) |
          ((source_green + (green + 127) / 255) << layout.green) |
          ((source_blue + (blue + 127) / 255) << layout.blue);
    }
  }
  return true;
}

// Puts a cached image back at its place on the pixels of the window.
//
// A shape that grows and shrinks, like the content of a popup while it comes,
// is drawn through a canvas that scales it. The scaled blit of Skia is slow:
// an image that takes a twentieth of a millisecond at its own size takes
// fifteen milliseconds at eighty-five percent of it. The pixels of the window
// are at hand, so a scaled image is put back here with the nearest pixel.
//
// The method answers with false when the image has to go through Skia: a
// canvas with a turn or a skew, a clip that is not a rectangle, a canvas that
// is not the canvas of the window, and an image whose pixels are not the
// pixels of the window.
bool blit_image_scaled(
    SkCanvas* canvas,
    DuiWindow* window,
    const SkImage* image,
    const SkRect& dst,
    double opacity) {
  if (image == nullptr || window == nullptr || window->surface == nullptr) {
    return false;
  }
  // The pixels of a window that draws with the GPU are not at hand.
  if (window->gpu) return false;
  if (canvas != window->surface->getCanvas()) return false;
  const auto matrix = canvas->getLocalToDeviceAs3x3();
  if (!matrix.isScaleTranslate()) return false;
  SkRect device;
  if (!matrix.mapRect(&device, dst)) return false;
  if (device.width() <= 0 || device.height() <= 0) return true;
  if (!canvas->isClipRect()) return false;

  SkPixmap target;
  if (!window->surface->peekPixels(&target)) return false;
  PixelLayout layout;
  if (!pixel_layout(target.colorType(), &layout) ||
      target.alphaType() != kPremul_SkAlphaType) {
    return false;
  }
  SkPixmap source;
  if (!image->peekPixels(&source)) return false;
  if (source.colorType() != target.colorType() ||
      source.alphaType() != kPremul_SkAlphaType) {
    return false;
  }

  SkIRect bounds = device.roundOut();
  // The intersect leaves a rectangle that has nothing in common with the
  // other one as it was, so the answer of the intersect tells whether there
  // is anything to draw.
  if (!bounds.intersect(canvas->getDeviceClipBounds())) return true;
  if (!bounds.intersect(SkIRect::MakeWH(target.width(), target.height()))) {
    return true;
  }
  if (bounds.isEmpty()) return true;

  // The image keeps its own size when it is not scaled, and Skia puts it back
  // at once then.
  if (bounds.width() == source.width() && bounds.height() == source.height()) {
    return false;
  }

  const auto source_width = source.width();
  const auto source_height = source.height();
  const auto scale_x = static_cast<double>(source_width) / device.width();
  const auto scale_y = static_cast<double>(source_height) / device.height();

  // The column of the image that every pixel of the window takes.
  std::vector<int32_t> columns(static_cast<size_t>(bounds.width()));
  for (int32_t x = bounds.left(); x < bounds.right(); x++) {
    const auto place = (x + 0.5 - device.left()) * scale_x;
    const auto column = static_cast<int32_t>(std::floor(place));
    columns[static_cast<size_t>(x - bounds.left())] =
        column < 0 ? 0 : (column >= source_width ? source_width - 1 : column);
  }

  auto* pixels = static_cast<uint8_t*>(target.writable_addr());
  const auto* origin = static_cast<const uint8_t*>(source.addr());
  if (pixels == nullptr || origin == nullptr) return false;
  const auto target_row_bytes = target.rowBytes();
  const auto source_row_bytes = source.rowBytes();

  for (int32_t y = bounds.top(); y < bounds.bottom(); y++) {
    const auto place = (y + 0.5 - device.top()) * scale_y;
    auto row_of_image = static_cast<int32_t>(std::floor(place));
    if (row_of_image < 0) row_of_image = 0;
    if (row_of_image >= source_height) row_of_image = source_height - 1;
    const auto* source_row = reinterpret_cast<const uint32_t*>(
        origin + static_cast<size_t>(row_of_image) * source_row_bytes);
    auto* target_row = reinterpret_cast<uint32_t*>(
        pixels + static_cast<size_t>(y) * target_row_bytes);
    for (int32_t x = bounds.left(); x < bounds.right(); x++) {
      uint32_t value = source_row[columns[static_cast<size_t>(
          x - bounds.left())]];
      if (opacity < 1.0) {
        // The picture is drawn at full strength, and the transparency of the
        // paint is taken here: a picture that fades keeps the same pixels.
        const auto factor = static_cast<uint32_t>(opacity * 255 + 0.5);
        const uint32_t faded_alpha = ((value >> layout.alpha) * factor + 127) / 255;
        const uint32_t faded_red =
            (((value >> layout.red) & 0xFFu) * factor + 127) / 255;
        const uint32_t faded_green =
            (((value >> layout.green) & 0xFFu) * factor + 127) / 255;
        const uint32_t faded_blue =
            (((value >> layout.blue) & 0xFFu) * factor + 127) / 255;
        value = (faded_alpha << layout.alpha) | (faded_red << layout.red) |
            (faded_green << layout.green) | (faded_blue << layout.blue);
      }
      const uint32_t alpha = value >> layout.alpha;
      if (alpha == 0) continue;
      if (alpha == 255) {
        target_row[x] = value;
        continue;
      }
      const uint32_t current = target_row[x];
      const uint32_t keep = 255 - alpha;
      const uint32_t blue = ((current >> layout.blue) & 0xFFu) * keep;
      const uint32_t green = ((current >> layout.green) & 0xFFu) * keep;
      const uint32_t red = ((current >> layout.red) & 0xFFu) * keep;
      const uint32_t opaque = ((current >> layout.alpha) & 0xFFu) * keep;
      target_row[x] = ((alpha + (opaque + 127) / 255) << layout.alpha) |
          ((((value >> layout.red) & 0xFFu) + (red + 127) / 255) << layout.red) |
          ((((value >> layout.green) & 0xFFu) + (green + 127) / 255) << layout.green) |
          ((((value >> layout.blue) & 0xFFu) + (blue + 127) / 255) << layout.blue);
    }
  }
  return true;
}

// Draws a rectangle or a rounded rectangle with its shadow and its glow.
//
// The drawing of a shape with a gradient, a shadow or a glow is expensive, and
// the same shape is drawn again and again. The window keeps the pixels of such
// a drawing and puts them back at the place of the shape, so a frame does not
// draw the shape again.
void draw_rect_with_effects(
    SkCanvas* canvas,
    DuiWindow* window,
    const DuiPaint* paint,
    const SkRect& rect,
    DuiShapeKind kind,
    double radius_x,
    double radius_y,
    double smoothing) {
  // A rectangle without corners that carries a translucent colour is blended
  // on the pixels of the window.
  if (kind == DuiShapeKind::kRect &&
      fill_translucent_rect(canvas, window, paint, rect)) {
    return;
  }
  const auto draw_shape = [rect, kind, radius_x, radius_y, smoothing](
                               SkCanvas* target, const SkPaint& value) {
    if (kind == DuiShapeKind::kSquircle) {
      SkPath path;
      dui::squircle_path(&path, rect, radius_x, radius_y, smoothing);
      target->drawPath(path, value);
      return;
    }
    if (kind == DuiShapeKind::kRounded) {
      const auto rrect = SkRRect::MakeRectXY(
        rect,
        static_cast<SkScalar>(radius_x),
        static_cast<SkScalar>(radius_y));
      target->drawRRect(rrect, value);
      return;
    }
    target->drawRect(rect, value);
  };
  // A blend mode that is not the ordinary one mixes the shape with the pixels
  // under it, so the shape cannot be drawn onto an empty surface and put back.
  //
  // The picture of the cache holds the shape at full strength, and the
  // transparency of the shape is taken when the picture is put back. A shape
  // that lets the pixels under it through cannot be drawn that way: its body
  // would hide the shadow and the glow under it, and the shadow and the glow
  // around it would fade with the shape. Such a shape is drawn at once.
  const auto translucent_with_effects = paint != nullptr &&
    paint_opacity(paint) < 1.0 && (has_shadow(paint) || has_glow(paint));
  const auto cacheable = paint != nullptr && paint->blend_mode == 0 &&
    !translucent_with_effects &&
    (has_gradient(paint) || has_shadow(paint) || has_glow(paint));
  if (!cacheable || window == nullptr || !window->cache_enabled ||
      window->surface == nullptr) {
    draw_shape_with_effects(canvas, window, paint, rect, radius_x, radius_y, draw_shape);
    return;
  }
  window->shape_cache_draws++;
  // The gradient of the paint is moved to the origin of the shape, so the
  // picture of the shape keeps the place of the gradient beside the shape and
  // the cache can hold the picture of the shape that moves.
  const auto moved = paint_at_origin(paint, rect.left(), rect.top());
  // The picture of the shape is drawn at full strength, and the transparency
  // of the paint is taken when the picture is put back. A shape that fades,
  // like the content of a popup while it comes, keeps one picture for the
  // whole run of the animation instead of a new picture in every frame.
  auto opaque = moved;
  opaque.opacity = 1;
  const auto scale = window->content_scale;
  const auto margin = shape_margin(paint);
  const auto key = make_shape_key(
    &opaque, rect, kind, radius_x, radius_y, smoothing, scale);
  // The budget of the cache grows with the window, because the drawing of a
  // shape that covers the whole window is as big as the window itself.
  auto& cache = window->shape_cache;
  auto found = cache.find(key);
  if (found == cache.end()) {
    window->shape_cache_misses++;
    DuiCachedShape cached;
    // The drawing of the shape is made only when it fits the cache: a shape
    // that does not fit is drawn at once, and the work of the picture is not
    // wasted.
    int32_t image_width = 0;
    int32_t image_height = 0;
    shape_image_size(rect, margin, scale, &image_width, &image_height);
    const auto pixels = static_cast<size_t>(image_width) *
      static_cast<size_t>(image_height);
    // The cache does not grow without a bound: the drawings that the window
    // does not need any more are dropped to make room for the new one.
    evict_shape_cache(window, pixels);
    if (window->shape_cache_pixels + pixels > shape_cache_limit(window)) {
      // The drawing does not fit the cache, so the shape is drawn at once.
      window->shape_cache_direct++;
      draw_shape_with_effects(canvas, window, paint, rect, radius_x, radius_y, draw_shape);
      return;
    }
    const auto image = render_shape_image(
      window,
      window->surface->imageInfo(),
      &opaque,
      rect,
      kind,
      radius_x,
      radius_y,
      smoothing,
      scale,
      margin,
      key.frac_x,
      key.frac_y,
      &cached.left,
      &cached.top);
    if (image == nullptr) {
      window->shape_cache_direct++;
      draw_shape_with_effects(canvas, window, paint, rect, radius_x, radius_y, draw_shape);
      return;
    }
    cached.image = image;
    cached.pixels = pixels;
    window->shape_cache_pixels += pixels;
    // The new drawing stands in front of the order, so it is the last one to
    // be dropped when the cache is full.
    window->shape_cache_order.push_front(key);
    cached.order = window->shape_cache_order.begin();
    found = cache.emplace(key, cached).first;
  } else {
    window->shape_cache_hits++;
    // The drawing was used again, so it stands in front of the order.
    window->shape_cache_order.splice(
      window->shape_cache_order.begin(),
      window->shape_cache_order,
      found->second.order);
  }
  // A shape that moves takes the image of the cache to its own place. The
  // place of the image is a whole number of the pixels of the window, and the
  // part of the place of the shape is already in the image itself.
  const auto origin_x = std::floor(rect.left() * scale) / scale;
  const auto origin_y = std::floor(rect.top() * scale) / scale;
  const auto dst = SkRect::MakeXYWH(
      origin_x + found->second.left / scale,
      origin_y + found->second.top / scale,
      found->second.image->width() / scale,
      found->second.image->height() / scale);
  const auto opacity = paint_opacity(paint);
  if (blit_image_scaled(
          canvas, window, found->second.image.get(), dst, opacity)) {
    return;
  }
  if (opacity < 1.0) {
    SkPaint fade;
    fade.setAlphaf(static_cast<SkScalar>(opacity));
    canvas->drawImageRect(
        found->second.image,
        dst,
        SkSamplingOptions(SkFilterMode::kNearest, SkMipmapMode::kNone),
        &fade);
    return;
  }
  canvas->drawImageRect(
      found->second.image,
      dst,
      SkSamplingOptions(SkFilterMode::kNearest, SkMipmapMode::kNone),
      nullptr);
}

void dui_draw_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    const DuiPaint* paint) {
  SdlScope lock;
  if (!window || !window->frame_active) return;
  const auto rect = SkRect::MakeXYWH(x, y, width, height);
  draw_rect_with_effects(
      window->surface->getCanvas(),
      window,
      paint,
      rect,
      DuiShapeKind::kRect,
      0,
      0,
      0);
}

void dui_draw_rounded_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y,
    const DuiPaint* paint) {
  SdlScope lock;
  if (!window || !window->frame_active) return;
  const auto rect = SkRect::MakeXYWH(x, y, width, height);
  draw_rect_with_effects(
      window->surface->getCanvas(),
      window,
      paint,
      rect,
      DuiShapeKind::kRounded,
      radius_x,
      radius_y,
      0);
}

void dui_draw_squircle_rect(
    DuiWindow* window,
    double x,
    double y,
    double width,
    double height,
    double radius_x,
    double radius_y,
    double smoothing,
    const DuiPaint* paint) {
  SdlScope lock;
  if (!window || !window->frame_active) return;
  const auto rect = SkRect::MakeXYWH(x, y, width, height);
  draw_rect_with_effects(
      window->surface->getCanvas(),
      window,
      paint,
      rect,
      DuiShapeKind::kSquircle,
      radius_x,
      radius_y,
      smoothing);
}

void dui_draw_line(
    DuiWindow* window,
    double x1,
    double y1,
    double x2,
    double y2,
    const DuiPaint* paint) {
  SdlScope lock;
  if (!window || !window->frame_active) return;
  const auto from = SkPoint::Make(x1, y1);
  const auto to = SkPoint::Make(x2, y2);
  draw_with_effects(
      window->surface->getCanvas(),
      paint,
      [from, to](SkCanvas* canvas, const SkPaint& value) {
        SkPaint stroke = value;
        stroke.setStyle(SkPaint::kStroke_Style);
        const auto width = stroke.getStrokeWidth() > 0
            ? stroke.getStrokeWidth()
            : static_cast<SkScalar>(1.0);
        stroke.setStrokeWidth(width);
        canvas->drawLine(from, to, stroke);
      });
}

DuiImage* dui_image_create_from_png(const uint8_t* data, size_t size) {
  SdlScope lock;
  clear_error();
  if (!data || size == 0) {
    set_error("The image data is empty.");
    return nullptr;
  }
  // The PNG signature is checked here, so a wrong file is reported right away
  // and not at the first draw.
  static const uint8_t k_png_signature[8] = {
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A};
  if (size < sizeof(k_png_signature) ||
      std::memcmp(data, k_png_signature, sizeof(k_png_signature)) != 0) {
    set_error("The image data is not a PNG file.");
    return nullptr;
  }
  sk_sp<const SkData> encoded = SkData::MakeWithCopy(data, size);
  if (!encoded) {
    set_error("Could not copy the image data.");
    return nullptr;
  }
  sk_sp<SkImage> image = SkImages::DeferredFromEncodedData(encoded);
  if (!image) {
    set_error("Could not decode the PNG image.");
    return nullptr;
  }
  auto* handle = new (std::nothrow) DuiImage();
  if (!handle) {
    set_error("Could not allocate the image.");
    return nullptr;
  }
  handle->image = std::move(image);
  return handle;
}

void dui_image_destroy(DuiImage* image) {
  SdlScope lock;
  delete image;
}

int32_t dui_image_get_size(const DuiImage* image, DuiImageSize* out_size) {
  SdlScope lock;
  clear_error();
  if (!image || !image->image || !out_size) {
    set_error("The image handle is not valid.");
    return 0;
  }
  out_size->struct_size = sizeof(DuiImageSize);
  out_size->width = static_cast<double>(image->image->width());
  out_size->height = static_cast<double>(image->image->height());
  return 1;
}

void dui_draw_image(
    DuiWindow* window,
    const DuiImage* image,
    double x,
    double y,
    double width,
    double height,
    const DuiPaint* paint) {
  SdlScope lock;
  if (!window || !window->frame_active) return;
  if (!image || !image->image) return;
  const float natural_width = static_cast<float>(image->image->width());
  const float natural_height = static_cast<float>(image->image->height());
  const auto destination = SkRect::MakeXYWH(
      static_cast<float>(x),
      static_cast<float>(y),
      width > 0 ? static_cast<float>(width) : natural_width,
      height > 0 ? static_cast<float>(height) : natural_height);
  draw_with_shadow(
      window->surface->getCanvas(),
      paint,
      [image, destination](SkCanvas* canvas, const SkPaint& value) {
        canvas->drawImageRect(
            image->image,
            destination,
            SkSamplingOptions(SkFilterMode::kLinear),
            &value);
      });
}

void dui_draw_path(
    DuiWindow* window,
    const DuiPathCommand* commands,
    int32_t count,
    const DuiPaint* paint) {
  SdlScope lock;
  if (!window || !window->frame_active) return;
  if (!commands || count <= 0) return;
  SkPathBuilder builder;
  for (int32_t index = 0; index < count; index++) {
    const DuiPathCommand& command = commands[index];
    switch (command.operation) {
      case 0:
        builder.moveTo(command.x1, command.y1);
        break;
      case 1:
        builder.lineTo(command.x1, command.y1);
        break;
      case 2:
        builder.quadTo(command.x1, command.y1, command.x2, command.y2);
        break;
      case 3:
        builder.cubicTo(
            command.x1,
            command.y1,
            command.x2,
            command.y2,
            command.x3,
            command.y3);
        break;
      case 4:
        builder.close();
        break;
      default:
        break;
    }
  }
  const SkPath path = builder.snapshot();
  if (path.isEmpty()) return;
  draw_with_effects(
      window->surface->getCanvas(),
      paint,
      [&path](SkCanvas* canvas, const SkPaint& value) {
        canvas->drawPath(path, value);
      });
}

int32_t dui_draw_text(
    DuiWindow* window,
    const char* text_utf8,
    double x,
    double y,
    double font_size,
    uint32_t rgba,
    int32_t alignment,
    double* out_width) {
    SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface || !text_utf8 ||
      !out_width || !std::isfinite(x) || !std::isfinite(y) ||
      !std::isfinite(font_size) || font_size <= 0 || alignment < 0 ||
      alignment > 2) {
    set_error("Invalid text drawing arguments or no active frame.");
    return 0;
  }
  try {
    const auto scale = static_cast<SkScalar>(dui_window_get_content_scale(window));
    const auto length = std::strlen(text_utf8);
    const std::string value(text_utf8, length);
    // The legacy text API never wraps: the paragraph is laid out without a
    // width limit and the alignment is applied by shifting the draw origin.
    constexpr SkScalar kUnlimitedWidth = 1.0e6f;

    // The key of the paragraph holds the text, the size of the font, the
    // scale of the window and the color of the text, so a text that changes
    // its size or its color gets a paragraph of its own.
    std::string key(value);
    key += '\x1f';
    key += std::to_string(font_size);
    key += '\x1f';
    key += std::to_string(static_cast<double>(scale));
    key += '\x1f';
    key += std::to_string(static_cast<double>(rgba));
    // A window with many texts keeps its paragraphs, but the cache does not
    // grow without a bound.
    if (window->legacy_texts.size() >= 256) {
      window->legacy_texts.clear();
    }
    auto& cache = window->legacy_texts[key];
    if (!cache.paragraph || cache.text != value ||
        cache.font_size != font_size || cache.scale != scale) {
      cache.paragraph = create_paragraph(
          value.data(),
          value.size(),
          nullptr,
          0,
          static_cast<SkScalar>(font_size * scale),
          0,
          0,
          kUnlimitedWidth * scale,
          static_cast<SkColor>(rgba));
      if (!cache.paragraph) {
        set_error("SkParagraph creation failed.");
        return 0;
      }
      cache.text = value;
      cache.font_size = font_size;
      cache.scale = scale;
    }
    auto* paragraph = cache.paragraph.get();

    const auto text_width = paragraph->getLongestLine();
    SkScalar text_offset = 0;
    switch (alignment) {
      case 1:
        text_offset = text_width * 0.5f;
        break;
      case 2:
        text_offset = text_width;
        break;
      default:
        break;
    }

    const auto utf16_length = utf16_length_of(value);
    *out_width = text_width / scale;
    if (utf16_length == 0) return 1;

    auto* canvas = window->surface->getCanvas();
    SkAutoCanvasRestore restore(canvas, true);
    const auto inverse_scale = static_cast<SkScalar>(1.0 / scale);
    canvas->scale(inverse_scale, inverse_scale);
    // The legacy text API places the baseline at y + font_size.
    const auto baseline = static_cast<SkScalar>(y + font_size) * scale;
    paragraph->paint(
        canvas,
        static_cast<SkScalar>(x) * scale - text_offset,
        baseline - paragraph->getAlphabeticBaseline());
    return 1;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native text drawing error.");
    return 0;
  }
}

DuiTextLayout* dui_text_layout_create(const DuiTextLayoutOptions* options) {
SdlScope lock;
  clear_error();
  if (!options || options->struct_size != sizeof(*options) ||
      (!options->text_utf8 && options->text_length != 0) ||
      (!options->font_family_utf8 && options->font_family_length != 0) ||
      !std::isfinite(options->font_size) || options->font_size <= 0 ||
      std::isnan(options->max_width) || options->max_width <= 0 ||
      !std::isfinite(options->scale) || options->scale <= 0 ||
      options->alignment < 0 || options->alignment > 2 ||
      options->direction < 0 || options->direction > 1 ||
      options->ellipsize < 0 || options->ellipsize > 3 ||
      options->font_weight < 1 || options->font_weight > 1000 ||
      !std::isfinite(options->font_size * options->scale) ||
      std::isnan(options->max_width * options->scale) ||
      options->max_width * options->scale <= 0) {
    set_error("Invalid text layout arguments.");
    return nullptr;
  }

  try {
    auto layout = std::make_unique<DuiTextLayout>();
    if (options->text_length != 0) {
      layout->text.assign(options->text_utf8, options->text_length);
    }
    layout->scale = options->scale;

    // The text must be valid UTF-8: the offsets of the text are the offsets of
    // its code points.
    size_t current = 0;
    while (current < layout->text.size()) {
      uint32_t code_point = 0;
      size_t next = 0;
      if (!decode_utf8(layout->text, current, &code_point, &next)) {
        set_error("Text layout input is not valid UTF-8.");
        return nullptr;
      }
      current = next;
    }

    // The options of the paragraph are kept: the paragraph is built again when
    // the color of the text changes.
    if (options->font_family_length != 0) {
      layout->font_family.assign(
          options->font_family_utf8, options->font_family_length);
    }
    layout->font_size = static_cast<SkScalar>(options->font_size * options->scale);
    layout->max_width = static_cast<SkScalar>(options->max_width * options->scale);
    layout->alignment = options->alignment;
    layout->direction = options->direction;
    layout->font_weight = options->font_weight;
    layout->color = kDefaultTextColor;

    // The length of the text is needed to read the offsets of the spans.
    layout->utf16_length = utf16_length_of(layout->text);

    // The spans of the text. The offsets of the spans are the offsets of the
    // text in UTF-16 code units, and the backend reads the text as bytes.
    std::vector<TextSpanStyle> spans;
    if (options->span_count != 0) {
      if (!options->spans) {
        set_error("Text layout spans are missing.");
        return nullptr;
      }
      for (uint32_t index = 0; index < options->span_count; ++index) {
        const auto& span = options->spans[index];
        if (span.struct_size != sizeof(DuiTextSpan) ||
            span.start_utf16 > span.end_utf16) {
          set_error("Invalid text span arguments.");
          return nullptr;
        }
        size_t start = 0;
        size_t end = 0;
        if (!utf16_to_utf8_offset(*layout, span.start_utf16, &start) ||
            !utf16_to_utf8_offset(*layout, span.end_utf16, &end)) {
          set_error("Text span offsets are outside UTF-16 text boundaries.");
          return nullptr;
        }
        TextSpanStyle style;
        style.start = start;
        style.end = end;
        style.rgba = span.rgba;
        style.flags = span.flags;
        style.index = index;
        if (span.flags & DUI_TEXT_SPAN_HAS_COLOR) {
          layout->has_span_color = true;
        }
        spans.push_back(style);
      }
    }

    // The places of the text that hold an object. The offsets of the places
    // are the offsets of the text in UTF-16 code units, and the backend reads
    // the text as bytes.
    std::vector<TextPlaceholderStyle> placeholders;
    if (options->placeholder_count != 0) {
      if (!options->placeholders) {
        set_error("Text layout places are missing.");
        return nullptr;
      }
      for (uint32_t index = 0; index < options->placeholder_count; ++index) {
        const auto& placeholder = options->placeholders[index];
        if (placeholder.struct_size != sizeof(DuiTextPlaceholder) ||
            placeholder.start_utf16 > placeholder.end_utf16 ||
            !std::isfinite(placeholder.width) || placeholder.width < 0 ||
            !std::isfinite(placeholder.height) || placeholder.height < 0) {
          set_error("Invalid text placeholder arguments.");
          return nullptr;
        }
        size_t start = 0;
        size_t end = 0;
        if (!utf16_to_utf8_offset(*layout, placeholder.start_utf16, &start) ||
            !utf16_to_utf8_offset(*layout, placeholder.end_utf16, &end)) {
          set_error("Text placeholder offsets are outside UTF-16 text boundaries.");
          return nullptr;
        }
        TextPlaceholderStyle style;
        style.start = start;
        style.end = end;
        style.width = static_cast<SkScalar>(placeholder.width * layout->scale);
        style.height = static_cast<SkScalar>(placeholder.height * layout->scale);
        placeholders.push_back(style);
      }
    }

    layout->paragraph = create_paragraph(
        layout->text.data(),
        layout->text.size(),
        options->font_family_utf8,
        options->font_family_length,
        layout->font_size,
        layout->alignment,
        layout->direction,
        layout->max_width,
        kDefaultTextColor,
        &spans,
        &placeholders,
        layout->font_weight);
    if (!layout->paragraph) {
      set_error("SkParagraph creation failed.");
      return nullptr;
    }

    // The text is cut when it does not fit the width, and the cut text takes
    // the ellipsis in place of the part it lost.
    if (options->ellipsize != kEllipsizeNone) {
      const auto cut = cut_layout_text(
          layout.get(), options->ellipsize, spans, placeholders);
      if (!cut.text.empty() && cut.text != layout->text) {
        layout->text = cut.text;
        // The spans of the cut text are the spans of the text that stayed.
        layout->spans = cut_spans(spans, cut.pieces);
        // The places of the cut text are the places of the text that stayed.
        layout->placeholders = cut_placeholders(placeholders, cut.pieces);
        layout->paragraph = create_paragraph(
            layout->text.data(),
            layout->text.size(),
            layout->font_family.data(),
            layout->font_family.size(),
            layout->font_size,
            layout->alignment,
            layout->direction,
            layout->max_width,
            kDefaultTextColor,
            &layout->spans,
            &layout->placeholders,
            layout->font_weight);
        if (!layout->paragraph) {
          set_error("SkParagraph creation failed.");
          return nullptr;
        }
      } else {
        layout->spans = spans;
        layout->placeholders = placeholders;
      }
    } else {
      layout->spans = spans;
      layout->placeholders = placeholders;
    }

    // The length of the text is the length of the text on the screen: the cut
    // text is the text of the layout.
    layout->utf16_length = utf16_length_of(layout->text);
    return layout.release();
  } catch (const std::exception& error) {
    set_error(error.what());
    return nullptr;
  } catch (...) {
    set_error("Unknown native text layout creation error.");
    return nullptr;
  }
}

void dui_text_layout_destroy(DuiTextLayout* layout) {
SdlScope lock;
  clear_error();
  delete layout;
}

int32_t dui_text_layout_measure(
    DuiTextLayout* layout,
    DuiTextMetrics* out_metrics) {
    SdlScope lock;
  clear_error();
  if (!layout || !layout->paragraph || !out_metrics) {
    set_error("Invalid text measurement arguments.");
    return 0;
  }
  try {
    std::memset(out_metrics, 0, sizeof(*out_metrics));
    out_metrics->struct_size = sizeof(*out_metrics);
    const auto longest_line = layout->text.empty()
                                  ? 0.0f
                                  : layout->paragraph->getLongestLine();
    out_metrics->width = longest_line / layout->scale;
    out_metrics->height = layout->paragraph->getHeight() / layout->scale;
    out_metrics->baseline =
        layout->paragraph->getAlphabeticBaseline() / layout->scale;
    return 1;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native text measurement error.");
    return 0;
  }
}

// The room that stands around the glyphs of the mask of a text.
constexpr int32_t kTextMaskPadding = 2;

// The largest side of the mask of a text. A text that is larger than that is
// drawn by Skia.
constexpr SkScalar kTextMaskLimit = 16384.0f;

// The largest number of colors of a text that gets a mask of its own. A text
// with more colors is drawn by Skia.
constexpr size_t kTextMaskColorLimit = 12;

// The largest size of all the masks of one text.
constexpr int64_t kTextMaskBytesLimit = 64ll * 1024 * 1024;

// The color of the glyphs a mask takes in, and the color of the glyphs a mask
// leaves out. The paint of a range of a paragraph does nothing in this build
// of Skia, so the parts of a text that a mask leaves out are made invisible by
// the color of their style: a style with a clear color draws no glyphs.
constexpr SkColor kTextMaskColor = 0xFF000000;
constexpr SkColor kTextMaskNoColor = 0x00000000;

// The transparency of a color that is drawn with the transparency of the
// layer, the way the Dart side fades a color.
uint32_t faded_alpha(uint32_t rgba, double opacity) {
  const double value = std::round(SkColorGetA(rgba) * opacity);
  if (value <= 0) return 0;
  if (value >= 255) return 255;
  return static_cast<uint32_t>(value);
}

// Builds the masks of the glyphs of a layout, one mask for every color.
//
// A mask holds the coverage of the glyphs, and the color comes with the
// blend, so a text whose spans have colors of their own needs a mask for
// every color. The paragraph of every color is built again with the parts of
// the other colors made invisible, so the layout of the text is the same in
// every mask.
bool build_text_masks(DuiTextLayout* layout) {
  auto* paragraph = layout->paragraph.get();
  SkScalar content_width = paragraph->getLongestLine();
  // A text that is not aligned to the start stands somewhere inside the room
  // of the layout, so the mask takes the whole room.
  if (layout->alignment != 0 && std::isfinite(layout->max_width)) {
    content_width = std::max(content_width, layout->max_width);
  }
  const SkScalar content_height = paragraph->getHeight();
  if (!std::isfinite(content_width) || !std::isfinite(content_height)) {
    return false;
  }
  if (content_width > kTextMaskLimit || content_height > kTextMaskLimit) {
    return false;
  }

  // The colors of the text: the color of the text itself and the colors of
  // the spans that have a color of their own.
  std::vector<DuiTextLayout::TextMaskPart> parts;
  DuiTextLayout::TextMaskPart text_part;
  text_part.is_text_color = true;
  parts.push_back(text_part);
  for (const auto& span : layout->spans) {
    if ((span.flags & DUI_TEXT_SPAN_HAS_COLOR) == 0) continue;
    const bool known = std::any_of(
        parts.begin(),
        parts.end(),
        [&span](const DuiTextLayout::TextMaskPart& part) {
          return !part.is_text_color && part.rgba == span.rgba;
        });
    if (known) continue;
    DuiTextLayout::TextMaskPart part;
    part.rgba = span.rgba;
    parts.push_back(part);
  }
  if (parts.size() > kTextMaskColorLimit) return false;

  const int32_t width =
      static_cast<int32_t>(std::ceil(content_width)) + 2 * kTextMaskPadding;
  const int32_t height =
      static_cast<int32_t>(std::ceil(content_height)) + 2 * kTextMaskPadding;
  const int64_t bytes =
      static_cast<int64_t>(width) * height * static_cast<int64_t>(parts.size());
  if (bytes > kTextMaskBytesLimit) return false;

  for (auto& part : parts) {
    std::vector<TextSpanStyle> spans = layout->spans;
    for (auto& span : spans) {
      if ((span.flags & DUI_TEXT_SPAN_HAS_COLOR) == 0) continue;
      const bool visible = !part.is_text_color && span.rgba == part.rgba;
      span.rgba = visible ? kTextMaskColor : kTextMaskNoColor;
    }
    auto group = create_paragraph(
        layout->text.data(),
        layout->text.size(),
        layout->font_family.data(),
        layout->font_family.size(),
        layout->font_size,
        layout->alignment,
        layout->direction,
        layout->max_width,
        part.is_text_color ? kTextMaskColor : kTextMaskNoColor,
        &spans,
        &layout->placeholders,
        layout->font_weight);
    if (!group) return false;
    auto surface = SkSurfaces::Raster(SkImageInfo::MakeA8(width, height));
    if (!surface) return false;
    auto* mask_canvas = surface->getCanvas();
    mask_canvas->clear(0);
    group->paint(
        mask_canvas,
        static_cast<SkScalar>(kTextMaskPadding),
        static_cast<SkScalar>(kTextMaskPadding));
    part.mask = surface->makeImageSnapshot();
  }

  layout->mask_parts = std::move(parts);
  layout->mask_width = width;
  layout->mask_height = height;
  layout->masks_ready = true;
  return true;
}

// Blends the mask of the glyphs of a text into the pixels of a window.
//
// The mask holds the coverage of the glyphs, and the color of the text comes
// with the blend, so the transparency of the color of the text is kept.
void blend_text_mask(
    SkPixmap* target,
    const SkPixmap* source,
    const PixelLayout& layout,
    const SkIRect& bounds,
    int32_t left,
    int32_t top,
    uint32_t rgba) {
  auto* pixels = static_cast<uint8_t*>(target->writable_addr());
  const auto* mask_pixels = static_cast<const uint8_t*>(source->addr());
  if (pixels == nullptr || mask_pixels == nullptr) return;
  const auto target_row_bytes = target->rowBytes();
  const auto source_row_bytes = source->rowBytes();
  const uint32_t color_alpha = SkColorGetA(rgba);
  if (color_alpha == 0) return;
  const uint32_t color_red = SkColorGetR(rgba);
  const uint32_t color_green = SkColorGetG(rgba);
  const uint32_t color_blue = SkColorGetB(rgba);
  for (int32_t row = bounds.top(); row < bounds.bottom(); row++) {
    const auto* mask_row =
        mask_pixels + static_cast<size_t>(row - top) * source_row_bytes;
    auto* target_row = reinterpret_cast<uint32_t*>(
        pixels + static_cast<size_t>(row) * target_row_bytes);
    for (int32_t column = bounds.left(); column < bounds.right(); column++) {
      const uint32_t coverage = mask_row[column - left];
      if (coverage == 0) continue;
      const uint32_t alpha = (coverage * color_alpha + 127) / 255;
      if (alpha == 0) continue;
      const uint32_t source_red = (color_red * alpha + 127) / 255;
      const uint32_t source_green = (color_green * alpha + 127) / 255;
      const uint32_t source_blue = (color_blue * alpha + 127) / 255;
      if (alpha == 255) {
        target_row[column] = (255u << layout.alpha) | (source_red << layout.red) |
            (source_green << layout.green) | (source_blue << layout.blue);
        continue;
      }
      const uint32_t current = target_row[column];
      const uint32_t keep = 255 - alpha;
      const uint32_t blue = ((current >> layout.blue) & 0xFFu) * keep;
      const uint32_t green = ((current >> layout.green) & 0xFFu) * keep;
      const uint32_t red = ((current >> layout.red) & 0xFFu) * keep;
      const uint32_t opaque = ((current >> layout.alpha) & 0xFFu) * keep;
      target_row[column] = ((alpha + (opaque + 127) / 255) << layout.alpha) |
          ((source_red + (red + 127) / 255) << layout.red) |
          ((source_green + (green + 127) / 255) << layout.green) |
          ((source_blue + (blue + 127) / 255) << layout.blue);
    }
  }
}

// Draws the text of a layout through the masks of its glyphs.
//
// The raster of the antialiased glyphs on the pixels of a window is slow: a
// line of the text takes more than a millisecond there, so a screen full of
// lines takes tens of milliseconds in every frame. The same glyphs drawn into
// a mask that holds only their coverage take a fraction of that, and the masks
// stay with the layout, so a text that is drawn again costs a blend of the
// masks and nothing more.
//
// The method answers with false when the text has to go through Skia: a text
// without letters, a canvas with a turn, a skew or another scale than the
// layout was made for, a clip that is not a rectangle, a text that is too
// large for a mask, a text with too many colors, and a window whose pixels are
// not the pixels of the surface.
bool draw_text_mask(
    DuiWindow* window,
    DuiTextLayout* layout,
    double x,
    double y,
    uint32_t rgba,
    double opacity) {
  if (window == nullptr || window->surface == nullptr) return false;
  // The pixels of a window that draws with the GPU are not at hand, so the
  // paragraph is painted by Skia, which draws the glyphs from its own cache of
  // the GPU.
  if (window->gpu) return false;
  if (layout == nullptr || layout->paragraph == nullptr) return false;
  if (layout->text.empty()) return false;
  if (layout->masks_refused) return false;
  auto* canvas = window->surface->getCanvas();
  if (canvas == nullptr) return false;
  const auto matrix = canvas->getLocalToDeviceAs3x3();
  if (!matrix.isScaleTranslate()) return false;
  if (std::abs(matrix.getScaleX() - layout->scale) > 0.001) return false;
  if (std::abs(matrix.getScaleY() - layout->scale) > 0.001) return false;
  if (!canvas->isClipRect()) return false;

  if (!layout->masks_ready && !build_text_masks(layout)) {
    layout->masks_refused = true;
    return false;
  }

  SkPixmap target;
  if (!window->surface->peekPixels(&target)) return false;
  PixelLayout channels;
  if (!pixel_layout(target.colorType(), &channels) ||
      target.alphaType() != kPremul_SkAlphaType) {
    return false;
  }
  if (target.writable_addr() == nullptr) return false;

  const auto device_x = x * matrix.getScaleX() + matrix.getTranslateX();
  const auto device_y = y * matrix.getScaleY() + matrix.getTranslateY();
  const int32_t left =
      static_cast<int32_t>(std::lround(device_x)) - kTextMaskPadding;
  const int32_t top =
      static_cast<int32_t>(std::lround(device_y)) - kTextMaskPadding;
  SkIRect bounds =
      SkIRect::MakeXYWH(left, top, layout->mask_width, layout->mask_height);
  // The intersect leaves a rectangle that has nothing in common with the
  // other one as it was, so the answer of the intersect tells whether there
  // is anything to draw.
  if (!bounds.intersect(canvas->getDeviceClipBounds())) return true;
  if (!bounds.intersect(SkIRect::MakeWH(target.width(), target.height()))) {
    return true;
  }
  if (bounds.isEmpty()) return true;

  for (const auto& part : layout->mask_parts) {
    SkPixmap source;
    if (!part.mask->peekPixels(&source)) return false;
    if (source.colorType() != kAlpha_8_SkColorType) return false;
    const uint32_t color = part.is_text_color ? rgba : part.rgba;
    const uint32_t alpha = faded_alpha(color, opacity);
    if (alpha == 0) continue;
    blend_text_mask(
        &target,
        &source,
        channels,
        bounds,
        left,
        top,
        (alpha << 24) | (color & 0x00FFFFFFu));
  }
  return true;
}

int32_t dui_text_layout_draw(
    DuiWindow* window,
    DuiTextLayout* layout,
    double x,
    double y,
    uint32_t rgba,
    double opacity) {
  SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface ||
      !layout || !layout->paragraph ||
      !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(opacity)) {
    set_error("Invalid text drawing arguments or no active frame.");
    return 0;
  }
  const double faded = std::min(std::max(opacity, 0.0), 1.0);
  try {
    if (draw_text_mask(window, layout, x, y, rgba, faded)) {
      layout->painted = true;
      return 1;
    }
    if (layout->color != rgba) {
      // The blob of a paragraph keeps the color it was built with, so the
      // paragraph is built again with the new color. A span with a color of
      // its own keeps its color in the new paragraph.
      if (!rebuild_paragraph(layout, rgba)) {
        set_error("Could not build the paragraph of the text again.");
        return 0;
      }
    }
    layout->painted = true;

    auto* canvas = window->surface->getCanvas();
    SkAutoCanvasRestore restore(canvas, true);
    const auto inverse_scale = static_cast<SkScalar>(1.0 / layout->scale);
    canvas->scale(inverse_scale, inverse_scale);
    const auto origin_x = static_cast<SkScalar>(x * layout->scale);
    const auto origin_y = static_cast<SkScalar>(y * layout->scale);
    if (faded < 1.0) {
      // The paint of a range of a paragraph does nothing in this build of
      // Skia, so the transparency of the layer is drawn by a layer of its own.
      SkScalar content_width = layout->paragraph->getLongestLine();
      if (layout->alignment != 0 && std::isfinite(layout->max_width)) {
        content_width = std::max(content_width, layout->max_width);
      }
      const SkRect bounds = SkRect::MakeXYWH(
          origin_x - kTextMaskPadding,
          origin_y - kTextMaskPadding,
          content_width + 2 * kTextMaskPadding,
          layout->paragraph->getHeight() + 2 * kTextMaskPadding);
      canvas->saveLayerAlpha(
          &bounds, static_cast<U8CPU>(std::lround(faded * 255.0)));
      layout->paragraph->paint(canvas, origin_x, origin_y);
      canvas->restore();
    } else {
      layout->paragraph->paint(canvas, origin_x, origin_y);
    }
    return 1;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native text drawing error.");
    return 0;
  }
}

int32_t dui_text_layout_hit_test(
    DuiTextLayout* layout,
    double x,
    double y,
    DuiTextPosition* out_position) {
    SdlScope lock;
  clear_error();
  if (!layout || !layout->paragraph || !out_position ||
      !std::isfinite(x) || !std::isfinite(y)) {
    set_error("Invalid text hit test arguments.");
    return 0;
  }
  try {
    const auto position = layout->paragraph->getGlyphPositionAtCoordinate(
        static_cast<SkScalar>(x * layout->scale),
        static_cast<SkScalar>(y * layout->scale));
    // Current SkParagraph editing APIs return UTF-16 offsets despite the
    // legacy "glyph position" comment in Paragraph.h.
    const auto non_negative_position = std::max(position.position, 0);
    const auto utf16_offset = static_cast<uint32_t>(std::min(
        static_cast<uint64_t>(non_negative_position),
        static_cast<uint64_t>(layout->utf16_length)));
    std::memset(out_position, 0, sizeof(*out_position));
    out_position->struct_size = sizeof(*out_position);
    out_position->offset_utf16 = utf16_offset;
    return 1;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native text hit test error.");
    return 0;
  }
}

// The box of the line that holds the offset.
//
// The caret stands in a line of the text, so its box is the box of the line
// and not the box of a glyph. The metrics of the line carry the place of the
// baseline and the space above and below it.
static SkRect caret_line_box(
    skia::textlayout::Paragraph* paragraph,
    size_t offset_utf16) {
  const auto line = paragraph->getLineNumberAtUTF16Offset(offset_utf16);
  skia::textlayout::LineMetrics metrics{};
  if (line < 0 || !paragraph->getLineMetricsAt(line, &metrics)) {
    return SkRect::MakeEmpty();
  }
  return SkRect::MakeXYWH(
      0,
      metrics.fBaseline - metrics.fAscent,
      0,
      metrics.fAscent + metrics.fDescent);
}

int32_t dui_text_layout_caret_rect(
    DuiTextLayout* layout,
    uint32_t offset_utf16,
    DuiRect* out_rect) {
    SdlScope lock;
  clear_error();
  if (!layout || !layout->paragraph || !out_rect) {
    set_error("Invalid caret rectangle arguments.");
    return 0;
  }
  try {
    size_t byte_offset = 0;
    if (!utf16_to_utf8_offset(*layout, offset_utf16, &byte_offset)) {
      set_error("Caret offset is outside a UTF-16 text boundary.");
      return 0;
    }
    if (layout->utf16_length == 0) {
      write_rect(out_rect, SkRect::MakeWH(0, layout->paragraph->getHeight()), layout->scale);
      return 1;
    }

    if (offset_utf16 < layout->utf16_length) {
      skia::textlayout::Paragraph::GlyphInfo info{};
      if (layout->paragraph->getGlyphInfoAtUTF16Offset(offset_utf16, &info)) {
        const auto& bounds = info.fGraphemeLayoutBounds;
        const auto left = info.fDirection == skia::textlayout::TextDirection::kRtl
            ? bounds.right()
            : bounds.left();
        const auto line = caret_line_box(layout->paragraph.get(), offset_utf16);
        const auto top = line.height() > 0 ? line.top() : bounds.top();
        const auto height = line.height() > 0 ? line.height() : bounds.height();
        write_rect(
            out_rect,
            SkRect::MakeXYWH(left, top, 0, height),
            layout->scale);
        return 1;
      }
    } else {
      const auto boxes = layout->paragraph->getRectsForRange(
          0,
          offset_utf16,
          skia::textlayout::RectHeightStyle::kMax,
          skia::textlayout::RectWidthStyle::kTight);
      if (!boxes.empty()) {
        const auto& box = boxes.back();
        const auto left = box.direction == skia::textlayout::TextDirection::kRtl
            ? box.rect.left()
            : box.rect.right();
        const auto line = caret_line_box(layout->paragraph.get(), offset_utf16);
        const auto top = line.height() > 0 ? line.top() : box.rect.top();
        const auto height =
            line.height() > 0 ? line.height() : box.rect.height();
        write_rect(
            out_rect,
            SkRect::MakeXYWH(left, top, 0, height),
            layout->scale);
        return 1;
      }
    }

    set_error("SkParagraph could not resolve the caret geometry.");
    return 0;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native caret rectangle error.");
    return 0;
  }
}

int32_t dui_text_layout_selection_rects(
    DuiTextLayout* layout,
    uint32_t start_utf16,
    uint32_t end_utf16,
    DuiRect* out_rects,
    uint32_t rect_capacity,
    uint32_t* out_count) {
    SdlScope lock;
  clear_error();
  if (!layout || !layout->paragraph || !out_count || start_utf16 > end_utf16) {
    set_error("Invalid selection rectangle arguments.");
    return 0;
  }
  *out_count = 0;
  try {
    size_t start = 0;
    size_t end = 0;
    if (!utf16_to_utf8_offset(*layout, start_utf16, &start) ||
        !utf16_to_utf8_offset(*layout, end_utf16, &end)) {
      set_error("Selection offsets are outside UTF-16 text boundaries.");
      return 0;
    }
    const auto boxes = layout->paragraph->getRectsForRange(
        start_utf16,
        end_utf16,
        skia::textlayout::RectHeightStyle::kMax,
        skia::textlayout::RectWidthStyle::kTight);
    if (boxes.size() > std::numeric_limits<uint32_t>::max()) {
      set_error("Too many selection rectangles.");
      return 0;
    }
    *out_count = static_cast<uint32_t>(boxes.size());
    if (!out_rects) return 1;
    if (rect_capacity < boxes.size()) {
      set_error("Selection rectangle buffer is too small.");
      return 0;
    }
    for (size_t index = 0; index < boxes.size(); ++index) {
      write_rect(&out_rects[index], boxes[index].rect, layout->scale);
    }
    return 1;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native selection rectangle error.");
    return 0;
  }
}

int32_t dui_text_layout_span_at(
    DuiTextLayout* layout,
    double x,
    double y,
    int32_t* out_span_index) {
  SdlScope lock;
  clear_error();
  if (!layout || !layout->paragraph || !out_span_index ||
      !std::isfinite(x) || !std::isfinite(y)) {
    set_error("Invalid text span lookup arguments.");
    return 0;
  }
  try {
    *out_span_index = -1;
    if (layout->spans.empty()) return 1;
    const auto position = layout->paragraph->getGlyphPositionAtCoordinate(
        static_cast<SkScalar>(x * layout->scale),
        static_cast<SkScalar>(y * layout->scale));
    // Current SkParagraph editing APIs return UTF-16 offsets despite the
    // legacy "glyph position" comment in Paragraph.h.
    const auto non_negative_position = std::max(position.position, 0);
    const auto utf16_offset = static_cast<uint32_t>(std::min(
        static_cast<uint64_t>(non_negative_position),
        static_cast<uint64_t>(layout->utf16_length)));
    size_t byte_offset = 0;
    if (!utf16_to_utf8_offset(*layout, utf16_offset, &byte_offset)) {
      set_error("Span lookup offset is outside a UTF-16 text boundary.");
      return 0;
    }
    for (const auto& span : layout->spans) {
      if (byte_offset >= span.start && byte_offset < span.end) {
        *out_span_index = static_cast<int32_t>(span.index);
        break;
      }
    }
    return 1;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native text span lookup error.");
    return 0;
  }
}

int32_t dui_text_layout_placeholder_rects(
    DuiTextLayout* layout,
    DuiRect* out_rects,
    uint32_t rect_capacity,
    uint32_t* out_count) {
  SdlScope lock;
  clear_error();
  if (!layout || !layout->paragraph || !out_count) {
    set_error("Invalid placeholder rectangle arguments.");
    return 0;
  }
  *out_count = 0;
  try {
    const auto boxes = layout->paragraph->getRectsForPlaceholders();
    if (boxes.size() > std::numeric_limits<uint32_t>::max()) {
      set_error("Too many placeholder rectangles.");
      return 0;
    }
    *out_count = static_cast<uint32_t>(boxes.size());
    if (!out_rects) return 1;
    if (rect_capacity < boxes.size()) {
      set_error("Placeholder rectangle buffer is too small.");
      return 0;
    }
    for (size_t index = 0; index < boxes.size(); ++index) {
      write_rect(&out_rects[index], boxes[index].rect, layout->scale);
    }
    return 1;
  } catch (const std::exception& error) {
    set_error(error.what());
    return 0;
  } catch (...) {
    set_error("Unknown native placeholder rectangle error.");
    return 0;
  }
}

int32_t dui_window_present(DuiWindow* window) {SdlScope lock;
  clear_error();
  if (!window || !window->frame_active || !window->surface) {
    set_error("No active frame to present.");
    return 0;
  }

  window->surface->getCanvas()->restore();
  if (window->gpu) {
    std::string reason;
    if (!window->gpu->present(&reason)) {
      if (window->gpu->surface_lost()) {
        // The system lost the surface of the window, so the pixels of this
        // frame are gone with it. The window makes its surface again when the
        // next frame begins.
        std::fprintf(
            stderr,
            "duix gpu: %s The window makes its surface again on the next "
            "frame.\n",
            reason.c_str());
      } else if (!window->gpu->lost()) {
        set_error(reason.c_str());
        return 0;
      } else {
        // The device of the GPU is gone, so the pixels of this frame are gone
        // with it. The windows of the host come back to the GPU when the next
        // frame begins, and a window that cannot come back draws with the
        // raster path.
        std::fprintf(
            stderr,
            "duix gpu: %s The windows come back to the GPU on the next "
            "frame.\n",
            reason.c_str());
      }
    }
    // The swapchain may have been made again while the frame was sent, so the
    // surface of the window follows the surface of the GPU and takes its size.
    if (window->gpu->surface() && window->gpu->surface() != window->surface) {
      window->surface = window->gpu->surface();
      window->pixel_width = window->gpu->width();
      window->pixel_height = window->gpu->height();
    }
    // The next frame paints the whole window, unless the Dart layer names the
    // region that changed before the frame begins.
    window->damage_full = true;
    window->frame_active = false;
    // The window appears together with its first frame. Before that the
    // window of the system would show its own background and its own size.
    if (SDL_GetWindowFlags(window->window) & SDL_WINDOW_HIDDEN) {
      SDL_ShowWindow(window->window);
    }
    return 1;
  }
  void* pixels = nullptr;
  int pitch = 0;
  SDL_Rect region;
  if (window->damage_full) {
    region.x = 0;
    region.y = 0;
    region.w = window->pixel_width;
    region.h = window->pixel_height;
  } else {
    region.x = window->damage_left;
    region.y = window->damage_top;
    region.w = window->damage_right - window->damage_left;
    region.h = window->damage_bottom - window->damage_top;
  }
  if (region.w <= 0 || region.h <= 0) {
    set_error("The window has an empty damaged region.");
    return 0;
  }
  if (!SDL_LockTexture(window->texture, &region, &pixels, &pitch)) {
    set_sdl_error();
    return 0;
  }
  SkPixmap pixmap;
  if (!window->surface->peekPixels(&pixmap)) {
    SDL_UnlockTexture(window->texture);
    set_error("Skia could not expose raster pixels.");
    return 0;
  }
  const size_t source_pitch = pixmap.rowBytes();
  const size_t row_bytes = std::min(
      static_cast<size_t>(region.w) * 4,
      static_cast<size_t>(pitch));
  auto* destination = static_cast<unsigned char*>(pixels);
  const auto* source = static_cast<const unsigned char*>(pixmap.addr()) +
      static_cast<size_t>(region.y) * source_pitch +
      static_cast<size_t>(region.x) * 4;
  for (int row = 0; row < region.h; ++row) {
    std::memcpy(destination + static_cast<size_t>(row) * pitch,
                source + static_cast<size_t>(row) * source_pitch,
                row_bytes);
  }
  SDL_UnlockTexture(window->texture);

  // Resize notifications can arrive before SDL resets the renderer output.
  // Always present to the full current target, not the previous viewport.
  if (window->transparent) {
    // The screen of the window starts clear, so the pixels of the window that
    // are clear stay clear and the desktop shows through them.
    SDL_SetRenderDrawColor(window->renderer, 0, 0, 0, 0);
  }
  if (!SDL_SetRenderViewport(window->renderer, nullptr) ||
      !SDL_SetRenderClipRect(window->renderer, nullptr) ||
      !SDL_RenderClear(window->renderer) ||
      !SDL_RenderTexture(window->renderer, window->texture, nullptr, nullptr) ||
      !SDL_RenderPresent(window->renderer)) {
    set_sdl_error();
    return 0;
  }
  // The next frame paints the whole window, unless the Dart layer names the
  // region that changed before the frame begins.
  window->damage_full = true;
  window->frame_active = false;
  // The window appears together with its first frame. Before that the
  // window of the system would show its own background and its own size.
  // A child window waits for its parent: the system keeps it hidden
  // until the parent is on the screen, so the call is repeated until
  // the window of the system stands on the screen.
  if (SDL_GetWindowFlags(window->window) & SDL_WINDOW_HIDDEN) {
    SDL_ShowWindow(window->window);
  }
  return 1;
}
