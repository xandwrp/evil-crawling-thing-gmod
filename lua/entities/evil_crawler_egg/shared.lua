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

-- The spawn-menu PHX cannonball, the same ball the snake's egg is, scaled so the ball's radius is
-- EvilCrawler.EGG_RADIUS. Its origin sits at the base of the ball, so cl_init.lua draws the shell and
-- init.lua builds the hull in that same space.
ENT.Model = "models/props_phx/cannonball.mdl"
-- The model is 44.8 across at scale 1, so this lands the ball's radius on EGG_RADIUS.
ENT.ModelScale = EvilCrawler.EGG_RADIUS / 22.4
