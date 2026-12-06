EvilCrawler = EvilCrawler or {}
local Flesh = {}
EvilCrawler.Flesh = Flesh
Flesh.Verts = 0 -- every vertex ever sent, for cl_profile.lua

Flesh.Material = CreateMaterial("evil_crawler_flesh", "UnlitGeneric", {
	["$basetexture"] = "vgui/white",
	["$vertexcolor"] = 1,
	["$nocull"] = 1,
})

local skin = Material("evil_crawler/flesh.png", "noclamp smooth mips")
if not skin:IsError() then Flesh.Material:SetTexture("$basetexture", skin:GetTexture("$basetexture")) end

local AXES = { Vector(1, 0, 0), Vector(-1, 0, 0), Vector(0, 1, 0), Vector(0, -1, 0), Vector(0, 0, 1), Vector(0, 0, -1) }
local cube = { 0, 0, 0, 0, 0, 0 }

function Flesh.SampleLight(pos, glow)
	for i, axis in ipairs(AXES) do
		local c = render.ComputeLighting(pos, axis) + render.ComputeDynamicLighting(pos, axis)
		cube[i] = Lerp(glow or 0, (c.x + c.y + c.z) / 3, 1)
	end
end

local function Bright(nx, ny, nz)
	local l = nx * nx * (nx > 0 and cube[1] or cube[2])
		+ ny * ny * (ny > 0 and cube[3] or cube[4])
		+ nz * nz * (nz > 0 and cube[5] or cube[6])
	return math.min(1.6, 0.08 + math.sqrt(l) * 1.3)
end

local scratch = Vector()
local vx, vy, vz, vr, vg, vb = {}, {}, {}, {}, {}, {}

-- colours are clamped when the ring is built, each vertex goes out several times
local function Vert(i, u, v)
	scratch:SetUnpacked(vx[i], vy[i], vz[i])
	mesh.Position(scratch)
	mesh.TexCoord(0, u, v)
	mesh.Color(vr[i], vg[i], vb[i], 255)
	mesh.AdvanceVertex()
end

local trig = {}
local function Trig(sides)
	local t = trig[sides]
	if not t then
		t = { c = {}, s = {} }
		for k = 0, sides do
			local a = k / sides * math.pi * 2
			t.c[k], t.s[k] = math.cos(a), math.sin(a)
		end
		trig[sides] = t
	end
	return t
end

-- one coordinate of a Catmull-Rom spline, numbers in so it makes no garbage
local function Spline(a0, a1, a2, a3, t, t2, t3)
	return (a1 * 2 + (a2 - a0) * t + (a0 * 2 - a1 * 5 + a2 * 4 - a3) * t2 + (a1 * 3 - a0 - a2 * 3 + a3) * t3) * 0.5
end

-- writes the point t along the spline through p1 and p2 into out, and returns out
function Flesh.CatmullRomInto(out, p0, p1, p2, p3, t)
	local t2 = t * t
	local t3 = t2 * t
	local x0, y0, z0 = p0:Unpack()
	local x1, y1, z1 = p1:Unpack()
	local x2, y2, z2 = p2:Unpack()
	local x3, y3, z3 = p3:Unpack()
	out:SetUnpacked(
		Spline(x0, x1, x2, x3, t, t2, t3),
		Spline(y0, y1, y2, y3, t, t2, t3),
		Spline(z0, z1, z2, z3, t, t2, t3)
	)
	return out
end

local px, py, pz, pf = {}, {}, {}, {}

-- Quads send each vertex 4 times, a strip about twice, but splits each quad along the other diagonal.
-- So strips are for tubes too small on screen for that shading shift to show
local function EmitQuads(count, sides)
	mesh.Begin(MATERIAL_QUADS, (count - 1) * sides)
	for j = 1, count - 1 do
		local v0, v1 = pf[j] * 4, pf[j + 1] * 4
		for k = 0, sides - 1 do
			local k2 = (k + 1) % sides
			local u0, u1 = k / sides, (k + 1) / sides
			Vert((j - 1) * sides + k + 1, u0, v0)
			Vert((j - 1) * sides + k2 + 1, u1, v0)
			Vert(j * sides + k2 + 1, u1, v1)
			Vert(j * sides + k + 1, u0, v1)
		end
	end
	mesh.End()
	return (count - 1) * sides * 4
