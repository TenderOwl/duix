// The GPU path of the windows of duix: Ganesh on Vulkan.
//
// The device and the context are shared by all the windows of the process. A
// device that works lives as long as the process does: the allocator of the
// memory of Skia has to go away after the context and before the device, and
// the objects of Skia that the windows keep (the paragraphs, the caches of the
// glyphs) go away whenever the process ends. A process that destroys the
// device while those objects are alive dies on the way out, and the video
// subsystem of SDL stays up for the same reason.
//
// A device that was lost is another matter: nothing of the process can draw
// with it any more, so every window drops what it holds on it, the device is
// thrown away, and the next window that binds to the device makes a new one.
//
// Every call comes from the native layer under its own lock, so the state is
// touched by one thread at a time.

#ifndef VK_NO_PROTOTYPES
#define VK_NO_PROTOTYPES
#endif
#ifndef SK_USE_INTERNAL_VULKAN_HEADERS
#define SK_USE_INTERNAL_VULKAN_HEADERS
#endif

#include <SDL3/SDL.h>
#include <SDL3/SDL_vulkan.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "dui_gpu.h"

#include "include/core/SkCanvas.h"
#include "include/core/SkColorSpace.h"
#include "include/core/SkImage.h"
#include "include/core/SkImageInfo.h"
#include "include/core/SkRefCnt.h"
#include "include/gpu/GpuTypes.h"
#include "include/gpu/MutableTextureState.h"
#include "include/gpu/ganesh/GrBackendSurface.h"
#include "include/gpu/ganesh/GrContextOptions.h"
#include "include/gpu/ganesh/GrDirectContext.h"
#include "include/gpu/ganesh/GrTypes.h"
#include "include/gpu/ganesh/SkSurfaceGanesh.h"
#include "include/gpu/ganesh/vk/GrVkBackendSurface.h"
#include "include/gpu/ganesh/vk/GrVkDirectContext.h"
#include "include/gpu/ganesh/vk/GrVkTypes.h"
#include "include/gpu/vk/VulkanBackendContext.h"
#include "include/gpu/vk/VulkanExtensions.h"
#include "include/gpu/vk/VulkanMutableTextureState.h"
#include "include/private/gpu/vk/SkiaVulkan.h"
#include "src/gpu/GpuTypesPriv.h"
#include "src/gpu/vk/vulkanmemoryallocator/VulkanMemoryAllocatorPriv.h"

