local ADDON, ns = ...
local Logic = ns.Logic
local FISHING = C_Spell.GetSpellName(7620) or "Fishing"
local FISHING_SKILL = 356 -- skill line ID

-- Soft-target settings so "Interact with Target" picks up the bobber.
-- Previous values are stored in SavedVariables and restored on close.
local CVARS = {
    SoftTargetInteract = "3", -- always soft-target interactables
    SoftTargetInteractArc = "2", -- any direction
    SoftTargetInteractRange = "30", -- bobbers land up to ~20yd away
}

local db
local fishing = false -- currently channeling Fishing
local ticker

local events = CreateFrame("Frame")
local window, statusText, lureText, poleCheck
-- the player swapped weapons themselves while the window was open: leave theirs alone
local poleDeclined = false

local function isFishing(spellID)
    return spellID and C_Spell.GetSpellName(spellID) == FISHING
end

local function msg(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99SpaceFish|r: " .. text)
end

---------------------------------------------------------------------------
-- Secure cast button (only a secure button may cast spells for us)
---------------------------------------------------------------------------
local castButton =
    CreateFrame("Button", "SpaceFishCastButton", UIParent, "SecureActionButtonTemplate")
castButton:SetAttribute("type", "spell")
castButton:SetAttribute("spell", FISHING)
-- SecureActionButton_OnClick only acts on the phase that matches the "cast on key down"
-- setting, so registering both casts once per press and follows that setting live.
castButton:RegisterForClicks("AnyUp", "AnyDown")
-- left shown (but sizeless, so invisible) so binding clicks always reach it

---------------------------------------------------------------------------
-- CVars
---------------------------------------------------------------------------
-- SetCVar is blocked in combat (ADDON_ACTION_BLOCKED, seen 2026-11-22 closing the window
-- mid-fight), so both wait: PLAYER_REGEN_ENABLED calls syncCVars, and savedCVars stays in the
-- saved variables until a restore gets through.
local function applyCVars()
    if InCombatLockdown() or db.savedCVars then
        return -- already applied (and originals already saved)
    end
    db.savedCVars = {}
    for name, value in pairs(CVARS) do
        db.savedCVars[name] = C_CVar.GetCVar(name)
        C_CVar.SetCVar(name, value)
    end
end

local function restoreCVars()
    if InCombatLockdown() or not db.savedCVars then
        return
    end
    for name, value in pairs(db.savedCVars) do
        C_CVar.SetCVar(name, value)
    end
    db.savedCVars = nil
end

local function syncCVars()
    if window and window:IsShown() then
        applyCVars()
    else
        restoreCVars()
    end
end

---------------------------------------------------------------------------
-- Bindings (override bindings only; your saved keybinds are never changed)
---------------------------------------------------------------------------
local function setStatus()
    if not statusText then
        return
    end
    if InCombatLockdown() then
        statusText:SetText("|cffff5555In combat: Space is jump|r")
    elseif fishing then
        statusText:SetText("|cff55ff55Fishing: Space to reel in|r")
    else
        statusText:SetText("Ready: Space to cast")
    end
end

local function applyBindings()
    if InCombatLockdown() then
        setStatus()
        return -- PLAYER_REGEN_ENABLED will call us again
    end
    ClearOverrideBindings(events)
    if window and window:IsShown() then
        if fishing then
            SetOverrideBinding(events, true, "SPACE", "INTERACTTARGET")
        else
            SetOverrideBindingClick(events, true, "SPACE", "SpaceFishCastButton")
        end
        SetOverrideBinding(events, true, "SHIFT-SPACE", "JUMP")
    end
    setStatus()
end

---------------------------------------------------------------------------
-- Fishing pole swap (option "equipPole")
---------------------------------------------------------------------------
-- The weapons we took off are kept in db.poleSwaps (per character: SpaceFishDB is
-- account-wide) until they're back on, so a /reload or logout with the window open still
-- gets them back at the next login.
local pendingOffHand -- off hand to equip once the main hand has landed
-- a restore asked for before the pole had landed: done once it lands
local restoreOnLanding

local function getSaved()
    return db.poleSwaps and db.poleSwaps[UnitGUID("player")]
end

local function setSaved(saved)
    db.poleSwaps = db.poleSwaps or {}
    db.poleSwaps[UnitGUID("player")] = saved
end

local function isPole(item)
    if not item then
        return false
    end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(item)
    return classID == Enum.ItemClass.Weapon and subClassID == Enum.ItemWeaponSubclass.Fishingpole
end

local function polesInBags()
    local poles = {}
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            if itemID and isPole(itemID) then
                poles[#poles + 1] = { itemID = itemID }
            end
        end
    end
    return poles
end

-- Lure time left. A temporary enchant only counts as a lure on a pole: on a weapon
-- it's a poison or sharpening stone.
local function updateLure()
    if not lureText then
        return
    end
    if not isPole(GetInventoryItemID("player", INVSLOT_MAINHAND)) then
        lureText:SetText("|cffff5555No fishing pole equipped|r")
        return
    end
    local enchant = C_PaperDollInfo.GetTemporaryEnchantmentInfo(INVSLOT_MAINHAND)
    if enchant then
        local s = math.floor(enchant.remainingTimeMs / 1000)
        lureText:SetFormattedText("Lure: |cff55ff55%d:%02d|r", math.floor(s / 60), s % 60)
    else
        lureText:SetText("Lure: |cffff5555none|r")
    end
end

-- quiet: don't say there's no pole (after a fight, the window was already open)
local function equipPole(quiet)
    if not db.equipPole or poleDeclined or InCombatLockdown() or getSaved() then
        return
    end
    if isPole(GetInventoryItemID("player", INVSLOT_MAINHAND)) then
        return -- already holding one; nothing to put back later
    end
    local pole = Logic.bestPole(polesInBags())
    if not pole then
        if not quiet then
            msg("no fishing pole in your bags.")
        end
        return
    end
    pendingOffHand, restoreOnLanding = nil, nil
    setSaved({
        main = GetInventoryItemLink("player", INVSLOT_MAINHAND),
        off = GetInventoryItemLink("player", INVSLOT_OFFHAND),
        pole = pole.itemID,
    })
    C_Item.EquipItemByName(pole.itemID, INVSLOT_MAINHAND)
end

local function restoreWeapons()
    local saved = getSaved()
    if not saved then
        return
    end
    setSaved(nil)
    if GetInventoryItemID("player", INVSLOT_MAINHAND) ~= saved.pole then
        if GetInventoryItemLink("player", INVSLOT_MAINHAND) == saved.main then
            -- equipping is asynchronous: the pole hasn't landed yet, so put the weapons
            -- back once it does (PLAYER_EQUIPMENT_CHANGED)
            restoreOnLanding = saved
            return
        end
        -- they put something else on themselves; don't undo that
        poleDeclined = window and window:IsShown() or false
        return
    end
    if saved.main then
        -- the off hand follows on PLAYER_EQUIPMENT_CHANGED, once the main hand is in
        pendingOffHand = saved.off
        C_Item.EquipItemByName(saved.main, INVSLOT_MAINHAND)
    elseif saved.off then
        C_Item.EquipItemByName(saved.off, INVSLOT_OFFHAND)
    end
    -- nothing was in the main hand: the pole stays on
end

-- Opening equips the pole, closing (or a fight) puts the weapons back.
local function syncPole()
    if window and window:IsShown() and not InCombatLockdown() then
        equipPole(true)
    else
        restoreWeapons()
    end
end

---------------------------------------------------------------------------
-- Zone info (the "i" in the window's corner)
---------------------------------------------------------------------------
local function showZoneTooltip(owner)
    local subzone = GetSubZoneText()
    local where = {
        mapID = C_Map.GetBestMapForUnit("player"),
        instanceID = select(8, GetInstanceInfo()),
        subzone = subzone,
    }
    local needed = Logic.needed(where)
    -- C_SkillInfo is in Forever's API docs (SkillInfoDocumentation) but not in retail's,
    -- so the annotations lack it.
    ---@diagnostic disable-next-line: undefined-global
    local skill = C_SkillInfo.GetSkillLineInfoByID(FISHING_SKILL)
    local total = skill and skill.rank + skill.modifier

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local zone = GetZoneText()
    if subzone ~= "" and Logic.SUBZONES[subzone] then
        zone = subzone
    end
    GameTooltip:AddLine("Fishing in " .. (zone ~= "" and zone or "this zone"), 1, 1, 1)
    if needed then
        GameTooltip:AddDoubleLine("No getaways from", needed, nil, nil, nil, 1, 1, 1)
    else
        GameTooltip:AddLine("No level known for this zone.", 0.5, 0.5, 0.5)
    end
    if skill then
        -- green: nothing gets away; orange: some fish will
        local color = ({ ok = "55ff55", low = "ff8040" })[Logic.verdict(total, needed)] or "ffffff"
        local text = "|cff" .. color .. total .. "|r"
        if skill.modifier ~= 0 then
            text = string.format("|cff808080%d %+d =|r %s", skill.rank, skill.modifier, text)
        end
        GameTooltip:AddDoubleLine("Your skill", text)
    else
        GameTooltip:AddLine("You haven't learned Fishing.", 1, 0.33, 0.33)
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function createWindow()
    window = CreateFrame("Frame", "SpaceFishWindow", UIParent, "BasicFrameTemplateWithInset")
    window:SetSize(216, 118)
    window:SetPoint(
        db.point or "CENTER",
        UIParent,
        db.relativePoint or db.point or "CENTER",
        db.x or 0,
        db.y or 0
    )
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        db.point, db.relativePoint, db.x, db.y = point, relativePoint, x, y
    end)
    window:Hide()

    local title = window.TitleText or window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not window.TitleText then
        title:SetPoint("TOP", 0, -5)
    end
    title:SetText("SpaceFish")

    statusText = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    statusText:SetPoint("TOPLEFT", 14, -32)

    local hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", statusText, "BOTTOMLEFT", 0, -6)
    hint:SetText("Shift+Space: jump")

    lureText = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lureText:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -6)

    poleCheck = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
    poleCheck:SetSize(22, 22)
    poleCheck:SetPoint("TOPLEFT", lureText, "BOTTOMLEFT", -4, -2)
    poleCheck.Text:SetText("Swap to fishing pole")
    poleCheck:SetChecked(db.equipPole)
    poleCheck:SetScript("OnClick", function(self)
        db.equipPole = self:GetChecked()
        if db.equipPole then
            poleDeclined = false
            equipPole()
        else
            restoreWeapons()
        end
    end)
    poleCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Swap to fishing pole")
        GameTooltip:AddLine(
            "While this window is open, wear your best fishing pole. Closing it, "
                .. "or a fight starting, puts your weapons back.",
            1,
            1,
            1,
            true
        )
        GameTooltip:Show()
    end)
    poleCheck:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- help-i has a lot of empty margin; Blizzard shows it at 28-30px too
    local info = CreateFrame("Button", nil, window)
    info:SetSize(28, 28)
    info:SetPoint("TOPRIGHT", -6, -24)
    info:SetNormalTexture("Interface\\common\\help-i")
    info:SetHighlightTexture("Interface\\common\\help-i", "ADD")
    info:SetScript("OnEnter", showZoneTooltip)
    info:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    window:SetScript("OnShow", function()
        -- already channeling (cast from an action bar): Space should reel in, not recast
        fishing = isFishing(select(8, UnitChannelInfo("player"))) or false
        applyCVars()
        applyBindings()
        updateLure()
        poleDeclined = false
        equipPole()
        ticker = C_Timer.NewTicker(1, updateLure)
    end)
    window:SetScript("OnHide", function()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
        applyBindings() -- clears them (window is hidden)
        restoreCVars()
        restoreWeapons()
    end)

    -- Escape closes the window
    tinsert(UISpecialFrames, "SpaceFishWindow")
