-- Deterministic procedural maze made of line segments on the XZ plane.
-- Server and clients call generate() with the same seed and get identical walls,
-- so only the seed has to be sent over the network.
--
-- Algorithm: recursive backtracker (every cell reachable), then extra walls are
-- knocked out to create loops, then edges are merged into long segments.
local Maze = {}

export type Segment = { x1: number, z1: number, x2: number, z2: number }

function Maze.generate(seed: number, cols: number, rows: number, cell: number, extra: number, margin: number?)
	local rnd = Random.new(seed)
	local ox, oz = -cols * cell / 2, -rows * cell / 2

	-- h[r][c]: wall on the -Z ("top") edge of cell (r,c); r = rows+1 is the bottom border
	-- v[r][c]: wall on the -X ("left") edge of cell (r,c); c = cols+1 is the right border
	local h, v, visited = {}, {}, {}
	for r = 1, rows + 1 do
		h[r] = {}
		for c = 1, cols do h[r][c] = true end
	end
	for r = 1, rows do
		v[r] = {}
		visited[r] = {}
		for c = 1, cols + 1 do v[r][c] = true end
	end

	local sr, sc = rnd:NextInteger(1, rows), rnd:NextInteger(1, cols)
	visited[sr][sc] = true
	local stack = { { sr, sc } }
	while #stack > 0 do
		local cur = stack[#stack]
		local r, c = cur[1], cur[2]
		local n = {}
		if r > 1 and not visited[r - 1][c] then table.insert(n, { r - 1, c, 1 }) end
		if r < rows and not visited[r + 1][c] then table.insert(n, { r + 1, c, 2 }) end
		if c > 1 and not visited[r][c - 1] then table.insert(n, { r, c - 1, 3 }) end
		if c < cols and not visited[r][c + 1] then table.insert(n, { r, c + 1, 4 }) end
		if #n == 0 then
			table.remove(stack)
		else
			local pick = n[rnd:NextInteger(1, #n)]
			local dir = pick[3]
			if dir == 1 then h[r][c] = false
			elseif dir == 2 then h[r + 1][c] = false
			elseif dir == 3 then v[r][c] = false
			else v[r][c + 1] = false end
			visited[pick[1]][pick[2]] = true
			table.insert(stack, { pick[1], pick[2] })
		end
	end

	-- knock out extra interior walls for loops
	for r = 2, rows do
		for c = 1, cols do
			if h[r][c] and rnd:NextNumber() < extra then h[r][c] = false end
		end
	end
	for r = 1, rows do
		for c = 2, cols do
			if v[r][c] and rnd:NextNumber() < extra then v[r][c] = false end
		end
	end

	-- merge runs of edges into segments
	local segs: { Segment } = {}
	for r = 1, rows + 1 do
		local c = 1
		while c <= cols do
			if h[r][c] then
				local s = c
				while c <= cols and h[r][c] do c += 1 end
				local z = oz + (r - 1) * cell
				table.insert(segs, { x1 = ox + (s - 1) * cell, z1 = z, x2 = ox + (c - 1) * cell, z2 = z })
			else
				c += 1
			end
		end
	end
	for c = 1, cols + 1 do
		local r = 1
		while r <= rows do
			if v[r][c] then
				local s = r
				while r <= rows and v[r][c] do r += 1 end
				local x = ox + (c - 1) * cell
				table.insert(segs, { x1 = x, z1 = oz + (s - 1) * cell, x2 = x, z2 = oz + (r - 1) * cell })
			else
				r += 1
			end
		end
	end

	-- spatial buckets: each cell lists the segments within `margin` of it,
	-- so bullet collision only checks a handful of walls
	local m = margin or 2
	local buckets = {}
	for r = 1, rows do
		buckets[r] = {}
		for c = 1, cols do buckets[r][c] = {} end
	end
	for _, s in segs do
		local c0 = math.clamp(math.floor((math.min(s.x1, s.x2) - m - ox) / cell) + 1, 1, cols)
		local c1 = math.clamp(math.floor((math.max(s.x1, s.x2) + m - ox) / cell) + 1, 1, cols)
		local r0 = math.clamp(math.floor((math.min(s.z1, s.z2) - m - oz) / cell) + 1, 1, rows)
		local r1 = math.clamp(math.floor((math.max(s.z1, s.z2) + m - oz) / cell) + 1, 1, rows)
		for r = r0, r1 do
			for c = c0, c1 do table.insert(buckets[r][c], s) end
		end
	end

	return {
		segs = segs, h = h, v = v, buckets = buckets,
		cols = cols, rows = rows, cell = cell, ox = ox, oz = oz,
	}
end

function Maze.query(m, x: number, z: number): { Segment }
	local c = math.clamp(math.floor((x - m.ox) / m.cell) + 1, 1, m.cols)
	local r = math.clamp(math.floor((z - m.oz) / m.cell) + 1, 1, m.rows)
	return m.buckets[r][c]
end

function Maze.cellCenter(m, r: number, c: number): (number, number)
	return m.ox + (c - 0.5) * m.cell, m.oz + (r - 0.5) * m.cell
end

-- Unit directions (dx, dz) you can face from a cell without staring into a wall
function Maze.openDirections(m, r: number, c: number)
	local d = {}
	if not m.h[r][c] then table.insert(d, { 0, -1 }) end
	if not m.h[r + 1][c] then table.insert(d, { 0, 1 }) end
	if not m.v[r][c] then table.insert(d, { -1, 0 }) end
	if not m.v[r][c + 1] then table.insert(d, { 1, 0 }) end
	return d
end

return Maze
