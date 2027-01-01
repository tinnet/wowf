local _, ns = ...
local Logic = {}

-- The master switch applies to both Leatrix's Fizzle group and custom files.
function Logic.leatrixMutes(saved, id)
    if type(saved) ~= "table" or saved.MuteGameSounds ~= "On" then
        return false
    end
    if saved.MuteFizzle == "On" then
        return true
    end
    if type(saved.MuteCustomSoundList) == "table" then
        for _, item in ipairs(saved.MuteCustomSoundList) do
            if type(item) == "table" and tonumber(item.id) == id then
                return true
            end
        end
    end
    return false
end

-- An observed external change supersedes the saved setting until reload.
function Logic.owner(enabled, saved, id, observed)
    if observed == nil then
        observed = Logic.leatrixMutes(saved, id)
    end
    if observed then
        return "other"
    elseif enabled then
        return "toolbox"
    end
end

if ns then
    ns.noFizzleLogic = Logic
end
return Logic
