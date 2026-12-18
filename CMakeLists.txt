cmake_minimum_required(VERSION 3.20)

project(DOOM3DO
    VERSION 2.0.0
    LANGUAGES C
)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)

set(DOOM3DO_SOURCE_FILES

    source/ammain.c
    source/base.c
    source/ceilng.c
    source/change.c
    source/data.c
    source/dmain.c
    source/doors.c
    source/enemy.c
    source/floor.c
    source/fmain.c
    source/game.c
    source/info.c
    source/inmain.c
    source/inter.c
    source/lights.c
    source/map.c
    source/maputl.c
    source/mmain.c
    source/mobj.c
    source/move.c
    source/omain.c
    source/phase1.c
    source/phase2.c
    source/phase6.c
    source/phase7.c
    source/phase8.c
    source/plats.c
    source/pspr.c
    source/rdata.c
    source/rmain.c
    source/setup.c
    source/shoot.c
    source/sight.c
    source/slide.c
    source/sound.c
    source/spec.c
    source/stmain.c
    source/switch.c
    source/tables.c
    source/telept.c
    source/tick.c
    source/user.c
    source/threedo.c
    source/celutils.c
    source/ResourceMgr.c
)

if(ANDROID)
    add_subdirectory(android/deps/SDL SDL)
    add_library(main SHARED ${DOOM3DO_SOURCE_FILES})
    set(midi "${CMAKE_CURRENT_SOURCE_DIR}/android/deps/midi/${ANDROID_ABI}")
    target_include_directories(main PRIVATE source "${midi}/include")
    target_link_libraries(main PRIVATE SDL3::SDL3 "${midi}/lib/libWildMidi.a" m)
    return()
endif()

# -----------------------------------------------------------------------------
# Dependency roots
#
# These can be supplied when configuring CMake, for example:
#
#   cmake -S . -B build ^
#       -DSDL3_ROOT=C:/Libraries/SDL3 ^
#       -DWILDMIDI_ROOT=C:/Libraries/WildMidi
#
# Or from the CMake GUI.
# -----------------------------------------------------------------------------

set(SDL3_ROOT "" CACHE PATH
    "Root directory of the SDL3 installation"
)

set(WILDMIDI_ROOT "" CACHE PATH
    "Root directory of the WildMidi installation"
)

set(DOOM3DO_MACOS_DATA_DIR "" CACHE PATH
    "Optional directory of 3DO DOOM data (REZFILE, Music, Sounds, etc.) to copy into the macOS .app Contents/Resources"
)

option(DOOM3DO_BUNDLE_LINUX_DEPS
    "Bundle SDL3 and WildMidi shared libraries during Linux install/CPack"
    OFF
)

# -----------------------------------------------------------------------------
# SDL3
# -----------------------------------------------------------------------------

if(SDL3_ROOT)

    message(STATUS
        "DOOM3DO: Using SDL3 root: ${SDL3_ROOT}"
    )

    list(PREPEND CMAKE_PREFIX_PATH
        "${SDL3_ROOT}"
    )

endif()

find_package(SDL3 CONFIG QUIET)

if(NOT SDL3_FOUND)

    message(FATAL_ERROR
        "\n"
        "============================================================\n"
        " SDL3 was not found.\n"
        "============================================================\n"
        "\n"
        "Please provide the SDL3 installation directory using:\n"
        "\n"
        "  -DSDL3_ROOT=<SDL3 installation directory>\n"
        "\n"
        "Example:\n"
        "\n"
        "  -DSDL3_ROOT=C:/Libraries/SDL3\n"
        "\n"
    )

endif()

message(STATUS "DOOM3DO: SDL3 found")

# -----------------------------------------------------------------------------
# Verify the SDL3 target
# -----------------------------------------------------------------------------

if(TARGET SDL3::SDL3)

    message(STATUS "DOOM3DO: SDL3 target: SDL3::SDL3")

elseif(TARGET SDL3)

    message(STATUS "DOOM3DO: SDL3 target: SDL3")

else()

    message(FATAL_ERROR
        "\n"
        "SDL3 was found, but no usable SDL3 target was provided.\n"
        "\n"
        "Expected one of:\n"
        "  SDL3::SDL3\n"
        "  SDL3\n"
        "\n"
    )

endif()

# Select the SDL3 target used by the executable.

