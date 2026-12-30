# PaCMake build wrapper for OpenSSL.
# Upstream OpenSSL provides no CMake build system, so this file translates the
# CMake configure/build/install steps performed by PaCMake into OpenSSL's own
# Configure/make workflow. OpenSSL installs its own CMake package configuration
# files along with the libraries.

cmake_minimum_required(VERSION 3.11)

project(openssl-build LANGUAGES C)

find_program(PACMAKE_OPENSSL_PERL_EXECUTABLE NAMES perl)
if(NOT PACMAKE_OPENSSL_PERL_EXECUTABLE)
	message(FATAL_ERROR "PaCMake: OpenSSL: Perl is required to run the OpenSSL Configure script.")
endif()

find_program(PACMAKE_OPENSSL_MAKE_EXECUTABLE NAMES gmake make)
if(NOT PACMAKE_OPENSSL_MAKE_EXECUTABLE)
	message(FATAL_ERROR "PaCMake: OpenSSL: A GNU make implementation (gmake or make) is required to build OpenSSL.")
endif()

set(PACMAKE_OPENSSL_TARGET "" CACHE STRING "OpenSSL configuration target (default: derived from CMAKE_SYSTEM_NAME and CMAKE_SYSTEM_PROCESSOR)")
set(PACMAKE_OPENSSL_CROSS_COMPILE_PREFIX "" CACHE STRING "OpenSSL cross compilation prefix (default: derived from CMAKE_C_COMPILER when cross compiling)")
set(PACMAKE_OPENSSL_CONFIGURE_ARGS "" CACHE STRING "Additional arguments appended to the OpenSSL Configure invocation")

# derive the OpenSSL configuration target from the CMake system identity
if(NOT PACMAKE_OPENSSL_TARGET)
	if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
		if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64)$")
			set(PACMAKE_OPENSSL_TARGET "linux-x86_64")
		elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64|ARM64)$")
			set(PACMAKE_OPENSSL_TARGET "linux-aarch64")
		elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(armv7[lh]?|arm.*eabi)$")
			set(PACMAKE_OPENSSL_TARGET "linux-armv4")
		elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(riscv64)$")
			set(PACMAKE_OPENSSL_TARGET "linux64-riscv64")
		elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(ppc64le|powerpc64le)$")
			set(PACMAKE_OPENSSL_TARGET "linux-ppc64le")
		elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(s390x)$")
			set(PACMAKE_OPENSSL_TARGET "linux64-s390x")
		else()
			message(FATAL_ERROR "PaCMake: OpenSSL: unsupported Linux processor (${CMAKE_SYSTEM_PROCESSOR}), set PACMAKE_OPENSSL_TARGET manually.")
		endif()
	elseif(CMAKE_SYSTEM_NAME STREQUAL "Darwin")
		if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64)$")
			set(PACMAKE_OPENSSL_TARGET "darwin64-x86_64")
		elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(arm64|aarch64)$")
			set(PACMAKE_OPENSSL_TARGET "darwin64-arm64")
		else()
			message(FATAL_ERROR "PaCMake: OpenSSL: unsupported macOS processor (${CMAKE_SYSTEM_PROCESSOR}), set PACMAKE_OPENSSL_TARGET manually.")
		endif()
	else()
		message(FATAL_ERROR "PaCMake: OpenSSL: unsupported platform (${CMAKE_SYSTEM_NAME} ${CMAKE_SYSTEM_PROCESSOR}), currently only Linux and macOS targets are supported, set PACMAKE_OPENSSL_TARGET manually at your own risk.")
	endif()
	message(STATUS "OpenSSL target: ${PACMAKE_OPENSSL_TARGET}")
endif()

# derive the cross compilation prefix from the C compiler name (<prefix>gcc / <prefix>clang[-version])
if(NOT PACMAKE_OPENSSL_CROSS_COMPILE_PREFIX AND CMAKE_CROSSCOMPILING AND CMAKE_C_COMPILER)
	get_filename_component(cCompilerName "${CMAKE_C_COMPILER}" NAME_WE)
	string(REGEX REPLACE "^(clang)(-[0-9.]+)?$" "" PACMAKE_OPENSSL_CROSS_COMPILE_PREFIX "${cCompilerName}")
	string(REGEX REPLACE "(gcc|clang|cc)(-[0-9.]+)?$" "" PACMAKE_OPENSSL_CROSS_COMPILE_PREFIX "${PACMAKE_OPENSSL_CROSS_COMPILE_PREFIX}")
endif()

# collect the OpenSSL Configure arguments reflecting the current CMake setup
set(configureArgs "${PACMAKE_OPENSSL_TARGET}" "--prefix=${CMAKE_INSTALL_PREFIX}" "--openssldir=${CMAKE_INSTALL_PREFIX}/ssl")
if(BUILD_SHARED_LIBS)
	list(APPEND configureArgs shared)
else()
	list(APPEND configureArgs no-shared)
endif()
if(CMAKE_POSITION_INDEPENDENT_CODE)
	list(APPEND configureArgs -fPIC)
endif()
if(PACMAKE_OPENSSL_CROSS_COMPILE_PREFIX)
	list(APPEND configureArgs "--cross-compile-prefix=${PACMAKE_OPENSSL_CROSS_COMPILE_PREFIX}")
endif()
if(PACMAKE_OPENSSL_CONFIGURE_ARGS)
	separate_arguments(extraConfigureArgs NATIVE_COMMAND "${PACMAKE_OPENSSL_CONFIGURE_ARGS}")
	list(APPEND configureArgs ${extraConfigureArgs})
endif()

