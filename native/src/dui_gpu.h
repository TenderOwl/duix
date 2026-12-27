// The GPU path of the windows of duix: Ganesh on Vulkan.
//
// A window that draws with the GPU keeps its pixels in a surface of the GPU
// that lives as long as the size of the window stays the same, so a frame that
// paints a part of the window keeps the pixels of the earlier frame. The
// present puts the whole surface on the screen through the swapchain of the
// window.
//
// The device and the context are shared by all the windows of the process, so
// the state of one window holds only what belongs to that window.
#ifndef DUI_GPU_H_
#define DUI_GPU_H_

#include <memory>
#include <string>

#include "include/core/SkImageInfo.h"
#include "include/core/SkSurface.h"

class GrDirectContext;
struct SDL_Window;

namespace dui_gpu {

// Whether this build of the library has a GPU path at all.
bool compiled_in();

// Whether the environment lets the windows use the GPU path. The variable
// DUIX_GPU=0 keeps every window on the raster path.
bool allowed();

// Whether the device of the process was lost and no window brought it back
// yet. A window that is made while this stands cannot draw with the GPU, so
// the caller has to bring the device back first.
bool device_lost();

// Throws the device of the process away after it was lost, so the next window
// that binds to the device makes a new one.
//
// Every window has to drop what it holds on the lost device before the call:
// the objects of Skia of one window cannot outlive the context they were made
// with. The answer is false when there is nothing to throw away or when the
// device is not lost, and the reason stands in the error.
bool drop_lost_device(std::string* error);

// The state of one window that draws with the GPU.
class Window {
 public:
  // Makes the state of a window. The window of SDL has to be made with
  // SDL_WINDOW_VULKAN. A transparent window keeps the alpha of every pixel of
  // its frame, so the swapchain of the window has to blend the pixels with the
  // screen. The answer is empty when the GPU path cannot be used, and the
  // reason stands in the error.
  static std::unique_ptr<Window> create(
      SDL_Window* window,
      bool transparent,
      std::string* error);

  virtual ~Window();

  Window(const Window&) = delete;
  Window& operator=(const Window&) = delete;

  // Makes the swapchain and the surface of the window for the size of its
  // pixels. The pixels that the window held are gone.
  virtual bool resize(int width, int height, std::string* error) = 0;

  virtual int width() const = 0;
  virtual int height() const = 0;

  // The surface that holds the pixels of the window.
  virtual sk_sp<SkSurface> surface() const = 0;

  // The context of the GPU that the window draws with.
  virtual GrDirectContext* context() const = 0;

  // Makes a surface of the GPU for a drawing that is kept, like the drawing
  // of a shape of the cache.
  virtual sk_sp<SkSurface> make_target(const SkImageInfo& info) const = 0;

  // Puts the pixels of the surface of the window on the screen.
  virtual bool present(std::string* error) = 0;

  // Whether the device of the GPU is gone. The window has to go back to the
  // raster path.
  virtual bool lost() const = 0;

  // Whether the system lost the surface of the window. The surface of a window
  // may go away while the window moves to another display, and the window has
  // to make its surface again before it can present a frame.
  virtual bool surface_lost() const = 0;

  // Makes the surface of the window again for the size of its pixels, and
  // binds it to the device of the process. The pixels that the window held
  // are gone.
  virtual bool rebuild_surface(int width, int height, std::string* error) = 0;

  // Drops everything that belongs to the device that was lost: the surfaces of
  // Skia first, then the swapchain and the objects of the queue. The window
  // keeps the surface of the instance, so it can bind to a new device.
  virtual void release_lost() = 0;

  // Binds the window to the device of the process, which is made anew when it
  // was thrown away, and makes the swapchain and the surface of the window for
  // the size of its pixels. The pixels that the window held are gone.
  virtual bool revive(int width, int height, std::string* error) = 0;

 protected:
  Window() = default;
};

}  // namespace dui_gpu

#endif  // DUI_GPU_H_
