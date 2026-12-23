-- CranKlown controller. Deliberately free of the `playdate` global (CrankStax
-- pattern): `Game:tick(input)` takes a plain input table and returns a list of
-- events, so the whole rules engine runs under stock `lua` with no stub.
--
-- input  = { crank = <degrees this frame>, docked = <bool>,
--            left/right = <held>, a = <pressed>, b = <pressed> }
-- events = { {kind = "pop", row = r, score = n}, {kind = "splat"}, ... }
--
-- The loop (Exidy Circus, 1977): one clown airborne, one waiting on the
-- lowered end of the seesaw. Catch the faller on the RAISED end and the plank
-- flips, launching the partner -- lever arm sets height, plank velocity plus
-- landing offset set aim. Landing on the flat of the plank is a weak rebound
-- with no launch; missing the plank is a splat. Rows refill instantly (arcade
-- rule), so play is continuous and difficulty escalates instead of resetting.
-- B flips the plank mid-air -- Circus Atari's one great addition.

Game = {}
Game.__index = Game

Game.STATE_TITLE   = "title"
Game.STATE_PLAYING = "playing"
Game.STATE_OVER    = "over"

function Game.new(rng)
    local self = setmetatable({}, Game)
    self.rng = rng or math.random
    self.state = Game.STATE_TITLE
    self.best = 0
    self:_reset()
    return self
end

function Game:_reset()
    self.seesaw = Seesaw.new()
    self.rows = Rows.new()
    self.clown = nil                -- the airborne clown, nil while serving
    self.score = 0
    self.lives = Const.LIVES
    self.waveIndex = 1
    self.rowClears = 0
    self.popped = 0         -- balloons burst this run; read by the results plate
    self.timeScale = 1      -- overwritten by _loadWave below
    self.serveSide = 1              -- 1 = the platform on the right
    self.events = {}
    self:_loadWave()
end

