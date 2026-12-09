local record mainboard
	record Board
		width: integer
		height: integer
		tiles: {string}
	end

	record Repair
		board: Board
		tiles: {string}
	end
end

local UNKNOWN, OPEN, CLOSED = 0, 1, 2

local UP, RIGHT, DOWN, LEFT = 1, 2, 3, 4
local DROW: {integer} = { -1, 0, 1, 0 }
local DCOL: {integer} = { 0, 1, 0, -1 }

local OPEN_SIDES: {string:{boolean}} = {
	["|"] = { true, false, true, false },
	["-"] = { false, true, false, true },
	["F"] = { false, true, true, false },
	["7"] = { false, false, true, true },
	["L"] = { true, true, false, false },
	["J"] = { true, false, false, true },
}

local PRINT_TIME: {string:integer} = {
	["|"] = 2,
	["-"] = 3,
	["F"] = 5,
	["7"] = 7,
	["L"] = 11,
	["J"] = 13,
}

local SHAPE_BY_SIDES: {string:string} = {}
for shape, sides in pairs(OPEN_SIDES) do
	local key: {string} = {}
	for dir = UP, LEFT do
		key[dir] = sides[dir] and "1" or "0"
	end
	SHAPE_BY_SIDES[table.concat(key)] = shape
end

local function where(board: mainboard.Board, t: integer): string
	return ("row %d, column %d"):format(math.floor((t - 1) / board.width) + 1, (t - 1) % board.width + 1)
end

