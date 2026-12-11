-- LostAndFound's map pins: a colored circle on the world map for each spawn area of a Lost mob
-- you still need (Logic.SPAWNS), sized to the area. Hover one for which mob it is.
--
-- Taint: Forever's gamepad interface reads the world map from secure code, so a value an addon
-- writes into the map's tables (a data provider, a pin from AcquirePin, a field set by calling a
-- map method) gets its protected calls blocked. So nothing here is added to the map: the circles
-- are frames of our own on the map's canvas, made with no parent and then set under it (the
-- gamepad interface hooks CreateFrame for parents on its open panels). They are plain frames
-- with OnEnter/OnLeave only, no clicks, so its navigation doesn't take them for buttons, and
-- clicks go through to the map. The map is only read (GetMapID, GetCanvas, sizes, frame levels).
-- Source of all that: Polestar 0.4.5's Nav/MapCanvas.lua and Core/Init.lua, which learned it
-- the hard way.
--
-- Cost: the frame that holds the circles has an OnUpdate, which the client only runs while the
-- map is open; each frame it reads the map's ID and size and redraws only when they changed.
-- Once you have all four items it is hidden for good.
--
-- OpenMap: in its stitched view the canvas belongs to the zone under the view and shows past
-- it, so Duskwood is placed on that zone's map through OpenMapAPI, while a zone is shown (not
-- zoomed out to a continent). Its controller and in-combat views draw on frames of their own:
-- no circles there.
local _, ns = ...
local Logic = ns.Logic
local MOBS, SPAWNS, DUSKWOOD = Logic.MOBS, Logic.SPAWNS, Logic.DUSKWOOD

local FILL_ALPHA = 0.35
local MIN_SIZE = 6 -- canvas units: the smallest circle drawn
local FALLBACK_YARDS = 2700 -- Duskwood's width, should C_Map not say
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local Pins = {}
ns.Pins = Pins

local map, canvas, host
local circles = {} -- { frame, id, spot }
local wanted = {} -- npcID -> true
local dirty = true
local last = {} -- what was drawn for: map ID, canvas size, OpenMap stitched

local function openMap()
    local O = rawget(_G, "OpenMapAPI")
    if
        type(O) == "table"
        and O.major == 1
        and type(O.IsStitched) == "function"
        and type(O.WorldFromMap) == "function"
        and type(O.MapFromWorld) == "function"
    then
        return O
    end
    return nil
end

local function stitched(O)
    if not O then
        return false
    end
    local ok, on = pcall(O.IsStitched)
    return ok and on == true
end

-- A point of Duskwood (0 to 1) on map `mapID`'s 0 to 1, through OpenMap's stitched world.
local function onMap(O, mapID, x, y)
    local ok, u, v = pcall(O.WorldFromMap, DUSKWOOD, x, y)
    if not (ok and type(u) == "number" and type(v) == "number") then
        return nil
    end
    local ok2, mx, my = pcall(O.MapFromWorld, mapID, u, v)
    if ok2 and type(mx) == "number" and type(my) == "number" then
        return mx, my
    end
    return nil
end

-- Duskwood's rectangle on the map shown, { l, t, r, b }, or nil where it isn't drawn.
local function duskwoodRect(mapID, O)
    if not mapID then
        return nil
    end
    if not O then
        return mapID == DUSKWOOD and { 0, 0, 1, 1 } or nil
    end
    if mapID ~= DUSKWOOD then
        local info = C_Map.GetMapInfo(mapID)
        if not (info and info.mapType == Enum.UIMapType.Zone) then
            return nil
        end
    end
    local l, t = onMap(O, mapID, 0, 0)
    local r, b = onMap(O, mapID, 1, 1)
    if not (l and t and r and b) or r <= l or b <= t then
        return nil
    end
    return { l, t, r, b }
end