namespace dui_gpu {

namespace {

// Whether the library tells what it does with the GPU. The variable
// DUIX_GPU_VERBOSE=1 turns the messages on.
bool verbose() {
  static const bool value = [] {
    const char* text =
        SDL_GetEnvironmentVariable(SDL_GetEnvironment(), "DUIX_GPU_VERBOSE");
    return text != nullptr && text[0] != '\0' && std::strcmp(text, "0") != 0;
  }();
  return value;
}

void say(const char* message) {
  if (verbose()) std::fprintf(stderr, "duix gpu: %s\n", message);
}

void say(const std::string& message) { say(message.c_str()); }

// The number of the frames after which the device reports that it was lost.
// The variable DUIX_GPU_FAKE_LOSS=<frames> turns the loss on, so a test can
// see what the windows do when the device of the GPU goes away. The loss
// happens once in the life of the process.
int fake_loss_after() {
  static const int value = [] {
    const char* text = SDL_GetEnvironmentVariable(SDL_GetEnvironment(),
                                                  "DUIX_GPU_FAKE_LOSS");
    if (text == nullptr || text[0] == '\0') return 0;
    const int frames = std::atoi(text);
    if (frames > 0) say("the device is lost on purpose after a few frames");
    return frames;
  }();
  return value;
}

// Whether the loss on purpose already happened.
bool g_fake_loss_done = false;

// The entry points of Vulkan. The library of Vulkan is loaded by SDL, so the
// code has no link against it and works on every platform duix runs on.
struct Functions {
  PFN_vkGetInstanceProcAddr GetInstanceProcAddr = nullptr;
  PFN_vkCreateInstance CreateInstance = nullptr;
  PFN_vkDestroyInstance DestroyInstance = nullptr;
  PFN_vkEnumeratePhysicalDevices EnumeratePhysicalDevices = nullptr;
  PFN_vkGetPhysicalDeviceProperties GetPhysicalDeviceProperties = nullptr;
  PFN_vkGetPhysicalDeviceFeatures GetPhysicalDeviceFeatures = nullptr;
  PFN_vkGetPhysicalDeviceQueueFamilyProperties
      GetPhysicalDeviceQueueFamilyProperties = nullptr;
  PFN_vkGetPhysicalDeviceSurfaceSupportKHR
      GetPhysicalDeviceSurfaceSupportKHR = nullptr;
  PFN_vkGetPhysicalDeviceSurfaceCapabilitiesKHR
      GetPhysicalDeviceSurfaceCapabilitiesKHR = nullptr;
  PFN_vkGetPhysicalDeviceSurfaceFormatsKHR
      GetPhysicalDeviceSurfaceFormatsKHR = nullptr;
  PFN_vkGetPhysicalDeviceSurfacePresentModesKHR
      GetPhysicalDeviceSurfacePresentModesKHR = nullptr;
  PFN_vkCreateDevice CreateDevice = nullptr;
  PFN_vkGetDeviceProcAddr GetDeviceProcAddr = nullptr;
  PFN_vkGetDeviceQueue GetDeviceQueue = nullptr;
  PFN_vkDeviceWaitIdle DeviceWaitIdle = nullptr;
  PFN_vkDestroyDevice DestroyDevice = nullptr;
  PFN_vkCreateSwapchainKHR CreateSwapchainKHR = nullptr;
  PFN_vkDestroySwapchainKHR DestroySwapchainKHR = nullptr;
  PFN_vkGetSwapchainImagesKHR GetSwapchainImagesKHR = nullptr;
  PFN_vkAcquireNextImageKHR AcquireNextImageKHR = nullptr;
  PFN_vkQueuePresentKHR QueuePresentKHR = nullptr;
  PFN_vkQueueSubmit QueueSubmit = nullptr;
  PFN_vkCreateSemaphore CreateSemaphore = nullptr;
  PFN_vkDestroySemaphore DestroySemaphore = nullptr;
  PFN_vkCreateFence CreateFence = nullptr;
  PFN_vkDestroyFence DestroyFence = nullptr;
  PFN_vkWaitForFences WaitForFences = nullptr;
  PFN_vkResetFences ResetFences = nullptr;
};

Functions vk;

template <typename T>
T instance_function(VkInstance instance, const char* name) {
  return reinterpret_cast<T>(vk.GetInstanceProcAddr(instance, name));
}

template <typename T>
T device_function(VkDevice device, const char* name) {
  return reinterpret_cast<T>(vk.GetDeviceProcAddr(device, name));
}

void load_instance_functions(VkInstance instance) {
  vk.DestroyInstance =
      instance_function<PFN_vkDestroyInstance>(instance, "vkDestroyInstance");
  vk.EnumeratePhysicalDevices =
      instance_function<PFN_vkEnumeratePhysicalDevices>(
          instance, "vkEnumeratePhysicalDevices");
  vk.GetPhysicalDeviceProperties =
      instance_function<PFN_vkGetPhysicalDeviceProperties>(
          instance, "vkGetPhysicalDeviceProperties");
  vk.GetPhysicalDeviceFeatures =
      instance_function<PFN_vkGetPhysicalDeviceFeatures>(
          instance, "vkGetPhysicalDeviceFeatures");
  vk.GetPhysicalDeviceQueueFamilyProperties =
      instance_function<PFN_vkGetPhysicalDeviceQueueFamilyProperties>(
          instance, "vkGetPhysicalDeviceQueueFamilyProperties");
  vk.GetPhysicalDeviceSurfaceSupportKHR =
      instance_function<PFN_vkGetPhysicalDeviceSurfaceSupportKHR>(
          instance, "vkGetPhysicalDeviceSurfaceSupportKHR");
  vk.GetPhysicalDeviceSurfaceCapabilitiesKHR =
      instance_function<PFN_vkGetPhysicalDeviceSurfaceCapabilitiesKHR>(
          instance, "vkGetPhysicalDeviceSurfaceCapabilitiesKHR");
  vk.GetPhysicalDeviceSurfaceFormatsKHR =
      instance_function<PFN_vkGetPhysicalDeviceSurfaceFormatsKHR>(
          instance, "vkGetPhysicalDeviceSurfaceFormatsKHR");
  vk.GetPhysicalDeviceSurfacePresentModesKHR =
      instance_function<PFN_vkGetPhysicalDeviceSurfacePresentModesKHR>(
          instance, "vkGetPhysicalDeviceSurfacePresentModesKHR");
  vk.CreateDevice =
      instance_function<PFN_vkCreateDevice>(instance, "vkCreateDevice");
  vk.GetDeviceProcAddr = instance_function<PFN_vkGetDeviceProcAddr>(
      instance, "vkGetDeviceProcAddr");
}

void load_device_functions(VkDevice device) {
  vk.GetDeviceQueue =
      device_function<PFN_vkGetDeviceQueue>(device, "vkGetDeviceQueue");
  vk.DeviceWaitIdle =
      device_function<PFN_vkDeviceWaitIdle>(device, "vkDeviceWaitIdle");
  vk.DestroyDevice =
      device_function<PFN_vkDestroyDevice>(device, "vkDestroyDevice");
  vk.CreateSwapchainKHR = device_function<PFN_vkCreateSwapchainKHR>(
      device, "vkCreateSwapchainKHR");
  vk.DestroySwapchainKHR = device_function<PFN_vkDestroySwapchainKHR>(
      device, "vkDestroySwapchainKHR");
  vk.GetSwapchainImagesKHR = device_function<PFN_vkGetSwapchainImagesKHR>(
      device, "vkGetSwapchainImagesKHR");
  vk.AcquireNextImageKHR = device_function<PFN_vkAcquireNextImageKHR>(
      device, "vkAcquireNextImageKHR");
  vk.QueuePresentKHR =
      device_function<PFN_vkQueuePresentKHR>(device, "vkQueuePresentKHR");
  vk.QueueSubmit =
      device_function<PFN_vkQueueSubmit>(device, "vkQueueSubmit");
  vk.CreateSemaphore =
      device_function<PFN_vkCreateSemaphore>(device, "vkCreateSemaphore");
  vk.DestroySemaphore =
      device_function<PFN_vkDestroySemaphore>(device, "vkDestroySemaphore");
  vk.CreateFence = device_function<PFN_vkCreateFence>(device, "vkCreateFence");
  vk.DestroyFence =
      device_function<PFN_vkDestroyFence>(device, "vkDestroyFence");
  vk.WaitForFences =
      device_function<PFN_vkWaitForFences>(device, "vkWaitForFences");
  vk.ResetFences =
      device_function<PFN_vkResetFences>(device, "vkResetFences");
}

// The instance of Vulkan of the process. The surface extensions of the
// platform come from SDL, so the instance can be made before any window.
VkInstance shared_instance(std::string* error) {
  static VkInstance instance = VK_NULL_HANDLE;
  if (instance != VK_NULL_HANDLE) return instance;

  if (!SDL_Vulkan_LoadLibrary(nullptr)) {
    *error = std::string("SDL could not load the library of Vulkan: ") +
             SDL_GetError();
    return VK_NULL_HANDLE;
  }
  vk.GetInstanceProcAddr = reinterpret_cast<PFN_vkGetInstanceProcAddr>(
      SDL_Vulkan_GetVkGetInstanceProcAddr());
  if (vk.GetInstanceProcAddr == nullptr) {
    *error = "SDL gave no way to find the entry points of Vulkan.";
    return VK_NULL_HANDLE;
  }
  vk.CreateInstance = instance_function<PFN_vkCreateInstance>(
      VK_NULL_HANDLE, "vkCreateInstance");
  if (vk.CreateInstance == nullptr) {
    *error = "The entry point vkCreateInstance was not found.";
    return VK_NULL_HANDLE;
  }

  Uint32 extension_count = 0;
  const char* const* extension_names =
      SDL_Vulkan_GetInstanceExtensions(&extension_count);
  if (extension_names == nullptr || extension_count == 0) {
    *error = std::string("SDL gave no extensions of the instance: ") +
             SDL_GetError();
    return VK_NULL_HANDLE;
  }

  VkApplicationInfo application{};
  application.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO;
  application.pApplicationName = "duix";
  application.apiVersion = VK_API_VERSION_1_1;
  VkInstanceCreateInfo info{};
  info.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO;
  info.pApplicationInfo = &application;
  info.enabledExtensionCount = extension_count;
  info.ppEnabledExtensionNames = extension_names;
  VkInstance created = VK_NULL_HANDLE;
  if (vk.CreateInstance(&info, nullptr, &created) != VK_SUCCESS) {
    *error = "The instance of Vulkan was not created.";
    return VK_NULL_HANDLE;
  }
  load_instance_functions(created);
  instance = created;
  return instance;
}

PFN_vkVoidFunction vulkan_get_proc(
    const char* name,
    VkInstance instance,
    VkDevice device) {
  if (device != VK_NULL_HANDLE) return vk.GetDeviceProcAddr(device, name);
  return vk.GetInstanceProcAddr(instance, name);
}

// The device of Vulkan and the context of Ganesh of the process.
struct Device {
  VkInstance instance = VK_NULL_HANDLE;
  VkPhysicalDevice physical_device = VK_NULL_HANDLE;
  VkDevice device = VK_NULL_HANDLE;
  VkQueue queue = VK_NULL_HANDLE;
  uint32_t queue_family = 0;
  VkPhysicalDeviceFeatures features{};
  skgpu::VulkanExtensions extensions;
  skgpu::VulkanBackendContext backend;
  sk_sp<GrDirectContext> context;
  std::string name;
  bool lost = false;
  // The number of the frames that the device presents before it reports that
  // it was lost on purpose.
  int frames_until_loss = 0;
};

// The device of the process. The first window that asks for it makes it, and
// the surface of that window tells which devices can present at all. The
// device is thrown away when it is lost, so a window that binds to the device
// after that makes a new one.
Device* g_device = nullptr;

Device* shared_device(VkInstance instance, VkSurfaceKHR surface,
                      std::string* error) {
  if (g_device != nullptr) {
    if (g_device->lost) {
      *error = "The device of the GPU is lost.";
      return nullptr;
    }
    VkBool32 supported = VK_FALSE;
    vk.GetPhysicalDeviceSurfaceSupportKHR(
        g_device->physical_device, g_device->queue_family, surface, &supported);
    if (supported == VK_FALSE) {
      *error = "The device of the GPU of another window cannot present this "
               "window.";
      return nullptr;
    }
    return g_device;
  }

  uint32_t device_count = 0;
  vk.EnumeratePhysicalDevices(instance, &device_count, nullptr);
  if (device_count == 0) {
    *error = "Vulkan found no device of a GPU.";
    return nullptr;
  }
  std::vector<VkPhysicalDevice> devices(device_count);
  vk.EnumeratePhysicalDevices(instance, &device_count, devices.data());

  VkPhysicalDevice chosen = VK_NULL_HANDLE;
  uint32_t chosen_family = 0;
  std::string chosen_name;
  bool chosen_discrete = false;
  for (VkPhysicalDevice candidate : devices) {
    VkPhysicalDeviceProperties properties{};
    vk.GetPhysicalDeviceProperties(candidate, &properties);
    uint32_t family_count = 0;
    vk.GetPhysicalDeviceQueueFamilyProperties(
        candidate, &family_count, nullptr);
    std::vector<VkQueueFamilyProperties> families(family_count);
    vk.GetPhysicalDeviceQueueFamilyProperties(
        candidate, &family_count, families.data());
    for (uint32_t index = 0; index < family_count; ++index) {
      if ((families[index].queueFlags & VK_QUEUE_GRAPHICS_BIT) == 0) continue;
      VkBool32 supports_present = VK_FALSE;
      vk.GetPhysicalDeviceSurfaceSupportKHR(
          candidate, index, surface, &supports_present);
      if (supports_present == VK_FALSE) continue;
      const bool discrete =
          properties.deviceType == VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU;
      // A discrete card draws faster than the graphics of a processor, so it
      // wins when both can present.
      if (chosen == VK_NULL_HANDLE || (discrete && !chosen_discrete)) {
        chosen = candidate;
        chosen_family = index;
        chosen_name = properties.deviceName;
        chosen_discrete = discrete;
      }
      break;
    }
  }
  if (chosen == VK_NULL_HANDLE) {
    *error = "Vulkan found no device with a queue that draws and presents.";
    return nullptr;
  }

  auto created = std::unique_ptr<Device>(new Device());
  created->instance = instance;
  created->physical_device = chosen;
  created->queue_family = chosen_family;
  created->name = chosen_name;
  vk.GetPhysicalDeviceFeatures(chosen, &created->features);

  const float priority = 1.0f;
  VkDeviceQueueCreateInfo queue_info{};
  queue_info.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO;
  queue_info.queueFamilyIndex = chosen_family;
  queue_info.queueCount = 1;
  queue_info.pQueuePriorities = &priority;
  const char* device_extensions[] = {VK_KHR_SWAPCHAIN_EXTENSION_NAME};
  VkDeviceCreateInfo device_info{};
  device_info.sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO;
  device_info.queueCreateInfoCount = 1;
  device_info.pQueueCreateInfos = &queue_info;
  device_info.enabledExtensionCount = 1;
  device_info.ppEnabledExtensionNames = device_extensions;
  device_info.pEnabledFeatures = &created->features;
  if (vk.CreateDevice(chosen, &device_info, nullptr, &created->device) !=
      VK_SUCCESS) {
    *error = "The device of Vulkan was not created.";
    return nullptr;
  }
  load_device_functions(created->device);
  vk.GetDeviceQueue(created->device, chosen_family, 0, &created->queue);

  created->extensions.init(
      vulkan_get_proc, instance, chosen, 1, device_extensions, 0, nullptr);
  created->backend.fInstance = instance;
  created->backend.fPhysicalDevice = chosen;
  created->backend.fDevice = created->device;
  created->backend.fQueue = created->queue;
  created->backend.fGraphicsQueueIndex = chosen_family;
  created->backend.fMaxAPIVersion = VK_API_VERSION_1_1;
  created->backend.fVkExtensions = &created->extensions;
  created->backend.fDeviceFeatures = &created->features;
  created->backend.fGetProc = vulkan_get_proc;
  created->backend.fMemoryAllocator = skgpu::VulkanMemoryAllocators::Make(
      created->backend, skgpu::ThreadSafe::kYes);
  if (!created->backend.fMemoryAllocator) {
    *error = "The allocator of the memory of the GPU was not made.";
    return nullptr;
  }

  GrContextOptions options;
  created->context = GrDirectContexts::MakeVulkan(created->backend, options);
  if (!created->context) {
    *error = "The context of Ganesh on Vulkan was not created.";
    return nullptr;
  }
  say("device " + created->name +
      (chosen_discrete ? " (discrete)" : " (integrated)"));
  if (!g_fake_loss_done) created->frames_until_loss = fake_loss_after();
  g_device = created.release();
  return g_device;
}

SkColorType color_type_of(VkFormat format) {
  switch (format) {
    case VK_FORMAT_B8G8R8A8_UNORM:
    case VK_FORMAT_B8G8R8A8_SRGB:
      return kBGRA_8888_SkColorType;
    case VK_FORMAT_R8G8B8A8_UNORM:
    case VK_FORMAT_R8G8B8A8_SRGB:
      return kRGBA_8888_SkColorType;
    default:
      return kRGBA_8888_SkColorType;
  }
}

// The number of the frames that may be sent to the GPU at the same time.
constexpr int kSlots = 2;

class VulkanWindow final : public Window {
 public:
  VulkanWindow(
      SDL_Window* window, VkInstance instance, Device* device,
      VkSurfaceKHR surface, bool transparent)
      : sdl_window_(window),
        instance_(instance),
        device_(device),
        surface_(surface),
        transparent_(transparent) {}

