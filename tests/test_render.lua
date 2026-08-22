-- Executes every drawing path against a stubbed playdate API.
-- Run: lua tests/test_render.lua
--
-- `pdc` compiles Lua without resolving globals, so a typo'd module name or a
-- nil field in a rarely-hit overlay survives the build and only explodes on
-- device (CrankStax precedent). This suite cannot judge how anything LOOKS --
-- that is the simulator's job -- but it proves every draw path runs.

local recorded = {}

local function record(name)
    return function(...)
        recorded[#recorded + 1] = { name = name, args = { ... } }
    end
end

local imageObj = {}
imageObj.__index = imageObj
function imageObj:draw(x, y)
    recorded[#recorded + 1] = { name = "image:draw", args = { x, y } }
end
function imageObj:drawScaled(x, y, scale)
    -- Recorded as a rect so the off-screen guard can measure it like any
    -- other primitive.
    recorded[#recorded + 1] = { name = "fillRect",
        args = { x, y, self.w * scale, self.h * scale } }
end

local gfx = {
    kColorBlack = "black", kColorWhite = "white", kColorXOR = "xor",
    pushContext = record("pushContext"),
    popContext = record("popContext"),
    kDrawModeFillWhite = "fillwhite", kDrawModeCopy = "copy",
    setColor = record("setColor"),
    setBackgroundColor = record("setBackgroundColor"),
    clear = record("clear"),
    drawLine = record("drawLine"),
    drawRect = record("drawRect"),
    fillRect = record("fillRect"),
    drawText = record("drawText"),
    fillTriangle = record("fillTriangle"),
    fillPolygon = record("fillPolygon"),
    setPattern = record("setPattern"),
    fillCircleAtPoint = record("fillCircleAtPoint"),
    drawCircleAtPoint = record("drawCircleAtPoint"),
    fillEllipseInRect = record("fillEllipseInRect"),
    getTextSize = function(s) return #s * 6, 14 end,
    setImageDrawMode = record("setImageDrawMode"),
    setDrawOffset = record("setDrawOffset"),
}

local fontObj = {}
fontObj.__index = fontObj
function fontObj:drawText(s, x, y)
    recorded[#recorded + 1] = { name = "font:drawText", args = { x, y, s } }
end
function fontObj:getTextWidth(s) return #s * 5 end
function fontObj:getHeight() return 10 end

gfx.font = {
    new = function() return setmetatable({}, fontObj) end,
    kVariantBold = "bold",
}
gfx.getSystemFont = function() return setmetatable({}, fontObj) end
gfx.setFont = record("setFont")
gfx.image = {
    new = function(w, h) return setmetatable({ w = w, h = h }, imageObj) end,
}

local synth = {}
synth.__index = synth
function synth:setADSR() end
function synth:playNote(...) recorded[#recorded + 1] = { name = "playNote", args = { ... } } end

playdate = {
    graphics = gfx,
    sound = {
        synth = { new = function() return setmetatable({}, synth) end },
        kWaveSquare = 1, kWaveTriangle = 2, kWaveSawtooth = 3, kWaveNoise = 4,
    },
    datastore = { read = function() return nil end, write = function() end },
    getCrankPosition = function() return 0 end,
    isCrankDocked = function() return false end,
    buttonJustPressed = function() return false end,
    buttonIsPressed = function() return false end,
    kButtonLeft = "l", kButtonRight = "r", kButtonA = "a", kButtonB = "b",
    getCurrentTimeMilliseconds = function() return 0 end,
    getSystemMenu = function()
        return { addCheckmarkMenuItem = function(_, _, _, fn)
            if fn then fn(false); fn(true) end
        end }
    end,
    -- performAfterDelay runs the callback IMMEDIATELY here, so every note of
    -- a sequenced fanfare is proven reachable and well-formed.
    timer = {
        updateTimers = function() end,
        performAfterDelay = function(_, fn) fn() end,
    },
}

dofile("source/constants.lua")
dofile("source/waves.lua")
dofile("source/model/rows.lua")
dofile("source/model/seesaw.lua")
dofile("source/model/clown.lua")
dofile("source/model/best_score.lua")
dofile("source/game.lua")
dofile("source/art.lua")
dofile("source/sfx.lua")
dofile("source/ui/fx.lua")
dofile("source/ui/hud.lua")
dofile("source/ui/title.lua")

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

local function run(label, fn)
    recorded = {}
    local ok, err = pcall(fn)
    check(ok, label, err and tostring(err))
    return recorded
end

local function countOf(log, name)
    local n = 0
    for _, c in ipairs(log) do
        if c.name == name then n = n + 1 end
    end
    return n
end

print("== boot")
run("Art.loadFonts runs", function() Art.loadFonts() end)
run("Sfx.init runs", function() Sfx.init() end)
run("BestScore.load survives an empty datastore", function()
    eq(BestScore.load(), 0, "returns 0 with no store")
end)

print("== every sound cue")
run("all sfx play", function()
    Sfx.pop(1); Sfx.pop(2); Sfx.pop(3)
    Sfx.flip(0); Sfx.flip(1); Sfx.thud(); Sfx.tilt(); Sfx.serve()
    Sfx.bounce(); Sfx.rowClear(200); Sfx.rowClear(1000); Sfx.extraClown()
    Sfx.escalate(); Sfx.splat(); Sfx.record(); Sfx.gameOver(); Sfx.start()
end)

print("== art")
run("backdrop renders", function() Art.drawBackdrop() end)
run("platforms render with and without an active side", function()
    Art.drawPlatforms(1); Art.drawPlatforms(-1); Art.drawPlatforms(nil)
end)
for row = 1, Const.ROWS do
    run("row-" .. row .. " balloon renders", function()
        Art.drawBalloon(100, Const.ROW_Y[row], row)
    end)
end
run("full rows render, including seam duplicates", function()
    local rows = Rows.new()
    rows.offset[1] = -3   -- park a balloon on the wrap seam
    Art.drawRows(rows)
end)
for _, pose in ipairs({ "fly", "dive", "stand", "splat" }) do
    run("clown pose '" .. pose .. "' renders at every lean", function()
        Art.drawClown(50, 100, pose, -2)
        Art.drawClown(50, 100, pose, 0)
        Art.drawClown(50, 100, pose, 2)
    end)
end
run("seesaw renders both tilts, with and without a waiter", function()
    local s = Seesaw.new()
    Art.drawSeesaw(s, true)
    s.up = -1
    Art.drawSeesaw(s, true)
    Art.drawSeesaw(s, false)
end)


print("== screens and hud")
do
    local g = Game.new(function(a) return a end)
    local log = run("title renders with no best", function() Screens.title(g) end)
    -- The first title drew a fixed-width marquee and its tagline hung off
    -- both edges of the box AND the screen. Every text the title draws must
    -- fit inside the screen with a margin.
    for _, c in ipairs(log) do
        if c.name == "drawText" then
            local text, x = c.args[1], c.args[2]
            local w = gfx.getTextSize(text)
            check(x >= 0 and x + w <= Const.SCREEN_W,
                  "title text fits on screen",
                  ("%q spans %d..%d"):format(text, x, x + w))
        end
    end
    g.best = 12340
    run("title renders with a best", function() Screens.title(g) end)
    g.score, g.popped, g.rowClears, g.waveIndex = 4155, 47, 3, 2
    local over = run("game-over plate renders",
                     function() Screens.gameOver(g, false) end)
    run("game-over plate renders a record", function() Screens.gameOver(g, true) end)

    -- The results plate's bands were eyeballed once and the BEST line landed
    -- straight through the middle stat's value, with the prompt on top of
    -- that. Each band must clear the one above it.
    local yOf = {}
    for _, c in ipairs(over) do
        if c.name == "drawText" then
            local t, ty = c.args[1], c.args[3]
            if t == "47" then yOf.statValue = ty end
            if type(t) == "string" and t:match("^BEST") then yOf.best = ty end
            if t == "A  AGAIN" then yOf.prompt = ty end
        end
    end
    check(yOf.statValue and yOf.best and yOf.best >= yOf.statValue + 14,
          "the BEST line clears the stat values",
          ("stat %s, best %s"):format(tostring(yOf.statValue), tostring(yOf.best)))
    check(yOf.best and yOf.prompt and yOf.prompt >= yOf.best + 12,
          "the prompt clears the BEST line",
          ("best %s, prompt %s"):format(tostring(yOf.best), tostring(yOf.prompt)))

    g.state = Game.STATE_PLAYING
    local log = run("HUD renders", function() Hud.draw(g) end)
    check(countOf(log, "drawText") > 0, "HUD drew text")
    -- The lives readout must be FIXED WIDTH. It used to draw one icon per
    -- clown, and a 9-clown run ran left into the WAVE readout.
    g.lives = 1
    local one = run("HUD renders one life", function() Hud.draw(g) end)
    g.lives = Const.LIVES_CAP
    local many = run("HUD renders max lives", function() Hud.draw(g) end)
    eq(countOf(many, "fillCircleAtPoint"), countOf(one, "fillCircleAtPoint"),
       "the lives readout does not grow with the life count")
    g.lives = 0
    run("HUD renders zero lives", function() Hud.draw(g) end)
end

print("== feedback tiers scale with value")
do
    -- Every score the game can produce maps to a tier, and the feedback is
    -- monotone in value -- the whole point of the tier table.
    local values = { 20, 50, 100, 200, 500, 1000 }
    local prevTier
    for _, v in ipairs(values) do
        local t = Const.popTier(v)
        check(t ~= nil, v .. " maps to a tier")
        if prevTier then
            check(t.shake >= prevTier.shake, v .. ": shake never shrinks")
            check(t.hold >= prevTier.hold, v .. ": hold never shrinks")
            check(t.notes >= prevTier.notes, v .. ": notes never shrink")
        end
        prevTier = t
    end
    check(Const.popTier(20) ~= Const.popTier(1000),
          "a bottom balloon and the top-row bonus are different tiers")
    check(Const.popTier(1000).hold > 0, "the top bonus stops time")
    check(Const.popTier(20).shake == 0, "a cheap pop does not shake")
end

print("== fx")
run("a pop bursts, receipts, and advances clean", function()
    Fx.reset(); Fx.resetScore()
    Fx.pop(100, 34, 100)
    Fx.rowBonus(1, 1000)
    Fx.banner("FASTER!", 10)
    Fx.splat(200)
    for _ = 1, 60 do
        Fx.advance()
        Fx.beginFrame()
        Fx.drawBursts()
        Fx.drawCorpse()
        Fx.drawPopups()
        Fx.endFrame()
    end
end)

do -- hit-stop must end
    Fx.reset()
    Fx.rowBonus(1, 1000)
    check(Fx.holding(), "the top bonus holds the world")
    for _ = 1, 40 do Fx.advance() end
    check(not Fx.holding(), "and the hold always releases")
end

do -- the shake toggle is honoured
    Fx.reset()
    Fx.allowShake = false
    Fx.pop(100, 34, 100)
    local log = run("beginFrame with shake disabled", function() Fx.beginFrame() end)
    check(#log == 1 and log[1].args[1] == 0 and log[1].args[2] == 0,
          "no jolt when shake is off")
    Fx.allowShake = true
end

do -- popups are capped
    run("popups are capped", function()
        Fx.reset()
        for i = 1, 40 do Fx.popup(10, 10, "+" .. i) end
        Fx.drawPopups()
    end)
end

do -- the score counter rolls, never teleports
    Fx.reset(); Fx.resetScore()
    local first = Fx.score(20000)
    check(first < 20000, "the counter does not jump straight to the value")
    local prev, settled = first, false
    for _ = 1, 300 do
        local v = Fx.score(20000)
        check(v >= prev, "the counter never runs backwards")
        prev = v
        if v == 20000 then settled = true break end
    end
    check(settled, "and it does reach the real score", "stopped at " .. prev)
end

print("== nothing is drawn fully off-screen")

-- The firmware logs "inverted rect in LCD_addUpdateRect()" for every
-- primitive that lands entirely outside the screen. The first simulator run
-- produced 3,117 of them in 40 seconds -- from wrap-seam balloon knots and
-- the roller wipe's off-screen bands -- and no headless suite could see it.
-- This is that check: the x-extent of every primitive must intersect
-- [0, SCREEN_W).
local function xExtent(call)
    local a = call.args
    local n = call.name
    if n == "fillRect" or n == "drawRect" or n == "fillEllipseInRect" then
        if type(a[1]) ~= "number" or type(a[3]) ~= "number" then return nil end
        return a[1], a[1] + a[3]
    elseif n == "fillCircleAtPoint" or n == "drawCircleAtPoint" then
        if type(a[1]) ~= "number" or type(a[3]) ~= "number" then return nil end
        return a[1] - a[3], a[1] + a[3]
    elseif n == "fillTriangle" then
        if type(a[1]) ~= "number" then return nil end
        return math.min(a[1], a[3], a[5]), math.max(a[1], a[3], a[5])
    elseif n == "drawLine" then
        if type(a[1]) ~= "number" then return nil end
        return math.min(a[1], a[3]), math.max(a[1], a[3])
    end
    return nil
end

local function assertOnScreen(log, label)
    for _, c in ipairs(log) do
        local lo, hi = xExtent(c)
        if lo then
            if hi < 0 or lo >= Const.SCREEN_W then
                check(false, label,
                    ("%s spans x %.1f..%.1f, entirely off-screen"):format(
                        c.name, lo, hi))
                return
            end
            if hi < lo then
                check(false, label,
                    ("%s has a negative width (%.1f..%.1f)"):format(
                        c.name, lo, hi))
                return
            end
        end
    end
    check(true, label)
end

do
    -- Balloons parked on the wrap seam, at both edges.
    local rows = Rows.new()
    for _, off in ipairs({ -3, -9, 2, 8, 0 }) do
        rows.offset[1] = off
        rows.offset[2] = off
        rows.offset[3] = off
        local log = run("rows render at seam offset " .. off, function()
            Art.drawRows(rows)
        end)
        assertOnScreen(log, "seam offset " .. off .. " draws nothing off-screen")
    end

    -- The roller wipe sweeps in from off-screen and out the far side.
    Fx.reset()
    Fx.startWipe()
    for i = 1, 30 do
        local log = run("wipe frame " .. i, function() Fx.drawWipe() end)
        assertOnScreen(log, "wipe frame " .. i .. " draws nothing off-screen")
        Fx.advance()
    end

    -- The plank now travels by its raised end, so its far end hangs off the
    -- screen at the extremes. Nothing it draws may end up wholly off-screen.
    for _, dir in ipairs({ -999, 999 }) do
        for _, up in ipairs({ 1, -1 }) do
            local s = Seesaw.new()
            s.up = up
            s:moveBy(dir)
            local side = dir < 0 and "left" or "right"
            local log = run(("seesaw at the %s wall, up=%d"):format(side, up),
                function() Art.drawSeesaw(s, true) end)
            assertOnScreen(log, ("seesaw at the %s wall (up=%d) stays on screen")
                :format(side, up))
        end
    end

    -- A burst on an edge balloon throws its ticks past the wall.
    for _, bx in ipairs({ 1, 399, 0, 398 }) do
        Fx.reset()
        Fx.pop(bx, Const.ROW_Y[1], 100)
        for i = 1, 8 do
            local log = run("burst at x=" .. bx, function() Fx.drawBursts() end)
            assertOnScreen(log, ("burst at x=%d frame %d stays on-screen")
                :format(bx, i))
            Fx.advance()
        end
    end
end

print("== main.lua's own update loop")
do
    local loaded = {}
    function import(path)
        if path:match("^CoreLibs/") then return end
        if loaded[path] then return end
        loaded[path] = true
        dofile("source/" .. path .. ".lua")
    end

    local ok, err = pcall(dofile, "source/main.lua")
    check(ok, "main.lua loads and runs setup()", err and tostring(err))

    if ok then
        recorded = {}
        local frames = 0
        local okRun, runErr = pcall(function()
            for i = 1, 600 do
                local pressA = (i % 45 == 0)
                local pressB = (i % 97 == 0)
                playdate.buttonJustPressed = function(b)
                    return (pressA and b == playdate.kButtonA)
                        or (pressB and b == playdate.kButtonB)
                end
                playdate.buttonIsPressed = function(b)
                    return i % 30 < 10 and b == playdate.kButtonRight
                end
                playdate.getCrankPosition = function() return (i * 7) % 360 end
                playdate.isCrankDocked = function() return i % 137 == 0 end
                playdate.getCurrentTimeMilliseconds = function() return i * 33 end
                playdate.update()
                frames = frames + 1
            end
        end)
        check(okRun, "600 frames of the real update loop run clean",
              runErr and tostring(runErr))
        check(frames == 600, "all frames completed", "ran " .. frames)
        check(countOf(recorded, "clear") >= 600, "each frame cleared the screen")
    end
end

print()
if failures == 0 then
    print(("PASS  %d checks"):format(checks))
else
    print(("FAIL  %d of %d checks"):format(failures, checks))
    os.exit(1)
end
