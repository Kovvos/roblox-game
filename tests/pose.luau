-- Reads the live pose of an animal, joint by joint, so previews can show it mid-act.
return function(rig, model)
	local ModelLibrary = rig.require(rig.shared.ModelLibrary)
	local still, tags = ModelLibrary.build(model:GetAttribute("Look"), { scale = model:GetAttribute("Scale") }), {}
	local rest = {}
	for _, part in still:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(rest, part)
		end
	end
	local i = 0
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			i += 1
			local tag = ModelLibrary.split(part.Name)
			if not tags[tag] then
				tags[tag] = { (part.CFrame * rest[i].CFrame:Inverse()):GetComponents() }
			end
		end
	end
	return tags
end
