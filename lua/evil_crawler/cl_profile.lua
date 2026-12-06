-- Times the crawler's drawing, without the profiler overhead FProfiler adds to every call.
--   evil_crawler_profile 1   starts counting
--   evil_crawler_profile 0   prints a report and stops
-- Per frame figures only count frames where a crawler was drawn.
EvilCrawler = EvilCrawler or {}
local Profile = { on = false }
EvilCrawler.Profile = Profile

local stats, order, frames, lastFrame

local function Reset()
	stats, order, frames, lastFrame = {}, {}, 0, nil
end
Reset()

-- seconds spent on name, and how much work that was, counted in unitName
function Profile.Add(name, seconds, units, unitName)
	local s = stats[name]
	if not s then
		s = { total = 0, calls = 0, worst = 0, units = 0, unitName = unitName or "" }
		stats[name] = s
		order[#order + 1] = name
	end
	s.total = s.total + seconds
	s.calls = s.calls + 1
	if seconds > s.worst then s.worst = seconds end
	s.units = s.units + (units or 0)

	local frame = FrameNumber()
	if frame ~= lastFrame then
		lastFrame = frame
		frames = frames + 1
	end
end

local function Report()
	if frames == 0 then
		print("evil_crawler_profile: no crawlers were drawn")
		return
	end
	print(("evil_crawler_profile: %d frames, map %s, %d crawlers, jit %s, %d fps"):format(
		frames, game.GetMap(), #ents.FindByClass("evil_crawler"), jit.status() and "on" or "off", math.Round(1 / RealFrameTime())))
	print(("%-16s %9s %9s %9s %9s %12s %9s"):format("", "ms/frame", "calls/fr", "us/call", "worst ms", "units/frame", "us/unit"))
	for _, name in ipairs(order) do
		local s = stats[name]
		local unitsPerFrame = s.units / frames
		print(("%-16s %9.3f %9.1f %9.1f %9.3f %12s %9s"):format(
			name,
			s.total / frames * 1000,
			s.calls / frames,
			s.total / s.calls * 1e6,
			s.worst * 1000,
			s.units > 0 and ("%.0f %s"):format(unitsPerFrame, s.unitName) or "",
			s.units > 0 and ("%.2f"):format(s.total / s.units * 1e6) or ""
		))
	end
end

cvars.AddChangeCallback("evil_crawler_profile", function(_, _, new)
	local on = tobool(new)
	if on == Profile.on then return end
	if on then Reset() else Report() end
	Profile.on = on
end, "evil_crawler_profile")

CreateClientConVar("evil_crawler_profile", "0", false, false, "1 times the crawler's drawing, 0 prints what it found")
