-- Damped springs for the viewmodel and camera, plus Evostrike-style viewmodel recoil.
-- Replaces FPS-Framework's SpringModule. Written for this game, not copied.
--
-- Spring: x'' = -stiffness * x - damping * x'. impulse() adds velocity. Stepped in small fixed
-- substeps so it stays stable at low frame rates.
--
-- ViewRecoil (Evostrike's idea): each shot kicks the gun back, up and to the side, and during a
-- spray the kicks grow a little with every bullet up to a cap, then reset on the next burst.
local ViewSpring = {}
ViewSpring.__index = ViewSpring

local SUBSTEP = 1 / 240

function ViewSpring.new(stiffness, damping)
	return setmetatable({ k = stiffness, c = damping, x = Vector3.zero, v = Vector3.zero, left = 0 }, ViewSpring)
end

function ViewSpring:impulse(v)
	if v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z then
		return
	end
	self.v += v
end

function ViewSpring:update(dt)
	self.left += math.min(dt, 0.1)
	while self.left >= SUBSTEP do
		self.left -= SUBSTEP
		local a = -self.x * self.k - self.v * self.c
		self.v += a * SUBSTEP
		self.x += self.v * SUBSTEP
	end
	return self.x
end

function ViewSpring:reset()
	self.x, self.v = Vector3.zero, Vector3.zero
end

local ViewRecoil = {}
ViewRecoil.__index = ViewRecoil
ViewSpring.Recoil = ViewRecoil

-- feel: WeaponData.Feel (viewKickGrowth, viewKickMax)
function ViewRecoil.new(feel)
	local self = setmetatable({}, ViewRecoil)
	self.feel = feel
	-- x pitch (deg), y yaw (deg), z push back (studs)
	self.spring = ViewSpring.new(432, 30)
	return self
end

-- bullet: shot number in the burst. side: -1..1 random side direction for this shot.
function ViewRecoil:fire(stats, bullet, side)
	local grow = math.min(1 + (bullet - 1) * self.feel.viewKickGrowth, self.feel.viewKickMax)
	local up = stats.recoilUp * 60 * grow
	local yaw = side * stats.recoilSide * 36 * grow
	local back = math.min(stats.recoilUp, 4) * 5.4 * math.min(grow, 1.3)
	self.spring:impulse(Vector3.new(up, yaw, back))
end

function ViewRecoil:update(dt)
	return self.spring:update(dt)
end

return ViewSpring
