package main

import (
	"fmt"
	"os"
)

func main() {
	path := "input.txt"
	if len(os.Args) > 1 {
		path = os.Args[1]
	}

	data, err := os.ReadFile(path)
	if err != nil {
		fmt.Fprintf(os.Stderr, "failed to read '%s': %v\n", path, err)
		os.Exit(1)
	}

	forest, err := Parse(data)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s: %v\n", path, err)
		os.Exit(1)
	}

	fmt.Println("Part 1:", forest.CountSquares())
	fmt.Println("Part 2:", forest.CountRotatedSquares())
}
