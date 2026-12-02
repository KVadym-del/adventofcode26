#pragma once

#include <array>
#include <expected>
#include <string_view>
#include <utility>

#include "Types.hpp"

inline constexpr std::string_view COLORS{ "roygbv" };

[[nodiscard]] constexpr std::expected<u64, usize> travel(std::string_view program) noexcept
{
	u64   distance{};
	usize at{};

	for (usize i{}; i < program.size(); ++i)
	{
		if (program[i] == '\n')
		{
			continue;
		}

		const usize to{ COLORS.find(program[i]) };
		if (to == std::string_view::npos)
		{
			return std::unexpected{ i };
		}

		distance += (to + COLORS.size() - 1 - at) % COLORS.size() + 1;
		at = to;
	}

	return distance;
}

[[nodiscard]] constexpr std::expected<u64, usize> travel_rearranged(std::string_view program) noexcept
{
	constexpr usize N{ COLORS.size() };

	std::array<u64, N> left{};
	for (usize i{}; i < program.size(); ++i)
	{
		if (program[i] == '\n')
		{
			continue;
		}

		const usize c{ COLORS.find(program[i]) };
		if (c == std::string_view::npos)
		{
			return std::unexpected{ i };
		}

		++left[c];
	}

	u64   distance{};
	usize at{};
	while(true)
	{
		distance += N * std::exchange(left[at], 0);

		usize back{ 1 };
		while (back < N && left[(at + N - back) % N] == 0)
		{
			++back;
		}
		if (back == N)
		{
			return distance;
		}

		at = (at + N - back) % N;
		distance += N - back;
		--left[at];
	}
}

static_assert(travel("obbvb") == 16);
static_assert(travel("roygbv") == 11);
static_assert(travel("vbgyor") == 30);
static_assert(travel("vvvvvv") == 35);

static_assert(travel_rearranged("rybryb") == 32);
static_assert(travel_rearranged("vrvbvg") == 33);
static_assert(travel_rearranged("groovyyoyo") == 55);
static_assert(travel_rearranged("roygbvroygbvroygbv") == 103);
