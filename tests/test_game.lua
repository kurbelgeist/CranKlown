-- Drives the real controller headlessly. Run: lua tests/test_game.lua
--
-- No playdate stub is needed: Game:tick takes a plain input table and returns
-- events, so the rules engine is exercised exactly as it runs on device
-- (CrankStax pattern).

dofile("source/constants.lua")
dofile("source/waves.lua")
dofile("source/model/rows.lua")
dofile("source/model/seesaw.lua")
dofile("source/model/clown.lua")
dofile("source/game.lua")

local failures, checks = 0, 0

local function check(ok, label, extra)
    checks = checks + 1
    if not ok then
        failures = failures + 1
        print(("  FAIL: %s%s"):format(label, extra and ("  (" .. extra .. ")") or ""))
    end
end

local function eq(got, want, label)
    check(got == want, label, ("got %s, want %s"):format(tostring(got), tostring(want)))
end

local function section(name) print("== " .. name) end

local NONE = {}

local function has(events, kind)
    for _, e in ipairs(events) do
        if e.kind == kind then return e end
    end
    return nil
end

local function newGame()
    local g = Game.new(function(a, b) return b and a or 0.5 end)
    g.state = Game.STATE_PLAYING
    return g
end

-- Crank input that steers the seesaw so its raised end tracks `targetX`.
-- The dial can sweep far faster than a clown drifts, so plain pursuit is a
-- perfect catcher; no prediction needed.
local function steerToward(g, targetX)
    local err = targetX - g.seesaw:upX()
    local maxPx = 44
    if err > maxPx then err = maxPx end
    if err < -maxPx then err = -maxPx end
    return err * Const.DEG_PER_PX
end

--------------------------------------------------------------------------
section("serve")

do
    local g = newGame()
    local ev = g:tick({ a = true })
    local serve = has(ev, "serve")
    check(serve ~= nil, "A serves a clown")
    eq(serve and serve.side, 1, "first serve dives from the right platform")
    check(g.clown ~= nil, "a clown is airborne")
    check(g.clown.x > Const.SCREEN_W / 2, "and starts at the right edge")
    check(g.clown.vx < 0, "diving toward the field")

    -- Let him splat, then serve again: the platform alternates.
    for _ = 1, 400 do
        if not g.clown then break end
        g:tick(NONE)
    end
    check(g.clown == nil, "the unattended serve splatted")
    local ev2 = g:tick({ a = true })
    eq(has(ev2, "serve").side, -1, "second serve comes from the left")
end

--------------------------------------------------------------------------
section("catch, launch, thud")

do
    local g = newGame()
    -- Drop a clown straight onto the raised end's centre.
    g.clown = Clown.new(g.seesaw:upX(), Const.SEESAW_Y - 5, 0, 3)
    local flip
    for _ = 1, 10 do
        flip = has(g:tick(NONE), "flip")
        if flip then break end
    end
    check(flip ~= nil, "landing on the raised end launches the partner")
    eq(g.score, Const.CATCH_SCORE, "a successful jump scores 10 (arcade)")
    check(g.clown.vy < 0, "the new clown is heading up")
    check(g.clown ~= nil and g.clown.vy <= -Const.LAUNCH_VY_MIN + 0.01,
        "with at least the minimum launch speed")
end

do
    local g = newGame()
    g.clown = Clown.new(g.seesaw.x, Const.SEESAW_Y - 5, 0, 3)   -- the pivot
    local thud
    for _ = 1, 10 do
        thud = has(g:tick(NONE), "thud")
        if thud then break end
    end
    check(thud ~= nil, "landing on the flat of the plank is a thud")
    eq(g.score, 0, "a thud scores nothing")
    check(g.clown.vy < 0, "but the clown rebounds alive")
end

--------------------------------------------------------------------------
section("tilt (Circus Atari's flip button)")

