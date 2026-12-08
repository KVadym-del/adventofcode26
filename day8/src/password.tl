local record password
	record Params
		seed: string
		start: integer
		length: integer
	end
end

local MAX_EXACT = 2 ^ 53

local function triangle(k: integer): integer
	return k * (k + 1) // 2
end

local function covering_step(q: integer): integer
	local k = math.ceil((math.sqrt(8 * q + 1) - 1) / 2)
	while triangle(k) < q do
		k = k + 1
	end
	while k > 1 and triangle(k - 1) >= q do
		k = k - 1
	end
	return k
end

function password.letter_at(seed: string, p: integer): string
	local n = #seed
	while p > n do
		local q = p - n
		local k = covering_step(q)
		p = 2 * k - (q - triangle(k - 1))
	end
	return seed:sub(p, p)
end

function password.generate(params: password.Params): string
	local letters: {string} = {}
	for i = 0, params.length - 1 do
		letters[i + 1] = password.letter_at(params.seed, params.start + i)
	end
	return table.concat(letters)
end

local function field(text: string, label: string): string
	return text:match("%f[%w]" .. label .. ":[ \t]*([^\r\n]*)")
end

local function positive(text: string, label: string): integer, string
	local raw = field(text, label)
	if not raw then
		return nil, "missing '" .. label .. ":' line"
	end
	raw = raw:match("^(.-)%s*$")
	if not raw:match("^%d+$") then
		return nil, label .. " must be a whole number, got '" .. raw .. "'"
	end
	local value = math.floor(tonumber(raw))
	if value < 1 or value >= MAX_EXACT then
		return nil, label .. " must be between 1 and 2^53, got " .. raw
	end
	return value
end

function password.parse(text: string): password.Params, string
	local seed = field(text, "Seed")
	if not seed then
		return nil, "missing 'Seed:' line"
	end
	seed = seed:match("^(.-)%s*$")
	if not seed:match("^%a+$") then
		return nil, "seed must be letters only, got '" .. seed .. "'"
	end
	if #seed < 2 then
		return nil, "seed must be at least 2 letters"
	end

	local start, err = positive(text, "Password start")
	if not start then
		return nil, err
	end
	local length: integer
	length, err = positive(text, "Password length")
	if not length then
		return nil, err
	end
	if start + length - 1 >= MAX_EXACT then
		return nil, "password ends past 2^53"
	end

	return { seed = seed, start = start, length = length }
end

return password
