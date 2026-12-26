# The files are listed in CMakeLists.txt and in VoxPopuli.vcxproj. A file missing in one of them must not go unnoticed.
set(project_file "${CMAKE_CURRENT_SOURCE_DIR}/VoxPopuli.vcxproj")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${project_file}")
file(STRINGS "${project_file}" project_files REGEX "<Cl(Compile|Include) Include=")
list(TRANSFORM project_files REPLACE ".*Include=\"([^\"]+)\".*" "\\1")
list(TRANSFORM project_files REPLACE "\\\\" "/")
set(only_project ${project_files})
list(REMOVE_ITEM only_project ${GAMECORE_SRC})
set(only_cmake ${GAMECORE_SRC})
list(REMOVE_ITEM only_cmake ${project_files})
if(only_project OR only_cmake)
    message(FATAL_ERROR "CMakeLists.txt and VoxPopuli.vcxproj have different files.\n"
        "Only in VoxPopuli.vcxproj: ${only_project}\nOnly in CMakeLists.txt: ${only_cmake}")
endif()
