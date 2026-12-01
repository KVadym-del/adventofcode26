#include <RIO/RIO.hpp>

#include <fmt/format.h>
#include <fmt/ranges.h>

#include <algorithm>
#include <array>
#include <cstdio>
#include <expected>
#include <optional>
#include <ranges>
#include <span>
#include <string_view>
#include <vector>

#include "Count.hpp"
#include "Types.hpp"

namespace
{
	struct Entry
	{
		u64 id{};
		u64 count{};
	};

	[[nodiscard]] std::vector<Entry> rank(const IdCounter& counts)
	{
		std::vector<Entry> entries{};
		entries.reserve(counts.distinct());
		counts.for_each([&](u64 id, u64 count) { entries.push_back({ id, count }); });

		std::ranges::sort(entries, [](const Entry& a, const Entry& b) {
			return a.count != b.count ? a.count > b.count : a.id < b.id;
		});

		return entries;
	}

	template <std::ranges::random_access_range R>
	[[nodiscard]] u64 product_of_first_three(std::string_view label, R&& ordered)
	{
		if (std::ranges::size(ordered) > 3 && ordered[2].count == ordered[3].count)
		{
			fmt::println(stderr, "warning ({}): tie for third place (ID {} and ID {} both appear {} times)",
				label, ordered[2].id, ordered[3].id, ordered[2].count
			);
		}

		u64 product{ 1 };
		for (const Entry& e : ordered | std::views::take(3))
		{
			fmt::println("  ID {:>6} appears {} times", e.id, e.count);
			product *= e.id;
		}

		return product;
	}

	constexpr std::array ALL_KERNELS{ Kernel::Scalar, Kernel::Vbmi };

	void print_usage(std::FILE* out, std::string_view program)
	{
		fmt::println(out,
			"usage: {} [--isa=<kernel>] [input]\n"
			"\n"
			"  input           puzzle input file (default: input.txt)\n"
			"  --isa=<kernel>  auto    vbmi if this CPU supports it, else scalar (default)\n"
			"                  scalar  \n"
			"                  vbmi    (x86-64-v4 + AVX-512 VBMI/VBMI2)\n"
			"                  this CPU: {}\n"
			"  -h, --help      show this help",
			program, vbmi_supported() ? "scalar, vbmi" : "scalar only");
	}

	struct Options
	{
		std::string_view      path{ "input.txt" };
		std::optional<Kernel> kernel{};
	};

	[[nodiscard]] std::expected<Options, i32> parse_args(std::span<char* const> args)
	{
		const std::string_view program{ args.empty() ? "day1" : args[0] };
		Options                opts{};
		bool                   have_path{ false };

		for (usize i{ 1 }; i < args.size(); ++i)
		{
			const std::string_view arg{ args[i] };

			if (arg == "-h" || arg == "--help")
			{
				print_usage(stdout, program);
				return std::unexpected{ 0 };
			}

			if (arg == "--isa" || arg.starts_with("--isa="))
			{
				std::string_view name{};
				if (arg == "--isa")
				{
					if (i + 1 >= args.size())
					{
						fmt::println(stderr, "--isa needs a value");
						return std::unexpected{ 2 };
					}
					name = args[++i];
				}
				else
				{
					name = arg.substr(6);
				}

				if (name == "auto")
				{
					opts.kernel.reset();
					continue;
				}

				const auto it{ std::ranges::find(ALL_KERNELS, name, [](Kernel k) { return format_as(k); }) };
				if (it == ALL_KERNELS.end())
				{
					fmt::println(stderr, "unknown --isa '{}' (expected auto, {})", name, fmt::join(ALL_KERNELS, ", "));
					return std::unexpected{ 2 };
				}
				if (*it == Kernel::Vbmi && !vbmi_supported())
				{
					fmt::println(stderr, "--isa=vbmi is not supported by this CPU (x86-64-v4)");
					return std::unexpected{ 2 };
				}
				opts.kernel = *it;
				continue;
			}

			if (arg.starts_with('-') && arg != "-")
			{
				fmt::println(stderr, "unknown option '{}'", arg);
				print_usage(stderr, program);
				return std::unexpected{ 2 };
			}

			if (have_path)
			{
				fmt::println(stderr, "only one input file is allowed (got '{}' and '{}')", opts.path, arg);
				return std::unexpected{ 2 };
			}
			opts.path = arg;
			have_path = true;
		}

		return opts;
	}
}

int main(int argc, char** argv)
{
	const auto opts{ parse_args({ argv, static_cast<usize>(argc) }) };
	if (!opts)
	{
		return opts.error();
	}
	const std::string_view path{ opts->path };
	const Kernel           kernel{ opts->kernel.value_or(best_kernel()) };

	const auto file{ RIO::read(path) };
	if (!file)
	{
		fmt::println(stderr, "failed to read '{}': {}", path, file.error().to_string());
		return 1;
	}

	fmt::println("Kernel: {}{}\n", kernel, opts->kernel ? "" : " (auto)");

	const auto counts{ count_ids(file->text(), kernel) };
	if (!counts)
	{
		fmt::println(stderr, "{}: {}", path, counts.error());
		return 1;
	}

	const auto ranked{ rank(*counts) };
	if (ranked.size() < 3)
	{
		fmt::println(stderr, "{}: need at least 3 distinct IDs, found {}", path, ranked.size());
		return 1;
	}

	fmt::println("Most common:");
	const u64 part1{ product_of_first_three("part 1", ranked) };
	fmt::println("Part 1: {}\n", part1);

	fmt::println("Least common:");
	const u64 part2{ product_of_first_three("part 2", ranked | std::views::reverse) };
	fmt::println("Part 2: {}", part2);
	return 0;
}
