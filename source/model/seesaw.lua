-- The seesaw: an absolute crank paddle with a tilt.
--
-- Plain Lua -- no `playdate` global. The crank arrives as degrees-this-frame;
-- one full revolution sweeps the playfield (CrankBoom's paddle idiom).
--
-- `up` is which end is raised: -1 = left end up, 1 = right end up. The waiting
-- clown always stands on the LOWERED end; the airborne clown must land on the
-- raised end to flip the plank and launch him. Landing anywhere else on the
-- plank is a thud (no launch), and missing the plank is a splat -- that rule
-- split is the game's whole skill floor.

Seesaw = {}
Seesaw.__index = Seesaw

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function Seesaw.new()
    local self = setmetatable({}, Seesaw)
    self.x = Const.SCREEN_W / 2   -- pivot centre
    self.up = 1                   -- right end raised
    self.vel = 0                  -- px/frame, tracked for launch aim
    return self
end

-- One frame of steering, from BOTH controls at once: `degrees` of crank plus
-- a d-pad direction in -1..1. Clamped so the plank cannot leave the screen;
-- overshoot must not build a dead zone, so the position IS the accumulator
-- (there is no separate angle store to wind up).
--
-- The two inputs are summed into a SINGLE moveBy, not applied one after the
-- other, because `vel` is the launch-aim input: two calls would leave it
-- holding only the second one's contribution.
function Seesaw:steer(degrees, dpadDir)
    self:moveBy((degrees or 0) / Const.DEG_PER_PX
                + (dpadDir or 0) * Const.DPAD_SPEED)
end

-- The plank travels by its RAISED END, not its centre: it may slide a lever
-- arm past each wall, letting its far end hang off-screen.
--
-- Clamping the centre at PLANK_W/2 meant the raised end could never get
-- within 51px of a wall, so a clown in those bands could only ever thud. Now
-- the correctly-oriented end covers the full width, and the wrong
-- orientation's dead band is a fifth of what it was -- which B still clears.
function Seesaw:moveBy(px)
    -- Centre stops half an end-zone from each wall, which is exactly far
    -- enough that the outward-facing raised end's catch zone reaches x = 0.
    local lo = Const.END_W / 2
    local nx = clamp(self.x + px, lo, Const.SCREEN_W - lo)
    self.vel = nx - self.x   -- actual movement, so a plank pinned at a wall
    self.x = nx              -- contributes no phantom aim to the next launch
end

-- Centre x of the raised end / lowered end.
function Seesaw:upX()
    return self.x + self.up * (Const.PLANK_W / 2 - Const.END_W / 2)
end

function Seesaw:downX()
    return self.x - self.up * (Const.PLANK_W / 2 - Const.END_W / 2)
end

-- Where does a clown falling through plank level at `x` land?
--   "launch" -- on the raised end: flips the plank, launches the partner
--   "thud"   -- elsewhere on the plank: caught, but nobody launches
--   nil      -- off the plank entirely (the caller splats him)
function Seesaw:landing(x)
    local half = Const.PLANK_W / 2
    if x < self.x - half or x > self.x + half then return nil end
    local upx = self:upX()
    if math.abs(x - upx) <= Const.END_W / 2 then return "launch" end
    return "thud"
end

-- The launch produced by a clown landing at `x` on the raised end.
-- outerness in 0..1: how far down the end zone toward the tip he landed --
-- the lever arm. offset in -1..1: signed position within the end zone,
-- which is the fine-aim input.
function Seesaw:launch(x)
    local upx = self:upX()
    local tipward = (x - upx) * self.up          -- + toward the tip
    local outerness = clamp(
        (tipward + Const.END_W / 2) / Const.END_W, 0, 1)
    local offset = clamp((x - upx) / (Const.END_W / 2), -1, 1)

    local vy = -(Const.LAUNCH_VY_MIN
        + (Const.LAUNCH_VY_MAX - Const.LAUNCH_VY_MIN) * outerness)
    local vx = clamp(Const.SEESAW_VX_GAIN * self.vel
        + Const.AIM_GAIN * offset * Const.END_W,
        -Const.MAX_VX, Const.MAX_VX)

    self.up = -self.up          -- the plank flips
    return vx, vy, outerness
end
