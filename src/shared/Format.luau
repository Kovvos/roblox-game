--!strict
-- The one number formatter: 1,850 then 12.4K then 3.1M.
local SUFFIX = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }
local Format = {}

function Format.number(value: number): string
	local n = math.floor(value)
	if n < 10000 then
		local s = tostring(n)
		return if #s > 3 then `{string.sub(s, 1, -4)},{string.sub(s, -3)}` else s
	end
	local tier = math.min(#SUFFIX, math.floor(math.log10(n) / 3 + 1e-9))
	local scaled = n / 1000 ^ tier
	local text = if scaled >= 100 then string.format("%d", math.floor(scaled)) else string.format("%.1f", math.floor(scaled * 10) / 10)
	return string.gsub(text, "%.0$", "") .. SUFFIX[tier]
end

function Format.cash(value: number): string
	if value > 0 and value < 100 and value % 1 ~= 0 then
		return string.format("$%.1f", value)
	end
	return "$" .. Format.number(value)
end

function Format.time(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

return Format
