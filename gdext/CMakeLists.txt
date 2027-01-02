# The Godot binding (ARC-4): a GDExtension that wraps the simulation core. Built with
# godot-cpp's CMake support, targeting the Godot 4.7 API. The library lands in ../bin,
# next to lattice.gdextension, where the Godot project loads it.
cmake_minimum_required(VERSION 3.22)
project(lattice_gdext LANGUAGES CXX)

# Plain variables rather than cache entries, so a stale cache can't override them
# (godot-cpp's option() calls honour them, CMP0077).
set(GODOTCPP_API_VERSION "4.7")
# The core reports bad configs and saves with exceptions, caught here.
set(GODOTCPP_DISABLE_EXCEPTIONS OFF)
# Our strict warnings are for our code, not godot-cpp's headers.
set(GODOTCPP_SYSTEM_HEADERS ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

add_subdirectory(godot-cpp)
add_subdirectory(../sim sim)

add_library(lattice_gdext SHARED
    src/lattice_sim.cpp
    src/register_types.cpp
)
target_link_libraries(lattice_gdext PRIVATE godot-cpp lattice_core)

# A new world is over a minute's work on a slow computer, nearly all of it in the simulation, so that's built as the runner is:
# -O3 with link-time optimisation, where the compiler has it.
include(CheckIPOSupported)
check_ipo_supported(RESULT LATTICE_IPO OUTPUT LATTICE_IPO_WHY LANGUAGES CXX)
if(LATTICE_IPO)
    set_target_properties(lattice_core lattice_gdext PROPERTIES INTERPROCEDURAL_OPTIMIZATION ON)
endif()
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
    target_compile_options(lattice_core PRIVATE -O3)
endif()


get_target_property(GODOTCPP_SUFFIX godot-cpp GODOTCPP_SUFFIX)
set(LATTICE_BIN_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../bin")
set_target_properties(lattice_gdext
    PROPERTIES
        CXX_EXTENSIONS OFF
        CXX_VISIBILITY_PRESET hidden
        LIBRARY_OUTPUT_DIRECTORY "$<1:${LATTICE_BIN_DIR}>"
        RUNTIME_OUTPUT_DIRECTORY "$<1:${LATTICE_BIN_DIR}>"
        PDB_OUTPUT_DIRECTORY "$<1:${LATTICE_BIN_DIR}>"
        PREFIX "lib"
        OUTPUT_NAME "lattice${GODOTCPP_SUFFIX}"
)
if(UNIX AND NOT APPLE)
    target_link_options(lattice_gdext PRIVATE "-Wl,--version-script=${CMAKE_CURRENT_SOURCE_DIR}/exports.map")
    set_target_properties(lattice_gdext PROPERTIES LINK_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/exports.map")
endif()
