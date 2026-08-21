-- Best score in playdate.datastore. Loads defensively: a datastore written by
-- an older build, or none at all, must not stop the game booting.
--
-- This is the one model file that touches the playdate global, so the
-- headless tests simply do not load it (CrankStax precedent).

BestScore = {}

local FILE = "cranklown_best"

function BestScore.load()
    local data = playdate.datastore.read(FILE)
    if type(data) == "table" and type(data.score) == "number" then
        return data.score
    end
    return 0
end

function BestScore.save(score)
    playdate.datastore.write({ score = score }, FILE)
end
