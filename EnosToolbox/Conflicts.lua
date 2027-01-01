local _, ns = ...
local Logic = {}
local features = {
    loot = {
        polestar = "fastLoot",
        leatrix = "FasterLooting",
        module = "Loot",
        part = "fastLoot",
        legacy = "FastLoot",
    },
    gossip = {
        polestar = "skipGossip",
        leatrix = "AutomateGossip",
        module = "QuestGivers",
        part = "autoGossip",
        legacy = "AutoGossip",
    },
}

-- Treat only a positive answer as a conflict. Keep each read isolated in case
-- an optional addon changes its tables or its accessor throws during startup.
local function active(read, source, feature)
    if type(source) ~= "table" then
        return false
    end
    local ok, result = pcall(read, source, feature)
    return ok and result == true
end

local function polestarEnabled(addon, feature)
    -- The same check as Polestar's own handlers, including Lite Mode.
    local qol = addon.QoL
    return qol and type(qol.On) == "function" and qol.On(feature.polestar)
end

local function leatrixEnabled(saved, feature)
    -- Leatrix keeps live edits private until reload or logout.
    return saved[feature.leatrix] == "On"
end

local function foreverEnabled(api, feature)
    local v1 = api.v1
    if type(v1) ~= "table" then
        return false
    end
    -- Forever++ merged modules into parts in 2.0. The parent alone isn't enough.
    if type(v1.IsPartEnabled) == "function" then
        local enabled = v1.IsPartEnabled(feature.module, feature.part)
        if enabled ~= nil then
            return enabled
        end
    end
    return type(v1.IsModuleEnabled) == "function" and v1.IsModuleEnabled(feature.legacy)
end

function Logic.conflicts(key, polestar, leatrix, forever)
    local feature = features[key]
    local names = {}
    if active(polestarEnabled, polestar, feature) then
        names[#names + 1] = "Polestar"
    end
    if active(leatrixEnabled, leatrix, feature) then
        names[#names + 1] = "Leatrix Plus"
    end
    if active(foreverEnabled, forever, feature) then
        names[#names + 1] = "Forever++"
    end
    if #names > 0 then
        return table.concat(names, ", ")
    end
end

if ns then
    function ns.conflicts(key)
        return Logic.conflicts(
            key,
            ns.loadedGlobal("Polestar", "Polestar"),
            ns.loadedGlobal("Leatrix_Plus", "LeaPlusDB"),
            ns.loadedGlobal("ForeverPlusPlus", "ForeverPlusPlusAPI")
        )
    end
end
return Logic