string(REPLACE ";" " " configureArgsString "${configureArgs}")
set(configureStamp "${configureArgsString}|CC=${CMAKE_C_COMPILER}|AR=${CMAKE_AR}|RANLIB=${CMAKE_RANLIB}|SYSROOT=${CMAKE_SYSROOT}")

# OpenSSL builds in-tree and embeds the configuration in the source directory,
# reconfigure whenever the requested setup changed (shared/static, PIC, prefix, toolchain, ...)
set(configureStampFile "${CMAKE_CURRENT_SOURCE_DIR}/PaCMake_configure.stamp")
set(prevConfigureStamp "")
if(EXISTS "${configureStampFile}")
	file(READ "${configureStampFile}" prevConfigureStamp)
endif()
if(NOT prevConfigureStamp STREQUAL configureStamp)
	if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/Makefile")
		execute_process(
			COMMAND "${PACMAKE_OPENSSL_MAKE_EXECUTABLE}" distclean
			WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
			OUTPUT_QUIET
			ERROR_QUIET
		)
	endif()

	message(STATUS "Configuring OpenSSL...")
	execute_process(
		COMMAND "${PACMAKE_OPENSSL_PERL_EXECUTABLE}" Configure ${configureArgs}
		WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
		RESULT_VARIABLE result
		OUTPUT_VARIABLE configureOutput
		ERROR_VARIABLE configureOutput
	)
	file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/openssl-configure.log" "${configureOutput}")
	if(NOT result EQUAL 0)
		message("\nOpenSSL Configure output:\n${configureOutput}")
		message(FATAL_ERROR "PaCMake: OpenSSL: Configure failed (see ${CMAKE_CURRENT_BINARY_DIR}/openssl-configure.log).")
	endif()
	file(WRITE "${configureStampFile}" "${configureStamp}")
else()
	message(STATUS "OpenSSL already configured, skipping Configure.")
endif()

if(DEFINED CMAKE_BUILD_PARALLEL_LEVEL)
	set(buildJobs "${CMAKE_BUILD_PARALLEL_LEVEL}")
else()
	include(ProcessorCount)
	ProcessorCount(buildJobs)
	if(NOT buildJobs GREATER 1)
		set(buildJobs 1)
	endif()
endif()

add_custom_target(build_openssl ALL
	COMMAND "${PACMAKE_OPENSSL_MAKE_EXECUTABLE}" "-j${buildJobs}"
	WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
)

# generates a helper script (invoked below after installation) adapting the
# OpenSSL-provided configuration: it exports shared-library import targets by
# default and only switches to static ones when OPENSSL_USE_STATIC_LIBS is
# enabled, while the library type is decided by the PaCMake package setup, so
# force static imports for static-only installations
if(NOT BUILD_SHARED_LIBS)
	file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/PaCMake_openssl_adapt_static.cmake" "
# PaCMake generated helper adjusting an OpenSSL installation to a static-only library type.
file(GLOB_RECURSE opensslConfigFiles \"${CMAKE_INSTALL_PREFIX}/*/OpenSSLConfig.cmake\")
list(LENGTH opensslConfigFiles nOpensslConfigFiles)
if(NOT nOpensslConfigFiles EQUAL 1)
	message(FATAL_ERROR \"PaCMake: OpenSSL: expected exactly one OpenSSLConfig.cmake under ${CMAKE_INSTALL_PREFIX}, found \${nOpensslConfigFiles}.\")
endif()
list(GET opensslConfigFiles 0 opensslConfigFile)
get_filename_component(opensslLibraryDirectory \"\${opensslConfigFile}\" DIRECTORY)
get_filename_component(opensslLibraryDirectory \"\${opensslLibraryDirectory}\" DIRECTORY)
get_filename_component(opensslLibraryDirectory \"\${opensslLibraryDirectory}\" DIRECTORY)
if(EXISTS \"\${opensslLibraryDirectory}/libssl.so\" OR EXISTS \"\${opensslLibraryDirectory}/libssl.dylib\")
	return()
endif()
file(READ \"\${opensslConfigFile}\" opensslConfigContents)
file(WRITE \"\${opensslConfigFile}\" \"set(OPENSSL_USE_STATIC_LIBS TRUE) \${opensslConfigContents}\")
message(STATUS \"PaCMake: OpenSSL adjusted \${opensslConfigFile} for the static-only library type.\")
")
else()
	file(REMOVE "${CMAKE_CURRENT_BINARY_DIR}/PaCMake_openssl_adapt_static.cmake")
endif()

# the OpenSSL install_sw target installs libraries, headers and pkg-config files without man pages/docs
# (an install() rule is required so the build system provides the standard "install" target)
install(CODE "
	execute_process(
		COMMAND \"${PACMAKE_OPENSSL_MAKE_EXECUTABLE}\" install_sw
		WORKING_DIRECTORY \"${CMAKE_CURRENT_SOURCE_DIR}\"
		RESULT_VARIABLE result
	)
	if(NOT result EQUAL 0)
		message(FATAL_ERROR \"PaCMake: OpenSSL: install_sw failed.\")
	endif()
	if(EXISTS \"${CMAKE_CURRENT_BINARY_DIR}/PaCMake_openssl_adapt_static.cmake\")
		execute_process(
			COMMAND \"${CMAKE_COMMAND}\" -P \"${CMAKE_CURRENT_BINARY_DIR}/PaCMake_openssl_adapt_static.cmake\"
			RESULT_VARIABLE adaptResult
			OUTPUT_VARIABLE adaptOutput
			ERROR_VARIABLE adaptOutput
		)
		if(NOT adaptResult EQUAL 0)
			message(\"\n\${adaptOutput}\")
			message(FATAL_ERROR \"PaCMake: OpenSSL: adapting the exported configuration failed.\")
		endif()
		message(STATUS \"\${adaptOutput}\")
	endif()
")