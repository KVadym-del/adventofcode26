#pragma once

#include <fmt/format.h>

#include <algorithm>
#include <array>
#include <bit>
#include <charconv>
#include <cstring>
#include <expected>
#include <ranges>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

#include <immintrin.h>

#include "Types.hpp"

#if !defined(__x86_64__) && !defined(_M_X64)
#error "Count.hpp targets x86-64"
#endif

struct IdCounter
{
	static constexpr usize INITIAL_DENSE{ 1024 };
	static constexpr usize DENSE_LIMIT{ 1u << 20 };

	std::vector<u64>             dense = std::vector<u64>(INITIAL_DENSE, 0);
	std::unordered_map<u64, u64> sparse{};

	void add(u64 id)
	{
		if (id < dense.size())
		{
			++dense[id];
		}
		else if (id < DENSE_LIMIT)
		{
			dense.resize(std::bit_ceil(static_cast<usize>(id) + 1), 0);
			++dense[id];
		}
		else
		{
			++sparse[id];
		}
	}

	template <class F>
	void for_each(F&& f) const
	{
		for (usize id{ 0 }; id < dense.size(); ++id)
		{
			if (dense[id] != 0)
			{
				f(u64{ id }, dense[id]);
			}
		}
		for (const auto& [id, count] : sparse)
		{
			f(id, count);
		}
	}

	[[nodiscard]] usize distinct() const
	{
		return sparse.size() + static_cast<usize>(std::ranges::count_if(dense, [](u64 c) { return c != 0; }));
	}
};

namespace Detail
{
	[[nodiscard]] inline std::string parse_line(std::string_view line, usize line_no, IdCounter& counter)
	{
		while (!line.empty() && (line.back() == '\r' || line.back() == ' ' || line.back() == '\t'))
		{
			line.remove_suffix(1);
		}
		while (!line.empty() && (line.front() == ' ' || line.front() == '\t'))
		{
			line.remove_prefix(1);
		}
		if (line.empty())
		{
			return {};
		}

		u64 id{};
		const auto [ptr, ec]{ std::from_chars(line.data(), line.data() + line.size(), id) };
		if (ec != std::errc{} || ptr != line.data() + line.size())
		{
			return fmt::format("line {}: invalid ID '{}'", line_no, line);
		}

		counter.add(id);
		return {};
	}

	[[nodiscard]] inline std::expected<IdCounter, std::string> count_ids_scalar(std::string_view text)
	{
		IdCounter counter{};

		for (auto&& [line_no, raw] : std::views::split(text, '\n') | std::views::enumerate)
		{
			if (std::string error{ parse_line(std::string_view{ raw }, static_cast<usize>(line_no) + 1, counter) };
				!error.empty())
			{
				return std::unexpected{ std::move(error) };
			}
		}

		return counter;
	}

	[[nodiscard, gnu::noinline, gnu::cold]] inline std::string parse_line_at(
		std::string_view text, usize begin, usize end, IdCounter& counter)
	{
		const auto line_no{ std::count(text.begin(), text.begin() + static_cast<isize>(begin), '\n') + 1 };
		return parse_line(text.substr(begin, end - begin), static_cast<usize>(line_no), counter);
	}
}

#define AOC_VBMI_TARGET "arch=x86-64-v4,avx512vbmi,avx512vbmi2"

