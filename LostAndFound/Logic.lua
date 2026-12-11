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
    [272260] = {
        name = "Lost Stalker",
        item = 281143,
        itemName = "Ira's Dagger",
        quest = 96137,
        color = { 1, 0.45, 0.2 },
    },
    [272291] = {
        name = "Lost Knight",
        item = 281147,
        itemName = "Grant's Shield",
        quest = 79362,
        color = { 0.3, 0.6, 1 },
    },
    [272273] = {
        name = "Lost Watcher",
        item = 281142,
        itemName = "Merrick's Bow",
        quest = 96138,
        color = { 0.35, 1, 0.35 },
    },
    [272284] = {
        name = "Lost Defender",
        item = 281145,
        itemName = "Silvia's Sword",
        quest = 79363,
        color = { 0.85, 0.45, 1 },
    },
}

-- Where each one spawns on Duskwood's map: { x, y (percent), radius (yards) } per cluster of
-- spawn points. From Polestar_QuestDB 0.4.5 (Npcs.lua, "uiMapID, frame, cluster count, x, y,
-- radius (yd) per cluster"; Polestar credits sniffed spawns from Forever's TrinityCore world
-- database), read 2026-12-10.
Logic.SPAWNS = {
    [272260] = { -- Lost Stalker, 37 spots
        { 48.4, 62.8, 75 },
        { 49.7, 17, 63 },
        { 9.3, 37.7, 65 },
        { 11.2, 51.2, 54 },
        { 32.4, 45.1, 56 },
        { 40.1, 22, 71 },
        { 52.7, 65.2, 65 },
        { 53.8, 60.5, 60 },
        { 11.1, 41.3, 63 },
        { 30.5, 50.5, 52 },
        { 56.9, 58.1, 55 },
        { 28.8, 32.7, 70 },
        { 42.6, 19.6, 62 },
        { 56.3, 62.6, 56 },
        { 67.3, 28.6, 66 },
        { 60.2, 19.9, 60 },
        { 12.1, 37, 59 },
        { 46.1, 66.3, 83 },
        { 59.8, 23.3, 74 },
        { 31.6, 29.8, 72 },
        { 52.5, 15.8, 66 },
        { 11.2, 55.6, 40 },
        { 62.5, 22.2, 48 },
        { 31.1, 34.6, 49 },
        { 68.3, 32.1, 61 },
        { 30.5, 54.5, 60 },
        { 32.6, 48.9, 45 },
        { 59.4, 59.2, 39 },
        { 61.1, 26.3, 73 },
        { 32.8, 40.6, 45 },
        { 13.7, 53.3, 39 },
        { 68.9, 26.4, 56 },
        { 31.4, 42, 25 },
        { 32.6, 53.2, 42 },
        { 55.8, 67, 53 },
        { 52.2, 18.5, 47 },
        { 70.2, 30, 41 },
    },
    [272291] = { -- Lost Knight, 26 spots
        { 20, 33.4, 65 },
        { 16.3, 37.7, 69 },
        { 13.8, 44.5, 83 },
        { 20.7, 38.1, 59 },
        { 22.5, 43.7, 55 },
        { 78.2, 69, 69 },
        { 23.8, 33.6, 55 },
        { 80.8, 60.5, 60 },
        { 24.2, 37.3, 54 },
        { 76.7, 32.4, 59 },
        { 24.3, 41.5, 44 },
        { 15.4, 47.9, 50 },
        { 16.3, 41.5, 55 },
        { 80.2, 65.6, 47 },
        { 17.3, 45.4, 53 },
        { 77.9, 35.8, 62 },
        { 78.8, 72.5, 47 },
        { 26.6, 33.3, 42 },
        { 80.8, 69.5, 34 },
        { 80.3, 33.4, 36 },
        { 81.2, 57.5, 32 },
        { 79.5, 31.5, 36 },
        { 16.4, 32.4, 48 },
        { 13.8, 34.9, 52 },
        { 78.2, 58.2, 74 },
        { 25.4, 30.1, 39 },
    },
    [272273] = { -- Lost Watcher, 23 spots
        { 15.4, 62, 79 },
        { 28.3, 64.4, 76 },
        { 30.5, 59.4, 91 },
        { 37.3, 72.2, 75 },
        { 62.6, 68.2, 66 },
        { 19.4, 62.4, 70 },
        { 61.5, 63.9, 74 },
        { 42.8, 69.4, 65 },
        { 32.2, 62.6, 77 },
        { 18.9, 58.6, 42 },
        { 41.2, 64.7, 67 },
        { 45.5, 66.8, 58 },
        { 73.9, 22.2, 45 },
        { 39, 74.3, 47 },
        { 76.6, 20.8, 48 },
        { 22.2, 60.5, 57 },
        { 63.5, 61, 63 },
        { 76.5, 23.4, 40 },
        { 73.6, 26, 37 },
        { 43.9, 63.4, 44 },
        { 44.2, 72.6, 39 },
        { 45.4, 70.1, 28 },
        { 80.5, 20, 1 },
    },
    [272284] = { -- Lost Defender, 17 spots
        { 60.4, 71, 81 },
        { 49, 74.1, 72 },
        { 18.6, 68.6, 85 },
        { 21.4, 65.3, 77 },
        { 22.4, 70.7, 60 },
        { 64, 69.2, 61 },
        { 72.9, 56, 91 },
        { 25.1, 66.8, 66 },
        { 76.7, 56.8, 68 },
        { 73.5, 52.3, 61 },
        { 52.6, 72.5, 55 },
        { 63, 73.3, 49 },
        { 51.7, 76.2, 67 },
        { 65.9, 71.9, 43 },
        { 76.7, 53.1, 43 },
        { 24.9, 70.2, 33 },
        { 74.6, 48.2, 22 },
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

---Where a spawn cluster goes on a map canvas, in canvas units.
---@param spot number[] { x, y (percent of Duskwood), radius (yards) }
---@param rect number[] { left, top, right, bottom }: Duskwood on the canvas's map (0 to 1; 0, 0, 1, 1
---when the map is Duskwood itself)
---@param w number the canvas's width
---@param h number its height
---@param yards number Duskwood's width in yards
---@param minSize number? the smallest diameter to draw, in canvas units
---@return number x the centre, from the canvas's left
---@return number y the centre, from its top
---@return number size the diameter
function Logic.Place(spot, rect, w, h, yards, minSize)
    local l, t, r, b = rect[1], rect[2], rect[3], rect[4]
    local x = (l + spot[1] / 100 * (r - l)) * w
    local y = (t + spot[2] / 100 * (b - t)) * h
    local size = 2 * spot[3] / yards * (r - l) * w
    if minSize and size < minSize then
        size = minSize
    end
    return x, y, size
end