local function frameLevel(O)
    local level = canvas:GetFrameLevel() + 1
    local levels = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
    local mapLevel = levels
        and levels.GetValidFrameLevel
        and levels:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION")
    if type(mapLevel) == "number" and mapLevel + 1 > level then
        level = mapLevel + 1
    end
    if O and type(O.ArtTopLevel) == "function" then
        local ok, top = pcall(O.ArtTopLevel)
        if ok and type(top) == "number" and top + 1 > level then
            level = top + 1
        end
    end
    return level
end

local function hideAll()
    for _, c in ipairs(circles) do
        c.frame:Hide()
    end
end

local function draw(mapID, w, h, O)
    local rect = duskwoodRect(mapID, O)
    if not rect or w <= 0 or h <= 0 then
        hideAll()
        return
    end
    local yards = C_Map.GetMapWorldSize(DUSKWOOD)
    if not yards or yards <= 0 then
        yards = FALLBACK_YARDS
    end
    host:SetFrameLevel(frameLevel(O))
    for _, c in ipairs(circles) do
        local f = c.frame
        if wanted[c.id] then
            local x, y, size = Logic.Place(c.spot, rect, w, h, yards, MIN_SIZE)
            f:ClearAllPoints()
            f:SetPoint("CENTER", host, "TOPLEFT", x, -y)
            f:SetSize(size, size)
            f:Show()
        else
            f:Hide()
        end
    end
end

local function onUpdate()
    local mapID = map:GetMapID()
    local w, h = canvas:GetWidth() or 0, canvas:GetHeight() or 0
    local O = openMap()
    local on = stitched(O)
    if
        not dirty
        and mapID == last.mapID
        and w == last.w
        and h == last.h
        and on == last.stitched
    then
        return
    end
    dirty = false
    last.mapID, last.w, last.h, last.stitched = mapID, w, h, on
    draw(mapID, w, h, on and O or nil)
end

local function showTooltip(self)
    local mob = MOBS[self.id]
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(mob.name, mob.color[1], mob.color[2], mob.color[3])
    GameTooltip:AddLine("Drops " .. mob.itemName .. ". Spawns somewhere in this circle.", 1, 1, 1)
    GameTooltip:Show()
end

local function newCircle(id, spot)
    local f = CreateFrame("Frame")
    f:SetParent(host)
    f:SetMouseMotionEnabled(true)
    f:SetMouseClickEnabled(false)
    f.id = id
    local fill = f:CreateTexture(nil, "ARTWORK")
    fill:SetAllPoints()
    fill:SetTexture("Interface\\Buttons\\WHITE8x8")
    fill:SetMask(MASK)
    local color = MOBS[id].color
    fill:SetVertexColor(color[1], color[2], color[3], FILL_ALPHA)
    f:SetScript("OnEnter", showTooltip)
    f:SetScript("OnLeave", GameTooltip_Hide)
    f:Hide()
    circles[#circles + 1] = { frame = f, id = id, spot = spot }
end

local function anyWanted()
    for _ in pairs(wanted) do
        return true
    end
    return false
end

local function build()
    if host or not WorldMapFrame then
        return
    end
    map = WorldMapFrame
    canvas = map:GetCanvas()
    host = CreateFrame("Frame")
    host:SetParent(canvas)
    host:SetAllPoints(canvas)
    for id, spots in pairs(SPAWNS) do
        for _, spot in ipairs(spots) do
            newCircle(id, spot)
        end
    end
    host:SetScript("OnUpdate", onUpdate)
    host:SetShown(anyWanted())
end

---The mobs to draw: npcID -> anything truthy, the ones still needed.
---@param set table
function Pins.SetWanted(set)
    wipe(wanted)
    for id in pairs(set) do
        wanted[id] = true
    end
    dirty = true
    if host then
        host:SetShown(anyWanted())
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" and name ~= "Blizzard_WorldMap" then
        return
    end
    build()
    if host then
        self:UnregisterAllEvents()
    end
end)
