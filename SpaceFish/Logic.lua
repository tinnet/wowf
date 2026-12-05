-- SpaceFish's plain logic: zone fishing levels and picking a pole. No game API here.
local _, ns = ...

local Logic = {}
ns.Logic = Logic

-- Fishing skill at which no fish get away, from timesaver.gg's WoW Forever fishing guide
-- (https://timesaver.gg/tools/wow-forever/professions/fishing, read 2026-12-05; it takes
-- zone levels from wow.gg's Forever data and adds 95). Not checked in game.
-- Zones by UiMap ID (wago.tools UiMap, build 1.60.1.71309).
Logic.ZONES = {
    -- 25
    [1426] = 25, -- Dun Morogh
    [1429] = 25, -- Elwynn Forest
    [1438] = 25, -- Teldrassil
    [1411] = 25, -- Durotar
    [1412] = 25, -- Mulgore
    [1420] = 25, -- Tirisfal Glades
    -- 75
    [1439] = 75, -- Darkshore
    [1457] = 75, -- Darnassus
    [1455] = 75, -- Ironforge
    [1432] = 75, -- Loch Modan
    [1421] = 75, -- Silverpine Forest
    [1453] = 75, -- Stormwind City
    [1413] = 75, -- The Barrens
    [1436] = 75, -- Westfall
    [1454] = 75, -- Orgrimmar
    [1456] = 75, -- Thunder Bluff
    [1458] = 75, -- Undercity
    -- 150
    [1440] = 150, -- Ashenvale
    [1431] = 150, -- Duskwood
    [1424] = 150, -- Hillsbrad Foothills
    [1433] = 150, -- Redridge Mountains
    [1442] = 150, -- Stonetalon Mountains
    [1437] = 150, -- Wetlands
    -- 225
    [1416] = 225, -- Alterac Mountains
    [1417] = 225, -- Arathi Highlands
    [1443] = 225, -- Desolace
    [1445] = 225, -- Dustwallow Marsh
    [1434] = 225, -- Stranglethorn Vale
    [1435] = 225, -- Swamp of Sorrows
    [1441] = 225, -- Thousand Needles
    -- 300
    [1447] = 300, -- Azshara
    [1448] = 300, -- Felwood
    [1444] = 300, -- Feralas
    [1450] = 300, -- Moonglade
    [1446] = 300, -- Tanaris
    [1425] = 300, -- The Hinterlands
    [1449] = 300, -- Un'Goro Crater
    [1422] = 300, -- Western Plaguelands
    -- 425 (more than the 300 cap: needs +125 from pole, lure and gear)
    [1428] = 425, -- Burning Steppes
    [1430] = 425, -- Deadwind Pass
    [1423] = 425, -- Eastern Plaguelands
    [1451] = 425, -- Silithus
    [1452] = 425, -- Winterspring
}

-- Dungeons by instance map ID (GetInstanceInfo's 8th return), same source.
Logic.INSTANCES = {
    [48] = 75, -- Blackfathom Deeps
    [36] = 75, -- The Deadmines
    [43] = 75, -- Wailing Caverns
    [189] = 225, -- Scarlet Monastery
    [349] = 300, -- Maraudon
    [109] = 300, -- Sunken Temple
    [289] = 425, -- Scholomance
    [329] = 425, -- Stratholme
    [309] = 425, -- Zul'Gurub
}

-- Spots that differ from their zone, by English subzone name, same source.
Logic.SUBZONES = {
    ["Jaguero Isle"] = 300, -- Stranglethorn Vale
    ["Bay of Storms"] = 425, -- Azshara
    ["Hetaera's Clutch"] = 425,
    ["Scalebeard's Cave"] = 425, -- Azshara
    ["Jademir Lake"] = 425, -- Feralas
}

-- Skill needed so no fish get away here, or nil when we have no data.
-- where = { mapID = uiMapID, instanceID = instance map ID or nil, subzone = name or nil }
function Logic.needed(where)
    if where.subzone and Logic.SUBZONES[where.subzone] then
        return Logic.SUBZONES[where.subzone]
    end
    if where.instanceID and Logic.INSTANCES[where.instanceID] then
        return Logic.INSTANCES[where.instanceID]
    end
    return where.mapID and Logic.ZONES[where.mapID] or nil
end

-- "ok" (no fish get away), "low" (some get away), or "unknown".
function Logic.verdict(skill, needed)
    if not skill or not needed then
        return "unknown"
    end
    return skill >= needed and "ok" or "low"
end

-- Fishing bonus of known poles (Classic item IDs and values; Forever may change them).
Logic.POLE_BONUS = {
    [6256] = 0, -- Fishing Pole
    [12225] = 3, -- Blump Family Fishing Pole
    [6365] = 5, -- Strong Fishing Pole
    [6366] = 15, -- Darkwood Fishing Pole
    [6367] = 20, -- Big Iron Fishing Pole
    [19022] = 25, -- Nat Pagle's Extreme Angler FC-5000
    [19970] = 35, -- Arcanite Fishing Pole
}

-- The best pole of a list of { itemID = n, ... } (first one wins a tie), or nil.
-- Unknown poles count as +0, so a known better one is preferred.
function Logic.bestPole(poles)
    local best, bestBonus
    for _, pole in ipairs(poles) do
        local bonus = Logic.POLE_BONUS[pole.itemID] or 0
        if not best or bonus > bestBonus then
            best, bestBonus = pole, bonus
        end
    end
    return best
end
