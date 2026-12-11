# =============================================================================
# macOS Application Bundle Dependency Bundler & Fixup Script
#
# Invoked as a POST_BUILD step for the macOS DOOM3DO.app bundle.
#
# Responsibilities:
#   1. Ensure Contents/Frameworks and Contents/Resources/shaders exist.
#   2. Copy SDL3 (framework or dylib), WildMidi (dylib), and any transitive
#      non-system dependencies into Contents/Frameworks/.
#   3. Rewrite Mach-O install names to @rpath/... so the bundle is fully
#      relocatable and self-contained (zero references to Homebrew or build
#      host paths).
#   4. Optionally copy game data into Contents/Resources/ when
#      DOOM3DO_MACOS_DATA_DIR is set.
#   5. Ad-hoc sign the bundle (required on Apple Silicon after install_name_tool)
#      and verify no external non-system dependencies remain.
# =============================================================================

if(NOT DEFINED APP_BUNDLE OR "${APP_BUNDLE}" STREQUAL "")
    message(FATAL_ERROR "bundle_deps.cmake: APP_BUNDLE must be defined")
endif()

set(CONTENTS_DIR "${APP_BUNDLE}/Contents")
set(MACOS_DIR "${CONTENTS_DIR}/MacOS")
set(FRAMEWORKS_DIR "${CONTENTS_DIR}/Frameworks")
set(RESOURCES_DIR "${CONTENTS_DIR}/Resources")
set(SHADERS_DEST "${RESOURCES_DIR}/shaders")

file(MAKE_DIRECTORY "${FRAMEWORKS_DIR}")
file(MAKE_DIRECTORY "${SHADERS_DEST}")

# Copy shaders if SHADERS_DIR was provided
if(DEFINED SHADERS_DIR AND EXISTS "${SHADERS_DIR}")
    file(GLOB _shader_files "${SHADERS_DIR}/*")
    foreach(_sf IN LISTS _shader_files)
        if(NOT IS_DIRECTORY "${_sf}")
            file(COPY "${_sf}" DESTINATION "${SHADERS_DEST}")
        endif()
    endforeach()
endif()

# Optionally copy game data into Contents/Resources/
if(DEFINED DATA_DIR AND NOT "${DATA_DIR}" STREQUAL "" AND EXISTS "${DATA_DIR}")
    message(STATUS "DOOM3DO macOS bundle: copying game data from ${DATA_DIR} into Contents/Resources/")
    file(GLOB _data_items "${DATA_DIR}/*")
    foreach(_item IN LISTS _data_items)
        file(COPY "${_item}" DESTINATION "${RESOURCES_DIR}")
    endforeach()
endif()

# Build list of search roots for resolving @rpath / @loader_path dependencies
set(_search_dirs "")
if(DEFINED EXTRA_SEARCH_DIRS)
    string(REPLACE "|" ";" _extra_search_dirs "${EXTRA_SEARCH_DIRS}")
    foreach(_d IN LISTS _extra_search_dirs)
        if(_d AND EXISTS "${_d}")
            list(APPEND _search_dirs "${_d}")
            if(EXISTS "${_d}/lib")
                list(APPEND _search_dirs "${_d}/lib")
            endif()
            if(EXISTS "${_d}/Frameworks")
                list(APPEND _search_dirs "${_d}/Frameworks")
            endif()
            file(GLOB _xcfw_macos
                "${_d}/*.xcframework/macos*"
                "${_d}/lib/*.xcframework/macos*"
                "${_d}/Frameworks/*.xcframework/macos*"
            )
            foreach(_xc IN LISTS _xcfw_macos)
                if(IS_DIRECTORY "${_xc}")
                    list(APPEND _search_dirs "${_xc}")
                endif()
            endforeach()
        endif()
    endforeach()
endif()
foreach(_sys_search "/opt/homebrew/lib" "/opt/homebrew/Frameworks" "/usr/local/lib" "/usr/local/Frameworks" "/Library/Frameworks")
    if(EXISTS "${_sys_search}")
        list(APPEND _search_dirs "${_sys_search}")
    endif()
endforeach()
list(REMOVE_DUPLICATES _search_dirs)