  ~VulkanWindow() override {
    if (device_ != nullptr && !device_->lost) {
      vk.DeviceWaitIdle(device_->device);
    }
    release_swapchain();
    surface_image_.reset();
    destroy_sync();
    if (surface_ != VK_NULL_HANDLE) {
      SDL_Vulkan_DestroySurface(instance_, surface_, nullptr);
    }
  }

  // Drops the objects of the queue. The device has to be alive: a device that
  // was thrown away takes its objects with it.
  void destroy_sync() {
    if (device_ == nullptr) return;
    for (int slot = 0; slot < kSlots; ++slot) {
      if (semaphores_[slot] != VK_NULL_HANDLE) {
        vk.DestroySemaphore(device_->device, semaphores_[slot], nullptr);
        semaphores_[slot] = VK_NULL_HANDLE;
      }
      if (fences_[slot] != VK_NULL_HANDLE) {
        vk.DestroyFence(device_->device, fences_[slot], nullptr);
        fences_[slot] = VK_NULL_HANDLE;
      }
    }
    if (acquire_fence_ != VK_NULL_HANDLE) {
      vk.DestroyFence(device_->device, acquire_fence_, nullptr);
      acquire_fence_ = VK_NULL_HANDLE;
    }
  }

  void release_lost() override {
    // The surfaces of Skia go first: they hold the images of the swapchain and
    // the surface of the window, and they cannot outlive the context.
    target_surfaces_.clear();
    targets_.clear();
    images_.clear();
    image_fences_.clear();
    surface_image_.reset();
    if (swapchain_ != VK_NULL_HANDLE && device_ != nullptr) {
      vk.DestroySwapchainKHR(device_->device, swapchain_, nullptr);
      swapchain_ = VK_NULL_HANDLE;
    }
    destroy_sync();
    width_ = 0;
    height_ = 0;
    swapchain_width_ = 0;
    swapchain_height_ = 0;
    slot_ = 0;
    // The device is thrown away after the call, so the window keeps no pointer
    // to it.
    device_ = nullptr;
  }

