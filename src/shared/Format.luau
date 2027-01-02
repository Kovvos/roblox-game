--!strict
-- The one number formatter: 1,850 then 12.4K then 3.1M.
local SUFFIX = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qd" }
local Format = {}

function Format.number(value: number): string
	local n = math.floor(math.clamp(value, -9999, 9.99e47))
	if n < 10000 then
		local s = tostring(n)
		return if #s > 3 then `{string.sub(s, 1, -4)},{string.sub(s, -3)}` else s
	end
	local tier = math.min(#SUFFIX, math.floor(math.log10(n) / 3 + 1e-9))
	local scaled = n / 1000 ^ tier
	local text = if scaled >= 100 then string.format("%.0f", math.floor(math.min(scaled, 999))) else string.format("%.1f", math.floor(scaled * 10) / 10)
	return (string.gsub(text, "%.0$", "")) .. SUFFIX[tier]
end

function Format.commas(value: number): string
	local text = string.format("%.0f", math.floor(value))
	repeat
		local n
		text, n = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until n == 0
	return text
end

function Format.cash(value: number): string
	return "$" .. Format.number(value)
end

function Format.time(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

-- For long waits: "3d 6h", then the same as short.
function Format.days(seconds: number): string
	return if seconds >= 86400 then `{seconds // 86400}d {seconds % 86400 // 3600}h` else Format.short(seconds)
end

-- For small labels: "24h", "59m" or "0:42".
function Format.short(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return if s >= 3600 then `{s // 3600}h {s % 3600 // 60}m` elseif s >= 600 then `{s // 60}m` else string.format("%d:%02d", s // 60, s % 60)
end

function Format.percent(p: number): string
	local v = p * 100
	return if v >= 10 then string.format("%.1f%%", v) elseif v >= 0.1 then string.format("%.2f%%", v) elseif v >= 0.0001 then string.format("%.4f%%", v) else string.format("%.7f%%", v)
end

return Format
