include("shared.lua")

-- The egg's shell: a plain white base tinted to the egg's own red, so nothing from the game is
-- redistributed. No bump map: the only stock one to hand is the cannonball's own, whose embossed
-- ridges show up as scars on a smooth sphere. Being a model material (VertexLitGeneric), map light
-- and flashlights land on it on their own. Built at load, the way the snake's egg builds its own.
local TINT = Vector(0.392, 0.102, 0.133) -- Color(100, 26, 34), the egg's own red

local Shell = CreateMaterial("evil_crawler_egg_shell_tinted", "VertexLitGeneric", {
	["$basetexture"] = "vgui/white",
	["$model"] = 1,
	["$halflambert"] = 1,
})

-- The tint goes on when the egg first draws, not at load: a material that has not been built yet
-- drops it and the shell stays plain white.
local tinted
local function Tint()
	if tinted then return end
	tinted = true
	Shell:SetVector("$color2", TINT)
end

function ENT:Draw()
	Tint()
	render.MaterialOverride(Shell)
	self:DrawModel()
	render.MaterialOverride()
end
