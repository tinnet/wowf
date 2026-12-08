-- NoFizzle: mutes the spell fizzle sounds that play when a cast fails ("not ready yet",
-- out of range, no mana). Turning off Sound_EnableErrorSpeech only stops the voice lines;
-- the game has no setting for these. MuteSoundFile is not in Blizzard's API docs, but
-- Forever addons (Leatrix Plus, LayerAnarchy) call it. Mutes are re-applied on every load.
-- Disable the addon and /reload (or relog) to hear them again.

-- File IDs of sound/spells/fizzle/fizzle<school>a.ogg.
local FIZZLES = {
    569772, -- FizzleHolyA
    569773, -- FizzleFireA
    569774, -- FizzleNatureA
    569775, -- FizzleFrostA
    569776, -- FizzleShadowA
}

for _, fileID in ipairs(FIZZLES) do
    MuteSoundFile(fileID)
end
