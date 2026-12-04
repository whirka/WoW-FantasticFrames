-- Loads addon files the way the game does: each gets (addon name, shared ns).
local helper = {}

function helper.load(file, ns)
	ns = ns or {}
	local chunk = assert(loadfile(file))
	chunk("FantasticFrames", ns)
	return ns
end

function helper.logic()
	return helper.load("Logic.lua").Logic
end

return helper
