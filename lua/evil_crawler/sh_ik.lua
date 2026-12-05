EvilCrawler = EvilCrawler or {}

local function Pull(xs, ys, zs, i, anchor, length)
	local x, y, z = xs[anchor], ys[anchor], zs[anchor]
	local dx, dy, dz = xs[i] - x, ys[i] - y, zs[i] - z
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	local k = dist > 0 and length / dist or 0
	xs[i], ys[i], zs[i] = x + dx * k, y + dy * k, z + dz * k
end

-- Bends a chain of points so each link is its length, reaching from its first point towards its last.
-- xs, ys and zs are the points' coordinates, solved in place.
function EvilCrawler.SolveChain(xs, ys, zs, lengths, iterations)
	local n = #lengths + 1
	local rootX, rootY, rootZ = xs[1], ys[1], zs[1]
	local targetX, targetY, targetZ = xs[n], ys[n], zs[n]
	for _ = 1, iterations do
		xs[n], ys[n], zs[n] = targetX, targetY, targetZ
		for i = n - 1, 1, -1 do Pull(xs, ys, zs, i, i + 1, lengths[i]) end
		xs[1], ys[1], zs[1] = rootX, rootY, rootZ
		for i = 2, n do Pull(xs, ys, zs, i, i - 1, lengths[i - 1]) end
	end
end
