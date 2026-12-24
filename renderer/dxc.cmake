# Dawn loads DXC at device creation. Keep both DLLs from the same SDK.
set(WINDFILM_DXC_DIR "" CACHE PATH "Directory containing x64 dxcompiler.dll and dxil.dll")
if(NOT WINDFILM_DXC_DIR)
    # Registry syntax supported by our minimum CMake (3.22).
    get_filename_component(kits
        "[HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Windows Kits\\Installed Roots;KitsRoot10]" ABSOLUTE)
    file(TO_CMAKE_PATH "$ENV{WindowsSdkDir}" sdk)
    set(versions)
    foreach(root IN ITEMS "${sdk}" "${kits}")
        if(NOT root)
            continue()
        endif()
        file(GLOB dirs "${root}/bin/10.*")
        list(APPEND versions ${dirs})
    endforeach()
    # The Windows 10 19041 pair loads but fails to create Dawn's DXC compiler.
    set(newest 10.0.19041.0)
    foreach(dir IN LISTS versions)
        get_filename_component(version "${dir}" NAME)
        if(version VERSION_GREATER newest AND EXISTS "${dir}/x64/dxcompiler.dll" AND EXISTS "${dir}/x64/dxil.dll")
            set(WINDFILM_DXC_DIR "${dir}/x64")
            set(newest "${version}")
        endif()
    endforeach()
endif()
if(NOT WINDFILM_DXC_DIR OR NOT EXISTS "${WINDFILM_DXC_DIR}/dxcompiler.dll" OR NOT EXISTS "${WINDFILM_DXC_DIR}/dxil.dll")
    message(FATAL_ERROR "D3D12 needs x64 dxcompiler.dll and dxil.dll. Install the Windows 11 SDK "
        "in Visual Studio Installer or set -DWINDFILM_DXC_DIR=<directory containing both DLLs>.")
endif()

# One writer for all films and check-gpu, even in parallel or single-target builds.
message(STATUS "D3D12 shader compiler: ${WINDFILM_DXC_DIR}")
add_custom_target(windfilm-dxc
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${film_bin}"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
        "${WINDFILM_DXC_DIR}/dxcompiler.dll" "${WINDFILM_DXC_DIR}/dxil.dll" "${film_bin}"
    VERBATIM)
add_dependencies(renderer windfilm-dxc)
