-- The crawler's egg, on the evil base egg (gmod-evil-api, entities/evil_egg), which does everything an
-- egg does. init.lua here is what makes it a crawler's.
ENT.Type = "anim"
ENT.Base = "evil_egg"
ENT.PrintName = "Evil Crawler Egg"
ENT.Category = "Syhgma's Evil Entities"
ENT.Spawnable = Evil ~= nil

-- The hunter sphere at its own size. Its radius is EvilCrawler.EGG_RADIUS, in evil_crawler/sh_eggs.lua,
-- where the crawler laying it reads it too.
ENT.Model = "models/hunter/misc/sphere075x075.mdl"
ENT.EggRest = EvilCrawler and EvilCrawler.EGG_RADIUS or 18
ENT.Blood = BLOOD_COLOR_YELLOW

-- Red flesh: the game's flesh texture for veins under the tint, and its normal map for the wet relief.
ENT.ShellTint = Vector(0.392, 0.102, 0.133) -- Color(100, 26, 34), the egg's own red
ENT.ShellBump = "models/flesh_nrm"
ENT.ShellDetail = "models/flesh"
