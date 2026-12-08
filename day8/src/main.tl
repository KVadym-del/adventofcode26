local here = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./"
package.path = here .. "?.lua;" .. package.path

local rio = require("rio")
local password = require("password")

local path = arg[1] or "input.txt"

local text, read_err = rio.read_file(path)
if not text then
	io.stderr:write(("failed to read '%s': %s\n"):format(path, read_err))
	os.exit(1)
end

local params, parse_err = password.parse(text)
if not params then
	io.stderr:write(("%s: %s\n"):format(path, parse_err))
	os.exit(1)
end

print(("Part 1: %s"):format(password.generate(params)))

local PART_TWO_OFFSET = 100000000000000

local shifted = {
	seed = params.seed,
	start = params.start + PART_TWO_OFFSET,
	length = params.length,
}
if shifted.start + shifted.length - 1 >= 2 ^ 53 then
	io.stderr:write("part 2 password ends past 2^53\n")
	os.exit(1)
end
print(("Part 2: %s"):format(password.generate(shifted)))