  bool revive(int width, int height, std::string* error) override {
    // The surface of the window may have been lost together with the device,
    // so it is made again before the window binds to the new device.
    if (surface_lost_ && !make_surface(error)) return false;
    device_ = shared_device(instance_, surface_, error);
    if (device_ == nullptr) return false;
    if (!make_sync(error)) return false;
    return resize(width, height, error);
  }

  bool make_sync(std::string* error) {
    VkSemaphoreCreateInfo semaphore_info{};
    semaphore_info.sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO;
    VkFenceCreateInfo fence_info{};
    fence_info.sType = VK_STRUCTURE_TYPE_FENCE_CREATE_INFO;
    // The fences start signalled, so the first frame does not wait for a
    // frame that was never sent.
    fence_info.flags = VK_FENCE_CREATE_SIGNALED_BIT;
    for (int slot = 0; slot < kSlots; ++slot) {
      if (vk.CreateSemaphore(device_->device, &semaphore_info, nullptr,
                             &semaphores_[slot]) != VK_SUCCESS ||
          vk.CreateFence(device_->device, &fence_info, nullptr,
                         &fences_[slot]) != VK_SUCCESS) {
        *error = "A semaphore or a fence of the GPU was not created.";
        return false;
      }
    }
    if (vk.CreateFence(device_->device, &fence_info, nullptr,
                       &acquire_fence_) != VK_SUCCESS) {
      *error = "The fence of the acquire was not created.";
      return false;
    }
    return true;
  }

