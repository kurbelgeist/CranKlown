-- The airborne clown: ballistic flight with wall and ceiling bounces.
-- Plain Lua -- no `playdate` global.
--
-- prev_y is kept so the plank test never tunnels: the catch condition is
-- "crossed plank level this frame while over the plank", not "is at plank
-- level", which fails at high fall speeds (the CrankBoom lesson).

Clown = {}
Clown.__index = Clown

-- `scale` is the wave's time scale k. Gravity goes up by k*k while every
-- velocity handed in has already been multiplied by k, which leaves the
-- trajectory's shape and apex identical and makes the whole flight happen k
-- times faster. That is what lets later waves threaten the player without
-- putting the top row of balloons out of reach.
function Clown.new(x, y, vx, vy, scale)
    local self = setmetatable({}, Clown)
    self.x, self.y = x, y
    self.vx, self.vy = vx or 0, vy or 0
    self.scale = scale or 1
    self.prev_y = y
    return self
end

-- One physics frame. Returns a list of "bounce" sides for the renderer/sfx:
-- "left" | "right" | "ceiling".
function Clown:step()
    local bounces = {}
    self.prev_y = self.y
    self.vy = self.vy + Const.GRAVITY * self.scale * self.scale
    self.x = self.x + self.vx
    self.y = self.y + self.vy

    if self.x < Const.CLOWN_R then
        self.x = Const.CLOWN_R + (Const.CLOWN_R - self.x)
        self.vx = -self.vx * Const.WALL_LOSS
        bounces[#bounces + 1] = "left"
    elseif self.x > Const.SCREEN_W - Const.CLOWN_R then
        local over = self.x - (Const.SCREEN_W - Const.CLOWN_R)
        self.x = Const.SCREEN_W - Const.CLOWN_R - over
        self.vx = -self.vx * Const.WALL_LOSS
        bounces[#bounces + 1] = "right"
    end

    if self.y < Const.CEIL_Y and self.vy < 0 then
        self.y = Const.CEIL_Y + (Const.CEIL_Y - self.y)
        self.vy = -self.vy
        bounces[#bounces + 1] = "ceiling"
    end

    return bounces
end

-- True the frame the clown falls through plank level.
function Clown:crossedPlank()
    return self.vy > 0
        and self.prev_y <= Const.SEESAW_Y
        and self.y >= Const.SEESAW_Y
end

function Clown:hitGround()
    return self.y >= Const.GROUND_Y
end
