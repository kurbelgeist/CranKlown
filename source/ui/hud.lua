-- The HUD strip: white on the black canopy band at the top. Drawn AFTER the
-- world (the band is opaque and would clip anything drawn into it -- the
-- CrankBoom/CrankLander bug class), but the band itself is painted by
-- Art.drawBackdrop so the scallops hang from it.
--
-- Font hierarchy (CrankStax identity lesson): Mini Sans for the small
-- stencil labels, system bold for the values the player actually reads.

local gfx <const> = playdate.graphics

Hud = {}

local function label(text, x, y)
    gfx.setFont(Art.fonts.label)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.drawText(text, x, y)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

local function value(text, x, y)
    gfx.setFont(Art.fonts.value)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.drawText(text, x, y)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
    return gfx.getTextSize(text)
end

-- A tiny clown-head icon for the lives row.
local function lifeIcon(x, y)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillCircleAtPoint(x, y, 3)
    gfx.fillRect(x - 1, y - 6, 2, 3)
end

function Hud.draw(game)
    -- Both readouts come from the SAME rolled value. Comparing the real
    -- score against `best` while showing the eased one made BEST read ahead
    -- of SCORE for the second or two the counter was catching up.
    local shown = Fx.score(game.score)
    label("SCORE", 8, 5)
    value(Const.comma(shown), 46, 1)

    label("BEST", 170, 5)
    value(Const.comma(math.max(game.best, shown)), 202, 1)

    label("WAVE", 280, 5)
    value(tostring(game.waveIndex), 314, 1)

    -- Lives: ONE clown head plus a count, not one head per clown. The
    -- top-row extra-clown rule pushes lives to 8 or 9 in a good run, and a
    -- growing row of icons ran left into the WAVE readout. A fixed-width
    -- readout cannot collide however long the run gets.
    local n = math.max(game.lives, 0)
    lifeIcon(Const.SCREEN_W - 36, 9)
    value("x" .. n, Const.SCREEN_W - 28, 1)
end