  bool resize(int width, int height, std::string* error) override {
    if (device_ == nullptr || device_->lost) {
      *error = "The device of the GPU is lost.";
      return false;
    }
    if (width <= 0 || height <= 0) {
      *error = "The window has an empty pixel surface.";
      return false;
    }
    vk.DeviceWaitIdle(device_->device);
    surface_image_.reset();
    if (!make_swapchain(width, height, error)) return false;
    // The pixels of the window are red, green, blue and alpha, as they are on
    // the raster path, so a frame draws the same pixels on both paths.
    const auto info = SkImageInfo::Make(
        swapchain_width_, swapchain_height_, kRGBA_8888_SkColorType,
        kPremul_SkAlphaType);
    surface_image_ = SkSurfaces::RenderTarget(
        device_->context.get(),
        skgpu::Budgeted::kNo,
        info,
        0,
        kTopLeft_GrSurfaceOrigin,
        nullptr);
    if (!surface_image_) {
      *error = "Skia could not allocate a surface of the GPU.";
      return false;
    }
    width_ = swapchain_width_;
    height_ = swapchain_height_;
    return true;
  }

  // Makes the swapchain and the surface of the window again for the size of
  // its pixels, and keeps the pixels that the window holds.
  bool refit(int width, int height, std::string* error) {
    auto kept = surface_image_ ? surface_image_->makeImageSnapshot() : nullptr;
    if (!resize(width, height, error)) return false;
    if (kept) surface_image_->getCanvas()->drawImage(kept, 0, 0);
    return true;
  }

  int width() const override { return width_; }
  int height() const override { return height_; }

  sk_sp<SkSurface> surface() const override { return surface_image_; }

  GrDirectContext* context() const override {
    return device_ == nullptr ? nullptr : device_->context.get();
  }

  sk_sp<SkSurface> make_target(const SkImageInfo& info) const override {
    if (device_ == nullptr || device_->lost) return nullptr;
    return SkSurfaces::RenderTarget(
        device_->context.get(),
        skgpu::Budgeted::kNo,
        info,
        0,
        kTopLeft_GrSurfaceOrigin,
        nullptr);
  }

  bool present(std::string* error) override {
    if (device_ == nullptr || device_->lost) {
      *error = "The device of the GPU is lost.";
      return false;
    }
    if (!surface_image_) {
      *error = "The window has no surface of the GPU.";
      return false;
    }
    for (int attempt = 0; attempt < 2; ++attempt) {
      bool out_of_date = false;
      if (present_once(error, &out_of_date)) return true;
      if (!out_of_date || device_->lost || surface_lost_) return false;
      // The swapchain does not fit the window any more, which happens while
      // the window changes its size. It is made again for the size the window
      // has now, and the frame is sent once more.
      int width = 0;
      int height = 0;
      if (!SDL_GetWindowSizeInPixels(sdl_window_, &width, &height) ||
          width <= 0 || height <= 0) {
        *error = "The window has an empty pixel surface.";
        return false;
      }
      say("the swapchain was out of date");
      if (!refit(width, height, error)) return false;
    }
    *error = "The frame was not presented twice.";
    return false;
  }

  bool lost() const override { return device_ == nullptr || device_->lost; }

  bool surface_lost() const override { return surface_lost_; }

  bool rebuild_surface(int width, int height, std::string* error) override {
    if (device_ == nullptr || device_->lost) {
      *error = "The device of the GPU is lost.";
      return false;
    }
    vk.DeviceWaitIdle(device_->device);
    surface_image_.reset();
    release_swapchain();
    if (!make_surface(error)) return false;
    return resize(width, height, error);
  }

 private:
  // Makes the surface of the window again. The surface of Vulkan goes away
  // when the system loses it, and SDL tells the new one from the window.
  bool make_surface(std::string* error) {
    if (surface_ != VK_NULL_HANDLE) {
      SDL_Vulkan_DestroySurface(instance_, surface_, nullptr);
      surface_ = VK_NULL_HANDLE;
    }
    VkSurfaceKHR surface = VK_NULL_HANDLE;
    if (!SDL_Vulkan_CreateSurface(sdl_window_, instance_, nullptr, &surface)) {
      *error = std::string("SDL could not create the surface of the window: ") +
               SDL_GetError();
      return false;
    }
    surface_ = surface;
    surface_lost_ = false;
    if (device_ == nullptr) return true;
    VkBool32 supported = VK_FALSE;
    vk.GetPhysicalDeviceSurfaceSupportKHR(
        device_->physical_device, device_->queue_family, surface_, &supported);
    if (supported == VK_FALSE) {
      *error = "The device of the GPU cannot present the window on this "
               "display.";
      return false;
    }
    return true;
  }

  void release_swapchain() {
    target_surfaces_.clear();
    targets_.clear();
    images_.clear();
    image_fences_.clear();
    if (swapchain_ != VK_NULL_HANDLE && device_ != nullptr) {
      vk.DestroySwapchainKHR(device_->device, swapchain_, nullptr);
      swapchain_ = VK_NULL_HANDLE;
    }
  }

