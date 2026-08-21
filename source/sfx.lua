-- Sound. One synth per voice so overlapping cues do not cut each other off
-- (CrankStax pattern).
--
-- Pops are pitched BY ROW using the same hierarchy as the fill coding: the
-- top row rings highest. The splat quotes Chopin's Funeral March, which is
-- what the Exidy cabinet actually played on a miss (and Chopin is long out
-- of copyright).

local snd <const> = playdate.sound

Sfx = {}

local voices = {}

local function voice(name, waveform)
    if not voices[name] then
        voices[name] = snd.synth.new(waveform)
    end
    return voices[name]
end

function Sfx.init()
    voice("pop", snd.kWaveTriangle):setADSR(0, 0.04, 0, 0.03)
    voice("boing", snd.kWaveSquare):setADSR(0, 0.06, 0.2, 0.08)
    voice("bad", snd.kWaveNoise):setADSR(0, 0.14, 0, 0.10)
    voice("chime", snd.kWaveTriangle):setADSR(0.01, 0.16, 0.3, 0.25)
    voice("dirge", snd.kWaveSquare):setADSR(0.01, 0.05, 0.6, 0.20)
    voice("tick", snd.kWaveSquare):setADSR(0, 0.012, 0, 0.01)
end

local function later(ms, fn)
    playdate.timer.performAfterDelay(ms, fn)
end

-- Row 1 = top = highest pitch, echoing the value hierarchy.
local POP_HZ <const> = { 784, 587, 440 }

function Sfx.pop(row)
    voice("pop"):playNote(POP_HZ[row] or 440, 0.35, 0.06)
end

-- The launch: a two-note boing rising with how hard the lever threw.
function Sfx.flip(outerness)
    local b = voice("boing")
    local base = 220 + 120 * (outerness or 0.5)
    b:playNote(base, 0.35, 0.06)
    later(60, function() b:playNote(base * 1.5, 0.35, 0.10) end)
end

function Sfx.thud()
    voice("bad"):playNote(120, 0.3, 0.08)
end

function Sfx.tilt()
    voice("tick"):playNote(1480, 0.12, 0.02)
end

function Sfx.serve()
    local b = voice("boing")
    b:playNote(392, 0.3, 0.06)
    later(70, function() b:playNote(523, 0.3, 0.08) end)
end

function Sfx.bounce()
    voice("tick"):playNote(660, 0.10, 0.02)
end

-- Row fanfare scales with the tier table's note count -- the same thresholds
-- that drive shake and hit-stop (one-table rule).
local FANFARE <const> = { 523, 659, 784, 1047 }

function Sfx.rowClear(bonus)
    local notes = Const.popTier(bonus).notes
    local c = voice("chime")
    for i = 1, notes do
        local hz = FANFARE[i]
        local len = (i == notes) and 0.22 or 0.10
        if i == 1 then
            c:playNote(hz, 0.45, len)
        else
            later((i - 1) * 85, function() c:playNote(hz, 0.45, len) end)
        end
    end
end

function Sfx.extraClown()
    local c = voice("chime")
    c:playNote(1319, 0.4, 0.08)
    later(70, function() c:playNote(1568, 0.4, 0.16) end)
end

-- A warning, not a reward (the CrankStax escalate lesson).
function Sfx.escalate()
    local b = voice("boing")
    b:playNote(330, 0.35, 0.08)
    later(90, function() b:playNote(494, 0.35, 0.14) end)
end

-- The Exidy cabinet's miss music: the opening of Chopin's Funeral March.
function Sfx.splat()
    local d = voice("dirge")
    d:playNote(196, 0.5, 0.30)
    later(340, function() d:playNote(196, 0.5, 0.12) end)
    later(500, function() d:playNote(196, 0.5, 0.12) end)
    later(660, function() d:playNote(196, 0.5, 0.40) end)
end

function Sfx.record()
    local c = voice("chime")
    for i, hz in ipairs({ 523, 784, 1047, 1319 }) do
        later((i - 1) * 95, function()
            c:playNote(hz, 0.5, i == 4 and 0.4 or 0.12)
        end)
    end
end

function Sfx.gameOver()
    local c = voice("chime")
    c:playNote(330, 0.5, 0.16)
    later(150, function() c:playNote(220, 0.55, 0.5) end)
end

function Sfx.start()
    voice("chime"):playNote(880, 0.4, 0.18)
end
