#include <RIO/RIO.hpp>

#include <fmt/format.h>

#include <string_view>

#include "Waypoints.hpp"

int main(int argc, char** argv)
{
	const std::string_view path{ argc > 1 ? argv[1] : "input.txt" };

	const auto file{ RIO::read(path) };
	if (!file)
	{
		fmt::println(stderr, "failed to read '{}': {}", path, file.error().to_string());
		return 1;
	}

	const auto part1{ travel(file->text()) };
	const auto part2{ travel_rearranged(file->text()) };
	if (!part1 || !part2)
	{
		fmt::println(stderr, "{}: byte {} is not a waypoint colour", path, part1 ? part2.error() : part1.error());
		return 1;
	}

	fmt::println("Part 1: {}", *part1);
	fmt::println("Part 2: {}", *part2);
	return 0;
}
