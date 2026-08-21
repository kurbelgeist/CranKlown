-- The title screen and the results banner.
--
-- IDENTITY: the big top. The title is a bulb-studded marquee under the tent;
-- the results screen is a banner hung from the canopy on two ropes. Both use
-- the same ornament vocabulary -- striped awning, scalloped fringe, chasing
-- bulbs -- so they read as one designed object rather than two plates.
--
-- Why not the obvious alternatives (a survey of the other twelve games):
--   * A nameplate between double rules with a deck line is CranKuro's
--     newspaper masthead. A circus playbill is one step away from it, so the
--     awning and scallops are what keep this distinct -- do not trade them
--     for rules.
--   * The centred, diamond-capped underline is Crankoids' AND CranKommand's.
--   * A black starfield ground is CranKest's, CrankLander's and
--     CrankAttack's. White paper with black ink is a real differentiator
--     here; do not flip it.
--   * A plain double-ruled rectangle as the whole game-over screen is
--     already CrankStax's and CrankBoom's, and was ours too. The ornament
--     has to appear on the results screen, or the game's best asset lives
--     only on a screen you see once.
--   * Seven siblings mark a record by swapping in the string "NEW BEST!".
--     Here the banner's bulbs all light instead -- the signature does the
--     celebrating, so no second ornament is needed.
--
-- Ink density is the value scale everywhere: solid black is worth most,
-- 50% dither next, outline least. That is the balloon scoring table
-- (100/50/20) reused as a design system.

local gfx <const> = playdate.graphics

Screens = {}

-- View-only frame clock, advanced by whichever screen is drawing. Drives the
-- bulb chase and the blink; the rules engine has no idea it exists.
local frame = 0

local BLINK <const> = 34        -- frames per on/off phase
local CHASE <const> = 6         -- frames per bulb step

local DIM <const> = { 0x88, 0x22, 0x88, 0x22, 0x88, 0x22, 0x88, 0x22 }  -- 25%