end

-- One strip for the whole tube, each band runs round the opposite way to the last.
-- Where bands meet, the repeated vertex makes two zero-area triangles, so no extra vertices are needed
local function EmitStrip(count, sides)
	local verts = (count - 1) * (sides + 1) * 2
	mesh.Begin(MATERIAL_TRIANGLE_STRIP, verts - 2)
	for j = 1, count - 1 do
		local v0, v1 = pf[j] * 4, pf[j + 1] * 4
		local first, last, step = 0, sides, 1
		if j % 2 == 0 then first, last, step = sides, 0, -1 end
		for k = first, last, step do
			local ring = k % sides + 1 -- the last k is the first again, with u at 1
			local u = k / sides
			Vert((j - 1) * sides + ring, u, v0)
			Vert(j * sides + ring, u, v1)
		end
	end
	mesh.End()
	return verts
end

-- strip: true to send it as a triangle strip, see EmitStrip
function Flesh.Tube(pts, sides, sub, radiusAt, colorAt, data, strip)
	local n = #pts
	if n < 2 then return end

	local count = 0
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, n)]
		local x0, y0, z0 = p0:Unpack()
		local x1, y1, z1 = p1:Unpack()
		local x2, y2, z2 = p2:Unpack()
		local x3, y3, z3 = p3:Unpack()
		for s = 0, sub - 1 do
			local t = s / sub
			local t2 = t * t
			local t3 = t2 * t
			count = count + 1
			px[count] = Spline(x0, x1, x2, x3, t, t2, t3)
			py[count] = Spline(y0, y1, y2, y3, t, t2, t3)
			pz[count] = Spline(z0, z1, z2, z3, t, t2, t3)
			pf[count] = (i - 1 + t) / (n - 1)
		end
	end
	count = count + 1
	px[count], py[count], pz[count] = pts[n]:Unpack()
	pf[count] = 1

	local tr = Trig(sides)
	local nx, ny, nz
	for j = 1, count do
		local a, b = math.max(j - 1, 1), math.min(j + 1, count)
		local tx, ty, tz = px[b] - px[a], py[b] - py[a], pz[b] - pz[a]
		local tl = math.sqrt(tx * tx + ty * ty + tz * tz)
		if tl < 1e-6 then tx, ty, tz, tl = 0, 0, 1, 1 end
		tx, ty, tz = tx / tl, ty / tl, tz / tl

		if not nx then
			if math.abs(tz) < 0.9 then nx, ny, nz = 0, 0, 1 else nx, ny, nz = 1, 0, 0 end
		end
		local d = nx * tx + ny * ty + nz * tz
		nx, ny, nz = nx - tx * d, ny - ty * d, nz - tz * d
		local nl = math.sqrt(nx * nx + ny * ny + nz * nz)
		if nl < 1e-6 then
			if math.abs(tz) < 0.9 then nx, ny, nz = -ty, tx, 0 else nx, ny, nz = 0, -tz, ty end
			nl = math.sqrt(nx * nx + ny * ny + nz * nz)
		end
		nx, ny, nz = nx / nl, ny / nl, nz / nl
		local bx, by, bz = ty * nz - tz * ny, tz * nx - tx * nz, tx * ny - ty * nx

		local f = pf[j]
		local r = radiusAt(f, data)
		local cr, cg, cb = colorAt(f, data)
		for k = 0, sides - 1 do
			local c, s = tr.c[k], tr.s[k]
			local dx, dy, dz = nx * c + bx * s, ny * c + by * s, nz * c + bz * s
			local i = (j - 1) * sides + k + 1
			vx[i], vy[i], vz[i] = px[j] + dx * r, py[j] + dy * r, pz[j] + dz * r
			local l = Bright(dx, dy, dz)
			vr[i], vg[i], vb[i] = math.min(255, cr * l), math.min(255, cg * l), math.min(255, cb * l)
		end
	end

	Flesh.Verts = Flesh.Verts + (strip and EmitStrip(count, sides) or EmitQuads(count, sides))
end
