// The GPU path of a build of duix that has none.
//
// The library is built with this file when Skia was built without Vulkan, so
// the rest of the native code asks the same questions and gets the answers of
// the raster path.

#include "dui_gpu.h"

namespace dui_gpu {

bool compiled_in() { return false; }

bool allowed() { return false; }

bool device_lost() { return false; }

bool drop_lost_device(std::string* error) {
  if (error != nullptr) *error = "This build of duix has no GPU path.";
  return false;
}

namespace {

class NoGpuWindow final : public Window {
 public:
  bool resize(int, int, std::string* error) override {
    if (error != nullptr) *error = "This build of duix has no GPU path.";
    return false;
  }

  int width() const override { return 0; }
  int height() const override { return 0; }
  sk_sp<SkSurface> surface() const override { return nullptr; }
  GrDirectContext* context() const override { return nullptr; }

  sk_sp<SkSurface> make_target(const SkImageInfo&) const override {
    return nullptr;
  }

  bool present(std::string* error) override {
    if (error != nullptr) *error = "This build of duix has no GPU path.";
    return false;
  }

  bool lost() const override { return false; }

  bool surface_lost() const override { return false; }

  bool rebuild_surface(int, int, std::string* error) override {
    if (error != nullptr) *error = "This build of duix has no GPU path.";
    return false;
  }

  void release_lost() override {}

  bool revive(int, int, std::string* error) override {
    if (error != nullptr) *error = "This build of duix has no GPU path.";
    return false;
  }
};

}  // namespace

Window::~Window() = default;

std::unique_ptr<Window> Window::create(
    SDL_Window*,
    bool,
    std::string* error) {
  if (error != nullptr) *error = "This build of duix has no GPU path.";
  return nullptr;
}

}  // namespace dui_gpu