function Game:_emit(kind, data)
    local e = data or {}
    e.kind = kind
    self.events[#self.events + 1] = e
end

function Game:_loadWave()
    local wave = Waves[math.min(self.waveIndex, #Waves)]
    for r = 1, Const.ROWS do
        self.rows.speed[r] = wave.speed[r]
    end
    -- Applied to the NEXT clown, not the one already in the air: changing
    -- gravity mid-flight would drop him short of a catch he had already
    -- lined up.
    self.timeScale = wave.scale

    -- Past the authored table the speed keeps creeping up. Without this the
    -- difficulty plateaus at the last wave while the counter keeps climbing,
    -- so a player who never misses is never beaten and the number on the HUD
    -- stops meaning anything -- a bot ran to wave 178 that way.
    if self.waveIndex > #Waves then
        local over = self.waveIndex - #Waves
        self.timeScale = math.min(wave.scale * (1 + Const.OVERTIME_STEP) ^ over,
                                  Const.MAX_TIME_SCALE)
    end
end

--------------------------------------------------------------------------
-- Frame

function Game:tick(input)
    self.events = {}

    if self.state == Game.STATE_TITLE then
        if input.a then
            self:_reset()
            self.state = Game.STATE_PLAYING
            self:_emit("start")
        end
    elseif self.state == Game.STATE_PLAYING then
        self:_tickPlaying(input)
    elseif self.state == Game.STATE_OVER then
        -- Both buttons are in use while playing: ignore them for a moment, or
        -- the results flash past. Then A plays again, B goes to the title.
        self.overT = (self.overT or 0) + 1
        if self.overT <= 25 then return self.events end
        if input.a then
            self:_reset()
            self.state = Game.STATE_PLAYING
            self:_emit("start")
        elseif input.b then
            self.state = Game.STATE_TITLE
        end
    end

    return self.events
end

function Game:_tickPlaying(input)
    -- Seesaw control: BOTH inputs are live every frame. The crank is primary
    -- and the d-pad always works alongside it -- gating the d-pad on a docked
    -- crank meant that the moment you turned the crank (which undocks it for
    -- the rest of the run) the arrows went dead for good. Reported as a bug,
    -- and it was one. d-pad fields are HELD, not edge-triggered: steering is
    -- continuous.
    local dir = (input.right and 1 or 0) - (input.left and 1 or 0)
    self.seesaw:steer(input.crank or 0, dir)

    -- B flips which end is raised while a clown is in the air (Circus Atari's
    -- red button). Free to press, but flipping under a falling clown is how
    -- you turn a lined-up catch into a thud, so it prices itself.
    if input.b and self.clown then
        self.seesaw.up = -self.seesaw.up
        self:_emit("tilt")
    end

    self.rows:update()

    if not self.clown then
        -- A calls the next clown: he dives off a side platform and the
        -- player must slide the seesaw under him (arcade start rule).
        if input.a then
            local side = self.serveSide
            self.serveSide = -side
            local x = (side > 0) and (Const.SCREEN_W - Const.CLOWN_R)
                                  or Const.CLOWN_R
            local k = self.timeScale
            self.clown = Clown.new(x, Const.PLATFORM_Y,
                                   -side * Const.SERVE_VX * k, 0, k)
            self.clown.dive = true      -- view hint: he is diving, not flying
            self:_emit("serve", { side = side })
        end
        return
    end

    local c = self.clown
    for _, side in ipairs(c:step()) do
        self:_emit("bounce", { side = side })
    end

    self:_scorePops(self.rows:popAt(c.x, c.y))

    if c:crossedPlank() then
        local landing = self.seesaw:landing(c.x)
        if landing == "launch" then
            local vx, vy, outerness = self.seesaw:launch(c.x)
            self.score = self.score + Const.CATCH_SCORE   -- ARCADE: 10/jump
            -- The faller becomes the waiting clown; the partner flies from
            -- the end the flip just raised (his old end).
            local fromX = self.seesaw:upX()
            local k = self.timeScale
            self.clown = Clown.new(fromX, Const.SEESAW_Y - 2, vx * k, vy * k, k)
            self:_emit("flip", { outerness = outerness, x = c.x,
                                 score = Const.CATCH_SCORE })
            return
        elseif landing == "thud" then
            -- On the plank but not the raised end: alive, but no launch and
            -- no aim -- a weak rebound that wastes time. It always sends him
            -- back toward mid-field, and never leaves him with zero
            -- horizontal speed: a motionless clown in the wall band the
            -- raised end cannot reach bounces in a single column forever,
            -- scoring nothing and never even dying. See Const.THUD_KICK.
            -- Every velocity here rides the clown's own time scale, so a
            -- thud at wave 16 rebounds as briskly as the rest of that wave.
            local k = c.scale
            c.y = Const.SEESAW_Y - 1
            c.vy = -Const.LAUNCH_VY_MIN * 0.85 * k
            local inward = (c.x < Const.SCREEN_W / 2) and 1 or -1
            local vx = c.vx * Const.THUD_DAMP + inward * Const.THUD_KICK * k
            if math.abs(vx) < Const.THUD_MIN * k then
                vx = inward * Const.THUD_MIN * k
            end
            c.vx = vx
            c.dive = nil
            self:_emit("thud")
        end
    end

    if c:hitGround() then
        self:_splat()
    end
end

function Game:_scorePops(pops)
    for _, p in ipairs(pops) do
        local points = Const.POP_SCORE[p.row]
        self.score = self.score + points
        self.popped = self.popped + 1
        self:_emit("pop", { row = p.row, x = p.x, y = Const.ROW_Y[p.row],
                            score = points })
        if self.rows:count(p.row) == 0 then
            self:_rowClear(p.row)
        end
    end
end

function Game:_rowClear(row)
    -- ARCADE: the bonus is 10x the balloon value, and a fresh row instantly
    -- replaces the old one.
    local bonus = Const.ROW_BONUS[row]
    self.score = self.score + bonus
    self.rows:refillRow(row)
    self:_emit("row_clear", { row = row, bonus = bonus })

    -- Circus Atari: clearing the TOP row earns an extra clown, repeatably.
    if row == 1 and self.lives < Const.LIVES_CAP then
        self.lives = self.lives + 1
        self:_emit("extra_clown", { lives = self.lives })
    end

    self.rowClears = self.rowClears + 1
    local wave = 1 + math.floor(self.rowClears / Const.ESCALATE_EVERY)
    if wave > self.waveIndex then
        self.waveIndex = wave
        self:_loadWave()
        self:_emit("escalate", { wave = wave })
    end
end

function Game:_splat()
    -- The balloon field persists across a splat (no source documents a
    -- reset, in either game).
    local x = self.clown and self.clown.x or 0
    self.lives = self.lives - 1
    self.clown = nil
    self:_emit("splat", { lives = self.lives, x = x })
    if self.lives <= 0 then
        self.state = Game.STATE_OVER
        self.overT = 0
        if self.score > self.best then
            self.best = self.score
            self:_emit("record")
        end
        self:_emit("gameover")
    end
end
