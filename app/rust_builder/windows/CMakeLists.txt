# The Flutter tooling requires that developers have a version of Visual Studio
# installed that includes CMake 3.14 or later. You should not increase this
# version, as doing so will cause the plugin to fail to compile for some
# customers of the plugin.
cmake_minimum_required(VERSION 3.14)

# Project-level configuration.
set(PROJECT_NAME "mediaforge_flutter_bridge")
project(${PROJECT_NAME} LANGUAGES CXX)

include("../cargokit/cmake/cargokit.cmake")
apply_cargokit(${PROJECT_NAME} ../../../../../../../crates/mediaforge-flutter-bridge mediaforge_flutter_bridge "")

# Constraint: Flutter adds this directory through a plugin symlink seven levels below the
# repository root, so the vendored media libraries are reached the same way as the crate above.
get_filename_component(MEDIAFORGE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../../../../../.." ABSOLUTE)
set(MEDIAFORGE_MEDIA_LIBRARY_DIR "${MEDIAFORGE_ROOT}/vendor/ffmpeg/windows-x64/bin")
file(GLOB MEDIAFORGE_MEDIA_LIBRARIES "${MEDIAFORGE_MEDIA_LIBRARY_DIR}/*.dll")
if(NOT MEDIAFORGE_MEDIA_LIBRARIES)
  message(FATAL_ERROR
    "No media libraries in ${MEDIAFORGE_MEDIA_LIBRARY_DIR}; "
    "run scripts/build-media-deps-windows.sh from an MSYS2 UCRT64 shell first.")
endif()

# Rationale: the Rust library resolves the FFmpeg DLLs by name at load time, so they ship
# beside the runner executable exactly like the plugin library itself.
set(mediaforge_flutter_bridge_bundled_libraries
  "${${PROJECT_NAME}_cargokit_lib}"
  ${MEDIAFORGE_MEDIA_LIBRARIES}
  PARENT_SCOPE
)
