include("shared.lua")

-- The egg's shell: the game's own cannon bump map over a white base tinted to the egg's colour, so
-- nothing from the game is redistributed. It is a model material (VertexLitGeneric), so map light and
-- flashlights land on it on their own. Built at load, the same way the snake's egg builds its own.
--
-- The model's origin is the centre of the ball, so the render bounds are symmetric about it, matching
-- the physics hull built in the same model space in init.lua.
local RADIUS = EvilCrawler.EGG_RADIUS
local TINT = Vector(0.392, 0.102, 0.133) -- Color(100, 26, 34), the egg's own red

local Shell = CreateMaterial("evil_crawler_egg_shell_tinted", "VertexLitGeneric", {
	["$basetexture"] = "vgui/white",
	["$bumpmap"] = "phoenix_storms/cannon_bump",
	["$model"] = 1,
	["$halflambert"] = 1,
})

Shell:SetVector("$color2", TINT)

function ENT:Initialize()
	self:SetRenderBounds(
		Vector(-RADIUS * 1.1, -RADIUS * 1.1, -RADIUS * 1.1),
		Vector(RADIUS * 1.1, RADIUS * 1.1, RADIUS * 1.1)
	)
end

function ENT:Draw()
	render.MaterialOverride(Shell)
	self:DrawModel()
	render.MaterialOverride()
end
