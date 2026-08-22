-- CranKlown constants.
--
-- Plain Lua on purpose: this file must never touch the `playdate` global so the
-- headless tests can `dofile` it directly (CrankStax precedent).
--
-- Values marked ARCADE follow the Exidy Circus service manual (1977) or the
-- Circus Atari manual (CX2630); see the design notes for sources and for which game
-- each rule was taken from. Everything else is our tuning.

Const = {}

-- Screen and playfield. Full-width playfield with a top HUD strip, CrankBoom's
-- layout: the HUD is drawn LAST and owns y < HUD_H opaquely, so nothing in the
-- world may be placed where it matters above that line (the bug class that
-- clipped CrankBoom's bomber and CrankLander's earth).
Const.SCREEN_W = 400
Const.SCREEN_H = 240
Const.HUD_H    = 18

-- Balloon rows. Three rows scrolling horizontally, top row worth most.
Const.ROWS       = 3
Const.ROW_Y      = { 34, 56, 78 }   -- balloon centre per row
Const.BALLOON_R  = 9                -- collision + draw radius
Const.SLOT_PITCH = 25               -- horizontal spacing between balloon slots
Const.SLOTS      = 16               -- slots per row (16 * 25 = 400, wraps)

-- Row scroll: direction alternates per row so the field reads as layered.
-- Speeds are per-wave (see waves.lua); these are the direction signs.
Const.ROW_DIR = { 1, -1, 1 }

-- Clown flight.
Const.GRAVITY    = 0.115            -- px/frame^2 at 30fps
Const.WALL_LOSS  = 1.0              -- side walls reflect at full speed (arcade)
Const.CEIL_Y     = Const.HUD_H + 4  -- clowns bounce off the top of the tent
Const.MAX_VX     = 4.2
Const.CLOWN_R    = 7                -- body radius for balloon overlap

-- Seesaw. Crank is an absolute paddle: one full revolution sweeps the field
-- (CrankBoom's idiom -- accumulate getCrankPosition deltas, never
-- getCrankChange).
Const.DEG_PER_PX   = 360 / Const.SCREEN_W
Const.SEESAW_Y     = 218            -- plank surface
Const.PLANK_W      = 64
Const.END_W        = 26             -- landing zone at each end of the plank
Const.DPAD_SPEED   = 5              -- px/frame when steering with a docked crank

-- Launch physics: the lever arm is the skill layer. Landing on the very tip
-- launches the partner hardest; landing near the pivot barely lofts him.
-- outerness = distance of the landing point from the pivot, 0..1.
Const.LAUNCH_VY_MIN  = 5.7          -- inner catch: reaches the bottom row only
Const.LAUNCH_VY_MAX  = 6.9          -- tip catch: reaches the top row
-- Aim: launched vx = SEESAW_VX_GAIN * plank velocity + AIM_GAIN * signed
-- landing offset within the end zone. Both inputs are the player's.
Const.SEESAW_VX_GAIN = 0.55
Const.AIM_GAIN       = 0.16

-- A thud (landing on the flat of the plank) is a weak rebound with no
-- launch. It must still impart horizontal motion: the old rule multiplied vx
-- by 0.4, which decays to exactly zero after a few bounces, and a clown with
-- vx = 0 inside a band the raised end cannot reach bounces in one column
-- forever -- alive, unable to score, and unable to die. The kick points back
-- toward mid-field, which is also where the plank can do something with him.
Const.THUD_DAMP = 0.4
Const.THUD_KICK = 0.9
Const.THUD_MIN  = 0.6   -- floor on |vx|, so the two terms can never cancel

-- Falling too fast into the plank is still a catch -- the seesaw is a spring,
-- not a floor -- but a clown that misses the plank entirely splats.
Const.GROUND_Y = 232

-- The serve: a fresh clown dives from a side platform and you slide the
-- seesaw under him (ARCADE start rule -- the serve is itself a catch, not a
-- free toss). Sides alternate.
Const.PLATFORM_Y  = 120
Const.SERVE_VX    = 1.4

-- ARCADE scoring (Exidy manual): 20/50/100 per balloon bottom-to-top, a
-- row-clear bonus of 10x the balloon value, and 10 points per successful
-- jump. Row index 1 is the TOP row throughout the codebase.
Const.POP_SCORE   = { 100, 50, 20 }
Const.ROW_BONUS   = { 1000, 500, 200 }
Const.CATCH_SCORE = 10

-- Lives. 2600 default is 5 clowns; clearing the top row earns an extra clown
-- (Circus Atari's repeatable rule, chosen over the arcade's murky
-- once-per-game version), capped so the HUD stays one digit.
Const.LIVES      = 5
Const.LIVES_CAP  = 9

-- Difficulty ramps continuously (ARCADE: "speed increases progressively"):
-- every N row clears advances a wave, which loads faster row speeds and a
-- higher time scale.
Const.ESCALATE_EVERY = 3

-- Beyond the last authored wave the time scale keeps creeping, so the game
-- eventually outruns anyone and the wave number always corresponds to real
-- difficulty. Capped so the physics stay sane at the far end.
Const.OVERTIME_STEP  = 0.03
Const.MAX_TIME_SCALE = 3.0

-- Feedback tiers: ONE table drives shake, hit-stop and note count together
-- (CrankStax rule -- channels escalating at different thresholds read as
-- broken, not layered). Thresholds sit on the scoring table's real steps:
-- pops are 20..100, row bonuses 200..1000.
Const.POP_TIERS = {
    { min =    0, shake = 0, hold = 0, notes = 1 },
    { min =  100, shake = 2, hold = 0, notes = 2 },  -- top-row balloon
    { min =  200, shake = 4, hold = 4, notes = 3 },  -- a row bonus
    { min = 1000, shake = 6, hold = 10, notes = 4 }, -- the top-row bonus
}

function Const.popTier(score)
    local tier = Const.POP_TIERS[1]
    for _, t in ipairs(Const.POP_TIERS) do
        if score >= t.min then tier = t end
    end
    return tier
end

function Const.comma(n)
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end
