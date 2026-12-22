-- CranKlown -- a Circus (Exidy, 1977) homage for Playdate.
--
-- main.lua is the only file that talks to the hardware: it gathers input into
-- a plain table, hands it to Game:tick, and maps the returned events to sound
-- and rendering. game.lua and model/* stay free of the `playdate` global,
-- which is what lets the whole rules engine be tested with plain `lua`.

import "CoreLibs/object"
import "CoreLibs/graphics"
import "CoreLibs/timer"

import "constants"
import "waves"
import "art"
import "sfx"
import "model/rows"
import "model/seesaw"
import "model/clown"
import "model/best_score"
import "game"
import "ui/fx"
import "ui/hud"
import "ui/title"

local pd <const> = playdate
local gfx <const> = pd.graphics

local game
local lastCrank = 0
local overlay = nil     -- { record = bool } once the run has ended

local function crankDelta()
    -- Absolute position with manual unwrapping, not getCrankChange: the
    -- seesaw is an absolute paddle and must not drift across docking.
    local pos = pd.getCrankPosition()
    local d = pos - lastCrank
    if d > 180 then
        d = d - 360
    elseif d < -180 then
        d = d + 360
    end
    lastCrank = pos
    return d
end

local function handle(events)
    for _, e in ipairs(events) do
        local k = e.kind
        if k == "pop" then
            Sfx.pop(e.row)
            Fx.pop(e.x, e.y, e.score)
        elseif k == "flip" then Sfx.flip(e.outerness)
        elseif k == "thud" then Sfx.thud()
        elseif k == "tilt" then Sfx.tilt()
        elseif k == "serve" then Sfx.serve()
        elseif k == "bounce" then Sfx.bounce()
        elseif k == "row_clear" then
            Sfx.rowClear(e.bonus)
            Fx.rowBonus(e.row, e.bonus)
        elseif k == "extra_clown" then
            Sfx.extraClown()
            Fx.banner("+1 CLOWN", 44)
        elseif k == "escalate" then
            Sfx.escalate()
            Fx.banner("FASTER!", 40)
        elseif k == "splat" then
            Sfx.splat()
            Fx.splat(e.x)
        elseif k == "start" then
            Sfx.start()
            overlay = nil
            Fx.reset()
            Fx.resetScore()
            Fx.startWipe()
        elseif k == "record" then
            Sfx.record()
            overlay = { record = true }
        elseif k == "gameover" then
            Sfx.gameOver()
            overlay = overlay or {}
            BestScore.save(game.best)
        end
    end
end

local function setup()
    gfx.setBackgroundColor(gfx.kColorWhite)
    Art.loadFonts()
    Sfx.init()
    lastCrank = pd.getCrankPosition()

    game = Game.new(math.random)
    game.best = BestScore.load()

    local menu = pd.getSystemMenu()
    menu:addCheckmarkMenuItem("screen shake", Fx.allowShake, function(on)
        Fx.allowShake = on
    end)
end

setup()

local function drawScene()
    gfx.clear(gfx.kColorWhite)
    if game.state == Game.STATE_TITLE then
        Screens.title(game)
        return
    end

    Fx.beginFrame()
    Art.drawBackdrop()
    Art.drawPlatforms(game.clown == nil and game.serveSide or nil)
    Art.drawRows(game.rows)
    Art.drawSeesaw(game.seesaw, true)
    if game.clown then
        local c = game.clown
        Art.drawClown(c.x, c.y, c.dive and "dive" or "fly", c.vx)
    elseif game.state == Game.STATE_PLAYING then
        -- The next clown fidgets on his platform until A calls him.
        local px = (game.serveSide > 0) and (Const.SCREEN_W - 10) or 10
        Art.drawClown(px, Const.PLATFORM_Y, "stand")
        if (pd.getCurrentTimeMilliseconds() // 400) % 2 == 0 then
            gfx.setFont(Art.fonts.plain)
            local t = "A: SERVE"
            local w = gfx.getTextSize(t)
            gfx.drawText(t, (Const.SCREEN_W - w) // 2, 130)
        end
    end
    Fx.drawBursts()
    Fx.drawCorpse()
    Hud.draw(game)          -- HUD after the world: the band is opaque
    Fx.drawPopups()
    Fx.endFrame()

    if game.state == Game.STATE_OVER and overlay then
        Screens.gameOver(game, overlay.record)
    end
end

function pd.gameWillResume()
    -- The crank may have turned while the system menu was open.
    lastCrank = pd.getCrankPosition()
end
pd.deviceDidUnlock = pd.gameWillResume   -- unlocking does not go through resume

-- Leaving mid-run (Home, sleep) keeps a record, on disk only: game over can
-- still announce it.
local function keep()
    if game.score > game.best then BestScore.save(game.score) end
end
pd.gameWillTerminate = keep
pd.deviceWillSleep = keep

function pd.update()
    -- Read the crank EVERY frame so lastCrank never goes stale; the delta is
    -- then dropped while docked or in hit-stop. Reading it only when used let
    -- the first frame after undocking or a hit-stop apply up to +-180 degrees.
    local crank = crankDelta()

    -- Hit-stop: hold the world so a big clear is actually seen before play
    -- moves on. Input is skipped for those frames on purpose -- the pause IS
    -- the feedback.
    if Fx.holding() then
        Fx.advance()
        drawScene()
        Fx.drawWipe()
        pd.timer.updateTimers()
        return
    end

    -- A docked crank reports no delta; the d-pad steers on its own and keeps
    -- working whether the crank is docked or not. There is deliberately no
    -- crank indicator: it covered the playfield, and with both controls
    -- always live it was never telling the player anything they needed.
    local events = game:tick({
        crank  = pd.isCrankDocked() and 0 or crank,
        left   = pd.buttonIsPressed(pd.kButtonLeft),
        right  = pd.buttonIsPressed(pd.kButtonRight),
        a      = pd.buttonJustPressed(pd.kButtonA),
        b      = pd.buttonJustPressed(pd.kButtonB),
    })
    handle(events)
    if game.state == Game.STATE_TITLE then overlay = nil end

    Fx.advance()
    drawScene()
    Fx.drawWipe()

    pd.timer.updateTimers()
end
