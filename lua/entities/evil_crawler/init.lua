AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
AddCSLuaFile("evil_crawler/sh_ik.lua")
AddCSLuaFile("evil_crawler/sh_morph.lua")
AddCSLuaFile("evil_crawler/sh_struggle.lua")
AddCSLuaFile("evil_crawler/cl_struggle.lua")
AddCSLuaFile("evil_crawler/cl_flesh.lua")
AddCSLuaFile("evil_crawler/cl_remains.lua")
AddCSLuaFile("evil_crawler/cl_stomach.lua")
AddCSLuaFile("evil_crawler/cl_profile.lua")
include("shared.lua")
if not Evil then return end

CreateConVar("evil_crawler_debug_eggs", "0", 0, "Reports every egg-laying check with its numbers and thresholds, and draws the spots it tried. Set it in the server console; the world drawings need developer 1 on the client")

include("sv_brain.lua")
include("sv_attack.lua")
include("sv_eggs.lua")

local cv_probes = CreateConVar("evil_crawler_debug_probes", "0", 0, "Draw surface probes (needs developer 1)")

-- Think and everything it calls each tick read fields off myTbl and call engine methods off entMeta,
-- self.X goes through the entity's slow __index every time
local entMeta = FindMetaTable("Entity")

local GRAVITY = EvilCrawler.GRAVITY
local STICK_RATE = 8
local HOLD_RATE = 10
local GRIP = 0.05
local REGRIP = 0.2
local PROBE_REACH = 2.2
local RUSH_SPEED = 250
local CROUCH = { 300, 1000, 0.35 }
local SWINGS = { prop_door_rotating = true, func_door_rotating = true }
local LEVELS = { 1, 0.5, 0.25 }
local AHEAD = 1.5
local ROOM_PAD = 40
local ROOM_MIN = 10
local SQUEEZED = 0.35
local DUCK_RATE, RISE_RATE = 12, 4
local FACING = -0.5
local GAP_GRIP = 0.1
local GAP_HOLD = 2
local WATER = bit.bor(CONTENTS_WATER, CONTENTS_SLIME)
local SWIM_PACE = 0.6
local SWIM_PUSH = 9
local SWIM_DRAG = 1.6
local SWIM_TURN = 5
local SURFACE = 8
local SINK = Vector(0, 0, -20)
local SINK_GRAVITY = 0.15