  bool make_swapchain(int width, int height, std::string* error) {
    VkSurfaceCapabilitiesKHR capabilities{};
    if (vk.GetPhysicalDeviceSurfaceCapabilitiesKHR(
            device_->physical_device, surface_, &capabilities) != VK_SUCCESS) {
      *error = "The capabilities of the surface of the window were not read.";
      return false;
    }

    uint32_t format_count = 0;
    vk.GetPhysicalDeviceSurfaceFormatsKHR(
        device_->physical_device, surface_, &format_count, nullptr);
    std::vector<VkSurfaceFormatKHR> formats(format_count);
    vk.GetPhysicalDeviceSurfaceFormatsKHR(
        device_->physical_device, surface_, &format_count, formats.data());
    if (formats.empty()) {
      *error = "The surface of the window has no formats.";
      return false;
    }
    VkSurfaceFormatKHR chosen = formats[0];
    for (const VkSurfaceFormatKHR& candidate : formats) {
      if (candidate.format == VK_FORMAT_B8G8R8A8_UNORM ||
          candidate.format == VK_FORMAT_R8G8B8A8_UNORM) {
        chosen = candidate;
        break;
      }
    }

    VkExtent2D extent{};
    extent.width = static_cast<uint32_t>(width);
    extent.height = static_cast<uint32_t>(height);
    if (capabilities.currentExtent.width != 0xFFFFFFFF &&
        capabilities.currentExtent.height != 0xFFFFFFFF) {
      // The surface of the window has a size of its own that the window
      // cannot change, so the swapchain takes that size.
      extent = capabilities.currentExtent;
    } else {
      // The swapchain takes the size the surface allows, which may be smaller
      // than the size of a window that is larger than the display.
      const uint32_t least_width = capabilities.minImageExtent.width;
      const uint32_t most_width = capabilities.maxImageExtent.width;
      const uint32_t least_height = capabilities.minImageExtent.height;
      const uint32_t most_height = capabilities.maxImageExtent.height;
      if (extent.width < least_width) extent.width = least_width;
      if (extent.width > most_width) extent.width = most_width;
      if (extent.height < least_height) extent.height = least_height;
      if (extent.height > most_height) extent.height = most_height;
    }
    if (extent.width == 0 || extent.height == 0) {
      *error = "The surface of the window has an empty size.";
      return false;
    }
    if (static_cast<int>(extent.width) != width ||
        static_cast<int>(extent.height) != height) {
      say(
          "the swapchain takes " + std::to_string(extent.width) + "x" +
          std::to_string(extent.height) + " for the window of " +
          std::to_string(width) + "x" + std::to_string(height));
    }

    uint32_t image_count = capabilities.minImageCount + 1;
    if (capabilities.maxImageCount > 0 &&
        image_count > capabilities.maxImageCount) {
      image_count = capabilities.maxImageCount;
    }

    VkCompositeAlphaFlagBitsKHR composite_alpha =
        VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR;
    if (transparent_) {
      // The pixels of the window keep their alpha, so the corners of the
      // window can be clear, and the screen of the system blends them with
      // what stands behind the window.
      composite_alpha = VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR;
      if (capabilities.supportedCompositeAlpha &
          VK_COMPOSITE_ALPHA_PRE_MULTIPLIED_BIT_KHR) {
        composite_alpha = VK_COMPOSITE_ALPHA_PRE_MULTIPLIED_BIT_KHR;
      } else if (capabilities.supportedCompositeAlpha &
                 VK_COMPOSITE_ALPHA_POST_MULTIPLIED_BIT_KHR) {
        composite_alpha = VK_COMPOSITE_ALPHA_POST_MULTIPLIED_BIT_KHR;
      } else {
        say(
            "the system cannot blend the pixels of the window with the screen, "
            "so the corners of the window stay square");
        transparent_ = false;
      }
    } else if ((capabilities.supportedCompositeAlpha &
                VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR) == 0) {
      if (capabilities.supportedCompositeAlpha &
          VK_COMPOSITE_ALPHA_INHERIT_BIT_KHR) {
        composite_alpha = VK_COMPOSITE_ALPHA_INHERIT_BIT_KHR;
      } else if (capabilities.supportedCompositeAlpha &
                 VK_COMPOSITE_ALPHA_PRE_MULTIPLIED_BIT_KHR) {
        composite_alpha = VK_COMPOSITE_ALPHA_PRE_MULTIPLIED_BIT_KHR;
      } else {
        composite_alpha = VK_COMPOSITE_ALPHA_POST_MULTIPLIED_BIT_KHR;
      }
    }

    // Skia wraps an image of the swapchain only when the image can be read
    // and written by a copy, so the usage of the swapchain carries the bits
    // of the transfer.
    VkImageUsageFlags usage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT |
                              VK_IMAGE_USAGE_TRANSFER_SRC_BIT |
                              VK_IMAGE_USAGE_TRANSFER_DST_BIT;
    usage &= capabilities.supportedUsageFlags;
    if ((usage & VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT) == 0 ||
        (usage & VK_IMAGE_USAGE_TRANSFER_SRC_BIT) == 0 ||
        (usage & VK_IMAGE_USAGE_TRANSFER_DST_BIT) == 0) {
      *error = "The surface of the window does not support the usage Skia "
               "needs.";
      return false;
    }

    VkSwapchainCreateInfoKHR info{};
    info.sType = VK_STRUCTURE_TYPE_SWAPCHAIN_CREATE_INFO_KHR;
    info.surface = surface_;
    info.minImageCount = image_count;
    info.imageFormat = chosen.format;
    info.imageColorSpace = chosen.colorSpace;
    info.imageExtent = extent;
    info.imageArrayLayers = 1;
    info.imageUsage = usage;
    info.imageSharingMode = VK_SHARING_MODE_EXCLUSIVE;
    info.preTransform = capabilities.currentTransform;
    info.compositeAlpha = composite_alpha;
    // The mode of the queue waits for the vertical blank, as the renderer of
    // SDL does on the raster path.
    info.presentMode = VK_PRESENT_MODE_FIFO_KHR;
    info.clipped = VK_TRUE;
    info.oldSwapchain = swapchain_;

    VkSwapchainKHR swapchain = VK_NULL_HANDLE;
    if (vk.CreateSwapchainKHR(device_->device, &info, nullptr, &swapchain) !=
        VK_SUCCESS) {
      *error = "The swapchain of the window was not created.";
      return false;
    }

    // The surfaces of the old swapchain go away before the images of the old
    // swapchain do.
    target_surfaces_.clear();
    targets_.clear();
    images_.clear();
    image_fences_.clear();
    if (swapchain_ != VK_NULL_HANDLE) {
      vk.DestroySwapchainKHR(device_->device, swapchain_, nullptr);
    }
    swapchain_ = swapchain;
    format_ = chosen.format;
    usage_ = usage;
    swapchain_width_ = static_cast<int>(extent.width);
    swapchain_height_ = static_cast<int>(extent.height);

    uint32_t count = 0;
    vk.GetSwapchainImagesKHR(device_->device, swapchain_, &count, nullptr);
    images_.resize(count);
    vk.GetSwapchainImagesKHR(device_->device, swapchain_, &count,
                             images_.data());
    image_fences_.assign(count, VK_NULL_HANDLE);

    for (VkImage image : images_) {
      GrVkImageInfo image_info;
      image_info.fImage = image;
      image_info.fImageTiling = VK_IMAGE_TILING_OPTIMAL;
      image_info.fImageLayout = VK_IMAGE_LAYOUT_PRESENT_SRC_KHR;
      image_info.fFormat = format_;
      image_info.fImageUsageFlags = usage_;
      image_info.fSampleCount = 1;
      image_info.fLevelCount = 1;
      image_info.fCurrentQueueFamily = device_->queue_family;
      image_info.fSharingMode = VK_SHARING_MODE_EXCLUSIVE;
      GrBackendRenderTarget target = GrBackendRenderTargets::MakeVk(
          swapchain_width_, swapchain_height_, image_info);
      if (!target.isValid()) {
        *error = "A render target of the swapchain was not made.";
        return false;
      }
      sk_sp<SkSurface> wrapped = SkSurfaces::WrapBackendRenderTarget(
          device_->context.get(),
          target,
          kTopLeft_GrSurfaceOrigin,
          color_type_of(format_),
          nullptr,
          nullptr);
      if (!wrapped) {
        *error = "An image of the swapchain was not wrapped by Skia.";
        return false;
      }
      targets_.push_back(target);
      target_surfaces_.push_back(wrapped);
    }
    return true;
  }

