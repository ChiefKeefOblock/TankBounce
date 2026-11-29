-- Deterministic bouncing-bullet simulation, shared by server and clients.
-- Bullets advance in fixed time ticks, so the server (which decides hits) and every
-- client (which only draws) compute exactly the same path from the same spawn data.
local Maze = require(script.Parent.Maze)

local BulletSim = {}

BulletSim.TICK = 1 / 240
BulletSim.WALL_HALF = 0.5 -- half of Config.WallThickness

export type Bullet = {
	id: number, owner: number,
	x: number, z: number, dx: number, dz: number,
	speed: number, radius: number,
	t: number, t0: number, life: number,
	bounces: number, maxBounces: number?,
	bounceMult: number?, maxSpeed: number?,
	damage: number?, safe: boolean?, gunId: string?,
}

-- spawn data as sent over the network
function BulletSim.fromData(d): Bullet
	return {
		id = d.id, owner = d.owner,
		x = d.x, z = d.z, dx = d.dx, dz = d.dz,
		speed = d.speed, radius = d.radius,
		t = d.t0, t0 = d.t0, life = d.life,
		bounces = 0, maxBounces = d.maxBounces,
		bounceMult = d.bounceMult, maxSpeed = d.maxSpeed,
		gunId = d.gunId,
	}
end

function BulletSim.toData(b: Bullet)
	return {
		id = b.id, owner = b.owner,
		x = b.x, z = b.z, dx = b.dx, dz = b.dz,
		speed = b.speed, radius = b.radius,
		t0 = b.t0, life = b.life,
		maxBounces = b.maxBounces, bounceMult = b.bounceMult, maxSpeed = b.maxSpeed,
		gunId = b.gunId,
	}
end

local function closestPoint(px: number, pz: number, s): (number, number)
	local dx, dz = s.x2 - s.x1, s.z2 - s.z1
	local len2 = dx * dx + dz * dz
	local t = ((px - s.x1) * dx + (pz - s.z1) * dz) / len2
	if t < 0 then t = 0 elseif t > 1 then t = 1 end
	return s.x1 + dx * t, s.z1 + dz * t
end
BulletSim.closestPoint = closestPoint

-- Moves the bullet one tick. Returns "expired" if it ran out of bounces, else nil.
-- Second return value is true if it bounced this tick.
local function tick(maze, b: Bullet): (string?, boolean)
	local step = b.speed * BulletSim.TICK
	b.x += b.dx * step
	b.z += b.dz * step
	b.t += BulletSim.TICK

	local best, bd, bx, bz = nil, math.huge, 0, 0
	for _, s in Maze.query(maze, b.x, b.z) do
		local cx, cz = closestPoint(b.x, b.z, s)
		local ddx, ddz = b.x - cx, b.z - cz
		local d2 = ddx * ddx + ddz * ddz
		if d2 < bd then
			best, bd, bx, bz = s, d2, cx, cz
		end
	end

	local minD = b.radius + BulletSim.WALL_HALF
	if best and bd < minD * minD then
		local d = math.sqrt(bd)
		local nx, nz
		if d > 1e-6 then
			nx, nz = (b.x - bx) / d, (b.z - bz) / d
		else
			local sx, sz = best.x2 - best.x1, best.z2 - best.z1
			local l = math.sqrt(sx * sx + sz * sz)
			nx, nz = -sz / l, sx / l
			if nx * b.dx + nz * b.dz > 0 then nx, nz = -nx, -nz end
		end
		b.x, b.z = bx + nx * minD, bz + nz * minD
		local dot = b.dx * nx + b.dz * nz
		if dot < 0 then
			b.dx -= 2 * dot * nx
			b.dz -= 2 * dot * nz
			b.bounces += 1
			if b.maxBounces and b.bounces > b.maxBounces then
				return "expired", true
			end
			if b.bounceMult then
				b.speed = math.min(b.speed * b.bounceMult, b.maxSpeed or math.huge)
			end
			return nil, true
		end
	end
	return nil, false
end

-- Advance the bullet up to `now` (server time).
-- onTick(b) is called after every tick; return true from it to stop (e.g. it hit a tank).
-- Returns: "expired" | "stopped" | nil (still flying), and the number of bounces this call.
function BulletSim.advance(maze, b: Bullet, now: number, onTick: ((Bullet) -> boolean)?): (string?, number)
	local bounced = 0
	local endTime = b.t0 + b.life
	local target = math.min(now, endTime)
	while b.t + BulletSim.TICK <= target do
		local res, didBounce = tick(maze, b)
		if didBounce then bounced += 1 end
		if res then return res, bounced end
		if onTick and onTick(b) then return "stopped", bounced end
	end
	if now >= endTime then return "expired", bounced end
	return nil, bounced
end

return BulletSim