local DOWN, RING = { Vector(0, 0, -1) }, {}
for i = 0, 7 do
	local a = i / 8 * math.pi * 2
	local h = Vector(math.cos(a), math.sin(a), 0)
	DOWN[#DOWN + 1] = (h * 0.7 - Vector(0, 0, 1)):GetNormalized()
	DOWN[#DOWN + 1] = (h * 1.6 - Vector(0, 0, 1)):GetNormalized()
	RING[#RING + 1] = h
end
local WRAP_DEPTHS = { 1.15, 1.6 }
local PROBE_COLOR = Color(0, 200, 255)

local function Rotate(v, axis, angle)
	local c, s = math.cos(angle), math.sin(angle)
	return v * c + axis:Cross(v) * s + axis * (axis:Dot(v) * (1 - c))
end

local function Turn(up, facing, n, t)
	local axis = up:Cross(n)
	local s, c = axis:Length(), up:Dot(n)
	if s < 1e-4 then
		if c > 0 then return up, facing end
		axis = facing
	else
		axis = axis / s
	end
	local angle = math.atan2(s, c) * t
	return Rotate(up, axis, angle):GetNormalized(), Rotate(facing, axis, angle):GetNormalized()
end

function ENT:SpawnFunction(ply, tr, class)
	if not tr.Hit then return end

	local ent = ents.Create(class)
	ent:SetPos(tr.HitPos + tr.HitNormal * self.BodyHeight * EvilCrawler.Setting("size"))
	ent:SetAngles(Angle(0, ply:EyeAngles().y + 180, 0))
	ent.Master = ply
	ent.SpawnUp = tr.HitNormal
	ent:Spawn()
	ent:Activate()
	return ent
end

function ENT:Initialize()
	self:SetModel("models/props_junk/PopCan01a.mdl")
	self:SetMoveType(MOVETYPE_NOCLIP)
	self:SetSolid(SOLID_BBOX)
	self:SetCollisionGroup(COLLISION_GROUP_WEAPON)

	if self:GetSeed() == 0 then self:SetSeed(math.random(1, 2 ^ 30)) end
	if self:GetBorn() <= 0 then self:SetBorn(EvilCrawler.Setting("size")) end
	local morph = EvilCrawler.Grow(self:GetSeed(), self:LegShare())
	self.BaseHeight = morph.height
	self:Resize()
	self:SetSaveValue("m_takedamage", 2)
	Evil.Stomach(self)

	local up = self.SpawnUp or Vector(0, 0, 1)
	local facing = self:GetForward()
	facing = facing - up * facing:Dot(up)
	if facing:LengthSqr() < 1e-4 then facing = up:Angle():Up() end

	self.BodyUp = up
	self.Facing = facing:GetNormalized()
	self.Vel = Vector()
	self.Falling = false
	self.Room = self.BodyHeight
	self:Expose()
end

function ENT:Resize()
	local myTbl = entMeta.GetTable(self)
	local size = myTbl.Size(self)
	if size == myTbl.Scale then return end
	myTbl.Scale = size
	myTbl.BodyHeight = myTbl.BaseHeight * size
	-- Has to fit inside the bullet sphere, see EvilCrawlerShot in sv_brain.
	entMeta.SetCollisionBounds(self, Vector(-12, -12, -12) * size, Vector(12, 12, 12) * size)
end

-- Premature crawlers, out of a broken egg on a couple of legs, keep falling over. Losing grip drops it
-- under gravity like a stun does, the tilt lands it on its side, and Crawl stands it back up.
local STUMBLE_GAP = { 1.5, 5 }     -- seconds between falls
local STUMBLE_DOWN = { 0.4, 0.9 }  -- seconds it lies there before it grips again
local STUMBLE_TILT = { 1.0, 1.4 }  -- radians it tips onto its side
local STUMBLE_SHOVE = 120          -- speed it tips over with
local STUMBLE_RETRY = 0.3          -- seconds before trying again, when it was mid leap or strike
-- Running, it trips onto its face as well, tumbling and skidding on.
-- Without this the sideways tip is lost in its momentum and it looks like it never fell.
local STUMBLE_RUN = 400            -- speed at which a trip is at its worst
local STUMBLE_PITCH = { 0.8, 1.6 } -- radians it pitches nose first, at full run
local STUMBLE_HOP = 150            -- speed it's flung up with, at full run
local STUMBLE_SOUNDS = { "physics/flesh/flesh_impact_hard1.wav", "physics/flesh/flesh_impact_hard4.wav" }

function ENT:Stumble(now)
	if self.Off or self.Falling or self:GetAct() ~= EvilCrawler.ACT_NONE then
		self.NextStumble = now + STUMBLE_RETRY
		return
	end
	self.NextStumble = now + math.Rand(STUMBLE_GAP[1], STUMBLE_GAP[2])
	local up, fwd = self.BodyUp, self.Facing
	local left = up:Cross(fwd)
	local run = math.min(1, self.Vel:Length() / STUMBLE_RUN)
	local side = math.random(2) == 1 and 1 or -1
	self.LetGoUntil = now + math.Rand(STUMBLE_DOWN[1], STUMBLE_DOWN[2]) * (1 + run)
	local tipped = Rotate(up, fwd, side * math.Rand(STUMBLE_TILT[1], STUMBLE_TILT[2]))
	self.BodyUp = Rotate(tipped, left, run * math.Rand(STUMBLE_PITCH[1], STUMBLE_PITCH[2]))
	self.Vel = self.Vel + left * (side * STUMBLE_SHOVE) + up * (run * STUMBLE_HOP)
	self:EmitSound(STUMBLE_SOUNDS[math.random(#STUMBLE_SOUNDS)], 55, math.random(140, 170))
end

function ENT:Think()
	local myTbl = entMeta.GetTable(self)
	local now = CurTime()
	myTbl.Off = myTbl.Switched(self)
	myTbl.Resize(self)
	if myTbl.NextStumble and now >= myTbl.NextStumble then myTbl.Stumble(self, now) end
	myTbl.Crawl(self, FrameTime())
	myTbl.UpdateAct(self, now)
	myTbl.EggCheck(self, now)
	entMeta.NextThink(self, now)
	return true
end

function ENT:SenseSurface(pos, fwd, left, up, move)
	local myTbl = entMeta.GetTable(self)
	local h = myTbl.BodyHeight
	local trace, gap = myTbl.Trace, myTbl.Gap
	local reach = h * PROBE_REACH
	local normal, point, grip = Vector(), Vector(), 0

	local function probe(from, dir, len, weight)
		local tr = trace(self, from, from + dir * len)
		if not tr.Hit or tr.StartSolid or tr.HitSky or tr.HitNoDraw then return false end
		local hit = tr.Entity
		if IsValid(hit) and SWINGS[entMeta.GetClass(hit)] then return false end
		if cv_probes:GetBool() then debugoverlay.Line(from, tr.HitPos, 0.05, PROBE_COLOR, true) end
		local near = 1 - math.min(1, tr.HitPos:Distance(pos) / reach)
		local w = weight * near * near
		if gap and tr.HitNormal:Dot(gap) < FACING then w = w * GAP_GRIP end
		normal:Add(tr.HitNormal * w)
		point:Add(tr.HitPos * w)
		grip = grip + w
		return true
	end

	local function world(v)
		return fwd * v.x + left * v.y + up * v.z
	end

	local downHits = 0
	for _, d in ipairs(DOWN) do
		if probe(pos, world(d), reach, 1) then downHits = downHits + 1 end
	end

	for _, d in ipairs(RING) do
		local dir = world(d)
		probe(pos, dir, h * 1.5, math.max(0.25, dir:Dot(move)))
	end

	if downHits < #DOWN * 0.6 then
		for _, depth in ipairs(WRAP_DEPTHS) do
			local below = pos - up * (h * depth)
			for _, d in ipairs(RING) do
				local dir = world(d)
				probe(below + dir * (h * 1.3), -dir, h * 1.3, math.max(0.3, dir:Dot(move)))
			end
		end
	end

	if grip <= 0 then return nil, nil, 0 end
	return normal:GetNormalized(), point / grip, grip
end

function ENT:Headroom(pos, up, height, dir)
	local myTbl = entMeta.GetTable(self)
	local h = myTbl.BodyHeight
	local trace = myTbl.Trace
	local floor = pos - up * height
	local squeeze = EvilCrawler.Setting("squeeze") > 0
	local room, ceiling = math.huge, h + ROOM_PAD
	if squeeze then
		local tr = trace(self, floor + up, floor + up * ceiling)
		if tr.Hit and not tr.StartSolid then
			ceiling = (tr.HitPos - floor):Dot(up)
			room = math.max(ceiling * 0.5, ceiling - ROOM_PAD)
		end
	end
	if not dir then return room end

	for i, k in ipairs(LEVELS) do
		if i > 1 and not squeeze then break end
		local from = floor + up * (h * k)
		if h * k < ceiling then
			local tr = trace(self, from, from + dir * (h * AHEAD))
			if i == 1 and IsValid(tr.Entity) then myTbl.Bash(self, tr.Entity, tr.HitPos) end
			if not tr.Hit then return i > 1 and math.min(room, h * k) or room, dir end
		end
	end
	return room
end

function ENT:Wet(at)
	return bit.band(util.PointContents(at), WATER) ~= 0
end

function ENT:SafeMove(from, to)
	local myTbl = entMeta.GetTable(self)
	local tr = myTbl.Trace(self, from, to)
	if not tr.Hit then return to end
	if IsValid(tr.Entity) then myTbl.Bash(self, tr.Entity, tr.HitPos) end
	if tr.StartSolid then return from end
	local vel = myTbl.Vel
	myTbl.Vel = vel - tr.HitNormal * math.min(0, vel:Dot(tr.HitNormal))
	return tr.HitPos + tr.HitNormal
end

function ENT:Crawl(dt)
	local myTbl = entMeta.GetTable(self)
	local h = myTbl.BodyHeight
	local pos = entMeta.GetPos(self)
	local up, fwd = myTbl.BodyUp, myTbl.Facing
	local move = myTbl.Vel:LengthSqr() > 100 and myTbl.Vel:GetNormalized() or fwd
	local normal, anchor, grip = myTbl.SenseSurface(self, pos, fwd, up:Cross(fwd), up, move)

	local now = CurTime()
	local loose = grip < (myTbl.Falling and REGRIP or GRIP)
	local held = now < (myTbl.LetGoUntil or 0)
	myTbl.Falling = loose or held
	local wet = myTbl.Wet(self, pos)

	local target, topSpeed, accel
	if not myTbl.Falling or wet and not held then target, topSpeed, accel = myTbl.Steer(self) end
	if not held and now < (myTbl.LetGoUntil or 0) then
		held = true
		myTbl.Falling = true
	end
	local swimming = myTbl.GetSwimming(self)
	local swim = wet and not held and (loose or not target and swimming
		or target and myTbl.Wet(self, target) and (swimming or (target - pos):Dot(up) > h * 0.5)) or false
	myTbl.SetSwimming(self, swim)

	local speed = myTbl.Vel:Length()
	local rush = math.max(1, speed / RUSH_SPEED)
	local crouch = math.Clamp((speed - CROUCH[1]) / (CROUCH[2] - CROUCH[1]), 0, 1) * CROUCH[3]

	if swim then
		myTbl.Falling, myTbl.Gap = false, nil
		local _, u = EvilCrawler.Stroke(myTbl.GetSeed(self), now)
		local push = target and u < EvilCrawler.STROKE_PUSH
		local want = SINK
		if target then
			local to = target - pos
			want = push and to:GetNormalized() * topSpeed * SWIM_PACE * math.Clamp((to:Length() - 24) / (h * 1.5), 0, 1) or vector_origin
		end
		myTbl.Vel = LerpVector(1 - math.exp(-dt * (push and SWIM_PUSH or SWIM_DRAG)), myTbl.Vel, want)
		local step = pos + myTbl.Vel * dt
		if myTbl.Vel.z > 0 and not myTbl.Wet(self, step + vector_up * SURFACE) then
			myTbl.Vel.z = 0
			step = pos + myTbl.Vel * dt
		end
		pos = myTbl.SafeMove(self, pos, step)

		if myTbl.Vel:LengthSqr() > 400 then
			fwd = LerpVector(1 - math.exp(-dt * SWIM_TURN), fwd, myTbl.Vel:GetNormalized()):GetNormalized()
		end
		up = up - fwd * up:Dot(fwd)
		if up:LengthSqr() < 1e-4 then up = fwd:Angle():Up() end
		up:Normalize()
	elseif not myTbl.Falling then
		up, fwd = Turn(up, fwd, normal, 1 - math.exp(-dt * STICK_RATE * rush))

		local wish = Vector()
		if target then
			local to = target - pos
			local flat = to - up * to:Dot(up)
			local along = flat:Length()
			if myTbl.Puppeting and along < to:Length() * 0.3 then flat, along = fwd, h * 3 end
			wish = flat:GetNormalized() * topSpeed * math.Clamp((along - 24) / (h * 1.5), 0, 1)
		end

		local height = (pos - anchor):Dot(normal)
		local dir = wish:LengthSqr() > 1 and wish:GetNormalized() or nil
		local room, gap = myTbl.Headroom(self, pos, normal, height, dir)
		if dir then
			myTbl.Gap, myTbl.GapAt = gap, now
		elseif now - (myTbl.GapAt or 0) > GAP_HOLD then
			myTbl.Gap = nil
		end
		room = math.Clamp(room, ROOM_MIN, h)
		myTbl.Room = Lerp(1 - math.exp(-dt * (room < myTbl.Room and DUCK_RATE or RISE_RATE)), myTbl.Room, room)
		local squeeze = math.Round(1 - myTbl.Room / h, 2)
		if squeeze ~= myTbl.GetSqueeze(self) then myTbl.SetSqueeze(self, squeeze) end
		wish = wish * math.max(SQUEEZED, math.min(1, myTbl.Room / myTbl.BaseHeight))

		myTbl.Vel = LerpVector(1 - math.exp(-dt * accel), myTbl.Vel, wish)
		myTbl.Vel = myTbl.Vel - up * myTbl.Vel:Dot(up)

		local err = math.min(h * (1 - crouch), myTbl.Room) - height
		pos = myTbl.SafeMove(self, pos, pos + myTbl.Vel * dt + normal * (err * (1 - math.exp(-dt * HOLD_RATE * rush))))
	else
		myTbl.Gap = nil
		up, fwd = Turn(up, fwd, vector_up, 1 - math.exp(-dt * 3))
		myTbl.Vel = myTbl.Vel - vector_up * (GRAVITY * (wet and SINK_GRAVITY or 1) * dt)
		if wet then myTbl.Vel = myTbl.Vel * math.exp(-dt * SWIM_DRAG) end
		local want = pos + myTbl.Vel * dt
		pos = myTbl.SafeMove(self, pos, want)
		if pos ~= want then myTbl.Vel = myTbl.Vel * math.exp(-dt * 6) end
	end

	if not myTbl.Falling and not swim and myTbl.Vel:LengthSqr() > 100 then
		fwd = LerpVector(1 - math.exp(-dt * 6 * rush), fwd, myTbl.Vel:GetNormalized())
	end
	fwd = fwd - up * fwd:Dot(up)
	if fwd:LengthSqr() < 1e-4 then fwd = up:Angle():Up() end
	fwd:Normalize()

	myTbl.BodyUp = up
	myTbl.Facing = fwd
	entMeta.SetPos(self, pos)
	entMeta.SetAngles(self, fwd:AngleEx(up))
end
