-- The effects layer: everything that makes an event land. All state here is
-- VIEW state -- the rules engine neither knows nor cares that it exists
-- (CrankStax pattern).
--
-- One tier table (Const.POP_TIERS) drives shake, hit-stop and note count
-- together. Do not escalate one channel without the others: a visual that
-- peaks at a different threshold from the audio reads as broken, not layered.
--
-- The scoring table spans 50x (a bottom balloon is 20, the top-row bonus is
-- 1000) and the feedback must span it too, or the game never teaches its own
-- value hierarchy (the CrankStax audit lesson).

local gfx <const> = playdate.graphics

Fx = {}

local popups = {}     -- floating score receipts
local bursts = {}     -- popped balloons: an expanding ring
local banners = {}    -- centred plates: FASTER!, +1 CLOWN
local corpse = nil    -- where the last clown splatted
local shake = 0
local hold = 0
local wipe = 0
local scoreShown = 0

Fx.allowShake = true

function Fx.reset()
    popups, bursts, banners = {}, {}, {}
    corpse = nil
    shake, hold, wipe = 0, 0, 0
end

function Fx.resetScore()
    scoreShown = 0
end

--------------------------------------------------------------------------
-- Queries

function Fx.holding()
    return hold > 0
end

-- Eases toward the real score so the counter rolls like a mechanical readout.
function Fx.score(actual)
    if actual < scoreShown then scoreShown = actual end
    local gap = actual - scoreShown
    if gap > 0 then
        scoreShown = scoreShown + math.max(1, gap * 0.22)
        if actual - scoreShown < 1 then scoreShown = actual end
    end
    return math.floor(scoreShown)
end

--------------------------------------------------------------------------
-- Events coming in

function Fx.startWipe()
    wipe = 26
end

function Fx.pop(x, y, score)
    bursts[#bursts + 1] = { x = x, y = y, t = 8 }
    Fx.popup(x, y - 6, "+" .. score)
    local tier = Const.popTier(score)
    if Fx.allowShake then shake = math.max(shake, tier.shake) end
end

function Fx.rowBonus(row, bonus)
    Fx.popup(Const.SCREEN_W / 2, Const.ROW_Y[row] + 8,
             "+" .. Const.comma(bonus))
    local tier = Const.popTier(bonus)
    if Fx.allowShake then shake = math.max(shake, tier.shake) end
    hold = math.max(hold, tier.hold)
end

function Fx.banner(text, frames)
    banners[#banners + 1] = { text = text, t = frames or 40 }
end

function Fx.splat(x)
    corpse = { x = x, t = 46 }
    if Fx.allowShake then shake = math.max(shake, 5) end
    hold = math.max(hold, 6)
end

function Fx.popup(x, y, text)
    if #popups >= 5 then table.remove(popups, 1) end
    popups[#popups + 1] = { x = x, y = y, vy = -0.8, text = text, ttl = 34 }
end

--------------------------------------------------------------------------
-- Per-frame

local SHAKE_TABLE <const> = { 3, -3, 2, -2, 2, -1, 1, 0 }

function Fx.beginFrame()
    if shake > 0 then
        shake = shake - 1
        local jolt = SHAKE_TABLE[shake + 1] or 0
        gfx.setDrawOffset(jolt, -jolt)
    else
        gfx.setDrawOffset(0, 0)
    end
end

function Fx.advance()
    if hold > 0 then hold = hold - 1 end
    if wipe > 0 then wipe = wipe - 1 end
    for i = #bursts, 1, -1 do
        bursts[i].t = bursts[i].t - 1
        if bursts[i].t <= 0 then table.remove(bursts, i) end
    end
    for i = #banners, 1, -1 do
        banners[i].t = banners[i].t - 1
        if banners[i].t <= 0 then table.remove(banners, i) end
    end
    if corpse then
        corpse.t = corpse.t - 1
        if corpse.t <= 0 then corpse = nil end
    end
end

-- Popped balloons burst as an expanding ring with escaping-air ticks.
function Fx.drawBursts()
    gfx.setColor(gfx.kColorBlack)
    for _, b in ipairs(bursts) do
        local r = Const.BALLOON_R + (8 - b.t) * 1.6
        gfx.drawCircleAtPoint(b.x, b.y, r)
        if b.t % 2 == 0 then
            for a = 0, 3 do
                local ang = a * 1.5708 + 0.7854
                local tx = b.x + math.cos(ang) * (r + 3) - 1
                -- A burst on a wrap-seam balloon throws ticks past the edge;
                -- fully off-screen primitives spam the firmware log.
                if tx + 2 >= 0 and tx < Const.SCREEN_W then
                    gfx.fillRect(tx, b.y + math.sin(ang) * (r + 3) - 1, 2, 2)
                end
            end
        end
    end
end

function Fx.drawCorpse()
    if corpse and corpse.t % 8 < 6 then
        Art.drawClown(corpse.x, Const.GROUND_Y + 1, "splat")
    end
end

-- Floating receipts: black text on a white chip (white-on-white was the
-- CrankStax invisible-receipt bug; our field is white too).
function Fx.drawPopups()
    for i = #popups, 1, -1 do
        local p = popups[i]
        p.ttl = p.ttl - 1
        if p.ttl <= 0 then
            table.remove(popups, i)
        else
            -- Stop under the canopy: a receipt that kept rising covered
            -- SCORE in the HUD band.
            p.y = math.max(p.y + p.vy, Const.HUD_H + 6)
            if p.ttl % 6 > 0 then
                local w = gfx.getTextSize(p.text)
                local x = math.max(4, math.min(p.x - w / 2 - 4,
                                               Const.SCREEN_W - w - 12))
                gfx.setColor(gfx.kColorWhite)
                gfx.fillRect(x, p.y, w + 8, 18)
                gfx.setColor(gfx.kColorBlack)
                gfx.drawRect(x, p.y, w + 8, 18)
                gfx.drawText(p.text, x + 4, p.y - 1)
            end
        end
    end

    for _, b in ipairs(banners) do
        if b.t % 8 < 6 then
            gfx.setFont(Art.fonts.value)
            local w = gfx.getTextSize(b.text)
            local x, y = (Const.SCREEN_W - w) // 2 - 8, 100
            gfx.setColor(gfx.kColorBlack)
            gfx.fillRect(x, y, w + 16, 22)
            gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
            gfx.drawText(b.text, x + 8, y + 2)
            gfx.setImageDrawMode(gfx.kDrawModeCopy)
        end
    end
end

-- CranKuro's roller wipe on run start.
local CHECK <const> = { 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55 }

function Fx.drawWipe()
    if wipe <= 0 then return end
    local progress = (26 - wipe) / 26
    local x = progress * (Const.SCREEN_W + 120) - 120
    -- The bar starts and ends fully off-screen; drawing it there costs a
    -- firmware "inverted rect" warning per frame, so cull each band.
    local function band(bx, bw, pattern)
        if bx + bw < 0 or bx >= Const.SCREEN_W then return end
        if pattern then gfx.setPattern(CHECK) else gfx.setColor(gfx.kColorBlack) end
        gfx.fillRect(bx, 0, bw, Const.SCREEN_H)
    end
    band(x, 60, false)
    band(x - 8, 8, true)
    band(x + 60, 8, true)
    gfx.setColor(gfx.kColorBlack)
end

function Fx.endFrame()
    gfx.setDrawOffset(0, 0)
end
