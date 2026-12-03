cmake_minimum_required(VERSION 3.18)
project(saurimart_offline_probe LANGUAGES CXX C)

# Use a local Valhalla checkout with its submodules and target dependencies.
# Pass the Android NDK or iOS toolchain when configuring for that target.
set(VALHALLA_SOURCE "" CACHE PATH "Valhalla 3.5.1 source matching the graph build")
if(NOT EXISTS "${VALHALLA_SOURCE}/valhalla/tyr/actor.h")
  message(FATAL_ERROR "Set VALHALLA_SOURCE to the graph-compatible Valhalla checkout")
endif()
foreach(feature HTTP SERVICES TOOLS DATA_TOOLS TESTS PYTHON_BINDINGS)
  set(ENABLE_${feature} OFF CACHE BOOL "" FORCE)
endforeach()
add_subdirectory("${VALHALLA_SOURCE}" valhalla EXCLUDE_FROM_ALL)
add_executable(offline_probe offline_probe.cpp)
target_compile_features(offline_probe PRIVATE cxx_std_17)
target_link_libraries(offline_probe PRIVATE valhalla)