  bool present_once(std::string* error, bool* out_of_date) {
    // The loss on purpose stands where a real loss shows up: the frame that
    // was sent does not reach the screen.
    if (device_->frames_until_loss > 0 && --device_->frames_until_loss == 0) {
      device_->lost = true;
      g_fake_loss_done = true;
      *error = "The device of the GPU was lost.";
      say("the device was lost on purpose (DUIX_GPU_FAKE_LOSS)");
      return false;
    }
    const int slot = slot_;
    if (vk.WaitForFences(device_->device, 1, &fences_[slot], VK_TRUE,
                         UINT64_MAX) != VK_SUCCESS) {
      *error = "The fence of the frame was not waited for.";
      return false;
    }
    vk.ResetFences(device_->device, 1, &fences_[slot]);

    uint32_t index = 0;
    VkResult result = vk.AcquireNextImageKHR(
        device_->device, swapchain_, 1000000000ull, VK_NULL_HANDLE,
        acquire_fence_, &index);
    if (result == VK_ERROR_OUT_OF_DATE_KHR) {
      *out_of_date = true;
      return false;
    }
    if (result == VK_ERROR_DEVICE_LOST) {
      device_->lost = true;
      *error = "The device of the GPU was lost.";
      return false;
    }
    if (result == VK_ERROR_SURFACE_LOST_KHR) {
      surface_lost_ = true;
      *error = "The surface of the window was lost.";
      return false;
    }
    if (result != VK_SUCCESS && result != VK_SUBOPTIMAL_KHR) {
      *error = "An image of the swapchain was not acquired.";
      return false;
    }
    vk.WaitForFences(device_->device, 1, &acquire_fence_, VK_TRUE, UINT64_MAX);
    vk.ResetFences(device_->device, 1, &acquire_fence_);
    if (image_fences_[index] != VK_NULL_HANDLE &&
        image_fences_[index] != fences_[slot]) {
      vk.WaitForFences(
          device_->device, 1, &image_fences_[index], VK_TRUE, UINT64_MAX);
    }
    image_fences_[index] = fences_[slot];

    // The whole surface of the window goes to the image of the swapchain: the
    // surface keeps the pixels of the parts of the window that the frame did
    // not paint.
    auto image = surface_image_->makeImageSnapshot();
    if (!image) {
      *error = "The pixels of the window were not read by Skia.";
      return false;
    }
    auto* canvas = target_surfaces_[index]->getCanvas();
    if (target_surfaces_[index]->width() != surface_image_->width() ||
        target_surfaces_[index]->height() != surface_image_->height()) {
      // The image of the swapchain is of another size than the surface of the
      // window, so the part that the surface does not cover would show what
      // the image held before.
      say(
          "the image of the swapchain is " +
          std::to_string(target_surfaces_[index]->width()) + "x" +
          std::to_string(target_surfaces_[index]->height()) +
          " and the surface of the window is " +
          std::to_string(surface_image_->width()) + "x" +
          std::to_string(surface_image_->height()));
      canvas->clear(SK_ColorTRANSPARENT);
    }
    if (transparent_) {
      // The pixels of the window keep their alpha, so they go to the image of
      // the swapchain as they are. A blend would mix them with what the image
      // held before, and the clear pixels of the window would not be clear.
      SkPaint paint;
      paint.setBlendMode(SkBlendMode::kSrc);
      canvas->drawImage(image, 0, 0, SkSamplingOptions(), &paint);
    } else {
      canvas->drawImage(image, 0, 0);
    }
    skgpu::MutableTextureState present_state =
        skgpu::MutableTextureStates::MakeVulkan(
            VK_IMAGE_LAYOUT_PRESENT_SRC_KHR, device_->queue_family);
    GrFlushInfo flush_info;
    device_->context->flush(
        target_surfaces_[index].get(), flush_info, &present_state);
    device_->context->submit();

    // The work of Skia is already in the queue, so an empty submit signals the
    // semaphore of the present and the fence of the frame.
    VkSubmitInfo submit{};
    submit.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO;
    submit.signalSemaphoreCount = 1;
    submit.pSignalSemaphores = &semaphores_[slot];
    if (vk.QueueSubmit(device_->queue, 1, &submit, fences_[slot]) !=
        VK_SUCCESS) {
      *error = "The frame was not sent to the queue of the GPU.";
      return false;
    }

    VkPresentInfoKHR present{};
    present.sType = VK_STRUCTURE_TYPE_PRESENT_INFO_KHR;
    present.waitSemaphoreCount = 1;
    present.pWaitSemaphores = &semaphores_[slot];
    present.swapchainCount = 1;
    present.pSwapchains = &swapchain_;
    present.pImageIndices = &index;
    result = vk.QueuePresentKHR(device_->queue, &present);
    slot_ = (slot + 1) % kSlots;
    if (result == VK_ERROR_OUT_OF_DATE_KHR ||
        result == VK_SUBOPTIMAL_KHR) {
      *out_of_date = true;
      return false;
    }
    if (result == VK_ERROR_DEVICE_LOST) {
      device_->lost = true;
      *error = "The device of the GPU was lost.";
      return false;
    }
    if (result == VK_ERROR_SURFACE_LOST_KHR) {
      surface_lost_ = true;
      *error = "The surface of the window was lost.";
      return false;
    }
    if (result != VK_SUCCESS) {
      *error = "The frame was not presented.";
      return false;
    }
    return true;
  }