local function centred(text, y, font)
    gfx.setFont(font)
    local w = gfx.getTextSize(text)
    gfx.drawText(text, (Const.SCREEN_W - w) // 2, y)
    return w
end

--------------------------------------------------------------------------

function Screens.title(game)
    frame = frame + 1
    gfx.clear(gfx.kColorWhite)

    -- The world first: tent, balloon field, seesaw, two clowns in flight.
    -- The title used to show no balloons at all, which sold nothing.
    Art.drawBackdrop()
    Art.drawPlatforms(1)
    Art.drawRows(Rows.new())
    -- No waiting clown on the plank here: he stands where the controls line
    -- has to go, and the two flying clowns already carry the idea.
    Art.drawSeesaw(Seesaw.new(), false)
    Art.drawClown(40, 124, "fly", 1)
    Art.drawClown(360, 132, "fly", -1)

    -- Best rides the canopy band, the HUD's own idiom, so it needs no plate.
    if game.best > 0 then
        gfx.setFont(Art.fonts.label)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        gfx.drawText("BEST " .. Const.comma(game.best), 8, 5)
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
    end

    -- THE MARQUEE. Sized to the name it carries, never fixed-width: the
    -- first version was fixed and its tagline hung off both edges.
    local name = "C R A N K L O W N"
    gfx.setFont(Art.fonts.value)
    local nw, nh = gfx.getTextSize(name)
    local mw, mh = nw + 44, nh + 22
    -- Hangs IN FRONT of the balloon field rather than below it: the screen
    -- is only 240 tall, and stacking tent, marquee and three lines of type
    -- left everything crowded against everything else.
    local mx, my = (Const.SCREEN_W - mw) // 2, 100

    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(mx, my, mw, mh)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(mx, my, mw, mh)
    Art.scallops(mx, my + mh, mw)
    gfx.drawText(name, (Const.SCREEN_W - nw) // 2, my + 10)
    Art.bulbs(mx, my, mw, mh, frame // CHASE)

    -- One quiet line on bare paper. No box: three stacked outlined boxes was
    -- the templated look this screen is getting away from. The crank leads
    -- the pitch, as it does on every store page in the series.
    -- No tagline here. It and the controls line were both doing the job of
    -- "explain the game", and on a handheld you are already holding, telling
    -- the player which button does what beats selling them the premise --
    -- which the picture is making anyway. Three elements, one job each:
    -- the marquee identifies, the ticket invites, the footer instructs.
    gfx.setImageDrawMode(gfx.kDrawModeCopy)

    -- The ticket is always drawn and only its lettering blinks. Blinking the
    -- whole thing punched a hole in the composition every other second.
    gfx.setFont(Art.fonts.value)
    local t = "PRESS A"
    local tw, th = gfx.getTextSize(t)
    local tkw, tkh = tw + 44, th + 8
    Art.ticket((Const.SCREEN_W - tkw) // 2, 162, tkw, tkh)
    if (frame % (BLINK * 2)) < BLINK then
        gfx.drawText(t, (Const.SCREEN_W - tw) // 2, 162 + 4)
    end

    -- Small caps, and clear of the plank, which owns everything below 204.
    centred("A SERVE     B TILT THE PLANK     CRANK STEERS", 192,
            Art.fonts.label)
end

--------------------------------------------------------------------------

-- Label over value, in a fixed column. CrankLander's results pattern; no
-- sibling arcade title reports secondary stats, and CranKlown tracks four.
local function stat(label, value, cx, y)
    gfx.setFont(Art.fonts.label)
    local lw = gfx.getTextSize(label)
    gfx.drawText(label, cx - lw // 2, y)
    gfx.setFont(Art.fonts.value)
    local vw = gfx.getTextSize(value)
    gfx.drawText(value, cx - vw // 2, y + 11)
end

function Screens.gameOver(game, record)
    frame = frame + 1

    -- House lights down: veil the frozen field at 25% so the banner reads as
    -- lit. It used to sit on an undrained field and competed with it.
    gfx.setPattern(DIM)
    gfx.fillRect(0, 0, Const.SCREEN_W, Const.SCREEN_H)
    gfx.setColor(gfx.kColorBlack)

    -- Sized so the dimmed field still shows all round it. At 292x150 it
    -- filled the screen and read as a wall rather than a banner hung in a
    -- tent.
    local w, h = 244, 140
    local x, y = (Const.SCREEN_W - w) // 2, 48

    -- Ropes: the banner hangs from the canopy, which is what ties it to the
    -- tent instead of floating like a dialog box.
    gfx.drawLine(x + 24, Const.HUD_H, x + 24, y)
    gfx.drawLine(x + w - 24, Const.HUD_H, x + w - 24, y)

    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(x, y, w, h)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(x, y, w, h)
    Art.scallops(x, y + h, w)
    -- A record lights every bulb; otherwise they keep chasing. That IS the
    -- celebration -- no second ornament, and no seventh sibling swapping in
    -- the string "NEW BEST!" and calling it a treatment.
    Art.bulbs(x, y, w, h, frame // CHASE, record)

    -- Explicit vertical bands. Eyeballed offsets put the BEST line straight
    -- through the middle stat's value and the prompt on top of that.
    local HEAD, SCORE, STATS, BEST, PROMPT = 14, 28, 68, 100, 116

    centred(record and "A NEW BEST" or "THE SHOW IS OVER", y + HEAD,
            Art.fonts.label)

    -- The score is what this screen is about, so it is the biggest thing on
    -- it. Drawn scaled, because the system font has one size and the stats
    -- below would otherwise be exactly as loud as the headline number.
    Art.bigText(Const.comma(game.score), Const.SCREEN_W // 2, y + SCORE, 2)

    stat("BALLOONS", tostring(game.popped), x + w // 4, y + STATS)
    stat("ROWS", tostring(game.rowClears), x + w // 2, y + STATS)
    stat("WAVE", tostring(game.waveIndex), x + w - w // 4, y + STATS)

    if not record and game.best > 0 then
        centred("BEST " .. Const.comma(game.best), y + BEST, Art.fonts.label)
    end

    -- Inside the plate: below it the prompt sits on the dimmed field, black
    -- on a 25% veil, and is effectively invisible.
    if (frame % (BLINK * 2)) < BLINK then
        centred("A  AGAIN", y + PROMPT, Art.fonts.label)
    end
end
