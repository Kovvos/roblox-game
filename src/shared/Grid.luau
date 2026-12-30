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

-- Each zone has one 3x3 lair in a corner. This is its middle cell.
local LAIR = { 3, 9, 14, 18, 21 }
local CORNER = { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 }, { 1, 1 } }

function Grid.lairCell(zone: number): (number, number)
	local n, side = LAIR[zone], CORNER[zone]
	return if side[1] > 0 then T.Count - 1 - n else n, if side[2] > 0 then T.Count - 1 - n else n
end

function Grid.isNest(col: number, row: number): boolean
	for zone = 1, #LAIR do
		local c, r = Grid.lairCell(zone)
		if math.abs(col - c) <= 1 and math.abs(row - r) <= 1 then
			return true
		end
	end
	return false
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

function Grid.lairCenter(zone: number): Vector3
	return Grid.top(Grid.lairCell(zone))
end

return Grid