function mainboard.parse(text: string): mainboard.Board, string
	local tiles: {string} = {}
	local width: integer = nil
	local height = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		line = line:gsub("\r$", "")
		if line ~= "" then
			if height > 0 and #line ~= width then
				return nil, ("row %d has %d tiles, expected %d"):format(height + 1, #line, width)
			end
			local bad = line:find("[^#.|%-F7LJ]")
			if bad then
				return nil, ("unexpected tile '%s' at row %d, column %d"):format(line:sub(bad, bad), height + 1, bad)
			end
			width = #line
			height = height + 1
			for col = 1, #line do
				tiles[#tiles + 1] = line:sub(col, col)
			end
		end
	end
	if height == 0 then
		return nil, "board is empty"
	end
	return { width = width, height = height, tiles = tiles }
end

local record Solver
	board: mainboard.Board
	loop: boolean
	traces: integer
	sides: {integer}
	edge_a: {integer}
	edge_b: {integer}
	state: {integer}
	open: integer
	partner: {integer}
	trail: {integer}
	queue: {integer}
	queued: {boolean}
	err: string
end

local function new_solver(board: mainboard.Board, loop: boolean): Solver
	local width, height = board.width, board.height
	local s: Solver = {
		board = board,
		loop = loop,
		traces = 0,
		sides = {},
		edge_a = {},
		edge_b = {},
		state = {},
		open = 0,
		partner = {},
		trail = {},
		queue = {},
		queued = {},
	}
	local function is_trace(row: integer, col: integer): boolean
		return row >= 0 and row < height and col >= 0 and col < width
			and board.tiles[row * width + col + 1] ~= "#"
	end
	for row = 0, height - 1 do
		for col = 0, width - 1 do
			local t = row * width + col + 1
			s.partner[t] = t
			s.queued[t] = false
			s.state[2 * t - 1] = UNKNOWN
			s.state[2 * t] = UNKNOWN
			if is_trace(row, col) then
				s.traces = s.traces + 1
			end
			for dir = UP, LEFT do
				local nrow, ncol = row + DROW[dir], col + DCOL[dir]
				local id = 0
				if is_trace(row, col) and is_trace(nrow, ncol) then
					local n = nrow * width + ncol + 1
					if dir == RIGHT then
						id = 2 * t - 1
					elseif dir == DOWN then
						id = 2 * t
					elseif dir == LEFT then
						id = 2 * n - 1
					else
						id = 2 * n
					end
					if dir == RIGHT or dir == DOWN then
						s.edge_a[id], s.edge_b[id] = t, n
					end
				end
				s.sides[4 * (t - 1) + dir] = id
			end
		end
	end
	return s
end

local function enqueue(s: Solver, t: integer)
	if not s.queued[t] then
		s.queued[t] = true
		s.queue[#s.queue + 1] = t
	end
end

local function set_partner(s: Solver, t: integer, p: integer)
	local trail = s.trail
	trail[#trail + 1] = s.partner[t]
	trail[#trail + 1] = -t
	s.partner[t] = p
end

local function set_edge(s: Solver, e: integer, value: integer, at: integer): boolean
	local current = s.state[e]
	if current == value then
		return true
	elseif current ~= UNKNOWN then
		s.err = "conflicting connections at " .. where(s.board, at)
		return false
	end

	local a, b = s.edge_a[e], s.edge_b[e]
	s.state[e] = value
	s.trail[#s.trail + 1] = e
	enqueue(s, a)
	enqueue(s, b)
	if value == CLOSED then
		return true
	end

	s.open = s.open + 1
	if not s.loop then
		return true
	end

	local pa, pb = s.partner[a], s.partner[b]
	if pa == b then
		if s.open == s.traces then
			return true
		end
		s.err = "traces close a loop early at " .. where(s.board, a)
		return false
	end
	set_partner(s, pa, pb)
	set_partner(s, pb, pa)

	if s.open + 1 < s.traces then
		for dir = UP, LEFT do
			local id = s.sides[4 * (pa - 1) + dir]
			if id ~= 0 and s.state[id] == UNKNOWN and (s.edge_a[id] == pb or s.edge_b[id] == pb) then
				return set_edge(s, id, CLOSED, pa)
			end
		end
	end
	return true
end

local function undo(s: Solver, mark: integer)
	local trail = s.trail
	local n = #trail
	while n > mark do
		local v = trail[n]
		if v > 0 then
			if s.state[v] == OPEN then
				s.open = s.open - 1
			end
			s.state[v] = UNKNOWN
			trail[n] = nil
			n = n - 1
		else
			s.partner[-v] = trail[n - 1]
			trail[n] = nil
			trail[n - 1] = nil
			n = n - 2
		end
	end
end

local function count_sides(s: Solver, t: integer): integer, integer
	local open, closed = 0, 0
	local base = 4 * (t - 1)
	for dir = UP, LEFT do
		local id = s.sides[base + dir]
		local value = id == 0 and CLOSED or s.state[id]
		if value == OPEN then
			open = open + 1
		elseif value == CLOSED then
			closed = closed + 1
		end
	end
	return open, closed
end

local function propagate(s: Solver): boolean
	local queue = s.queue
	local head = 1
	local ok = true
	while ok and head <= #queue do
		local t = queue[head]
		head = head + 1
		s.queued[t] = false

		local open, closed = count_sides(s, t)
		if open > 2 or closed > 2 then
			s.err = "trace at " .. where(s.board, t) .. " cannot connect in exactly two directions"
			ok = false
		elseif open + closed < 4 and (open == 2 or closed == 2) then
			local fill = open == 2 and CLOSED or OPEN
			local base = 4 * (t - 1)
			for dir = UP, LEFT do
				local id = s.sides[base + dir]
				if ok and id ~= 0 and s.state[id] == UNKNOWN then
					ok = set_edge(s, id, fill, t)
				end
			end
		end
	end
	for i = 1, #queue do
		s.queued[queue[i]] = false
		queue[i] = nil
	end
	return ok
end

local function seed(s: Solver): boolean
	local board = s.board
	for t, tile in ipairs(board.tiles) do
		local shape = OPEN_SIDES[tile]
		if tile ~= "#" then
			enqueue(s, t)
		end
		if shape then
			for dir = UP, LEFT do
				local id = s.sides[4 * (t - 1) + dir]
				if id == 0 then
					if shape[dir] then
						s.err = "trace at " .. where(board, t) .. " connects to nothing"
						return false
					end
				elseif not set_edge(s, id, shape[dir] and OPEN or CLOSED, t) then
					return false
				end
			end
		end
	end
	return propagate(s)
end

local function choose_edge(s: Solver): integer
	local best, best_choices = 0, 5
	local fallback = 0
	for t, tile in ipairs(s.board.tiles) do
		if tile ~= "#" then
			local open, closed = count_sides(s, t)
			local choices = 4 - open - closed
			if choices > 0 then
				local base = 4 * (t - 1)
				for dir = UP, LEFT do
					local id = s.sides[base + dir]
					if id ~= 0 and s.state[id] == UNKNOWN then
						if fallback == 0 then
							fallback = id
						end
						if open == 1 and choices < best_choices then
							best, best_choices = id, choices
						end
						break
					end
				end
				if best_choices == 2 then
					return best
				end
			end
		end
	end
	return best ~= 0 and best or fallback
end

local function search(s: Solver): boolean
	if s.open == s.traces then
		return true
	end
	local e = choose_edge(s)
	if e == 0 then
		return false
	end
	for _, value in ipairs({ OPEN, CLOSED }) do
		local mark = #s.trail
		if set_edge(s, e, value, s.edge_a[e]) and propagate(s) and search(s) then
			return true
		end
		undo(s, mark)
	end
	return false
end

local function result(s: Solver): mainboard.Repair
	local tiles: {string} = {}
	for t, tile in ipairs(s.board.tiles) do
		if tile == "." then
			local key: {string} = {}
			local known = true
			for dir = UP, LEFT do
				local id = s.sides[4 * (t - 1) + dir]
				local value = id == 0 and CLOSED or s.state[id]
				known = known and value ~= UNKNOWN
				key[dir] = value == OPEN and "1" or "0"
			end
			tile = known and SHAPE_BY_SIDES[table.concat(key)] or "."
		end
		tiles[t] = tile
	end
	return { board = s.board, tiles = tiles }
end

function mainboard.repair(board: mainboard.Board): mainboard.Repair, string
	local s = new_solver(board, false)
	if not seed(s) then
		return nil, s.err
	end
	return result(s)
end

function mainboard.complete(board: mainboard.Board): mainboard.Repair, string
	local s = new_solver(board, true)
	if s.traces < 4 then
		return nil, "too few traces to form a loop"
	end
	if not seed(s) then
		return nil, s.err
	end
	if not search(s) then
		return nil, "traces cannot form a single closed loop"
	end
	return result(s)
end

function mainboard.print_time(repair: mainboard.Repair): integer
	local width = repair.board.width
	local total = 0
	for t, tile in ipairs(repair.tiles) do
		local cost = PRINT_TIME[tile]
		if cost then
			local row, col = math.floor((t - 1) / width), (t - 1) % width
			total = total + cost * (1 + row + 1000 * col)
		end
	end
	return total
end

function mainboard.render(repair: mainboard.Repair): string
	local width = repair.board.width
	local rows: {string} = {}
	for row = 0, repair.board.height - 1 do
		rows[row + 1] = table.concat(repair.tiles, "", row * width + 1, (row + 1) * width)
	end
	return table.concat(rows, "\n")
end

return mainboard