  SDL_Window* sdl_window_ = nullptr;
  VkInstance instance_ = VK_NULL_HANDLE;
  Device* device_ = nullptr;
  VkSurfaceKHR surface_ = VK_NULL_HANDLE;
  // Whether the pixels of the window keep their alpha, so the corners of the
  // window can be clear.
  bool transparent_ = false;

  VkSwapchainKHR swapchain_ = VK_NULL_HANDLE;
  VkFormat format_ = VK_FORMAT_UNDEFINED;
  VkImageUsageFlags usage_ = 0;
  int swapchain_width_ = 0;
  int swapchain_height_ = 0;
  std::vector<VkImage> images_;
  std::vector<GrBackendRenderTarget> targets_;
  std::vector<sk_sp<SkSurface>> target_surfaces_;
  std::vector<VkFence> image_fences_;

  sk_sp<SkSurface> surface_image_;
  int width_ = 0;
  int height_ = 0;

  VkSemaphore semaphores_[kSlots] = {VK_NULL_HANDLE, VK_NULL_HANDLE};
  VkFence fences_[kSlots] = {VK_NULL_HANDLE, VK_NULL_HANDLE};
  VkFence acquire_fence_ = VK_NULL_HANDLE;
  int slot_ = 0;
  // Whether the system lost the surface of the window since it was made.
  bool surface_lost_ = false;
};

}  // namespace

bool compiled_in() { return true; }

bool allowed() {
  static const bool value = [] {
    const char* text =
        SDL_GetEnvironmentVariable(SDL_GetEnvironment(), "DUIX_GPU");
    const bool off = text != nullptr && std::strcmp(text, "0") == 0;
    if (off) say("the raster path is used for every window (DUIX_GPU=0)");
    return !off;
  }();
  return value;
}

Window::~Window() = default;

std::unique_ptr<Window> Window::create(
    SDL_Window* window,
    bool transparent,
    std::string* error) {
  std::string local;
  std::string* reason = error != nullptr ? error : &local;
  if (window == nullptr) {
    *reason = "The window is not valid.";
    return nullptr;
  }
  VkInstance instance = shared_instance(reason);
  if (instance == VK_NULL_HANDLE) return nullptr;

  VkSurfaceKHR surface = VK_NULL_HANDLE;
  if (!SDL_Vulkan_CreateSurface(window, instance, nullptr, &surface)) {
    *reason = std::string("SDL could not create the surface of the window: ") +
              SDL_GetError();
    return nullptr;
  }
  Device* device = shared_device(instance, surface, reason);
  if (device == nullptr) {
    SDL_Vulkan_DestroySurface(instance, surface, nullptr);
    return nullptr;
  }
  auto created = std::make_unique<VulkanWindow>(
      window, instance, device, surface, transparent);
  if (!created->make_sync(reason)) return nullptr;
  return created;
}

bool device_lost() { return g_device != nullptr && g_device->lost; }

bool drop_lost_device(std::string* error) {
  Device* device = g_device;
  if (device == nullptr) {
    *error = "The process has no device of the GPU to throw away.";
    return false;
  }
  if (!device->lost) {
    *error = "The device of the GPU is not lost.";
    return false;
  }
  // The context gives up everything it holds without asking the lost device
  // for work, and the allocator of the memory goes away after the context and
  // before the device.
  if (device->context) device->context->abandonContext();
  device->context.reset();
  device->backend.fMemoryAllocator.reset();
  if (device->device != VK_NULL_HANDLE) {
    vk.DestroyDevice(device->device, nullptr);
    device->device = VK_NULL_HANDLE;
  }
  delete device;
  g_device = nullptr;
  say("the lost device was thrown away");
  return true;
}

}  // namespace dui_gpu