do
    local g = newGame()
    g.clown = Clown.new(200, 100, 0, -2)
    local up = g.seesaw.up
    local ev = g:tick({ b = true })
    eq(g.seesaw.up, -up, "B flips which end is raised")
    check(has(ev, "tilt") ~= nil, "and says so")

    g.clown = nil
    local before = g.seesaw.up
    g:tick({ b = true })
    eq(g.seesaw.up, before, "B does nothing while no clown is airborne")
end

--------------------------------------------------------------------------
section("splat and game over")

do
    local g = newGame()
    g.score = 500   -- so the final record check has something to record
    local lives = g.lives
    g.clown = Clown.new(30, Const.GROUND_Y - 3, 0, 5)   -- far from the plank
    local ev
    for _ = 1, 10 do
        ev = g:tick(NONE)
        if has(ev, "splat") then break end
    end
    eq(g.lives, lives - 1, "a splat costs a clown")
    check(g.clown == nil, "and clears the airborne clown")
    eq(g.state, Game.STATE_PLAYING, "the run continues")

    for _ = 1, lives - 2 do
        g.clown = Clown.new(30, Const.GROUND_Y - 3, 0, 5)
        for _ = 1, 10 do
            if has(g:tick(NONE), "splat") then break end
        end
    end
    eq(g.lives, 1, "down to the last clown")

    g.clown = Clown.new(30, Const.GROUND_Y - 3, 0, 5)
    local over, record
    for _ = 1, 10 do
        ev = g:tick(NONE)
        over = over or has(ev, "gameover")
        record = record or has(ev, "record")
        if over then break end
    end
    check(over ~= nil, "losing the last clown ends the run")
    check(record ~= nil, "and a first score is a record")
    eq(g.best, 500, "best is kept")

    for _ = 1, 25 do g:tick({ a = true, b = true }) end
    eq(g.state, Game.STATE_OVER, "tapping on does not skip the result")
    g:tick({ b = true })
    eq(g.state, Game.STATE_TITLE, "B returns to the title")
    g.state = Game.STATE_OVER
    g:tick({ a = true })
    eq(g.state, Game.STATE_PLAYING, "A plays again, as the plate says")
    eq(g.score, 0, "from nothing")
end

--------------------------------------------------------------------------
section("pops, row bonus, extra clown, escalation")

do
    local g = newGame()
    -- Park a slow clown inside a bottom-row balloon. Use a MID-FIELD slot:
    -- at slot 1 (x = 0) the wall bounce shoves the clown to x = 14, from
    -- where it legitimately grazes two balloons 25px apart and the counts
    -- below stop meaning what they say.
    g.rows.speed = { 0, 0, 0 }
    local bx = g.rows:slotX(3, 5)
    g.clown = Clown.new(bx, Const.ROW_Y[3], 0, -0.2)
    local ev = g:tick(NONE)
    local pop = has(ev, "pop")
    check(pop ~= nil, "overlapping a balloon pops it")
    eq(pop and pop.score, 20, "bottom row pays 20 (arcade)")
    eq(g.popped, 1, "and the run's balloon count rises (results plate reads it)")
end

do -- row clear: bonus, instant refill, no extra clown for a lower row
    local g = newGame()
    g.rows.speed = { 0, 0, 0 }
    for i = 2, Const.SLOTS do g.rows.slots[3][i] = false end
    local bx = g.rows:slotX(3, 1)
    g.clown = Clown.new(bx, Const.ROW_Y[3], 0, -0.2)
    local ev = g:tick(NONE)
    local clear = has(ev, "row_clear")
    check(clear ~= nil, "popping the last balloon clears the row")
    eq(clear and clear.bonus, 200, "bottom row bonus is 10x the balloon (arcade)")
    eq(g.score, 220, "pop plus bonus")
    eq(g.rows:count(3), Const.SLOTS, "a fresh row instantly replaces it (arcade)")
    check(has(ev, "extra_clown") == nil, "no extra clown for the bottom row")
    eq(g.rowClears, 1, "the clear is counted")
end

