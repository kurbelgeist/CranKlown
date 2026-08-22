-- All drawing primitives. This file may touch the playdate global.
--
-- Look: a 1-bit big top. White ground, black ink, a scalloped canopy under
-- the HUD (which is also the ceiling the clown bounces off), tent posts at
-- the walls, a dotted ring floor.
--
-- Balloon rows are VALUE-CODED BY FILL, boldest = richest: top row (100 pts)
-- solid black, middle row (50) dithered, bottom row (20) outline only. Three
-- fills are separable at r=9 in 1-bit where five were not at CrankStax's
-- 26px; the row position double-codes it anyway. The player learns the
-- scoring table from the picture.

local gfx <const> = playdate.graphics

Art = {}

local DITHER <const> = { 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55 }

Art.fonts = {}

function Art.loadFonts()
    Art.fonts.label = gfx.font.new("fonts/Mini Sans")
    Art.fonts.value = gfx.getSystemFont(gfx.font.kVariantBold)
    Art.fonts.plain = gfx.getSystemFont()
end

--------------------------------------------------------------------------
-- Backdrop

function Art.drawBackdrop()
    -- Canopy: a row of scallops hanging from the HUD line; their underside
    -- is the ceiling the clown bounces off (Const.CEIL_Y).
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(0, 0, Const.SCREEN_W, Const.HUD_H)
    local n, w = 10, Const.SCREEN_W / 10
    for i = 0, n - 1 do
        gfx.fillEllipseInRect(i * w, Const.HUD_H - 4, w, 9)
    end

    -- Tent posts at the side walls.
    gfx.fillRect(0, Const.HUD_H, 3, Const.SCREEN_H - Const.HUD_H)
    gfx.fillRect(Const.SCREEN_W - 3, Const.HUD_H, 3,
                 Const.SCREEN_H - Const.HUD_H)

    -- The ring floor: a dotted line the clown must not reach.
    for x = 6, Const.SCREEN_W - 8, 8 do
        gfx.fillRect(x, Const.GROUND_Y + 4, 4, 2)
    end
end

-- The serve platforms, one per wall. The active one (next serve) gets a
-- little diving board.
function Art.drawPlatforms(activeSide)
    gfx.setColor(gfx.kColorBlack)
    local y = Const.PLATFORM_Y + Const.CLOWN_R
    gfx.fillRect(0, y, 16, 3)
    gfx.fillRect(Const.SCREEN_W - 16, y, 16, 3)
    if activeSide then
        local x = (activeSide > 0) and (Const.SCREEN_W - 22) or 16
        gfx.fillRect(x, y, 6, 2)
    end
end

--------------------------------------------------------------------------
-- Marquee ornament: the game's signature, shared by the title and the
-- results banner so the two screens read as one designed object.
--
-- Ink density carries value throughout CranKlown -- solid black is worth
-- most, 50% dither next, outline least (that is the balloon scoring table,
-- 100/50/20). The ornament follows the same rule: a lit bulb is solid, an
-- unlit one is an outline.