if(TARGET SDL3::SDL3)

    set(DOOM3DO_SDL3_TARGET SDL3::SDL3)

else()

    set(DOOM3DO_SDL3_TARGET SDL3)

endif()

# -----------------------------------------------------------------------------
# WildMidi
# -----------------------------------------------------------------------------

if(WILDMIDI_ROOT)

    message(STATUS
        "DOOM3DO: Using WildMidi root: ${WILDMIDI_ROOT}"
    )

    # Header directory.

    find_path(WILDMIDI_INCLUDE_DIR
        NAMES
            wildmidi_lib.h
            wildmidi.h
        PATHS
            "${WILDMIDI_ROOT}/include"
            "${WILDMIDI_ROOT}/include/wildmidi"
        NO_DEFAULT_PATH
    )

    # Library directory.

    find_library(WILDMIDI_LIBRARY
        NAMES
            WildMidi
            wildmidi
            LibWildMidi
            libWildMidi
        PATHS
            "${WILDMIDI_ROOT}/lib"
            "${WILDMIDI_ROOT}/lib64"
            "${WILDMIDI_ROOT}/lib/x64"
            "${WILDMIDI_ROOT}/lib/Release"
            "${WILDMIDI_ROOT}/lib/Debug"
            "${WILDMIDI_ROOT}/lib/x64/Release"
            "${WILDMIDI_ROOT}/lib/x64/Debug"
            "${WILDMIDI_ROOT}/x64"
        NO_DEFAULT_PATH
    )

else()

    message(STATUS
        "DOOM3DO: Searching system paths for WildMidi"
    )

    find_path(WILDMIDI_INCLUDE_DIR
        NAMES
            wildmidi_lib.h
            wildmidi.h
    )

    find_library(WILDMIDI_LIBRARY
        NAMES
            WildMidi
            wildmidi
            LibWildMidi
            libWildMidi
    )

endif()

# -----------------------------------------------------------------------------
# Validate WildMidi
# -----------------------------------------------------------------------------

if(NOT WILDMIDI_INCLUDE_DIR)

    message(FATAL_ERROR
        "\n"
        "============================================================\n"
        " WildMidi headers were not found.\n"
        "============================================================\n"
        "\n"
        "Please provide the WildMidi installation directory using:\n"
        "\n"
        "  -DWILDMIDI_ROOT=<WildMidi installation directory>\n"
        "\n"
        "Example:\n"
        "\n"
        "  -DWILDMIDI_ROOT=C:/Libraries/WildMidi\n"
        "\n"
    )

endif()

if(NOT WILDMIDI_LIBRARY)

    message(FATAL_ERROR
        "\n"
        "============================================================\n"
        " WildMidi library was not found.\n"
        "============================================================\n"
        "\n"
        "Expected a library named one of:\n"
        "\n"
        "  WildMidi\n"
        "  wildmidi\n"
        "  LibWildMidi\n"
        "\n"
        "Please check WILDMIDI_ROOT.\n"
        "\n"
    )

endif()

message(STATUS
    "DOOM3DO: WildMidi include: ${WILDMIDI_INCLUDE_DIR}"
)

message(STATUS
    "DOOM3DO: WildMidi library: ${WILDMIDI_LIBRARY}"
)

# -----------------------------------------------------------------------------
# Create imported WildMidi target
# -----------------------------------------------------------------------------

if(NOT TARGET WildMidi::WildMidi)

    add_library(WildMidi::WildMidi UNKNOWN IMPORTED)

    set_target_properties(WildMidi::WildMidi PROPERTIES
        IMPORTED_LOCATION
            "${WILDMIDI_LIBRARY}"

        INTERFACE_INCLUDE_DIRECTORIES
            "${WILDMIDI_INCLUDE_DIR}"
    )

endif()

# -----------------------------------------------------------------------------
# Locate WildMidi runtime DLL on Windows
# -----------------------------------------------------------------------------

