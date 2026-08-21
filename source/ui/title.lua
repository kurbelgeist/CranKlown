-- The title screen and the game-over plate.

local gfx <const> = playdate.graphics

Screens = {}

-- A plate that sizes itself from its lines (the CrankStax lesson: no caller
-- picks a height, so a plate can never clip its last line).
local function plate(lines, y)
    gfx.setFont(Art.fonts.value)
    local w = 0
    for _, l in ipairs(lines) do
        w = math.max(w, gfx.getTextSize(l.text))
    end
    local lineH = 20
    local h = #lines * lineH + 14
    local x = (Const.SCREEN_W - w) // 2 - 14
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(x, y, w + 28, h)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(x, y, w + 28, h)
    gfx.drawRect(x + 2, y + 2, w + 24, h - 4)
    for i, l in ipairs(lines) do
        gfx.setFont(l.font or Art.fonts.value)
        local tw = gfx.getTextSize(l.text)
        gfx.drawText(l.text, (Const.SCREEN_W - tw) // 2, y + 8 + (i - 1) * lineH)
    end
end

-- A centred white chip sized to its own text, so nothing can overflow its
-- box: the first title drew a fixed-width marquee and the tagline hung off
-- both edges. Returns the y below the chip so callers can stack.
local function chip(text, y, font, pad)
    gfx.setFont(font)
    local w, h = gfx.getTextSize(text)
    pad = pad or 8
    local x = (Const.SCREEN_W - w) // 2 - pad
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(x, y, w + pad * 2, h + pad)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(x, y, w + pad * 2, h + pad)
    gfx.drawText(text, x + pad, y + pad // 2)
    return y + h + pad, x, w + pad * 2
end

function Screens.title(game)
    gfx.clear(gfx.kColorWhite)
    Art.drawBackdrop()
    Art.drawPlatforms(1)

    -- A posed scene: the full balloon field up top, the seesaw at the
    -- bottom, clowns in the gaps either side of the marquee. The title used
    -- to show no balloons at all, which sold nothing about the game.
    Art.drawRows(Rows.new())
    Art.drawSeesaw(Seesaw.new(), true)
    Art.drawClown(58, 112, "fly", 1)
    Art.drawClown(342, 118, "fly", -1)

    -- Best goes on the canopy band, the HUD's own idiom, rather than into a
    -- fourth stacked chip that would crowd the seesaw.
    if game.best > 0 then
        gfx.setFont(Art.fonts.label)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        gfx.drawText("BEST " .. Const.comma(game.best), 8, 5)
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
    end

    -- Marquee: a striped awning sized to the name it carries. Sits BELOW the
    -- balloon rows (which end at ROW_Y[3] + r), not on top of them.
    local name = "C R A N K L O W N"
    gfx.setFont(Art.fonts.value)
    local nw = gfx.getTextSize(name)
    local mw = nw + 48
    local mx, my = (Const.SCREEN_W - mw) // 2, 94
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(mx, my, mw, 46)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(mx, my, mw, 46)
    local stripes = 12
    for i = 0, stripes - 1 do
        if i % 2 == 0 then
            gfx.fillRect(mx + i * (mw / stripes), my, mw / stripes, 8)
        end
    end
    gfx.drawText(name, (Const.SCREEN_W - nw) // 2, my + 16)

    -- Tagline and controls get their own chips below, so a long line can
    -- never collide with the marquee's frame.
    local y = chip("CRANK THE SEESAW - CATCH THE CLOWN - POP THE ROWS",
                   my + 50, Art.fonts.label, 6)
    chip("A serve    B tilt the plank    crank steers",
         y + 4, Art.fonts.plain, 6)
end

function Screens.gameOver(game, record)
    local lines = {
        { text = "THE SHOW IS OVER" },
        { text = "score  " .. Const.comma(game.score) },
        { text = record and "A NEW BEST!" or
                 ("best  " .. Const.comma(game.best)) },
        { text = "A: again", font = Art.fonts.plain },
    }
    plate(lines, 74)
end
