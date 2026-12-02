cmake_minimum_required(VERSION 3.25)
project(aoc_day1 LANGUAGES CXX)

if(NOT CMAKE_CXX_COMPILER_ID STREQUAL "Clang")
	message(FATAL_ERROR "Needs Clang (clang++ or clang-cl): Count.hpp uses #pragma clang attribute")
endif()
if(NOT CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64|amd64)$")
	message(FATAL_ERROR "x86-64 only (got ${CMAKE_SYSTEM_PROCESSOR})")
endif()

set(CMAKE_CXX_STANDARD 26)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

option(AOC_NATIVE "-march=native" OFF)

find_package(fmt CONFIG REQUIRED)
find_package(RIO CONFIG REQUIRED)

add_library(aoc_options INTERFACE)
if(CMAKE_CXX_COMPILER_FRONTEND_VARIANT STREQUAL "MSVC") # clang-cl
	target_compile_options(aoc_options INTERFACE /W4 /EHsc)
	if(AOC_NATIVE)
		target_compile_options(aoc_options INTERFACE /clang:-march=native)
	endif()

	execute_process(
		COMMAND "${CMAKE_CXX_COMPILER}" /clang:--rtlib=compiler-rt /clang:-print-libgcc-file-name
		OUTPUT_VARIABLE AOC_CLANG_RT_BUILTINS
		OUTPUT_STRIP_TRAILING_WHITESPACE
	)
	if(EXISTS "${AOC_CLANG_RT_BUILTINS}")
		target_link_libraries(aoc_options INTERFACE "${AOC_CLANG_RT_BUILTINS}")
	else()
		message(WARNING "compiler-rt builtins not found ('${AOC_CLANG_RT_BUILTINS}'); "
			"linking may fail with unresolved __cpu_model. Install LLVM's compiler-rt for Windows."
		)
	endif()
else()
	target_compile_options(aoc_options INTERFACE -Wall -Wextra -Wpedantic $<$<BOOL:${AOC_NATIVE}>:-march=native>)
endif()
target_link_libraries(aoc_options INTERFACE fmt::fmt RIO::RIO)

add_executable(day1 main.cpp)
target_link_libraries(day1 PRIVATE aoc_options)
