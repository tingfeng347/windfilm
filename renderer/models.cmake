# Track adding/removing a declaration after configuration. Films without one
# need neither a generator nor a Python interpreter to compile.
function(windfilm_models target folder)
    get_filename_component(scene "${folder}" ABSOLUTE)
    file(GLOB declaration CONFIGURE_DEPENDS "${scene}/models.json")
    if(NOT declaration)
        return()
    endif()
    find_package(Python3 3.9 REQUIRED COMPONENTS Interpreter)
    set(output "${CMAKE_CURRENT_BINARY_DIR}/models/${target}")
    # Validate the selected graph on every build, including removed resources.
    # The generator only replaces the header when its contents change.
    add_custom_target("windfilm.${target}.models"
        COMMAND "${Python3_EXECUTABLE}" -m renderer.models "${scene}" "${output}"
        BYPRODUCTS "${output}/windfilm_assets.hpp"
        WORKING_DIRECTORY "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/.."
        VERBATIM)
    add_dependencies("${target}" "windfilm.${target}.models")
    get_filename_component(library "${scene}/../../models" ABSOLUTE)
    target_include_directories("${target}" BEFORE PRIVATE "${output}" "${library}")
endfunction()