#pragma clang attribute push(__attribute__((target(AOC_VBMI_TARGET))), apply_to = function)
namespace Detail
{
	[[nodiscard, gnu::noinline]] inline std::expected<IdCounter, std::string> count_ids_vbmi(std::string_view text)
	{
		IdCounter counter{};

		const char* const base{ text.data() };
		const usize       size{ text.size() };
		u64*              counts{ counter.dense.data() };
		usize             capacity{ counter.dense.size() };
		usize             line_start{ 0 };
		std::string       error{};

		const auto line{ [&] [[gnu::always_inline]] (usize end) -> bool {
			error    = parse_line_at(text, line_start, end, counter);
			counts   = counter.dense.data();
			capacity = counter.dense.size();
			return error.empty();
		} };

		usize pos{ 0 };

		static constexpr auto IOTA{ [] {
			std::array<u8, 64> a{};
			for (usize i{ 0 }; i < 64; ++i) a[i] = static_cast<u8>(i);
			return a;
		}() };

		static constexpr auto GATHER_BASE{ [] {
			std::array<u8, 64> a{};
			for (usize i{ 0 }; i < 64; ++i) a[i] = static_cast<u8>(56 + i % 8);
			return a;
		}() };

		static constexpr auto LANE_BROADCAST{ [] {
			std::array<u8, 64> a{};
			for (usize i{ 0 }; i < 64; ++i) a[i] = static_cast<u8>(i % 16 < 8 ? 0 : 8);
			return a;
		}() };

		const __m512i iota{ _mm512_loadu_si512(IOTA.data()) };
		const __m512i gather_base{ _mm512_loadu_si512(GATHER_BASE.data()) };
		const __m512i lane_broadcast{ _mm512_loadu_si512(LANE_BROADCAST.data()) };
		const __m512i newline{ _mm512_set1_epi8('\n') };
		const __m512i ascii_zero{ _mm512_set1_epi8('0') };
		const __m512i nine{ _mm512_set1_epi8(9) };
		const __m512i pair_weights{ _mm512_set1_epi16(0x010A) };    // bytes {10, 1}
		const __m512i quad_weights{ _mm512_set1_epi32(0x00010064) }; // words {100, 1}
		const __m512i ten_thousand{ _mm512_set1_epi64(10000) };
		const __m512i all_ones{ _mm512_set1_epi64(-1) };
		const __m512i one{ _mm512_set1_epi64(1) };
		const __m512i eight{ _mm512_set1_epi64(8) };
		const __m512i carriage_return{ _mm512_set1_epi64('\r') };
		__m512i       prev{ _mm512_setzero_si512() };

		const auto block{ [&] [[gnu::always_inline]] (const char* data, usize block_base) -> bool {
			const __m512i   cur{ _mm512_loadu_si512(data) };
			const __mmask64 newlines{ _mm512_cmpeq_epi8_mask(cur, newline) };
			if (newlines == 0)
			{
				prev = cur;
				return true;
			}

			alignas(64) u8 positions[64];
			_mm512_store_si512(positions, _mm512_maskz_compress_epi8(newlines, iota));
			const usize count{ static_cast<usize>(std::popcount(newlines)) };

			i64 prev_newline{ static_cast<i64>(line_start) - static_cast<i64>(block_base) - 1 };

			for (usize g{ 0 }; g < count; g += 8)
			{
				const usize    n{ std::min<usize>(8, count - g) };
				const __mmask8 active{ static_cast<__mmask8>((1u << n) - 1) };

				const __m512i ends{ _mm512_cvtepu8_epi64(_mm_loadl_epi64(reinterpret_cast<const __m128i*>(positions + g))) };
				const __m512i starts{ _mm512_alignr_epi64(ends, _mm512_set1_epi64(prev_newline), 7) };
				__m512i       len{ _mm512_sub_epi64(_mm512_sub_epi64(ends, starts), one) };

				const __m512i gather{ _mm512_add_epi8(_mm512_shuffle_epi8(ends, lane_broadcast), gather_base) };
				__m512i       chunk{ _mm512_permutex2var_epi8(prev, gather, cur) };

				const __mmask8 cr{ _mm512_cmpeq_epi64_mask(_mm512_srli_epi64(chunk, 56), carriage_return) };
				chunk = _mm512_mask_slli_epi64(chunk, cr, chunk, 8);
				len   = _mm512_mask_sub_epi64(len, cr, len, one);

				const __mmask8 len_ok{ _mm512_cmplt_epu64_mask(_mm512_sub_epi64(len, one), eight) };
				const __m512i  keep{ _mm512_sllv_epi64(all_ones, _mm512_slli_epi64(_mm512_sub_epi64(eight, len), 3)) };
				chunk = _mm512_ternarylogic_epi64(keep, chunk, ascii_zero, 0xCA);

				const __m512i   digits{ _mm512_sub_epi8(chunk, ascii_zero) };
				const __mmask64 digit_bytes{ _mm512_cmple_epu8_mask(digits, nine) };
				const __mmask8  digits_ok{ _mm512_cmpeq_epi64_mask(_mm512_movm_epi8(digit_bytes), all_ones) };

				const __m512i quads{ _mm512_madd_epi16(_mm512_maddubs_epi16(digits, pair_weights), quad_weights) };
				const __m512i ids{ _mm512_add_epi64(_mm512_mul_epu32(quads, ten_thousand), _mm512_srli_epi64(quads, 32)) };
				const __mmask8 in_range{ _mm512_cmplt_epu64_mask(ids, _mm512_set1_epi64(static_cast<i64>(capacity))) };

				alignas(64) u64 id_list[8];
				_mm512_store_si512(id_list, ids);

				const __mmask8 ok{ static_cast<__mmask8>(active & len_ok & digits_ok & in_range) };
				if (ok == active) [[likely]]
				{
					for (usize i{ 0 }; i < n; ++i)
					{
						++counts[id_list[i]];
					}
				}
				else
				{
					line_start = static_cast<usize>(static_cast<i64>(block_base) + prev_newline + 1);
					for (usize i{ 0 }; i < n; ++i)
					{
						const usize end{ block_base + positions[g + i] };
						if ((ok >> i) & 1)
						{
							++counts[id_list[i]];
						}
						else if (!line(end))
						{
							return false;
						}
						line_start = end + 1;
					}
				}

				prev_newline = positions[g + n - 1];
			}

			line_start = block_base + positions[count - 1] + 1;
			prev       = cur;
			return true;
		} };

		for (; pos + 64 <= size; pos += 64)
		{
			if (!block(base + pos, pos)) [[unlikely]]
			{
				return std::unexpected{ std::move(error) };
			}
		}

		if (pos < size)
		{
			alignas(64) char tail[64]{};
			std::memcpy(tail, base + pos, size - pos);
			if (base[size - 1] != '\n')
			{
				tail[size - pos] = '\n';
			}
			if (!block(tail, pos)) [[unlikely]]
			{
				return std::unexpected{ std::move(error) };
			}
			pos = size;
		}

		if (line_start < size && !line(size)) [[unlikely]]
		{
			return std::unexpected{ std::move(error) };
		}

		return counter;
	}
}
#pragma clang attribute pop

enum class Kernel : u8
{
	Scalar,
	Vbmi,   // x86-64-v4
};

[[nodiscard]] constexpr std::string_view format_as(Kernel kernel) noexcept
{
	switch (kernel)
	{
		case Kernel::Scalar: return "scalar";
		case Kernel::Vbmi:   return "vbmi";
	}
	return "?";
}

[[nodiscard]] inline bool vbmi_supported() noexcept
{
	__builtin_cpu_init();
	return __builtin_cpu_supports("x86-64-v4") && __builtin_cpu_supports("avx512vbmi") && __builtin_cpu_supports("avx512vbmi2");
}

[[nodiscard]] inline Kernel best_kernel() noexcept
{
	static const Kernel kernel{ vbmi_supported() ? Kernel::Vbmi : Kernel::Scalar };
	return kernel;
}

[[nodiscard]] inline std::expected<IdCounter, std::string> count_ids(std::string_view text, Kernel kernel)
{
	return kernel == Kernel::Vbmi ? Detail::count_ids_vbmi(text) : Detail::count_ids_scalar(text);
}

[[nodiscard]] inline std::expected<IdCounter, std::string> count_ids(std::string_view text)
{
	return count_ids(text, best_kernel());
}
