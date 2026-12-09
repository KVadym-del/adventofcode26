local here = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./"
package.path = here .. "?.lua;" .. package.path

local rio = require("rio")
local mainboard = require("mainboard")

local path = arg[1] or "input.txt"

local text, read_err = rio.read_file(path)
if not text then
	io.stderr:write(("failed to read '%s': %s\n"):format(path, read_err))
	os.exit(1)
end

local board, parse_err = mainboard.parse(text)
if not board then
	io.stderr:write(("%s: %s\n"):format(path, parse_err))
	os.exit(1)
end

local repair, repair_err = mainboard.repair(board)
if not repair then
	io.stderr:write(("%s: %s\n"):format(path, repair_err))
	os.exit(1)
end

print(("Part 1: %d"):format(mainboard.print_time(repair)))

local complete, complete_err = mainboard.complete(board)
if not complete then
	io.stderr:write(("%s: %s\n"):format(path, complete_err))
	os.exit(1)
end

print(("Part 2: %d"):format(mainboard.print_time(complete)))
