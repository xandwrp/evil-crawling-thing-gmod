-- Laying. A crawler that has finished eating a body gets the urge to lay one egg. Laying uses the meal
-- up, so it has to finish another body before it can lay again.
--
-- Where it lays, and how its young come back to lay there too, is the nest library in the evil base
-- (gmod-evil-api, evil_api/sv_nest.lua). What's here is the crawler's own: when it is too busy to go
-- laying, and how it walks to a nest. EggCheck runs from Think, EggSeek from Ponder.

local NEST_PACE = 0.8 -- how hard it walks at a nest, against the 0.09 wander

local WALKING = { roam = true, search = true, track = true, listen = true, scavenge = true }

-- Why a crawler with the urge can't go laying right now, or nil when it can. Only while it is walking
-- about: not hunting, feeding, fleeing, raging or being driven.
local function Busy(crawler)
	if crawler:GetAct() ~= EvilCrawler.ACT_NONE then return "mid-action" end
	if crawler:Piloted() then return "piloted" end
	if not WALKING[crawler.State] then return "in " .. tostring(crawler.State) end
	if EvilCrawler.EggsFull() then return "at the cap" end
end

Evil.Nest.Install(ENT, {
	radius = EvilCrawler.EGG_RADIUS,
	egg = "evil_crawler_egg",
	debug = "evil_crawler_debug_eggs",
	Enabled = function() return EvilCrawler.Setting("eggs") > 0 end,
	-- The body sits a whole BodyHeight off the surface it walks on.
	Pose = function(crawler) return crawler:GetPos(), crawler.BodyUp, crawler.BodyHeight end,
	Busy = Busy,
	Walk = function(crawler, pos)
		crawler.Still = false
		crawler.Pace = NEST_PACE
		crawler.Goal = pos
	end,
	Laid = function(crawler, egg)
		egg.Master = crawler.Master
		EvilCrawler.EggsChanged()
	end,
})
