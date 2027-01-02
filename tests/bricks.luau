-- Animals are bricks welded to one brick per joint. The test bench has no welds, so this works out where each one is.
return {
	meshless = function(rig, id)
		return rig.require(rig.shared.ModelLibrary).animal(id)
	end,
	spot = function(part)
		local weld = part:FindFirstChildOfClass("Weld")
		return if weld then weld.Part0.CFrame * weld.C0 else part.CFrame
	end,
}