if(WIN32)

    find_file(WILDMIDI_RUNTIME
        NAMES
            libWildMidi.dll
            WildMidi.dll
            wildmidi.dll
            LibWildMidi.dll
        PATHS
            "${WILDMIDI_ROOT}/bin"
            "${WILDMIDI_ROOT}/bin/x64"
            "${WILDMIDI_ROOT}/bin/Release"
            "${WILDMIDI_ROOT}/bin/Debug"
            "${WILDMIDI_ROOT}/bin/x64/Release"
            "${WILDMIDI_ROOT}/bin/x64/Debug"
            "${WILDMIDI_ROOT}/lib"
            "${WILDMIDI_ROOT}/lib/x64"
            "${WILDMIDI_ROOT}/x64"
        NO_DEFAULT_PATH
    )

    if(WILDMIDI_RUNTIME)

        message(STATUS
            "DOOM3DO: WildMidi runtime: ${WILDMIDI_RUNTIME}"
        )

    else()

        message(WARNING
            "DOOM3DO: WildMidi DLL was not found. "
            "The executable may require the DLL to be supplied manually."
        )

    endif()

endif()

# -----------------------------------------------------------------------------
# Source files
# -----------------------------------------------------------------------------



# -----------------------------------------------------------------------------
# Executable
# -----------------------------------------------------------------------------

