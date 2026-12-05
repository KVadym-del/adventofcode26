package main

import (
	"fmt"
	"math/bits"
)

type Forest struct {
	rows, cols    int
	words, stride int
	bits          []uint64
	shifts        []uint64
}

func Parse(input []byte) (*Forest, error) {
	rows, cols, width := 0, 0, 0
	for _, b := range input {
		switch b {
		case '\n':
			if width > 0 {
				rows++
			}
			width = 0
		case '\r':
		default:
			width++
			cols = max(cols, width)
		}
	}
	if width > 0 {
		rows++
	}

	words := (cols + 63) >> 6
	stride := words + 1
	f := &Forest{rows: rows, cols: cols, words: words, stride: stride, bits: make([]uint64, rows*stride)}

	r, c, line := 0, 0, 1
	for _, b := range input {
		switch b {
		case '\n':
			if c > 0 {
				r++
			}
			c = 0
			line++
		case '\r':
		case '#':
			f.bits[r*stride+c>>6] |= 1 << (c & 63)
			c++
		case '.':
			c++
		default:
			return nil, fmt.Errorf("line %d, column %d: unexpected byte %q", line, c+1, b)
		}
	}
	return f, nil
}

func (f *Forest) buildShifts() {
	if f.shifts != nil {
		return
	}
	limit := min(f.rows, f.cols)
	w, block := f.words, f.rows*f.words
	f.shifts = make([]uint64, limit*block)
	for s := range limit {
		q, sh := s>>6, uint(s&63)
		dst := f.shifts[s*block : (s+1)*block]
		for r := range f.rows {
			src := f.bits[r*f.stride : (r+1)*f.stride]
			out := dst[r*w : (r+1)*w]
			for i := 0; i+q < w; i++ {
				out[i] = src[i+q]>>sh | src[i+q+1]<<(64-sh)
			}
		}
	}
}

func (f *Forest) shifted(s, r, n int) []uint64 {
	base := (s*f.rows + r) * f.words
	return f.shifts[base : base+n*f.words]
}

func (f *Forest) countVector(a, b int) int {
	n := f.rows - a - b
	if n <= 0 {
		return 0
	}
	c0 := f.shifted(b, 0, n)
	c1 := f.shifted(a+b, b, n)
	c2 := f.shifted(0, a, n)
	c3 := f.shifted(a, a+b, n)

	c1, c2, c3 = c1[:len(c0)], c2[:len(c0)], c3[:len(c0)]
	total := 0
	for i, w := range c0 {
		total += bits.OnesCount64(w & c1[i] & c2[i] & c3[i])
	}
	return total
}

func (f *Forest) CountSquares() int {
	f.buildShifts()
	total := 0
	for a := 1; a < min(f.rows, f.cols); a++ {
		total += f.countVector(a, 0)
	}
	return total
}

func (f *Forest) CountRotatedSquares() int {
	f.buildShifts()
	limit := min(f.rows, f.cols)
	total := 0
	for a := 1; a < limit; a++ {
		for b := 0; a+b < limit; b++ {
			total += f.countVector(a, b)
		}
	}
	return total
}