# Helper: extract all dependent library paths from a Mach-O binary via otool -L
function(doom3do_get_deps binary_path out_var)
    execute_process(
        COMMAND otool -L "${binary_path}"
        OUTPUT_VARIABLE _otool_out
        ERROR_VARIABLE _otool_err
        RESULT_VARIABLE _otool_res
    )
    if(NOT _otool_res EQUAL 0)
        message(FATAL_ERROR "otool -L failed for ${binary_path}: ${_otool_err}")
    endif()

    string(REPLACE "\n" ";" _lines "${_otool_out}")
    # First line is "<binary_path>:"
    list(LENGTH _lines _line_count)
    if(_line_count GREATER 0)
        list(REMOVE_AT _lines 0)
    endif()

    # Check if second line is the library's own install name (for dylibs/frameworks)
    execute_process(
        COMMAND otool -D "${binary_path}"
        OUTPUT_VARIABLE _id_out
        ERROR_QUIET
    )
    string(REPLACE "\n" ";" _id_lines "${_id_out}")
    set(_self_id "")
    list(LENGTH _id_lines _id_count)
    if(_id_count GREATER 1)
        list(GET _id_lines 1 _self_id)
        string(STRIP "${_self_id}" _self_id)
    endif()

    set(_deps "")
    foreach(_line IN LISTS _lines)
        string(STRIP "${_line}" _trimmed)
        if(_trimmed STREQUAL "")
            continue()
        endif()
        # Strip " (compatibility version ...)"
        string(REGEX REPLACE " \\(compatibility version.*$" "" _dep "${_trimmed}")
        string(STRIP "${_dep}" _dep)
        if(_dep STREQUAL "" OR _dep STREQUAL "${_self_id}")
            continue()
        endif()
        # Skip macOS system libraries and frameworks
        if(_dep MATCHES "^/usr/lib/" OR _dep MATCHES "^/System/Library/")
            continue()
        endif()
        list(APPEND _deps "${_dep}")
    endforeach()
    list(REMOVE_DUPLICATES _deps)
    set(${out_var} "${_deps}" PARENT_SCOPE)
endfunction()

# Helper: resolve a dependency reference (absolute, @rpath, @loader_path, @executable_path)
function(doom3do_resolve_dep dep_ref referrer_path out_resolved out_is_framework out_fw_dir out_fw_relpath)
    set(_resolved "")
    set(_is_fw FALSE)
    set(_fw_dir "")
    set(_fw_rel "")

    get_filename_component(_ref_dir "${referrer_path}" DIRECTORY)

    if(dep_ref MATCHES "^@rpath/(.+)$")
        set(_rel "${CMAKE_MATCH_1}")
        # Check if already bundled in Contents/Frameworks
        if(EXISTS "${FRAMEWORKS_DIR}/${_rel}")
            set(_resolved "${FRAMEWORKS_DIR}/${_rel}")
        else()
            foreach(_sd IN LISTS _search_dirs)
                if(EXISTS "${_sd}/${_rel}")
                    set(_resolved "${_sd}/${_rel}")
                    break()
                endif()
            endforeach()
        endif()
    elseif(dep_ref MATCHES "^@loader_path/(.+)$")
        set(_rel "${CMAKE_MATCH_1}")
        if(EXISTS "${_ref_dir}/${_rel}")
            set(_resolved "${_ref_dir}/${_rel}")
        endif()
    elseif(dep_ref MATCHES "^@executable_path/(.+)$")
        set(_rel "${CMAKE_MATCH_1}")
        if(EXISTS "${MACOS_DIR}/${_rel}")
            set(_resolved "${MACOS_DIR}/${_rel}")
        endif()
    elseif(EXISTS "${dep_ref}")
        set(_resolved "${dep_ref}")
    endif()

    if(_resolved STREQUAL "")
        # Fallback: try matching basename in search dirs
        get_filename_component(_base "${dep_ref}" NAME)
        foreach(_sd IN LISTS _search_dirs)
            if(EXISTS "${_sd}/${_base}")
                set(_resolved "${_sd}/${_base}")
                break()
            endif()
        endforeach()
    endif()

    if(NOT _resolved STREQUAL "")
        # Detect .framework bundle
        if(_resolved MATCHES "^(.+/([^/]+\\.framework))/(.+)$")
            set(_is_fw TRUE)
            set(_fw_dir "${CMAKE_MATCH_1}")
            set(_fw_name "${CMAKE_MATCH_2}")
            set(_fw_inner "${CMAKE_MATCH_3}")
            set(_fw_rel "${_fw_name}/${_fw_inner}")
        endif()
    endif()

    set(${out_resolved} "${_resolved}" PARENT_SCOPE)
    set(${out_is_framework} "${_is_fw}" PARENT_SCOPE)
    set(${out_fw_dir} "${_fw_dir}" PARENT_SCOPE)
    set(${out_fw_relpath} "${_fw_rel}" PARENT_SCOPE)
endfunction()

# Find main executable inside Contents/MacOS
file(GLOB _main_execs "${MACOS_DIR}/*")
set(_queue ${_main_execs})
set(_processed "")

