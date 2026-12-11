AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")
if not Evil then return end

-- The crawler's egg. Everything an egg does is in the base egg (gmod-evil-api, entities/evil_egg).
-- This is what makes it a crawler's: a crawler hatches out of it, and broken open early, a runt
-- that soon dies of it.

function ENT:EggTime() return EvilCrawler.Setting("egg_time") end
function ENT:AtCap() return EvilCrawler.AtCap() end

-- Crawlers climb about their own eggs without knocking them down.
function ENT:IsKin(ent) return ent:GetClass() == "evil_crawler" end

----------------------------------------------------------------------------------------------------
-- Birth
-- Hatched, or broken open early, a crawler comes out knowing the nest it came from.

local PREMATURE_SIZE = 0.35      -- a crawler out of a broken egg, against one that hatched
local PREMATURE_LIFE = { 45, 90 } -- seconds a premature crawler lives

-- Home is the nest the egg was laid in, and the crawler goes back there to lay its own. An egg placed
-- by hand founds one where it lies. See Evil.Nest for how nests that work are the ones that last.
-- Premature: broken open early, it comes out small, with a quarter of its legs, and dies of it soon.
-- Small is also what makes it easy to kill, hits to go down scale with size.
local function Birth(egg, at, up, premature)
	local crawler = ents.Create("evil_crawler")
	if not IsValid(crawler) then return end
	crawler:SetPos(at)
	crawler:SetAngles(Angle(0, math.Rand(0, 360), 0))
	crawler.Master = egg.Master
	crawler.SpawnUp = up
	crawler.Home = egg.NestPos or egg:GetPos()
	if premature then
		crawler:SetBorn(math.max(0.05, EvilCrawler.Setting("size") * PREMATURE_SIZE))
		crawler:SetRunt(true)
	end
	crawler:Spawn()
	crawler:Activate()
	-- It belongs to the egg's creator, if it has one.
	local maker = egg:GetCreator()
	if IsValid(maker) then
		crawler:SetCreator(maker)
		maker:AddCleanup("npcs", crawler)
	end
	if premature then
		crawler.NextStumble = CurTime() + 1 -- it keeps falling over, see Stumble
		timer.Simple(math.Rand(PREMATURE_LIFE[1], PREMATURE_LIFE[2]), function()
			if IsValid(crawler) and crawler.State ~= "dead" then crawler:Die() end
		end)
	end
	return crawler
end

function ENT:HatchOut(at, normal)
	return Birth(self, at, normal)
end

-- Room under the cap allowing, a runt.
function ENT:BreakOut(pos, up)
	if not self:AtCap() then Birth(self, pos + up * 4, up, true) end
end
