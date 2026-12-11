-- LostAndFound's rules: plain data in, plain data out, no game API calls, so tests/ can run
-- it under busted. LostAndFound.lua reads the game and calls in here.
local _, ns = ...
local Logic = {}
ns.Logic = Logic

local format, match, tonumber, type = string.format, string.match, tonumber, type

-- Duskwood's UiMap ID.
Logic.DUSKWOOD = 1431

-- The four Lost mobs in Duskwood. Each drops one heirloom of the Valor family, and that item
-- starts a quest. IDs from Polestar_QuestDB 0.4.5 (Items.lua: item -> the NPC it drops from;
-- Quests.lua: the quest it starts) and a RareScanner custom NPC list; names are English, the
-- game's own are used where it gives one.
Logic.MOBS = {
    [272260] = { name = "Lost Stalker", item = 281143, itemName = "Ira's Dagger", quest = 96137 },
    [272291] = { name = "Lost Knight", item = 281147, itemName = "Grant's Shield", quest = 79362 },
    [272273] = { name = "Lost Watcher", item = 281142, itemName = "Merrick's Bow", quest = 96138 },
    [272284] = {
        name = "Lost Defender",
        item = 281145,
        itemName = "Silvia's Sword",
        quest = 79363,
    },
}

---A creature's NPC ID from its GUID ("Creature-0-A-B-C-272260-00004F1A2B" is 272260), or nil
---for players, objects, pets and anything that isn't a GUID.
---@param guid any
---@return number?
function Logic.NpcID(guid)
    if type(guid) ~= "string" then
        return nil
    end
    local kind, id = match(guid, "^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
    if kind == "Creature" then
        return tonumber(id)
    end
    return nil
end

---Whether a mob's item is taken care of: the item is in your bags or bank, or its quest is in
---your log or done.
---@param have { count: number?, inLog: boolean?, completed: boolean? }
---@return boolean
function Logic.Done(have)
    return (have.count or 0) > 0 or have.inLog == true or have.completed == true
end

---Whether to listen for nameplates and the mouse at all: only in Duskwood, outside rest areas
---(Darkshire), and while something is still missing.
---@param mapID number? the player's UiMap
---@param resting boolean
---@param remaining number mobs still wanted
---@return boolean
function Logic.ShouldWatch(mapID, resting, remaining)
    return mapID == Logic.DUSKWOOD and not resting and remaining > 0
end

---Why it isn't watching, for /lostandfound; nil when it is.
---@return string?
function Logic.Idle(mapID, resting, remaining)
    if remaining == 0 then
        return "you have all four, nothing left to look for"
    elseif mapID ~= Logic.DUSKWOOD then
        return "only active in Duskwood"
    elseif resting then
        return "paused in rest areas (Darkshire)"
    end
    return nil
end

---A spot on a map (0 to 1) the way the game shows coordinates: "47.5, 65.6". Nil without one.
---@param x number?
---@param y number?
---@return string?
function Logic.Coords(x, y)
    if type(x) ~= "number" or type(y) ~= "number" then
        return nil
    end
    return format("%.1f, %.1f", x * 100, y * 100)
end

---The chat line for a sighting.
---@param name string the mob's name
---@param itemName string what it drops
---@param x number? where the player is
---@param y number?
---@return string
function Logic.Line(name, itemName, x, y)
    local coords = Logic.Coords(x, y)
    local line = format("%s nearby (drops %s)", name, itemName)
    if coords then
        line = line .. format(", you're at %s", coords)
    end
    return line
end