while(_queue)
    list(GET _queue 0 _current)
    list(REMOVE_AT _queue 0)

    get_filename_component(_current_real "${_current}" REALPATH)
    list(FIND _processed "${_current_real}" _seen)
    if(NOT _seen EQUAL -1)
        continue()
    endif()
    list(APPEND _processed "${_current_real}")

    doom3do_get_deps("${_current}" _deps)
    foreach(_dep IN LISTS _deps)
        doom3do_resolve_dep("${_dep}" "${_current}" _resolved _is_fw _fw_dir _fw_rel)

        if(_resolved STREQUAL "")
            message(FATAL_ERROR
                "DOOM3DO macOS bundle: could not locate dependency '${_dep}' "
                "referenced by '${_current}'. Search dirs: ${_search_dirs}"
            )
        endif()

        if(_is_fw)
            get_filename_component(_fw_name "${_fw_dir}" NAME)
            set(_dest_fw_dir "${FRAMEWORKS_DIR}/${_fw_name}")
            set(_dest_bin "${FRAMEWORKS_DIR}/${_fw_rel}")
            set(_new_ref "@rpath/${_fw_rel}")

            if(NOT EXISTS "${_dest_fw_dir}")
                message(STATUS "DOOM3DO macOS bundle: embedding framework ${_fw_name}")
                execute_process(
                    COMMAND ditto "${_fw_dir}" "${_dest_fw_dir}"
                    RESULT_VARIABLE _cp_res
                )
                if(NOT _cp_res EQUAL 0)
                    message(FATAL_ERROR "Failed to copy framework ${_fw_dir} -> ${_dest_fw_dir}")
                endif()
                # Remove unnecessary Headers / PrivateHeaders / Modules from embedded framework
                foreach(_strip_sub "Headers" "PrivateHeaders" "Modules" "Versions/A/Headers" "Versions/A/PrivateHeaders" "Versions/A/Modules")
                    if(EXISTS "${_dest_fw_dir}/${_strip_sub}")
                        file(REMOVE_RECURSE "${_dest_fw_dir}/${_strip_sub}")
                    endif()
                endforeach()
                execute_process(COMMAND chmod -R u+w "${_dest_fw_dir}")
                get_filename_component(_dest_bin_real "${_dest_bin}" REALPATH)
                execute_process(
                    COMMAND install_name_tool -id "${_new_ref}" "${_dest_bin_real}"
                    RESULT_VARIABLE _id_res
                )
            endif()

            if(NOT "${_dep}" STREQUAL "${_new_ref}")
                execute_process(
                    COMMAND install_name_tool -change "${_dep}" "${_new_ref}" "${_current}"
                    RESULT_VARIABLE _chg_res
                )
                if(NOT _chg_res EQUAL 0)
                    message(FATAL_ERROR "install_name_tool -change failed on ${_current}")
                endif()
            endif()

            get_filename_component(_dest_bin_real "${_dest_bin}" REALPATH)
            list(APPEND _queue "${_dest_bin_real}")
        else()
            get_filename_component(_dep_name "${_dep}" NAME)
            set(_dest_dylib "${FRAMEWORKS_DIR}/${_dep_name}")
            set(_new_ref "@rpath/${_dep_name}")

            if(NOT EXISTS "${_dest_dylib}")
                get_filename_component(_resolved_real "${_resolved}" REALPATH)
                message(STATUS "DOOM3DO macOS bundle: embedding dylib ${_dep_name} (from ${_resolved_real})")
                file(COPY_FILE "${_resolved_real}" "${_dest_dylib}")
                execute_process(COMMAND chmod u+w "${_dest_dylib}")
                execute_process(
                    COMMAND install_name_tool -id "${_new_ref}" "${_dest_dylib}"
                    RESULT_VARIABLE _id_res
                )
                if(NOT _id_res EQUAL 0)
                    message(FATAL_ERROR "install_name_tool -id failed on ${_dest_dylib}")
                endif()
            endif()

            if(NOT "${_dep}" STREQUAL "${_new_ref}")
                execute_process(
                    COMMAND install_name_tool -change "${_dep}" "${_new_ref}" "${_current}"
                    RESULT_VARIABLE _chg_res
                )
                if(NOT _chg_res EQUAL 0)
                    message(FATAL_ERROR "install_name_tool -change failed on ${_current}")
                endif()
            endif()

            list(APPEND _queue "${_dest_dylib}")
        endif()
    endforeach()
endwhile()

# Ad-hoc sign the bundle (required on Apple Silicon after Mach-O modification)
message(STATUS "DOOM3DO macOS bundle: ad-hoc signing ${APP_BUNDLE}")
execute_process(
    COMMAND codesign --force --deep --sign - "${APP_BUNDLE}"
    OUTPUT_VARIABLE _cs_out
    ERROR_VARIABLE _cs_err
    RESULT_VARIABLE _cs_res
)
if(NOT _cs_res EQUAL 0)
    message(FATAL_ERROR "codesign failed on ${APP_BUNDLE}: ${_cs_err}")
endif()

# Verify no external non-system dependencies remain in any bundled Mach-O binary
foreach(_bin IN LISTS _processed)
    doom3do_get_deps("${_bin}" _final_deps)
    foreach(_fdep IN LISTS _final_deps)
        if(NOT _fdep MATCHES "^@rpath/")
            message(FATAL_ERROR
                "DOOM3DO macOS bundle verification failed: '${_bin}' still links "
                "external dependency '${_fdep}'"
            )
        endif()
    endforeach()
endforeach()

message(STATUS "DOOM3DO macOS bundle: verified self-contained at ${APP_BUNDLE}")
