# All compiler and linker options are in CvGameCoreDLL_Expansion2/CMakeLists.txt: drop the defaults of CMake.
set(CMAKE_CXX_FLAGS_DEBUG "")
set(CMAKE_CXX_FLAGS_RELEASE "")
set(CMAKE_RC_FLAGS_DEBUG "")
set(CMAKE_SHARED_LINKER_FLAGS_DEBUG "/INCREMENTAL:NO")
set(CMAKE_SHARED_LINKER_FLAGS_RELEASE "/INCREMENTAL:NO")
set(CMAKE_CXX_STANDARD_LIBRARIES "")

# The game has the release runtime only, so Debug uses it too.
set(CMAKE_MSVC_RUNTIME_LIBRARY MultiThreadedDLL)
# Debug information in the object files (/Z7): cl.exe of 2008 has no /FS to share one .pdb between parallel compiles.
set(CMAKE_MSVC_DEBUG_INFORMATION_FORMAT Embedded)

if(NOT CMAKE_CXX_COMPILER_ID STREQUAL "Clang")
    # CMake's own link step asks for /MANIFEST:EMBED, which link.exe of 2008 does not have: mt.exe puts the manifest in.
    set(CMAKE_CXX_CREATE_SHARED_LIBRARY
        "<CMAKE_LINKER> /nologo <OBJECTS> /out:<TARGET> /implib:<TARGET_IMPLIB> /pdb:<TARGET_PDB> /dll <LINK_FLAGS> <LINK_LIBRARIES> /MANIFEST /MANIFESTFILE:<TARGET>.manifest"
        "<CMAKE_MT> /nologo /manifest <TARGET>.manifest /outputresource:<TARGET>\;#2")
endif()
