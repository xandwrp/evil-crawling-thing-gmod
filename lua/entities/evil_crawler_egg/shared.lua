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

-- Already the right size, with its own collision model. Its radius is EvilCrawler.EGG_RADIUS, in
-- evil_crawler/sh_eggs.lua, where the crawler laying it can read it too.
ENT.Model = "models/hunter/misc/sphere075x075.mdl"
ENT.Material = "evil_crawler/egg_shell"
