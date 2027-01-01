-- DressCode's reading of BagBrother's saved data (BrotherBags). Plain data, no game API,
-- so it's unit tested (tests/dresscode_spec.lua).
--
-- BrotherBags[realm][owner] is one table per character. On Forever "realm" is the
-- ruleset ("PvE", "PvP", "RP-PvE", ...) and the owner is "Name Surname". Guild banks are
-- owners whose name ends in "*", and BrotherBags.account is the warband bank. Older
-- BagBrother versions kept Forever characters under BrotherBags.forever until they log in
-- again. A character's equipped items are owner.equip[slot], slots 1-19 (no ammo).
local _, ns = ...
local Logic = {}
ns.dressCodeLogic = Logic

-- BagBrother saves an item as its link's payload ("6537:66::::::::17:...") or, when that
-- adds nothing, just the item ID ("1769"); stacks get ";count" appended. Anything that
-- isn't an item keeps its "type:" prefix. Returns something SetHyperlink and
-- C_Item.GetItemInfo take, or nil for an empty slot.
function Logic.link(saved)
    if type(saved) ~= "string" then
        return nil
    end
    saved = saved:match("^[^;]*")
    if saved:match("^%l+:") then
        return saved
    elseif saved:match("^%d+") then
        return "item:" .. saved
    end
end

function Logic.itemID(saved)
    local link = Logic.link(saved)
    return link and tonumber(link:match("^item:(%d+)"))
end

-- Every character BagBrother has saved gear for, highest level first, then by name.
function Logic.characters(db)
    local list = {}
    if type(db) ~= "table" then
        return list
    end
    for realm, owners in pairs(db) do
        if realm ~= "account" and type(owners) == "table" then
            for name, data in pairs(owners) do
                if
                    type(name) == "string"
                    and not name:find("%*$")
                    and type(data) == "table"
                    and type(data.equip) == "table"
                then
                    list[#list + 1] = {
                        name = name,
                        realm = tostring(realm),
                        class = data.class,
                        level = tonumber(data.level),
                        equip = data.equip,
                    }
                end
            end
        end
    end
    table.sort(list, function(a, b)
        local la, lb = a.level or 0, b.level or 0
        if la ~= lb then
            return la > lb
        elseif a.name ~= b.name then
            return a.name < b.name
        end
        return a.realm < b.realm
    end)
    return list
end

-- True when the characters come from more than one realm (ruleset), so the list should
-- say which is which.
function Logic.severalRealms(list)
    for i = 2, #list do
        if list[i].realm ~= list[1].realm then
            return true
        end
    end
    return false
end

-- Syndicator stores ammo at index 1, then equipment slots 1-19 at indices
-- 2-20. Normalize its character records without changing the source data.
function Logic.syndicatorGear(records)
    local db = {}
    for _, record in pairs(records) do
        local info = type(record) == "table" and record.details
        if
            type(info) == "table"
            and type(info.character) == "string"
            and type(record.equipped) == "table"
            and next(record.equipped)
            and not (type(info.show) == "table" and info.show.inventory == false)
        then
            local realm = info.realm or ""
            db[realm] = db[realm] or {}
            local equip = {}
            for slot = 1, 19 do
                local item = record.equipped[slot + 1]
                if type(item) == "table" then
                    local payload = type(item.itemLink) == "string"
                        and item.itemLink:match("|H(item:[^|]+)")
                    if payload or item.itemID then
                        equip[slot] = payload or tostring(item.itemID)
                    end
                end
            end
            db[realm][info.character] =
                { equip = equip, class = info.className, level = info.level }
        end
    end
    return db
end

function Logic.hasDressup(saved)
    return type(saved) == "table" and saved.EnhanceDressup == "On"
end
