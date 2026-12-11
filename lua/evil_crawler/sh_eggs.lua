-- What the crawler that lays an egg (entities/evil_crawler/sv_eggs.lua) and the egg itself
-- (entities/evil_crawler_egg) both need to know. Loaded from autorun, so it is there before either.
EvilCrawler = EvilCrawler or {}

----------------------------------------------------------------------------------------------------
-- The egg's size
-- The egg's radius, confirmed in game: GetModelRadius gives 18.04.
-- It's a constant because the nest needs it to pick a spot, before there's an egg to ask.
-- The model's origin is the centre of the ball, so an egg's position is a whole radius off what it rests on.
EvilCrawler.EGG_RADIUS = 18

----------------------------------------------------------------------------------------------------
-- Population
-- What the cap is checked against, before laying and before hatching.

-- Living crawlers, not counting corpses.
function EvilCrawler.Population()
	local n = 0
	for _, c in ipairs(ents.FindByClass("evil_crawler")) do
		if c.State ~= "dead" then n = n + 1 end
	end
	return n
end

-- Whether the population cap is reached or over. Always false at cap 0.
function EvilCrawler.AtCap()
	local cap = EvilCrawler.Setting("crawler_cap")
	return cap > 0 and EvilCrawler.Population() >= cap
end

-- Eggs in play: laid by a crawler or placed from the spawn menu, not yet hatched or broken.
-- Only this class, so eggs built on it, like glee's weird egg, don't count, and crawlers can lay
-- while one waits on the cap. They're rare enough that it doesn't matter.
function EvilCrawler.EggCount()
	local n = 0
	for _, egg in ipairs(ents.FindByClass("evil_crawler_egg")) do
		if not egg.Broken and not egg.Hatched then n = n + 1 end
	end
	return n
end

-- Whether the cap is already spoken for once the eggs still waiting count against it. AtCap alone only
-- delays a hatch, so without this, eggs kept being laid while every one of them sat there waiting.
-- Every ready crawler asks this each thought, so the answer is kept for a second. Laying an egg calls
-- EggsChanged, so the next one asking sees it at once.
local FULL_KEEP = 1
local fullUntil, full = 0, false
function EvilCrawler.EggsFull()
	local now = CurTime()
	if now < fullUntil then return full end
	local cap = EvilCrawler.Setting("crawler_cap")
	full = cap > 0 and EvilCrawler.Population() + EvilCrawler.EggCount() >= cap
	fullUntil = now + FULL_KEEP
	return full
end

function EvilCrawler.EggsChanged()
	fullUntil = 0
end
