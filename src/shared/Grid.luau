--!strict
-- Maths for the square dig pit. A tile index is row * Count + col, starting at 0.
local Config = require(script.Parent.Config)

local T = Config.Tile
local HALF = T.Count / 2
local RINGS = { 24, 17, 12, 8, 4, 0 } -- half-width of each zone, in tiles

local Grid = {}

function Grid.half(zone: number): number
	return RINGS[zone] * T.Size
end

function Grid.surface(zone: number): number
	return -T.Drop * (zone - 1)
end

function Grid.index(col: number, row: number): number
	return row * T.Count + col
end

function Grid.cell(index: number): (number, number)
	return index % T.Count, index // T.Count
end

function Grid.valid(index: number): boolean
	return index >= 0 and index < T.Count * T.Count and index % 1 == 0
end

function Grid.zoneOfCell(col: number, row: number): number
	local d = math.max(math.abs(col - HALF + 0.5), math.abs(row - HALF + 0.5))
	for zone = 5, 1, -1 do
		if d < RINGS[zone] then
			return zone
		end
	end
	return 0
end

-- 0 when outside the pit.
function Grid.zoneAt(position: Vector3): number
	local d = math.max(math.abs(position.X), math.abs(position.Z)) / T.Size
	for zone = 5, 1, -1 do
		if d < RINGS[zone] then
			return zone
		end
	end
	return 0
end

function Grid.cellAt(position: Vector3): (number, number)
	return math.floor(position.X / T.Size + HALF), math.floor(position.Z / T.Size + HALF)
end

-- The four 3x3 nest platforms sit in the corners of zone 2.
function Grid.isNest(col: number, row: number): boolean
	local c, r = math.min(col, T.Count - 1 - col), math.min(row, T.Count - 1 - row)
	return c >= 8 and c <= 10 and r >= 8 and r <= 10
end

function Grid.isPath(col: number, row: number): boolean
	return math.abs(col - HALF + 0.5) < 1 or math.abs(row - HALF + 0.5) < 1
end

function Grid.diggable(col: number, row: number): boolean
	if col < 0 or row < 0 or col >= T.Count or row >= T.Count then
		return false
	end
	return not Grid.isPath(col, row) and not Grid.isNest(col, row)
end

-- Centre of the tile at its untouched surface.
function Grid.top(col: number, row: number): Vector3
	return Vector3.new((col - HALF + 0.5) * T.Size, Grid.surface(Grid.zoneOfCell(col, row)), (row - HALF + 0.5) * T.Size)
end

function Grid.nestCenter(corner: number): Vector3
	local off = (HALF - 9.5) * T.Size
	local sx = if corner == 1 or corner == 4 then 1 else -1
	local sz = if corner <= 2 then 1 else -1
	return Vector3.new(sx * off, Grid.surface(2), sz * off)
end

return Grid
