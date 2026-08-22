-- Model tests: rows, seesaw, clown ballistics. Run: lua tests/test_model.lua
-- No playdate stub needed -- the model is plain Lua (house rule).

dofile("source/constants.lua")
dofile("source/waves.lua")
dofile("source/model/rows.lua")
dofile("source/model/seesaw.lua")
dofile("source/model/clown.lua")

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

local function near(got, want, tol, label)
    check(math.abs(got - want) <= tol, label,
        ("got %s, want %s +/- %s"):format(tostring(got), tostring(want), tostring(tol)))
end

local function section(name) print("== " .. name) end

--------------------------------------------------------------------------
section("rows: geometry and popping")

do
    local rows = Rows.new()
    eq(rows:count(1), Const.SLOTS, "row starts full")
    eq(rows:allClear(), false, "field starts full")

    -- A clown parked exactly on slot 1's balloon pops it and only it.
    local x = rows:slotX(1, 1)
    local pops = rows:popAt(x, Const.ROW_Y[1])
    eq(#pops, 1, "direct hit pops one balloon")
    eq(pops[1].row, 1, "in the right row")
    eq(rows:count(1), Const.SLOTS - 1, "and the slot is now empty")

    pops = rows:popAt(x, Const.ROW_Y[1])
    eq(#pops, 0, "popping the same spot again finds nothing")
end

do -- vertical miss: right x, but above every row band
    local rows = Rows.new()
    local x = rows:slotX(1, 1)
    local pops = rows:popAt(x, Const.ROW_Y[1] - Const.BALLOON_R - Const.CLOWN_R - 1)
    eq(#pops, 0, "a clown outside the row bands pops nothing")
end

do -- wrap-aware horizontal distance: balloon near x=0, clown near x=SCREEN_W
    local rows = Rows.new()
    local span = Const.SLOTS * Const.SLOT_PITCH
    rows.offset[1] = -2   -- slot 1 centre lands at span - 2, i.e. x = 398
    local bx = rows:slotX(1, 1)
    near(bx, span - 2, 0.01, "slot wrapped to the right edge")
    local pops = rows:popAt(1, Const.ROW_Y[1])   -- clown at x=1: 3px away across the seam
    eq(#pops, 1, "pop works across the wrap seam")
end

do -- scrolling wraps and respects direction signs
    local rows = Rows.new()
    rows.speed = { 1.0, 1.0, 1.0 }
    local before = rows:slotX(2, 1)
    rows:update()
    local after = rows:slotX(2, 1)
    local d = after - before
    local span = Const.SLOTS * Const.SLOT_PITCH
    if d > span / 2 then d = d - span end
    if d < -span / 2 then d = d + span end
    near(d, Const.ROW_DIR[2] * 1.0, 0.01, "middle row moves by its signed speed")
end

do -- refill
    local rows = Rows.new()
    for i = 1, Const.SLOTS do rows.slots[3][i] = false end
    eq(rows:count(3), 0, "row emptied")
    rows:refillRow(3)
    eq(rows:count(3), Const.SLOTS, "refillRow restores it")
end

--------------------------------------------------------------------------
section("seesaw: crank dial and landing zones")

do
    local s = Seesaw.new()
    near(s.x, Const.SCREEN_W / 2, 0.01, "starts centred")

    s:steer(Const.DEG_PER_PX * 10, 0)
    near(s.x, Const.SCREEN_W / 2 + 10, 0.01, "10px worth of crank moves 10px")
    near(s.vel, 10, 0.01, "and the plank velocity is tracked")

    -- The plank travels by its raised END, so the centre comes within half
    -- an end-zone of the wall and the far end hangs off-screen. Clamping the
    -- centre at PLANK_W/2 left a 51px band at each wall that the raised end
    -- could never reach, where a clown could only ever thud.
    local WALL <const> = Const.END_W / 2
    s:steer(-Const.DEG_PER_PX * 10000, 0)
    near(s.x, WALL, 0.01, "hard left pins at the wall")
    near(s.vel, -(Const.SCREEN_W / 2 + 10 - WALL), 0.01,
        "vel is the ACTUAL movement, so a pinned plank adds no phantom aim")
    s:steer(Const.DEG_PER_PX * 5, 0)
    near(s.x, WALL + 5, 0.01,
        "and moves immediately after -- clamping builds no dead zone")
end

do -- both controls at once, in one combined move
    local s = Seesaw.new()
    local x0 = s.x
    s:steer(0, 1)
    near(s.x, x0 + Const.DPAD_SPEED, 0.01, "the d-pad alone steers")

    s = Seesaw.new()
    x0 = s.x
    s:steer(Const.DEG_PER_PX * 10, 1)
    near(s.x, x0 + 10 + Const.DPAD_SPEED, 0.01,
        "crank and d-pad in one frame sum into a single move")
    near(s.vel, 10 + Const.DPAD_SPEED, 0.01,
        "and vel holds the WHOLE frame's movement, not just the last input")

    s = Seesaw.new()
    x0 = s.x
    s:steer(Const.DEG_PER_PX * Const.DPAD_SPEED, -1)
    near(s.x, x0, 0.01, "opposing inputs cancel")
    near(s.vel, 0, 0.01, "and leave no velocity")

    s = Seesaw.new()
    s:steer(0, 0)
    near(s.vel, 0, 0.01, "a still frame zeroes the velocity")
end

do
    local s = Seesaw.new()          -- up = 1: right end raised
    local upx, downx = s:upX(), s:downX()
    check(upx > s.x, "raised end is on the right")
    check(downx < s.x, "lowered end is on the left")

    eq(s:landing(upx), "launch", "raised end centre is a launch")
    eq(s:landing(s.x), "thud", "the pivot is a thud")
    eq(s:landing(downx), "thud", "the occupied end is a thud, not a launch")
    eq(s:landing(s.x + Const.PLANK_W), nil, "off the plank is a miss")
end

do -- launch physics: lever arm and flip
    local s = Seesaw.new()
    local upx = s:upX()
    local tip = upx + Const.END_W / 2      -- outermost landing
    local _, vyTip = s:launch(tip)
    eq(s.up, -1, "the plank flipped")

    s = Seesaw.new()
    local _, vyInner = s:launch(upx - Const.END_W / 2)
    check(vyTip < vyInner, "tip catch launches harder than inner catch",
        ("tip %s inner %s"):format(vyTip, vyInner))
    near(-vyTip, Const.LAUNCH_VY_MAX, 0.01, "tip catch is the max launch")
    near(-vyInner, Const.LAUNCH_VY_MIN, 0.01, "inner catch is the min launch")
end

do -- aim: plank velocity carries into launch vx
    local s = Seesaw.new()
    s:moveBy(4)   -- moving right at 4 px/f
    local vx = s:launch(s:upX())
    check(vx > 0, "a rightward-moving plank throws rightward", tostring(vx))
end

--------------------------------------------------------------------------
section("clown: ballistics")

do -- determinism
    local a = Clown.new(200, 100, 1.5, -3)
    local b = Clown.new(200, 100, 1.5, -3)
    for _ = 1, 120 do a:step(); b:step() end
    eq(a.x, b.x, "flight is deterministic (x)")
    eq(a.y, b.y, "flight is deterministic (y)")
end

do -- wall bounce reflects at full speed
    local c = Clown.new(Const.CLOWN_R + 2, 120, -3, 0)
    local sides = {}
    for _ = 1, 10 do
        for _, s in ipairs(c:step()) do sides[#sides + 1] = s end
    end
    eq(sides[1], "left", "left wall bounce reported")
    near(math.abs(c.vx), 3, 0.01, "no speed lost at the wall")
end

do -- ceiling bounce
    local c = Clown.new(200, Const.CEIL_Y + 3, 0, -4)
    local bounced = false
    for _ = 1, 10 do
        for _, s in ipairs(c:step()) do
            if s == "ceiling" then bounced = true end
        end
    end
    check(bounced, "clown bounces off the tent roof")
    check(c.vy > 0 or c.y > Const.CEIL_Y, "and is heading back down")
end

do -- plank crossing never tunnels, even at absurd fall speed
    local c = Clown.new(200, Const.SEESAW_Y - 1, 0, 40)
    c:step()
    check(c:crossedPlank(), "a 40px/frame faller still registers the crossing")
end

do -- reachability: the tuned launch speeds actually reach their rows.
    -- Simulated, not closed-form, so integration error is included.
    local function apex(vy0)
        local c = Clown.new(200, Const.SEESAW_Y - 2, 0, vy0)
        local top = c.y
        for _ = 1, 300 do
            c:step()
            if c.y < top then top = c.y end
            if c.vy > 0 then break end
        end
        return top
    end
    local reach = Const.BALLOON_R + Const.CLOWN_R
    check(apex(-Const.LAUNCH_VY_MAX) <= Const.ROW_Y[1] + reach,
        "a tip launch reaches the top row",
        ("apex %.1f, need <= %.1f"):format(apex(-Const.LAUNCH_VY_MAX),
                                           Const.ROW_Y[1] + reach))
    check(apex(-Const.LAUNCH_VY_MIN) <= Const.ROW_Y[3] + reach,
        "an inner launch still reaches the bottom row",
        ("apex %.1f, need <= %.1f"):format(apex(-Const.LAUNCH_VY_MIN),
                                           Const.ROW_Y[3] + reach))
    check(apex(-Const.LAUNCH_VY_MIN) > Const.ROW_Y[2],
        "but an inner launch cannot reach the middle row -- the lever arm matters")
end

do
    -- The wave time scale multiplies gravity by k*k and every velocity by k,
    -- which must leave the apex EXACTLY where it was: if it did not, the top
    -- row would drift out of reach at speed and the scoring hierarchy would
    -- quietly invert. Checked at every authored wave, not just the extremes.
    local function apexAt(vy0, k)
        local c = Clown.new(200, Const.SEESAW_Y - 2, 0, vy0 * k, k)
        local top = c.y
        for _ = 1, 2000 do
            c:step()
            if c.y < top then top = c.y end
            if c.vy > 0 then break end
        end
        return top
    end

    local base = apexAt(-Const.LAUNCH_VY_MAX, 1)
    local reach = Const.BALLOON_R + Const.CLOWN_R
    for i, wave in ipairs(Waves) do
        local a = apexAt(-Const.LAUNCH_VY_MAX, wave.scale)
        check(math.abs(a - base) <= 2.5,
            ("wave %d (k=%.2f) keeps the tip-launch apex"):format(i, wave.scale),
            ("apex %.1f vs %.1f"):format(a, base))
        check(a <= Const.ROW_Y[1] + reach,
            ("wave %d still reaches the top row"):format(i))
    end

    -- ...and the flight really is faster, or the scale is decorative.
    local function airtime(k)
        local c = Clown.new(200, Const.SEESAW_Y - 2, 0, -Const.LAUNCH_VY_MAX * k, k)
        for f = 1, 2000 do
            c:step()
            if c:crossedPlank() then return f end
        end
        return 2000
    end
    local slow, fast = airtime(1), airtime(Waves[#Waves].scale)
    check(fast < slow * 0.75,
        "the last wave gives markedly less time to react",
        ("%d frames vs %d"):format(fast, slow))
end

--------------------------------------------------------------------------
print(("%d checks, %d failures"):format(checks, failures))
if failures > 0 then os.exit(1) end
