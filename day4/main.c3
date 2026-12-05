module day4;

import std::io;
import barcode;

fn int main(String[] args)
{
	String path = args.len > 1 ? args[1] : "input.txt";

	char[]? data = file::load(mem, path);
	if (catch err = data)
	{
		io::eprintfn("failed to read '%s': %s", path, err);
		return 1;
	}
	defer free(data);

	usz? total = barcode::total_instructions((String)data);
	if (catch err = total)
	{
		io::eprintfn("%s: %s", path, err);
		return 1;
	}

	io::printfn("Part 1: %d", total);

	usz? joined = barcode::joined_instructions((String)data);
	if (catch err = joined)
	{
		io::eprintfn("%s: %s", path, err);
		return 1;
	}
	io::printfn("Part 2: %d", joined);
	return 0;
}
