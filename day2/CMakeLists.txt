cmake_minimum_required(VERSION 3.25)
project(aoc_day2 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 26)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

find_package(fmt CONFIG REQUIRED)
find_package(RIO CONFIG REQUIRED)

add_executable(day2 main.cpp)
target_link_libraries(day2 PRIVATE fmt::fmt RIO::RIO)
if(MSVC)
	target_compile_options(day2 PRIVATE /W4)
else()
	target_compile_options(day2 PRIVATE -Wall -Wextra -Wpedantic)
endif()