do -- top row clear: extra clown, capped
    local g = newGame()
    g.rows.speed = { 0, 0, 0 }
    for i = 2, Const.SLOTS do g.rows.slots[1][i] = false end
    local bx = g.rows:slotX(1, 1)
    g.clown = Clown.new(bx, Const.ROW_Y[1], 0, -0.2)
    local ev = g:tick(NONE)
    local extra = has(ev, "extra_clown")
    check(extra ~= nil, "clearing the top row earns an extra clown (2600 rule)")
    eq(g.lives, Const.LIVES + 1, "lives went up")

    g.lives = Const.LIVES_CAP
    for i = 2, Const.SLOTS do g.rows.slots[1][i] = false end
    g.clown = Clown.new(g.rows:slotX(1, 1), Const.ROW_Y[1], 0, -0.2)
    ev = g:tick(NONE)
    check(has(ev, "extra_clown") == nil, "but never past the cap")
    eq(g.lives, Const.LIVES_CAP, "lives capped")
end

do -- past the authored table the game must keep getting faster
    local g = newGame()
    eq(g.timeScale, Waves[1].scale, "wave 1 runs at the authored scale")

    g.waveIndex = #Waves
    g:_loadWave()
    local atLast = g.timeScale
    eq(atLast, Waves[#Waves].scale, "the last authored wave uses its own scale")

    g.waveIndex = #Waves + 1
    g:_loadWave()
    check(g.timeScale > atLast,
          "the wave after the table is faster still -- difficulty never plateaus",
          ("%s vs %s"):format(g.timeScale, atLast))

    g.waveIndex = #Waves + 500
    g:_loadWave()
    eq(g.timeScale, Const.MAX_TIME_SCALE, "but it is capped so the physics stay sane")
end

do -- escalation: every ESCALATE_EVERY row clears loads the next wave
    local g = newGame()
    g.rows.speed = { 0, 0, 0 }
    g.rowClears = Const.ESCALATE_EVERY - 1
    for i = 2, Const.SLOTS do g.rows.slots[3][i] = false end
    g.clown = Clown.new(g.rows:slotX(3, 1), Const.ROW_Y[3], 0, -0.2)
    local ev = g:tick(NONE)
    local esc = has(ev, "escalate")
    check(esc ~= nil, "the Nth row clear escalates")
    eq(g.waveIndex, 2, "to wave 2")
    eq(g.rows.speed[1], Waves[2].speed[1], "and the new speeds are live")
end

--------------------------------------------------------------------------
section("steering: both controls stay live")

do
    local g = newGame()
    local x = g.seesaw.x
    g:tick({ right = true })
    eq(g.seesaw.x, x + Const.DPAD_SPEED, "held right steers the plank")
    g:tick({ left = true })
    eq(g.seesaw.x, x, "held left steers back")
end

do
    -- The bug Kai reported: the d-pad used to be gated behind a DOCKED
    -- crank, so one turn of the crank (which undocks it for the rest of the
    -- run) killed the arrows permanently.
    local g = newGame()
    g:tick({ crank = Const.DEG_PER_PX * 20 })      -- use the crank first
    local afterCrank = g.seesaw.x
    g:tick({ right = true })
    eq(g.seesaw.x, afterCrank + Const.DPAD_SPEED,
       "the d-pad still steers after the crank has been used")

    -- ...and the reverse: the crank must survive using the arrows.
    local afterDpad = g.seesaw.x
    g:tick({ crank = Const.DEG_PER_PX * 7 })
    eq(g.seesaw.x, afterDpad + 7, "the crank still steers after the d-pad")

    -- Both in the same frame is one combined move.
    local before = g.seesaw.x
    g:tick({ crank = Const.DEG_PER_PX * 6, right = true })
    eq(g.seesaw.x, before + 6 + Const.DPAD_SPEED,
       "crank and d-pad in one frame combine")
end

--------------------------------------------------------------------------
section("soft-lock: a clown can never bounce in one column forever")

do
    -- The exact state a two-hour probe froze in: clown pinned against the
    -- left wall with NO horizontal speed, plank pinned at its leftmost with
    -- the raised end pointing away from him. He thudded, rebounded straight
    -- up into an empty column, and repeated -- alive, scoring nothing, and
    -- unable to die, so the run could not even end. Reproduced here with a
    -- player who never steers and never presses B.
    local g = newGame()
    g.seesaw.x = 0
    g.seesaw:moveBy(-999)           -- pin it as far left as it will go
    g.seesaw.up = 1                 -- raised end pointing AWAY from the wall
    g.clown = Clown.new(8, Const.SEESAW_Y - 4, 0, 3)

    local startX, freed, thuds = g.clown.x, false, 0
    for _ = 1, 900 do               -- 30 seconds
        for _, e in ipairs(g:tick(NONE)) do
            if e.kind == "thud" then thuds = thuds + 1 end
        end
        if not g.clown then freed = true break end          -- launched or lost
        if math.abs(g.clown.x - startX) > 40 then freed = true break end
    end
    check(thuds > 0, "the trap state does still produce thuds", "thuds = " .. thuds)
    check(freed, "a clown pinned at the wall always works his way out")
end

do -- a thud must never leave the clown with no horizontal speed
    for _, vx0 in ipairs({ 0, 2.25, -2.25, 0.5, -4 }) do
        local g = newGame()
        g.seesaw.x = Const.SCREEN_W / 2
        g.clown = Clown.new(g.seesaw.x, Const.SEESAW_Y - 2, vx0, 3)
        for _ = 1, 6 do
            g:tick(NONE)
            if not g.clown then break end
        end
        check(g.clown == nil or math.abs(g.clown.vx) >= Const.THUD_MIN - 0.001,
              "a thud from vx=" .. vx0 .. " leaves real horizontal speed",
              g.clown and ("vx = " .. g.clown.vx) or "clown gone")
    end
end

do -- the correctly-oriented raised end must cover the whole playfield
    local s = Seesaw.new()
    s.up = -1                       -- left end raised, reaching for the wall
    s:moveBy(-999)
    check(s:landing(Const.CLOWN_R) == "launch",
          "a clown at the left wall is catchable when the plank faces him",
          "raised end at " .. s:upX())

    s = Seesaw.new()
    s.up = 1
    s:moveBy(999)
    check(s:landing(Const.SCREEN_W - Const.CLOWN_R) == "launch",
          "and the same at the right wall")
end

--------------------------------------------------------------------------
section("autopilot: a pursuit player survives and scores")

do
    -- The seesaw sweeps far faster than a clown drifts, so pure pursuit of
    -- the airborne clown's x with the raised end is a perfect catcher. The
    -- run must last 6000 frames (3+ minutes) with zero splats and real
    -- scoring across all three rows.
    local g = newGame()
    local flips, pops, splats, serves = 0, 0, 0, 0
    local rowsHit = {}
    for frame = 1, 6000 do
        local input
        if not g.clown then
            input = { a = true }
        else
            input = { crank = steerToward(g, g.clown.x) }
        end
        for _, e in ipairs(g:tick(input)) do
            if e.kind == "flip" then flips = flips + 1 end
            if e.kind == "serve" then serves = serves + 1 end
            if e.kind == "pop" then
                pops = pops + 1
                rowsHit[e.row] = true
            end
            if e.kind == "splat" then splats = splats + 1 end
        end
    end
    eq(splats, 0, "the autopilot never splats")
    eq(serves, 1, "one serve carries the whole run")
    check(flips >= 20, "the seesaw keeps the clown flying", "flips = " .. flips)
    check(pops >= 30, "balloons are popping", "pops = " .. pops)
    check(rowsHit[3], "the bottom row gets hit")
    check(rowsHit[2], "the middle row gets hit")
    check(g.score > 0, "score accumulated: " .. g.score)
end

--------------------------------------------------------------------------
print(("%d checks, %d failures"):format(checks, failures))
if failures > 0 then os.exit(1) end
