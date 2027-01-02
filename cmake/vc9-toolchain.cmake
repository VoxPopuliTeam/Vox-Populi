# Finds Visual C++ 2008 SP1 (VC9) and a Windows SDK of its time, for clang-cl and for cl.exe.
# No developer prompt is needed. VC9_DIR and WINDOWS_SDK_DIR can be set by hand (-D).
# On Linux both come from extract-vc9.sh of vc9-toolset: set the environment variable VC9_ROOT to the folder it made.

if(NOT CMAKE_HOST_WIN32)
    set(CMAKE_SYSTEM_NAME Windows)
    set(CMAKE_SYSTEM_PROCESSOR x86)
endif()

if(NOT VC9_DIR)
    set(program_files_x86 "ProgramFiles(x86)")
    set(candidates "$ENV{${program_files_x86}}/Microsoft Visual Studio 9.0/VC")
    if(DEFINED ENV{VS90COMNTOOLS})
        cmake_path(SET vs90_tools NORMALIZE "$ENV{VS90COMNTOOLS}/../../VC")
        list(PREPEND candidates "${vs90_tools}")
    endif()
    if(DEFINED ENV{VC9_ROOT})
        list(PREPEND candidates "$ENV{VC9_ROOT}/VC")
    endif()
    foreach(candidate IN LISTS candidates)
        if(EXISTS "${candidate}/include/yvals.h")
            cmake_path(SET candidate NORMALIZE "${candidate}")
            set(VC9_DIR "${candidate}" CACHE PATH "VC folder of Visual C++ 2008 SP1")
            break()
        endif()
    endforeach()
endif()
# SP1 brought TR1, which the first version does not have
if(NOT EXISTS "${VC9_DIR}/include/array")
    message(FATAL_ERROR "Visual C++ 2008 SP1 not found. https://github.com/JohnsterID/vc9-toolset has it with SDK 7.0, without Visual Studio "
        "2008: install-vc9.ps1 installs it on Windows; on Linux, extract-vc9.sh unpacks it into a folder, and VC9_ROOT has to name that folder. "
        "Set VC9_DIR if it is in another folder.")
endif()

if(NOT WINDOWS_SDK_DIR AND EXISTS "$ENV{VC9_ROOT}/WinSDK/Include/windows.h")
    set(WINDOWS_SDK_DIR "$ENV{VC9_ROOT}/WinSDK" CACHE PATH "Windows SDK 7.0, 7.0A or 6.0A")
elseif(NOT WINDOWS_SDK_DIR)
    set(program_files_x86 "ProgramFiles(x86)")
    foreach(version IN ITEMS v7.0 v7.0A v6.0A)
        foreach(root IN ITEMS "$ENV{${program_files_x86}}" "$ENV{ProgramW6432}" "$ENV{ProgramFiles}")
            if(NOT WINDOWS_SDK_DIR AND EXISTS "${root}/Microsoft SDKs/Windows/${version}/Include/Windows.h")
                cmake_path(SET sdk NORMALIZE "${root}/Microsoft SDKs/Windows/${version}")
                set(WINDOWS_SDK_DIR "${sdk}" CACHE PATH "Windows SDK 7.0, 7.0A or 6.0A")
            endif()
        endforeach()
    endforeach()
endif()
if(NOT EXISTS "${WINDOWS_SDK_DIR}/Include/windows.h")
    message(FATAL_ERROR "Windows SDK 7.0, 7.0A or 6.0A not found. Set WINDOWS_SDK_DIR if it is in another folder.")
endif()

list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES VC9_DIR WINDOWS_SDK_DIR)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

# Only these folders, also when INCLUDE and LIB name a newer Visual Studio
unset(ENV{INCLUDE})
unset(ENV{LIB})
set(CMAKE_SHARED_LINKER_FLAGS_INIT "/LIBPATH:\"${VC9_DIR}/lib\" /LIBPATH:\"${WINDOWS_SDK_DIR}/Lib\"")

if(CMAKE_CXX_COMPILER MATCHES "clang-cl")
    # -imsvc, not -I: clang's own vadefs.h has to come before the one of VC9, whose va_start breaks in inlined functions.
    # The version is the one of cl.exe of SP1; without it clang takes the newest Visual Studio on the computer.
    set(CMAKE_CXX_FLAGS_INIT "-m32 -fms-compatibility-version=15.00.30729.1 -imsvc\"${VC9_DIR}/include\" -imsvc\"${WINDOWS_SDK_DIR}/Include\"")
else()
    set(CMAKE_CXX_COMPILER "${VC9_DIR}/bin/cl.exe")
    set(CMAKE_LINKER "${VC9_DIR}/bin/link.exe")
    set(CMAKE_RC_COMPILER "${WINDOWS_SDK_DIR}/Bin/RC.Exe")
    set(CMAKE_MT "${WINDOWS_SDK_DIR}/Bin/mt.exe")
    set(CMAKE_CXX_FLAGS_INIT "-I\"${VC9_DIR}/include\" -I\"${WINDOWS_SDK_DIR}/Include\"")
    set(CMAKE_RC_FLAGS_INIT "/l0x0409 -I\"${WINDOWS_SDK_DIR}/Include\" -I\"${VC9_DIR}/include\"")
endif()
