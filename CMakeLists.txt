# CMake build of the game core DLL, next to VoxPopuli_vs2013.sln and the clang scripts.
#
#   cmake --preset clang-release
#   cmake --build --preset clang-release
#
# The DLL is in cmake-build/<preset>. See docs/build-toolchain.md.
cmake_minimum_required(VERSION 3.25)

if(NOT CMAKE_TOOLCHAIN_FILE)
    set(CMAKE_TOOLCHAIN_FILE "${CMAKE_CURRENT_SOURCE_DIR}/cmake/vc9-toolchain.cmake")
endif()

project(VoxPopuli LANGUAGES CXX)

if(NOT MSVC OR NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
    message(FATAL_ERROR "The game is a 32-bit Visual C++ 2008 program: build the DLL with clang-cl, or with cl.exe of Visual C++ 2008 SP1.")
endif()
if(NOT CMAKE_BUILD_TYPE MATCHES "^(Debug|Release)$")
    message(FATAL_ERROR "CMAKE_BUILD_TYPE must be Debug or Release (is '${CMAKE_BUILD_TYPE}').")
endif()

include(cmake/compilers.cmake)

# Next to the build files of the preset, not in the folder of the target.
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}")

add_subdirectory(CvGameCoreDLL_Expansion2)

# Version of the DLL: commit_id.inc, written by update_commit_id.bat (or .sh) as in the other builds. The script runs on a copy,
# and the result is only taken over when it changed, so a build without changes compiles and links nothing.
set(version_dir "${CMAKE_CURRENT_BINARY_DIR}/version")
if(CMAKE_HOST_WIN32)
    configure_file(update_commit_id.bat "${version_dir}/update_commit_id.bat" COPYONLY)
    set(update_commit_id cmd /c "${version_dir}/update_commit_id.bat")
else()
    configure_file(update_commit_id.sh "${version_dir}/update_commit_id.sh" COPYONLY)
    set(update_commit_id bash "${version_dir}/update_commit_id.sh")
endif()
configure_file(commit_id_archive.txt "${version_dir}/commit_id_archive.txt" COPYONLY)
add_custom_target(update_commit_id
    COMMAND ${update_commit_id}
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${version_dir}/commit_id.inc" "${CMAKE_CURRENT_SOURCE_DIR}/commit_id.inc"
    BYPRODUCTS "${CMAKE_CURRENT_SOURCE_DIR}/commit_id.inc"
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    COMMENT "Updating the version of the DLL"
    VERBATIM
)
add_dependencies(CvGameCore_Expansion2 update_commit_id)
