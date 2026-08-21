-- Balloon rows: three horizontal conveyors of balloon slots, wrapping at the
-- screen edges. Plain Lua -- no `playdate` global (house rule; see the design notes).
--
-- Each row is a ring of Const.SLOTS booleans plus a scroll offset in pixels.
-- A slot's screen x is derived, never stored, so scrolling is one number per
-- row and popping is index arithmetic.

Rows = {}
Rows.__index = Rows

function Rows.new()
    local self = setmetatable({}, Rows)
    self.speed = { 0.8, 0.6, 0.4 }   -- overwritten per wave
    self:refillAll()
    return self
end

function Rows:refillAll()
    self.slots = {}
    self.offset = {}
    for r = 1, Const.ROWS do
        self.slots[r] = {}
        for i = 1, Const.SLOTS do self.slots[r][i] = true end
        self.offset[r] = 0
    end
end

function Rows:refillRow(r)
    for i = 1, Const.SLOTS do self.slots[r][i] = true end
end

function Rows:update()
    for r = 1, Const.ROWS do
        local span = Const.SLOTS * Const.SLOT_PITCH
        self.offset[r] = (self.offset[r]
            + self.speed[r] * Const.ROW_DIR[r]) % span
    end
end

-- Screen x of a slot's balloon centre.
function Rows:slotX(r, i)
    local span = Const.SLOTS * Const.SLOT_PITCH
    return ((i - 1) * Const.SLOT_PITCH + self.offset[r]) % span
end

function Rows:count(r)
    local n = 0
    for i = 1, Const.SLOTS do
        if self.slots[r][i] then n = n + 1 end
    end
    return n
end

function Rows:allClear()
    for r = 1, Const.ROWS do
        if self:count(r) > 0 then return false end
    end
    return true
end

-- Pop every balloon overlapping the clown at (x, y). Returns a list of
-- {row, i, x} pops -- usually one, but a clown can graze two neighbours.
-- Overlap is circle-vs-circle with the row's fixed y.
function Rows:popAt(x, y)
    local pops = {}
    local rr = Const.BALLOON_R + Const.CLOWN_R
    for r = 1, Const.ROWS do
        local dy = y - Const.ROW_Y[r]
        if dy * dy <= rr * rr then
            for i = 1, Const.SLOTS do
                if self.slots[r][i] then
                    local bx = self:slotX(r, i)
                    local dx = x - bx
                    -- wrap-aware horizontal distance
                    local span = Const.SLOTS * Const.SLOT_PITCH
                    if dx > span / 2 then dx = dx - span end
                    if dx < -span / 2 then dx = dx + span end
                    if dx * dx + dy * dy <= rr * rr then
                        self.slots[r][i] = false
                        pops[#pops + 1] = { row = r, i = i, x = bx }
                    end
                end
            end
        end
    end
    return pops
end