end

local function toggle()
    window:SetShown(not window:IsShown())
end

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------
local minimapButton

local function placeMinimapButton()
    local a = math.rad(db.minimapAngle or 200)
    local r = Minimap:GetWidth() / 2 + 10
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

-- Angles (degrees) of other small frames sitting around the minimap's rim:
-- other addons' minimap buttons and Blizzard's (mail, tracking, ...).
local function occupiedAngles()
    local mx, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local r = Minimap:GetWidth() / 2 * ms
    local angles = {}
    local function scan(parent)
        if not parent then
            return
        end
        for _, child in ipairs({ parent:GetChildren() }) do
            local cx, cy = child:GetCenter()
            if child ~= minimapButton and child:IsShown() and cx then
                local cs = child:GetEffectiveScale()
                local dx, dy = cx * cs - mx * ms, cy * cs - my * ms
                local dist = math.sqrt(dx * dx + dy * dy)
                local size = math.max(child:GetSize()) * cs
                if size < r and dist > r * 0.75 and dist < r * 1.6 then
                    angles[#angles + 1] = math.deg(math.atan2(dy, dx))
                end
            end
        end
    end
    scan(Minimap)
    scan(MinimapCluster)
    return angles
end

-- Put the button in the biggest free gap on the rim (ties go to the default spot).
local function autoPlaceMinimapButton()
    local taken = occupiedAngles()
    local bestAngle, bestGap = 200, -1
    for step = 0, 71 do
        local a = (200 + step * 5) % 360
        local gap = 180
        for _, t in ipairs(taken) do
            local d = math.abs((a - t + 180) % 360 - 180)
            gap = math.min(gap, d)
        end
        if gap > bestGap then
            bestAngle, bestGap = a, gap
        end
    end
    db.minimapAngle = bestAngle
    placeMinimapButton()
end

local function createMinimapButton()
    local b = CreateFrame("Button", "SpaceFishMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\Trade_Fishing")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    local function onDragUpdate()
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        db.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx))
        placeMinimapButton()
    end

    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", onDragUpdate)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnClick", toggle)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("SpaceFish")
        GameTooltip:AddLine("Click to toggle the fishing window.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move.", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    minimapButton = b
    placeMinimapButton()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
events:SetScript("OnEvent", function(_, event, arg1, _, spellID)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then
            return
        end
        SpaceFishDB = SpaceFishDB or {}
        db = SpaceFishDB
        if db.equipPole == nil then
            db.equipPole = false
        end
        restoreCVars() -- left over from a /reload or crash with the window open
        createWindow()
        createMinimapButton()
        events:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        if not db.minimapAngle then
            -- first run: wait for other addons to place their buttons, then avoid them
            C_Timer.After(2, autoPlaceMinimapButton)
        end
        if db.savedWeapons then
            -- 0.2.0 kept one account-wide entry; most likely this character's
            setSaved(db.savedWeapons)
            db.savedWeapons = nil
        end
        if getSaved() then
            -- logged out or reloaded with the pole on: put the weapons back once bags load
            C_Timer.After(2, syncPole)
        end
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        if isFishing(spellID) then
            fishing = true
            applyBindings()
        end
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if fishing then
            fishing = false
            applyBindings()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- last moment before combat lockdown: give Space back to jump, weapons back on
        ClearOverrideBindings(events)
        setStatus()
        restoreWeapons()
    elseif event == "PLAYER_REGEN_ENABLED" then
        syncCVars()
        applyBindings()
        syncPole()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if arg1 == INVSLOT_MAINHAND then
            local mainID = GetInventoryItemID("player", INVSLOT_MAINHAND)
            if restoreOnLanding then
                local saved = restoreOnLanding
                restoreOnLanding = nil
                if mainID == saved.pole then
                    -- the pole landed after the window closed or a fight began
                    setSaved(saved)
                    restoreWeapons()
                end
            elseif pendingOffHand then
                local off = pendingOffHand
                pendingOffHand = nil
                -- only once the weapon replaced the (two-handed) pole; if that equip
                -- failed, a stale off hand would knock the next pole off
                if not isPole(mainID) then
                    C_Item.EquipItemByName(off, INVSLOT_OFFHAND)
                end
            end
        end
        updateLure()
    elseif event == "PLAYER_LOGOUT" then
        restoreCVars() -- don't leave our soft-target settings behind
    end
end)

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")

-- also listed in the minimap's addon menu (AddonCompartmentFunc in the .toc)
function SpaceFish_Toggle()
    toggle()
end

SLASH_SPACEFISH1 = "/spacefish"
SlashCmdList.SPACEFISH = function(msg)
    if msg:lower():match("^%s*minimap") then
        autoPlaceMinimapButton() -- re-pick a free spot on the rim
    else
        toggle()
    end
end
