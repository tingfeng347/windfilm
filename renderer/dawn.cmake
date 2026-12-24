# Prefer an existing SDK, including source builds installed by the user.
find_package(Threads REQUIRED)
# Check lib64 explicitly, including when the user supplies a Linux installation prefix.
set(dawn_suffixes lib/cmake/Dawn lib64/cmake/Dawn)
# A previous configure may have cached our download as a local installation.
# Re-evaluate its version and checksum when the toolset or the pin changes.
option(WINDFILM_FETCH_DAWN "Download the pinned Dawn binary SDK if no local SDK was found" ON)
if(WIN32 AND WINDFILM_FETCH_DAWN AND Dawn_DIR STREQUAL "${CMAKE_BINARY_DIR}/_deps/windfilm_dawn-src/lib/cmake/Dawn")
    unset(Dawn_DIR CACHE)
endif()
find_package(Dawn CONFIG QUIET PATH_SUFFIXES ${dawn_suffixes})
if(TARGET dawn::webgpu_dawn)
    return()
endif()

if(NOT WINDFILM_FETCH_DAWN)
    message(FATAL_ERROR "Install Dawn and set CMAKE_PREFIX_PATH to the installation prefix")
endif()

# https://github.com/google/dawn/releases/tag/v20261210.185708
set(release "v20261210.185708")
set(revision "012d339b80be5c3eed5222a915f866ab0c15958f")
string(TOLOWER "${CMAKE_SYSTEM_PROCESSOR}" cpu)
if(APPLE AND CMAKE_OSX_ARCHITECTURES)
    set(cpu "${CMAKE_OSX_ARCHITECTURES}")
endif()
if(APPLE AND cpu STREQUAL "arm64")
    set(platform macos-latest)
    set(hash ff7ee92d4a18fdf0d6eab9470f12b036e0bcb5cf2c363ea66ebbe830b1c2a813)
elseif(APPLE AND cpu STREQUAL "x86_64")
    set(platform macos-15-intel)
    set(hash 0dbccd41bfcd5fe0c7f44de70d4e6709680c84d9b8612189241ac535f882e9eb)
elseif(WIN32 AND MSVC AND cpu MATCHES "^(amd64|x86_64)$" AND CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(platform windows-latest)
    set(hash 69c3a0942d8dbdea5db66c5bb3bc0631eff2d24b73b0b7147a0253f357776dbc)
    # The December package references newer MSVC STL symbols. Use an official
    # v143 build on older toolsets instead of emulating private STL entry points.
    if(MSVC_VERSION LESS 1944)
        message(FATAL_ERROR "The bundled Dawn SDK needs VS 2022 17.14 (MSVC 19.44) or newer. "
            "Update the C++ toolset or set Dawn_DIR to a matching local build.")
    elseif(MSVC_VERSION LESS 1952)
        set(release "v20260423.175430")
        set(revision "31e25af254ab572c77054edec4946d2244e184dd")
        set(hash fbfd98f7b2faf47987c80dcc4178cb042af09752b1f6f1541600fca8902258ef)
    endif()
    message(STATUS "Dawn ${release} for MSVC ${MSVC_VERSION}")
elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND cpu MATCHES "^(amd64|x86_64)$")
    set(platform ubuntu-latest)
    set(hash e3bd58908c1c4c6182a86b5c499cd6f8327afa95f80d73e0de84a3681dbd20e7)
else()
    message(FATAL_ERROR "No bundled SDK for this target. Install Dawn and set CMAKE_PREFIX_PATH.")
endif()

include(FetchContent)
if(POLICY CMP0135)
    cmake_policy(SET CMP0135 NEW)
endif()
FetchContent_Declare(windfilm_dawn
    URL "https://github.com/google/dawn/releases/download/${release}/Dawn-${revision}-${platform}-Release.tar.gz"
    URL_HASH "SHA256=${hash}"
    TLS_VERIFY ON
)
FetchContent_MakeAvailable(windfilm_dawn)
# Dawn's Linux release installs to lib64 even on Debian-style systems.
find_package(Dawn CONFIG REQUIRED
    PATHS "${windfilm_dawn_SOURCE_DIR}"
    PATH_SUFFIXES ${dawn_suffixes}
    NO_DEFAULT_PATH
)
