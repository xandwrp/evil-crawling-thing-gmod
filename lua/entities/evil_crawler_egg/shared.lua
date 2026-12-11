ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Evil Crawler Egg"
ENT.Category = "Syhgma's Evil Entities"
ENT.Spawnable = Evil ~= nil
ENT.RenderGroup = RENDERGROUP_OPAQUE
-- Keeps the egg out of duplicator dupes and saves. The duplicator skips any entity that sets this,
-- so a save or a dupe that includes an egg is refused rather than restoring one;
-- setting ent.NoDuplicate on the instance does nothing at all.
ENT.DoNotDuplicate = true

-- The hunter sphere at its own size, so nothing has to scale it. Its radius is EvilCrawler.EGG_RADIUS,
-- and it ships its own collision model, so init.lua just asks the engine for one.
ENT.Model = "models/hunter/misc/sphere075x075.mdl"
