cmake_minimum_required(VERSION 3.24)
project(dui_native VERSION 0.1.0 LANGUAGES CXX)

# Skia's default Windows GN build uses the static MSVC runtime.
if(MSVC)
  set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
endif()

# Skia is built with C++20, and its headers use the concepts of the
# language, so the native library has to be built with it as well.
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_VISIBILITY_PRESET hidden)

find_package(SDL3 CONFIG REQUIRED)
set(SKIA_EXTRA_LIBRARIES "" CACHE STRING "Additional libraries required by static Skia")
option(DUI_SDL_STATIC "Link SDL3 statically" ON)
option(DUI_GPU "Draw the frames with Ganesh on Vulkan" ON)

if(NOT SKIA_ROOT)
  message(FATAL_ERROR "Set SKIA_ROOT to a Skia source/build checkout.")
endif()
if(NOT SKIA_LIBRARY)
  message(FATAL_ERROR "Set SKIA_LIBRARY to the built Skia library path.")
endif()

add_library(dui_native SHARED
  src/dui_native.cpp
  src/uia_windows.cpp
)

# The GPU path needs a Skia that was built with Ganesh on Vulkan. A Skia that
# has no Vulkan is linked with the stub of the GPU path, and every window then
# draws with the raster path.
set(DUI_GPU_SOURCE src/dui_gpu_stub.cpp)
if(DUI_GPU)
  include(CheckCXXSourceCompiles)
  # The test project writes the libraries into a file of its own, where a path
  # with backslashes is read as an escape sequence, so the paths are made
  # portable before they are handed over.
  set(DUI_CHECK_INCLUDES "")
  foreach(directory ${SKIA_ROOT} "${SKIA_ROOT}/include")
    file(TO_CMAKE_PATH "${directory}" directory)
    list(APPEND DUI_CHECK_INCLUDES "${directory}")
  endforeach()
  set(DUI_CHECK_LIBRARIES "")
  foreach(library ${SKIA_LIBRARY} ${SKIA_EXTRA_LIBRARIES})
    file(TO_CMAKE_PATH "${library}" library)
    list(APPEND DUI_CHECK_LIBRARIES "${library}")
  endforeach()
  set(CMAKE_REQUIRED_INCLUDES ${DUI_CHECK_INCLUDES})
  set(CMAKE_REQUIRED_LIBRARIES ${DUI_CHECK_LIBRARIES})
  set(CMAKE_REQUIRED_DEFINITIONS -DVK_NO_PROTOTYPES -DSK_USE_INTERNAL_VULKAN_HEADERS)
  # The libraries of Skia are built with the release runtime, so the test has
  # to be built with it too.
  set(CMAKE_TRY_COMPILE_CONFIGURATION Release)
  # The answer of the test is dropped before every run: the libraries of Skia
  # are rebuilt in place, and a cached answer of an earlier build would keep
  # the GPU path out of a library that now has it.
  unset(DUI_SKIA_HAS_VULKAN CACHE)
  check_cxx_source_compiles("
#include \"include/gpu/ganesh/GrContextOptions.h\"
#include \"include/gpu/ganesh/GrDirectContext.h\"
#include \"include/gpu/ganesh/vk/GrVkDirectContext.h\"
#include \"include/gpu/vk/VulkanBackendContext.h\"
int main() {
  skgpu::VulkanBackendContext backend;
  GrContextOptions options;
  sk_sp<GrDirectContext> context = GrDirectContexts::MakeVulkan(backend, options);
  return context ? 0 : 1;
}
" DUI_SKIA_HAS_VULKAN)
  unset(CMAKE_REQUIRED_INCLUDES)
  unset(CMAKE_REQUIRED_LIBRARIES)
  unset(CMAKE_REQUIRED_DEFINITIONS)
  if(DUI_SKIA_HAS_VULKAN)
    set(DUI_GPU_SOURCE src/dui_gpu_vulkan.cpp)
  else()
    message(STATUS "Skia was built without Vulkan: duix is built without the GPU path.")
  endif()
endif()
target_sources(dui_native PRIVATE ${DUI_GPU_SOURCE})
set_source_files_properties(${DUI_GPU_SOURCE} PROPERTIES
  COMPILE_DEFINITIONS "VK_NO_PROTOTYPES;SK_USE_INTERNAL_VULKAN_HEADERS"
)

target_include_directories(dui_native
  PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/include
  PRIVATE
    ${SKIA_ROOT}
    ${SKIA_ROOT}/include
)

if(DUI_SDL_STATIC AND TARGET SDL3::SDL3-static)
  set(DUI_SDL_TARGET SDL3::SDL3-static)
else()
  set(DUI_SDL_TARGET SDL3::SDL3)
endif()

target_link_libraries(dui_native
  PRIVATE
    ${DUI_SDL_TARGET}
    ${SKIA_LIBRARY}
    ${SKIA_EXTRA_LIBRARIES}
)

add_executable(dui_paragraph_smoke
  src/paragraph_smoke.cpp
)
target_include_directories(dui_paragraph_smoke
  PRIVATE
    ${SKIA_ROOT}
    ${SKIA_ROOT}/include
)
target_link_libraries(dui_paragraph_smoke
  PRIVATE
    ${SKIA_LIBRARY}
    ${SKIA_EXTRA_LIBRARIES}
)
if(MSVC)
  target_compile_options(
    dui_paragraph_smoke PRIVATE /D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH
  )
endif()
set_target_properties(dui_paragraph_smoke PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin
)

if(WIN32)
  # UI Automation serves the semantics tree of the windows to the assistive
  # technologies of the system, so the helpers of the subsystem are needed.
  target_link_libraries(dui_native PRIVATE ole32 UIAutomationCore)
elseif(APPLE)
  enable_language(OBJCXX)
  target_sources(dui_native PRIVATE src/file_dialog_macos.mm)
  set_source_files_properties(
    src/file_dialog_macos.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc"
  )
  # A plain name would be turned into "-lAppKit", which does not find a
  # framework. A framework has to be passed as a path, and CMake then links it
  # with "-framework". The same frameworks are needed by the Skia libraries of
  # the paragraph smoke.
  foreach(framework
      AppKit
      ApplicationServices
      CoreText
      CoreGraphics
      Foundation
      UniformTypeIdentifiers)
    find_library(DUI_FRAMEWORK_${framework} ${framework})
    if(NOT DUI_FRAMEWORK_${framework})
      message(FATAL_ERROR "The ${framework} framework was not found.")
    endif()
    target_link_libraries(dui_native PRIVATE ${DUI_FRAMEWORK_${framework}})
    target_link_libraries(
      dui_paragraph_smoke PRIVATE ${DUI_FRAMEWORK_${framework}}
    )
  endforeach()
elseif(UNIX)
  find_package(PkgConfig REQUIRED)
  pkg_check_modules(GTK4 REQUIRED IMPORTED_TARGET gtk4>=4.10)
  target_link_libraries(dui_native PRIVATE PkgConfig::GTK4)
endif()

if(MSVC)
  target_compile_options(dui_native PRIVATE /W4 /EHsc)
  # Newer Visual Studio versions ship an STL that refuses older clang
  # versions, and Skia silences the same check for its own build. The native
  # library uses the same compiler, so the check has to be silenced here too.
  target_compile_options(
    dui_native PRIVATE /D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH
  )
else()
  target_compile_options(dui_native PRIVATE -Wall -Wextra -Wpedantic)
endif()

set_target_properties(dui_native PROPERTIES
  OUTPUT_NAME dui_native
  RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin
  LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin
)

# The ICU data file is loaded from the directory of the executable or of the
# native library, so it has to be installed next to the library. Only Windows
# loads it from the disk, on the other systems Skia links it into the library.
set(SKIA_ICU_DATA "${SKIA_ROOT}/out/Release/icudtl.dat" CACHE FILEPATH
    "Path to the Skia ICU data file (icudtl.dat)")

# CMake re-parses install() arguments at install time, and a Windows path with
# backslashes would be read as an escape sequence ("\U" is invalid). Normalize
# the path to forward slashes once, at configure time.
if(SKIA_ICU_DATA)
  file(TO_CMAKE_PATH "${SKIA_ICU_DATA}" DUI_ICU_DATA)
endif()

if(WIN32)
  install(TARGETS dui_native RUNTIME DESTINATION bin)
  if(DUI_ICU_DATA AND EXISTS "${DUI_ICU_DATA}")
    install(FILES "${DUI_ICU_DATA}" DESTINATION bin)
  else()
    message(WARNING "Skia ICU data file not found (${SKIA_ICU_DATA}); "
                    "Unicode shaping will be limited.")
  endif()
else()
  install(TARGETS dui_native LIBRARY DESTINATION lib)
endif()

if(APPLE)
  # A packaged application loads the library from its own bundle, so the
  # install name and the runtime search path stay relative to the executable.
  set_target_properties(dui_native PROPERTIES
    BUILD_WITH_INSTALL_NAME_DIR TRUE
    INSTALL_NAME_DIR "@rpath"
    INSTALL_RPATH "@executable_path;@loader_path;@executable_path/../Frameworks"
  )
elseif(UNIX)
  # Private dependencies are shipped next to the library.
  set_target_properties(dui_native PROPERTIES
    BUILD_RPATH "$ORIGIN"
    INSTALL_RPATH "$ORIGIN"
  )
endif()