if(APPLE)

    # Native macOS application bundle.
    set(DOOM3DO_MACOS_SHADERS
        "${CMAKE_CURRENT_SOURCE_DIR}/shaders/doom3do.vert"
        "${CMAKE_CURRENT_SOURCE_DIR}/shaders/doom3do.frag"
    )
    set_source_files_properties(${DOOM3DO_MACOS_SHADERS} PROPERTIES
        MACOSX_PACKAGE_LOCATION "Resources/shaders"
    )

    set(DOOM3DO_MACOS_ICON_FILE "")
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/packaging/macos/DOOM3DO.icns")
        set(DOOM3DO_MACOS_ICON_FILE "${CMAKE_CURRENT_SOURCE_DIR}/packaging/macos/DOOM3DO.icns")
    elseif(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/DOOM3DO.icns")
        set(DOOM3DO_MACOS_ICON_FILE "${CMAKE_CURRENT_SOURCE_DIR}/DOOM3DO.icns")
    endif()

    set(DOOM3DO_MACOS_RESOURCES ${DOOM3DO_MACOS_SHADERS})
    if(DOOM3DO_MACOS_ICON_FILE)
        set_source_files_properties("${DOOM3DO_MACOS_ICON_FILE}" PROPERTIES
            MACOSX_PACKAGE_LOCATION "Resources"
        )
        list(APPEND DOOM3DO_MACOS_RESOURCES "${DOOM3DO_MACOS_ICON_FILE}")
    endif()

    add_executable(doom3do MACOSX_BUNDLE
        ${DOOM3DO_SOURCE_FILES}
        ${DOOM3DO_MACOS_RESOURCES}
    )

elseif(WIN32)

    # Native Windows GUI executable.
    #
    # doom3do.rc contains:
    #   - Application icon (3DO_32x32.ico)
    #   - File version information
    #   - Product information
    #   - Copyright information

    set(DOOM3DO_WIN32_RESOURCES "")
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/3DO_32x32.ico")
        list(APPEND DOOM3DO_WIN32_RESOURCES doom3do.rc)
    else()
        message(STATUS "DOOM3DO: 3DO_32x32.ico not found; building Windows executable without doom3do.rc")
    endif()

    add_executable(doom3do WIN32
        ${DOOM3DO_SOURCE_FILES}
        ${DOOM3DO_WIN32_RESOURCES}
    )

else()

    add_executable(doom3do
        ${DOOM3DO_SOURCE_FILES}
    )

endif()

# -----------------------------------------------------------------------------
# Include directories
# -----------------------------------------------------------------------------

target_include_directories(doom3do PRIVATE

    ${CMAKE_CURRENT_SOURCE_DIR}/source

    ${WILDMIDI_INCLUDE_DIR}

)

# -----------------------------------------------------------------------------
# Compiler warnings
# -----------------------------------------------------------------------------

target_compile_options(doom3do PRIVATE

    $<$<COMPILE_LANG_AND_ID:C,GNU,Clang,AppleClang>:
        -Wall;
        -Wextra;
    >

)

# -----------------------------------------------------------------------------
# Libraries
# -----------------------------------------------------------------------------

target_link_libraries(doom3do PRIVATE

    ${DOOM3DO_SDL3_TARGET}

    WildMidi::WildMidi

)

# -----------------------------------------------------------------------------
# Linux math library
# -----------------------------------------------------------------------------

if(UNIX AND NOT APPLE)

    target_link_libraries(doom3do PRIVATE
        m
    )

endif()

# -----------------------------------------------------------------------------
# Windows linker settings
#
# Build as a GUI application without a console window while retaining:
#
#     int main(int argc, char **argv)
#
# No WinMain() wrapper is required.
# -----------------------------------------------------------------------------

if(MSVC)

    target_link_options(doom3do PRIVATE
        "/SUBSYSTEM:WINDOWS"
        "/ENTRY:mainCRTStartup"
    )

endif()

# -----------------------------------------------------------------------------
# macOS application bundle properties & Frameworks bundling
# -----------------------------------------------------------------------------

if(APPLE)

    if(CMAKE_OSX_DEPLOYMENT_TARGET)
        set(DOOM3DO_MACOS_MIN_VERSION "${CMAKE_OSX_DEPLOYMENT_TARGET}")
    else()
        set(DOOM3DO_MACOS_MIN_VERSION "11.0")
    endif()

    set(MACOSX_BUNDLE_EXECUTABLE_NAME "DOOM3DO")
    set(DOOM3DO_MACOS_ICON_NAME "")
    if(DOOM3DO_MACOS_ICON_FILE)
        get_filename_component(DOOM3DO_MACOS_ICON_NAME "${DOOM3DO_MACOS_ICON_FILE}" NAME)
    endif()

    set_target_properties(doom3do PROPERTIES

        OUTPUT_NAME
            "DOOM3DO"

        MACOSX_BUNDLE_EXECUTABLE_NAME
            "DOOM3DO"

        MACOSX_BUNDLE_BUNDLE_NAME
            "Burger Doom"

        MACOSX_BUNDLE_GUI_IDENTIFIER
            "com.doom3do.doom3do"

        MACOSX_BUNDLE_BUNDLE_VERSION
            "${PROJECT_VERSION}"

        MACOSX_BUNDLE_SHORT_VERSION_STRING
            "${PROJECT_VERSION}"

        MACOSX_BUNDLE_ICON_FILE
            "${DOOM3DO_MACOS_ICON_NAME}"

        MACOSX_BUNDLE_INFO_PLIST
            "${CMAKE_CURRENT_SOURCE_DIR}/packaging/macos/Info.plist.in"

        MACOSX_RPATH
            TRUE

        BUILD_RPATH
            "@executable_path/../Frameworks"

        INSTALL_RPATH
            "@executable_path/../Frameworks"

        BUILD_WITH_INSTALL_RPATH
            TRUE

    )

    # Resolve directories where SDL3 and WildMidi binaries live for bundling
    get_filename_component(DOOM3DO_WILDMIDI_LIB_DIR "${WILDMIDI_LIBRARY}" DIRECTORY)
    set(DOOM3DO_MACOS_SEARCH_DIRS "${DOOM3DO_WILDMIDI_LIB_DIR}")
    if(SDL3_ROOT)
        list(APPEND DOOM3DO_MACOS_SEARCH_DIRS "${SDL3_ROOT}")
    endif()
    if(WILDMIDI_ROOT)
        list(APPEND DOOM3DO_MACOS_SEARCH_DIRS "${WILDMIDI_ROOT}")
    endif()
    if(CMAKE_PREFIX_PATH)
        list(APPEND DOOM3DO_MACOS_SEARCH_DIRS ${CMAKE_PREFIX_PATH})
    endif()

    # If SDL3::SDL3-shared is a real file/framework target, include its location
    set(DOOM3DO_SDL3_FILE_DIR_EXPR "")
    if(TARGET SDL3::SDL3-shared)
        get_target_property(_sdl3_shared_type SDL3::SDL3-shared TYPE)
        if(NOT _sdl3_shared_type STREQUAL "INTERFACE_LIBRARY")
            set(DOOM3DO_SDL3_FILE_DIR_EXPR "$<TARGET_FILE_DIR:SDL3::SDL3-shared>")
        endif()
    else()
        get_target_property(_sdl3_type ${DOOM3DO_SDL3_TARGET} TYPE)
        if(NOT _sdl3_type STREQUAL "INTERFACE_LIBRARY")
            set(DOOM3DO_SDL3_FILE_DIR_EXPR "$<TARGET_FILE_DIR:${DOOM3DO_SDL3_TARGET}>")
        endif()
    endif()

    if(DOOM3DO_SDL3_FILE_DIR_EXPR)
        list(APPEND DOOM3DO_MACOS_SEARCH_DIRS
            "${DOOM3DO_SDL3_FILE_DIR_EXPR}"
            "${DOOM3DO_SDL3_FILE_DIR_EXPR}/.."
            "${DOOM3DO_SDL3_FILE_DIR_EXPR}/../.."
            "${DOOM3DO_SDL3_FILE_DIR_EXPR}/../../.."
        )
    endif()

    # Join search dirs with '|' so semicolons in the CMake list are never
    # interpreted by /bin/sh as command separators in the POST_BUILD command.
    string(JOIN "|" DOOM3DO_MACOS_SEARCH_DIRS_STR ${DOOM3DO_MACOS_SEARCH_DIRS})

    # Copy SDL3, WildMidi, transitive non-system deps into Contents/Frameworks,
    # ensure shaders (and optional game data) are in Contents/Resources,
    # fix install_name/@rpath references, and ad-hoc codesign the bundle.
    add_custom_command(TARGET doom3do POST_BUILD
        COMMAND ${CMAKE_COMMAND}
            "-DAPP_BUNDLE=$<TARGET_BUNDLE_DIR:doom3do>"
            "-DSHADERS_DIR=${CMAKE_CURRENT_SOURCE_DIR}/shaders"
            "-DDATA_DIR=${DOOM3DO_MACOS_DATA_DIR}"
            "-DEXTRA_SEARCH_DIRS=${DOOM3DO_MACOS_SEARCH_DIRS_STR}"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/packaging/macos/bundle_deps.cmake"
        COMMENT "Bundling macOS Frameworks, Resources, and signing DOOM3DO.app"
        VERBATIM
    )

endif()

# -----------------------------------------------------------------------------
# Installation
# -----------------------------------------------------------------------------

include(GNUInstallDirs)

if(WIN32)

    # -------------------------------------------------------------------------
    # Windows executable
    # -------------------------------------------------------------------------

    install(TARGETS doom3do
        RUNTIME DESTINATION .
    )

    # -------------------------------------------------------------------------
    # Shaders
    # -------------------------------------------------------------------------

    install(DIRECTORY
        "${CMAKE_CURRENT_SOURCE_DIR}/shaders"
        DESTINATION .
    )

    # -------------------------------------------------------------------------
    # SDL3 runtime DLL
    # -------------------------------------------------------------------------

    set(DOOM3DO_SDL3_RUNTIME_TARGET "")
    if(TARGET SDL3::SDL3-shared)
        get_target_property(_sdl3_rt_type SDL3::SDL3-shared TYPE)
        if(NOT _sdl3_rt_type STREQUAL "INTERFACE_LIBRARY")
            set(DOOM3DO_SDL3_RUNTIME_TARGET SDL3::SDL3-shared)
        endif()
    else()
        get_target_property(_sdl3_rt_type ${DOOM3DO_SDL3_TARGET} TYPE)
        if(NOT _sdl3_rt_type STREQUAL "INTERFACE_LIBRARY")
            set(DOOM3DO_SDL3_RUNTIME_TARGET ${DOOM3DO_SDL3_TARGET})
        endif()
    endif()

    if(DOOM3DO_SDL3_RUNTIME_TARGET)
        install(FILES
            "$<TARGET_FILE:${DOOM3DO_SDL3_RUNTIME_TARGET}>"
            DESTINATION .
        )
    elseif(CMAKE_VERSION VERSION_GREATER_EQUAL "3.21")
        install(FILES
            $<TARGET_RUNTIME_DLLS:doom3do>
            DESTINATION .
        )
    endif()

    # -------------------------------------------------------------------------
    # WildMidi runtime DLL
    # -------------------------------------------------------------------------

    if(WILDMIDI_RUNTIME)

        install(FILES
            "${WILDMIDI_RUNTIME}"
            DESTINATION .
        )

    endif()

elseif(APPLE)

    # -------------------------------------------------------------------------
    # macOS application bundle (self-contained .app with Frameworks & Resources)
    # -------------------------------------------------------------------------

    install(TARGETS doom3do
        BUNDLE DESTINATION .
    )

else()

    # -------------------------------------------------------------------------
    # Linux executable & shaders
    # -------------------------------------------------------------------------

    set_target_properties(doom3do PROPERTIES
        INSTALL_RPATH "$ORIGIN/../${CMAKE_INSTALL_LIBDIR}"
    )

    install(TARGETS doom3do
        RUNTIME DESTINATION
            "${CMAKE_INSTALL_BINDIR}"
    )

    install(DIRECTORY
        "${CMAKE_CURRENT_SOURCE_DIR}/shaders"
        DESTINATION
            "${CMAKE_INSTALL_BINDIR}"
    )

    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/packaging/linux/doom3do.desktop")
        install(FILES
            "${CMAKE_CURRENT_SOURCE_DIR}/packaging/linux/doom3do.desktop"
            DESTINATION
                "${CMAKE_INSTALL_DATAROOTDIR}/applications"
        )
    endif()

    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/packaging/linux/doom3do.png")
        install(FILES
            "${CMAKE_CURRENT_SOURCE_DIR}/packaging/linux/doom3do.png"
            DESTINATION
                "${CMAKE_INSTALL_DATAROOTDIR}/icons/hicolor/256x256/apps"
        )
    endif()

    if(DOOM3DO_BUNDLE_LINUX_DEPS)
        get_filename_component(DOOM3DO_WILDMIDI_LIB_DIR "${WILDMIDI_LIBRARY}" DIRECTORY)
        file(GLOB DOOM3DO_WILDMIDI_SO_FILES "${DOOM3DO_WILDMIDI_LIB_DIR}/libWildMidi.so*")
        if(DOOM3DO_WILDMIDI_SO_FILES)
            install(FILES ${DOOM3DO_WILDMIDI_SO_FILES}
                DESTINATION "${CMAKE_INSTALL_LIBDIR}"
            )
        endif()

        set(DOOM3DO_SDL3_SO_DIRS "")
        if(SDL3_ROOT)
            list(APPEND DOOM3DO_SDL3_SO_DIRS
                "${SDL3_ROOT}/lib"
                "${SDL3_ROOT}/lib64"
                "${SDL3_ROOT}/lib/x86_64-linux-gnu"
                "${SDL3_ROOT}/lib/aarch64-linux-gnu"
            )
        endif()
        foreach(_sdir IN LISTS DOOM3DO_SDL3_SO_DIRS)
            if(EXISTS "${_sdir}")
                file(GLOB DOOM3DO_SDL3_SO_FILES "${_sdir}/libSDL3.so*")
                if(DOOM3DO_SDL3_SO_FILES)
                    install(FILES ${DOOM3DO_SDL3_SO_FILES}
                        DESTINATION "${CMAKE_INSTALL_LIBDIR}"
                    )
                    break()
                endif()
            endif()
        endforeach()
    endif()

endif()

# -----------------------------------------------------------------------------
# CPack
#
# Windows -> ZIP
# macOS   -> DMG containing the .app
# Linux   -> TGZ
# -----------------------------------------------------------------------------

set(CPACK_PACKAGE_NAME
    "DOOM3DO"
)

set(CPACK_PACKAGE_VENDOR
    "DOOM3DO"
)

set(CPACK_PACKAGE_DESCRIPTION_SUMMARY
    "DOOM3DO"
)

set(CPACK_PACKAGE_VERSION
    "${PROJECT_VERSION}"
)

# -----------------------------------------------------------------------------
# Windows CPack
# -----------------------------------------------------------------------------

if(WIN32)

    set(CPACK_GENERATOR
        "ZIP"
    )

    set(CPACK_ARCHIVE_FILE_NAME
        "DOOM3DO-${PROJECT_VERSION}-win64"
    )

# -----------------------------------------------------------------------------
# macOS CPack
# -----------------------------------------------------------------------------

elseif(APPLE)

    set(CPACK_GENERATOR
        "DragNDrop"
    )

    set(CPACK_DMG_VOLUME_NAME
        "DOOM3DO"
    )

    if(DOOM3DO_MACOS_ICON_FILE)
        set(CPACK_DMG_VOLUME_ICON
            "${DOOM3DO_MACOS_ICON_FILE}"
        )
    endif()

    set(CPACK_PACKAGE_FILE_NAME
        "DOOM3DO-${PROJECT_VERSION}-macOS"
    )

# -----------------------------------------------------------------------------
# Linux CPack
# -----------------------------------------------------------------------------

else()

    set(CPACK_GENERATOR
        "TGZ"
    )

    set(CPACK_PACKAGE_FILE_NAME
        "DOOM3DO-${PROJECT_VERSION}-Linux"
    )

endif()

include(CPack)