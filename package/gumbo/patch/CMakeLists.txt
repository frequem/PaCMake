cmake_minimum_required(VERSION 3.11)

project(gumbo-parser LANGUAGES C VERSION 0.14.1)

set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -O3")
set(CMAKE_C_STANDARD 99)
if(NOT CMAKE_BUILD_TYPE)
	set(CMAKE_BUILD_TYPE Release)
endif()
message("-- Selected build type: ${CMAKE_BUILD_TYPE}")

set(gumbo_src "src/attribute.c"
	"src/char_ref.c"
	"src/char_ref_gperf.c"
	"src/error.c"
	"src/parser.c"
	"src/string_buffer.c"
	"src/string_piece.c"
	"src/tag.c"
	"src/tokenizer.c"
	"src/utf8.c"
	"src/util.c"
	"src/vector.c"
)

add_library(gumbo ${gumbo_src})

include(GNUInstallDirs)

install(
	TARGETS gumbo
	EXPORT "gumboTargets"
    LIBRARY DESTINATION "${CMAKE_INSTALL_LIBDIR}"
    ARCHIVE DESTINATION "${CMAKE_INSTALL_LIBDIR}"
    RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}"
    INCLUDES DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}"
)

install(
	FILES "src/gumbo.h" "src/tag_enum.h"
	DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}/gumbo"
)

include(CMakePackageConfigHelpers)

write_basic_package_version_file("${CMAKE_BINARY_DIR}/gumboConfigVersion.cmake"
  VERSION 0.14.1
  COMPATIBILITY AnyNewerVersion
)

install(
	EXPORT "gumboTargets"
	FILE "gumboConfig.cmake"
	NAMESPACE "${PROJECT_NAME}::"
	DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/gumbo"
)