-- Bulbs around the outside of a rect, alternating lit/unlit and stepping one
-- position every few frames so the lights chase. `allLit` overrides for a
-- celebration -- that is the whole record treatment, rather than a second
-- ornament competing with this one.
-- Bulbs ring the OUTSIDE of the frame, offset clear of it. Sitting them on
-- the border put them in the same band as the awning stripes and the two
-- ornaments turned into a jumble.
-- The bulbs arch over the top and run down both sides, stopping short of the
-- bottom, where the scalloped cloth hangs -- bulbs there merged with the
-- fringe into one black band.
--
-- The points are walked around the PERIMETER in order (top left-to-right,
-- down the right, up the left) so that neighbouring bulbs are adjacent in
-- the list. Building them as top/bottom pairs instead gave every bulb on an
-- edge the same parity, so the whole top row lit and unlit together and the
-- chase could not travel.
function Art.bulbs(x, y, w, h, phase, allLit)
    local off = 6
    x, y, w, h = x - off, y - off, w + off * 2, h + off * 2
    -- Dense enough to read as a ring of lights. At a 17px pitch they looked
    -- like scattered dots, which is worse than no ornament at all.
    local nx = math.max(3, math.floor(w / 13))
    local ny = math.max(2, math.floor(h / 13))
    local sx, sy = w / nx, h / ny

    local pts = {}
    for i = ny - 1, 1, -1 do pts[#pts + 1] = { x, y + i * sy } end
    for i = 0, nx do pts[#pts + 1] = { x + i * sx, y } end
    for i = 1, ny - 1 do pts[#pts + 1] = { x + w, y + i * sy } end

    for i, p in ipairs(pts) do
        local lit = allLit or ((i + (phase or 0)) % 2 == 0)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(p[1], p[2], 3)   -- knock a hole in the ground
        gfx.setColor(gfx.kColorBlack)
        if lit then
            gfx.fillCircleAtPoint(p[1], p[2], 3)
        else
            gfx.drawCircleAtPoint(p[1], p[2], 3)
        end
    end
end

-- Text rendered into an image and blown up, because the Playdate's system
-- fonts do not scale. The results screen needs a real size jump between the
-- score and the stats under it -- drawn at the same size, the "hierarchy"
-- was imaginary.
function Art.bigText(text, cx, y, scale)
    local w, h = gfx.getTextSize(text)
    local img = gfx.image.new(w, h)
    gfx.pushContext(img)
    gfx.drawText(text, 0, 0)
    gfx.popContext()
    img:drawScaled(cx - (w * scale) // 2, y, scale)
end

-- A fringe of scallops hanging below an edge -- the same shape the big top's
-- canopy uses in drawBackdrop, so the marquee and the results banner read as
-- cloth belonging to the same tent.
-- Count is derived from the width, not passed in: fat scallops on a wide
-- banner read as a solid black bar rather than cloth.
function Art.scallops(x, y, w)
    gfx.setColor(gfx.kColorBlack)
    local count = math.max(4, math.floor(w / 16))
    local sw = w / count
    for i = 0, count - 1 do
        gfx.fillEllipseInRect(x + i * sw, y - 3, sw, 7)
    end
end

-- An admission ticket: a plate with a dashed tear line near each end. Used
-- for the start prompt instead of the portfolio's default blinking "Press A
-- to Start" line -- five siblings already use that, so it reads as neutral,
-- while a ticket is an artifact from this game's own world.
--
-- The first version bit semicircular notches out of the ends, but against a
-- white ground a white circle reads as a bump stuck ON the ticket rather
-- than a bite taken out of it. Tear lines say "ticket" unambiguously at this
-- size and cost two dashed strokes.
function Art.ticket(x, y, w, h)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(x, y, w, h)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(x, y, w, h)
    for _, tx in ipairs({ x + 12, x + w - 12 }) do
        for dy = 3, h - 3, 4 do
            gfx.fillRect(tx, y + dy, 1, 2)
        end
    end
end

--------------------------------------------------------------------------
-- Balloons

-- A balloon straddling the wrap seam is drawn twice, once per edge, so one
-- copy can land entirely off-screen. The firmware logs "inverted rect in
-- LCD_addUpdateRect()" for every such primitive -- 3,117 lines in the first
-- 40-second simulator run -- so every part is culled independently. The
-- glint and the knot are small and offset from the body, so either can fall
-- off the edge while the body is still partly visible.
local function visible(cx, half)
    return cx + half >= 0 and cx - half < Const.SCREEN_W
end

function Art.drawBalloon(x, y, row)
    local r = Const.BALLOON_R
    if not visible(x, r) then return end
    if row == 1 then
        gfx.setColor(gfx.kColorBlack)
        gfx.fillCircleAtPoint(x, y, r)
        -- a white glint so a solid disc still reads as a balloon
        if visible(x - r / 3, 2) then
            gfx.setColor(gfx.kColorWhite)
            gfx.fillCircleAtPoint(x - r / 3, y - r / 3, 2)
        end
    elseif row == 2 then
        gfx.setPattern(DITHER)
        gfx.fillCircleAtPoint(x, y, r)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawCircleAtPoint(x, y, r)
    else
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(x, y, r)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawCircleAtPoint(x, y, r)
    end
    if visible(x, 2) then
        gfx.setColor(gfx.kColorBlack)
        gfx.fillTriangle(x - 2, y + r + 3, x + 2, y + r + 3, x, y + r)
    end
end

function Art.drawRows(rows)
    local span = Const.SLOTS * Const.SLOT_PITCH
    for r = 1, Const.ROWS do
        local y = Const.ROW_Y[r]
        for i = 1, Const.SLOTS do
            if rows.slots[r][i] then
                local x = rows:slotX(r, i)
                Art.drawBalloon(x, y, r)
                -- a balloon straddling the wrap seam appears at both edges
                if x < Const.BALLOON_R then
                    Art.drawBalloon(x + span, y, r)
                elseif x > span - Const.BALLOON_R then
                    Art.drawBalloon(x - span, y, r)
                end
            end
        end
    end
end

--------------------------------------------------------------------------
-- The seesaw and the clowns

-- pose: "fly" (limbs out), "stand" (waiting on the plank), "dive" (arms
-- forward, the serve), "splat" (flat).
--
-- Culled when wholly off-screen: the plank now travels by its raised end, so
-- its lowered end -- and the clown waiting on it -- can sit past the wall,
-- and off-screen primitives make the firmware log an "inverted rect" every
-- frame.
function Art.drawClown(x, y, pose, vx)
    if x + 8 < 0 or x - 8 >= Const.SCREEN_W then return end
    gfx.setColor(gfx.kColorBlack)
    if pose == "splat" then
        gfx.fillEllipseInRect(x - 8, y - 3, 16, 6)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(x, y - 1, 1)
        return
    end

    -- head with a tiny hat
    gfx.fillCircleAtPoint(x, y - 5, 3)
    gfx.fillRect(x - 1, y - 10, 2, 3)
    -- body
    gfx.fillRect(x - 2, y - 3, 4, 6)
    if pose == "fly" then
        local lean = (vx or 0) > 0.3 and 1 or ((vx or 0) < -0.3 and -1 or 0)
        gfx.drawLine(x - 2, y - 2, x - 6, y - 6 + lean * 2)
        gfx.drawLine(x + 2, y - 2, x + 6, y - 6 - lean * 2)
        gfx.drawLine(x - 1, y + 3, x - 5, y + 7)
        gfx.drawLine(x + 1, y + 3, x + 5, y + 7)
    elseif pose == "dive" then
        local d = (vx or 0) >= 0 and 1 or -1
        gfx.drawLine(x, y - 2, x + 6 * d, y - 4)
        gfx.drawLine(x, y - 1, x + 6 * d, y - 2)
        gfx.drawLine(x - 1, y + 3, x - 4 * d, y + 7)
        gfx.drawLine(x + 1, y + 3, x - 2 * d, y + 8)
    else -- stand
        gfx.drawLine(x - 2, y - 2, x - 4, y + 1)
        gfx.drawLine(x + 2, y - 2, x + 4, y + 1)
        gfx.drawLine(x - 1, y + 3, x - 2, y + 7)
        gfx.drawLine(x + 1, y + 3, x + 2, y + 7)
    end
end

-- The plank is drawn tilted: the raised end is up TILT_PX, the other down.
local TILT_PX <const> = 7

function Art.drawSeesaw(seesaw, waiting)
    local half = Const.PLANK_W / 2
    local y = Const.SEESAW_Y
    local lx, rx = seesaw.x - half, seesaw.x + half
    local ly = y + (seesaw.up > 0 and TILT_PX or -TILT_PX)
    local ry = y + (seesaw.up > 0 and -TILT_PX or TILT_PX)

    gfx.setColor(gfx.kColorBlack)
    -- pivot
    gfx.fillTriangle(seesaw.x - 6, Const.GROUND_Y + 4,
                     seesaw.x + 6, Const.GROUND_Y + 4,
                     seesaw.x, y + 2)
    -- plank, with thickness
    gfx.fillPolygon(lx, ly, rx, ry, rx, ry + 4, lx, ly + 4)
    -- end caps so the landing zones read as zones
    gfx.fillRect(lx, ly - 2, Const.END_W, 2)
    gfx.fillRect(rx - Const.END_W, ry - 2, Const.END_W, 2)

    -- The waiting clown stands on the LOWERED end, which now hangs past the
    -- wall when the plank is pinned. Drawn only when the whole figure fits:
    -- a partly-off clown still puts individual limbs and his head wholly
    -- off-screen, and each one costs a firmware warning every frame.
    if waiting then
        local wx = seesaw:downX()
        if wx >= 10 and wx <= Const.SCREEN_W - 10 then
            local wy = (wx < seesaw.x) and ly or ry
            Art.drawClown(wx, wy - 8, "stand")
        end
    end
end
