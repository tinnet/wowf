local _, ns = ...
local Logic = {}

-- Treat only a positive answer as a conflict. Keep each read isolated in case
-- an optional addon changes its tables or its accessor throws during startup.
local function active(read, source)
    if type(source) ~= "table" then
        return false
    end
    local ok, result = pcall(read, source)
    return ok and result == true
end

local function polestarFastLoot(addon)
    -- The same check as Polestar's loot handler, including Lite Mode.
    local qol = addon.QoL
    return qol and type(qol.On) == "function" and qol.On("fastLoot")
end

local function leatrixFastLoot(saved)
    -- Leatrix installs its handler at login. Changes take effect on reload.
    return saved.FasterLooting == "On"
end

local function foreverFastLoot(api)
    local v1 = api.v1
    if type(v1) ~= "table" then
        return false
    end
    -- FastLoot became a part of Loot in 2.0. The parent alone isn't enough.
    if type(v1.IsPartEnabled) == "function" then
        local enabled = v1.IsPartEnabled("Loot", "fastLoot")
        if enabled ~= nil then
            return enabled
        end
    end
    return type(v1.IsModuleEnabled) == "function" and v1.IsModuleEnabled("FastLoot")
end

function Logic.conflicts(polestar, leatrix, forever)
    local names = {}
    if active(polestarFastLoot, polestar) then
        names[#names + 1] = "Polestar"
    end
    if active(leatrixFastLoot, leatrix) then
        names[#names + 1] = "Leatrix Plus"
    end
    if active(foreverFastLoot, forever) then
        names[#names + 1] = "Forever++"
    end
    if #names > 0 then
        return table.concat(names, ", ")
    end
end

if ns then
    ns.snapLootLogic = Logic
end
return Logic
