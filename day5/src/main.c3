module day5;

import std::io;
import rio;
import microwave;

fn int main(String[] args)
{
	String path = args.len > 1 ? args[1] : "input.txt";

	rio::File? file = rio::read_file(path);
	if (catch file)
	{
		io::eprintfn("failed to read '%s': %s", path, rio::last_error_message());
		return 1;
	}
	defer file.free();

	String? part1 = microwave::reachable_sum(mem, file.text());
	if (catch err = part1)
	{
		io::eprintfn("%s: %s", path, err);
		return 1;
	}
	defer free(part1);
	io::printfn("Part 1: %s", part1);

	String part2 = microwave::reachable_sum(mem, file.text(), microwave::UNLIMITED, 4)!!;
	defer free(part2);
	io::printfn("Part 2: %s", part2);
	return 0;
}
