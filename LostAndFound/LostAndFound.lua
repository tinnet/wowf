-- LostAndFound: says when one of the four Lost mobs of Duskwood (the Valor family quests) is
-- near, with a sound, a line in chat, a banner, and a button that targets it. Pins.lua draws
-- where they spawn on the world map.
--
-- Cost: outside Duskwood, in a rest area (Darkshire), or once you have all four items, it
-- listens to nothing but zone and resting changes; with all four it stops even those until
-- the next login or /reload. Only in Duskwood does it look at nameplates, your target and
-- your mouseover, and then it's one GUID read and a table lookup each.
--
-- It sees what your enemy nameplates (V) and your mouse reach: these are ordinary mobs, so
-- the game marks them nowhere else.
local _, ns = ...
local Logic = ns.Logic
local MOBS = Logic.MOBS

local BUTTON = "LostAndFoundButton"
local SHOW_SECONDS = 60 -- how long the target button stays up after a sighting
local BANNER_SECONDS = 8

local function chat(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99LostAndFound|r: " .. msg)
end

-- issecretvalue only exists on clients with secret values; treat those as unknown.
local function plain(value)
    if issecretvalue and issecretvalue(value) then
        return nil
    end
    return value
end

local frame = CreateFrame("Frame")

local wanted = {} -- npcID -> MOBS entry, the ones whose item you still need
local remaining = 0
local watching = false
local alerted = {} -- GUID -> true: one alert per spawn, however often its nameplate comes back
local warnedPlates = false

---------------------------------------------------------------------------
-- Banner (plain frame: shown and hidden any time, combat included)
---------------------------------------------------------------------------
local banner = CreateFrame("Frame", nil, UIParent)
banner:SetSize(600, 40)
banner:SetPoint("TOP", UIParent, "TOP", 0, -120)
banner:SetFrameStrata("HIGH")
banner:Hide()
local bannerText = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
bannerText:SetAllPoints()
local bannerToken = 0

local function showBanner(text)
    bannerText:SetText(text)
    banner:Show()
    bannerToken = bannerToken + 1
    local token = bannerToken
    C_Timer.After(BANNER_SECONDS, function()
        if token == bannerToken then
            banner:Hide()
        end
    end)
end

---------------------------------------------------------------------------
-- Target button (secure: set up and shown only out of combat)
---------------------------------------------------------------------------
-- Anchored to UIParent on its own, not to the banner, so the banner stays unprotected.
local button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
button:SetSize(40, 40)
button:SetPoint("TOP", UIParent, "TOP", 0, -165)
button:SetFrameStrata("HIGH")
button:RegisterForClicks("LeftButtonUp")
button:SetAttribute("useOnKeyDown", false)
button:Hide()

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
label:SetPoint("TOP", button, "BOTTOM", 0, -4)
label:SetText("Click to target")

local shown -- { id, name, at } of what the button targets, or nil
local pending -- a sighting that came in combat, set up when combat ends
local hideAfterCombat = false

local function needRegen()
    if pending or hideAfterCombat then
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
    end
end

local function hideButton()
    if InCombatLockdown() then
        hideAfterCombat = true
    else
        button:Hide()
        button:SetAttribute("type", nil)
        shown, hideAfterCombat = nil, false
    end
    needRegen()
end

local function showButton(id, name)
    if InCombatLockdown() then
        pending = { id = id, name = name, at = GetTime() }
        needRegen()
        return
    end
    pending = nil
    local mob = MOBS[id]
    icon:SetTexture(C_Item.GetItemIconByID(mob.item) or 134400)
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", "/targetexact " .. name)
    button:Show()
    local at = GetTime()
    shown, hideAfterCombat = { id = id, name = name, at = at }, false
    needRegen()
    C_Timer.After(SHOW_SECONDS, function()
        if shown and shown.at == at then
            hideButton()
        end
    end)
end

button:SetScript("PostClick", function()
    if not InCombatLockdown() then
        hideButton()
    end
end)

button:SetScript("OnEnter", function(self)
    if not shown then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(shown.name)
    GameTooltip:AddLine("Click to target. Drops " .. MOBS[shown.id].itemName .. ".", 1, 1, 1)
    GameTooltip:Show()
end)
button:SetScript("OnLeave", GameTooltip_Hide)

---------------------------------------------------------------------------
-- What you still need, and whether to listen
---------------------------------------------------------------------------
local function refreshWanted()
    remaining = 0
    for id, mob in pairs(MOBS) do
        local done = Logic.Done({
            count = C_Item.GetItemCount(mob.item, true),
            inLog = C_QuestLog.GetLogIndexForQuestID(mob.quest) ~= nil,
            completed = C_QuestLog.IsQuestFlaggedCompleted(mob.quest),
        })
        wanted[id] = not done and mob or nil
        if not done then
            remaining = remaining + 1
        end
    end
    ns.Pins.SetWanted(wanted)
    if shown and not wanted[shown.id] then
        hideButton()
    end
    if pending and not wanted[pending.id] then
        pending = nil
        needRegen()
    end
end

local function setWatching(on)
    if on == watching then
        return
    end
    watching = on
    if on then
        frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
        frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
        frame:RegisterEvent("PLAYER_TARGET_CHANGED")
        -- to notice the item drop or the quest, and stop looking for that one
        frame:RegisterEvent("BAG_UPDATE_DELAYED")
        frame:RegisterEvent("QUEST_ACCEPTED")
        frame:RegisterEvent("QUEST_TURNED_IN")
        if not warnedPlates and not C_CVar.GetCVarBool("nameplateShowEnemies") then
            warnedPlates = true
            chat("enemy nameplates are off (V), so I only notice the Lost on mouseover or target.")
        end
    else
        frame:UnregisterEvent("NAME_PLATE_UNIT_ADDED")
        frame:UnregisterEvent("UPDATE_MOUSEOVER_UNIT")
        frame:UnregisterEvent("PLAYER_TARGET_CHANGED")
        frame:UnregisterEvent("BAG_UPDATE_DELAYED")
        frame:UnregisterEvent("QUEST_ACCEPTED")
        frame:UnregisterEvent("QUEST_TURNED_IN")
    end
end

local function playerMap()
    return C_Map.GetBestMapForUnit("player")
end

local function update()
    refreshWanted()
    setWatching(Logic.ShouldWatch(playerMap(), IsResting(), remaining))
    if remaining == 0 then
        -- all four found: nothing to do until the next login or /reload
        frame:UnregisterEvent("PLAYER_ENTERING_WORLD")
        frame:UnregisterEvent("ZONE_CHANGED_NEW_AREA")
        frame:UnregisterEvent("PLAYER_UPDATE_RESTING")
    end
end

---------------------------------------------------------------------------
-- Sightings
---------------------------------------------------------------------------
local function alert(id, name)
    local mob = MOBS[id]
    PlaySound(SOUNDKIT.RAID_WARNING)
    showBanner(name .. " is near!")
    local x, y
    local map = playerMap()
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    if pos then
        x, y = pos:GetXY()
    end
    chat(Logic.Line(name, mob.itemName, x, y))
    showButton(id, name)
end

local function sighting(unit)
    local guid = plain(UnitGUID(unit))
    local id = Logic.NpcID(guid)
    if not (guid and id and wanted[id]) or alerted[guid] then
        return
    end
    if plain(UnitIsDead(unit)) == true then
        return
    end
    alerted[guid] = true
    alert(id, plain(UnitName(unit)) or MOBS[id].name)
end

frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "NAME_PLATE_UNIT_ADDED" then
        sighting(arg1)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        sighting("mouseover")
    elseif event == "PLAYER_TARGET_CHANGED" then
        sighting("target")
    elseif event == "PLAYER_REGEN_ENABLED" then
        if hideAfterCombat then
            hideButton()
        end
        local p = pending
        if p then
            pending = nil
            if GetTime() - p.at < SHOW_SECONDS and wanted[p.id] then
                showButton(p.id, p.name)
            end
        end
        needRegen()
    else
        update()
    end
end)

frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("PLAYER_UPDATE_RESTING")

---------------------------------------------------------------------------
-- /lostandfound: what's left and whether it's listening
---------------------------------------------------------------------------
SLASH_LOSTANDFOUND1 = "/lostandfound"
SLASH_LOSTANDFOUND2 = "/laf"
SlashCmdList.LOSTANDFOUND = function()
    refreshWanted()
    local left = {}
    for id, mob in pairs(MOBS) do
        if wanted[id] then
            left[#left + 1] = mob.name .. " (" .. mob.itemName .. ")"
        end
    end
    table.sort(left)
    if #left > 0 then
        chat("still looking for: " .. table.concat(left, ", ") .. ".")
    end
    local why = Logic.Idle(playerMap(), IsResting(), remaining)
    chat(why and ("not listening: " .. why .. ".") or "listening for nameplates and your mouse.")
end
