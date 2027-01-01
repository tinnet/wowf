-- Read-only gear viewer for characters recorded by Syndicator or BagBrother.
local _, ns = ...
local Logic = ns.dressCodeLogic

local ROW_HEIGHT = 20
local SLOT_SIZE = 22
local SLOT_STEP = 25

-- slot name (for GetInventorySlotInfo's empty-slot texture), column, row
local SLOTS = {
    { "HeadSlot", 1, 1 },
    { "NeckSlot", 1, 2 },
    { "ShoulderSlot", 1, 3 },
    { "BackSlot", 1, 4 },
    { "ChestSlot", 1, 5 },
    { "ShirtSlot", 1, 6 },
    { "TabardSlot", 1, 7 },
    { "WristSlot", 1, 8 },
    { "HandsSlot", 2, 1 },
    { "WaistSlot", 2, 2 },
    { "LegsSlot", 2, 3 },
    { "FeetSlot", 2, 4 },
    { "Finger0Slot", 2, 5 },
    { "Finger1Slot", 2, 6 },
    { "Trinket0Slot", 2, 7 },
    { "Trinket1Slot", 2, 8 },
    { "MainHandSlot", 1, 9 },
    { "SecondaryHandSlot", 2, 9 },
    { "RangedSlot", 1, 10 },
}

local panel, listBox, headerText, statusText
local updateButton
local slotButtons = {} -- inventory slot ID -> button
local characters = {}
local selected -- the picked character's record from Logic.characters
local showRealm = false
local waiting = {} -- item IDs the client is loading
local refreshPending = false

local function playerKey()
    -- BagBrother keys Forever characters as "Name Surname" (UnitFullName's second value
    -- is the surname there, not a realm).
    local name, surname = UnitFullName("player")
    if surname and surname ~= "" then
        return name .. " " .. surname
    end
    return name
end

local function classColor(class)
    local color = class and C_ClassColor.GetClassColor(class)
    return color or HIGHLIGHT_FONT_COLOR
end

local function describe(c)
    local class = c.class and LOCALIZED_CLASS_NAMES_MALE[c.class] or ""
    local text = c.level and ("Level %s %s"):format(c.level, class) or class
    if showRealm then
        text = text .. " (" .. c.realm .. ")"
    end
    return text
end

---------------------------------------------------------------------------
-- The gear
---------------------------------------------------------------------------
local function showSlot(button)
    local saved = selected and selected.equip[button.slot]
    local link = Logic.link(saved)
    button.link = link
    if not link then
        SetItemButtonTexture(button, button.emptyTexture)
        SetItemButtonQuality(button, nil)
        button.name:SetText("")
        button.level:SetText("")
        return
    end

    local itemID = Logic.itemID(saved)
    local name, _, quality = C_Item.GetItemInfo(link)
    SetItemButtonTexture(button, select(5, C_Item.GetItemInfoInstant(link)))
    if not name then
        if itemID and not waiting[itemID] then
            waiting[itemID] = true
            C_Item.RequestLoadItemDataByID(itemID)
        end
        SetItemButtonQuality(button, nil)
        button.name:SetText("|cff999999Loading...|r")
        button.level:SetText("")
        return
    end
    SetItemButtonQuality(button, quality, link)
    local r, g, b = C_Item.GetItemQualityColor(quality or 1)
    button.name:SetText(name)
    button.name:SetTextColor(r, g, b)
    local itemLevel = C_Item.GetDetailedItemLevelInfo(link)
    button.level:SetText(itemLevel and tostring(itemLevel) or "")
end

local function showGear()
    if selected then
        local color = classColor(selected.class)
        local you = selected.name == playerKey() and " |cff999999(you)|r" or ""
        headerText:SetText(
            color:WrapTextInColorCode(selected.name) .. you .. "  " .. describe(selected)
        )
    else
        headerText:SetText("")
    end
    for _, button in pairs(slotButtons) do
        button:SetShown(selected ~= nil)
        if selected then
            showSlot(button)
        end
    end
end

---------------------------------------------------------------------------
-- The characters
---------------------------------------------------------------------------
local function readSyndicator(api)
    local records = {}
    for _, key in ipairs(api.GetAllCharacters()) do
        records[#records + 1] = api.GetCharacter(key)
    end
    return Logic.characters(Logic.syndicatorGear(records))
end

local function readGear()
    local syndicator = ns.loadedGlobal("Syndicator", "Syndicator")
    if type(syndicator) == "table" and type(syndicator.API) == "table" then
        local ok, list = pcall(readSyndicator, syndicator.API)
        if ok and #list > 0 then
            return list, "Syndicator"
        end
    end
    local bags = ns.loadedGlobal("BagBrother", "BrotherBags")
    if type(bags) == "table" then
        return Logic.characters(bags), "BagBrother"
    end
    return {}, nil
end

local function refresh()
    if not panel:IsVisible() then
        return
    end
    local previous = selected
    local source
    characters, source = readGear()
    showRealm = Logic.severalRealms(characters)
    selected = nil
    for _, c in ipairs(characters) do
        if previous and c.name == previous.name and c.realm == previous.realm then
            selected = c
        end
    end
    if not selected then
        -- start on an alt: the first character that isn't the one you're playing
        local me = playerKey()
        for _, c in ipairs(characters) do
            if c.name ~= me then
                selected = c
                break
            end
        end
        selected = selected or characters[1]
    end

    listBox:SetDataProvider(CreateDataProvider(characters), ScrollBoxConstants.RetainScrollPosition)
    if #characters == 0 then
        statusText:SetText(
            "No saved gear. Log in on each character with Syndicator or BagBrother enabled."
        )
    else
        statusText:SetText(source .. "  •  Gear from each character's last session")
    end
    showGear()
end

-- Item data arrives in bursts: redraw at most a few times a second.
local function refreshSoon()
    if refreshPending then
        return
    end
    refreshPending = true
    C_Timer.After(0.3, function()
        refreshPending = false
        refresh()
    end)
end

local function initRow(row, c)
    if not row.label then
        row:SetHeight(ROW_HEIGHT)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.mark = row:CreateTexture(nil, "BACKGROUND")
        row.mark:SetAllPoints()
        row.mark:SetColorTexture(1, 0.82, 0, 0.15)
        row.level = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        row.level:SetPoint("RIGHT", -4, 0)
        row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", 4, 0)
        row.label:SetPoint("RIGHT", row.level, "LEFT", -4, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            selected = self.character
            listBox:ForEachFrame(function(other)
                other.mark:SetShown(other.character == selected)
            end)
            showGear()
        end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.character.name)
            GameTooltip:AddLine(describe(self.character), 1, 1, 1)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end
    row.character = c
    row.label:SetText(classColor(c.class):WrapTextInColorCode(c.name))
    row.level:SetText(c.level and tostring(c.level) or "")
    row.mark:SetShown(c == selected)
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function createSlot(parent, slotName, column, row)
    local slot, emptyTexture = GetInventorySlotInfo(slotName)
    local button = CreateFrame("ItemButton", nil, parent)
    button:SetSize(SLOT_SIZE, SLOT_SIZE)
    button:SetPoint("TOPLEFT", 164 + (column - 1) * 180, -106 - (row - 1) * SLOT_STEP)
    button.slot = slot
    button.emptyTexture = emptyTexture

    button.name = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    button.name:SetPoint("LEFT", button, "RIGHT", 5, 0)
    button.name:SetWidth(117)
    button.name:SetJustifyH("LEFT")
    button.name:SetWordWrap(false)
    button.level = button:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    button.level:SetPoint("RIGHT", button, "LEFT", 171, 0)

    button:SetScript("OnEnter", function(self)
        if self.link then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function(self)
        -- shift-click links it in chat, ctrl-click tries it on
        local link = self.link and select(2, C_Item.GetItemInfo(self.link))
        if link and IsModifiedClick() then
            HandleModifiedItemClick(link)
        end
    end)
    slotButtons[slot] = button
end

local function createViewer(frame)
    panel = frame
    listBox = CreateFrame("Frame", nil, panel, "WowScrollBoxList")
    listBox:SetPoint("TOPLEFT", 0, -104)
    listBox:SetPoint("BOTTOMLEFT", 0, 0)
    listBox:SetWidth(136)
    local bar = CreateFrame("EventFrame", nil, panel, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", listBox, "TOPRIGHT", 6, 0)
    bar:SetPoint("BOTTOMLEFT", listBox, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(ROW_HEIGHT)
    view:SetElementInitializer("Button", initRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(listBox, bar, view)

    statusText = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    statusText:SetPoint("TOPLEFT", 0, -86)
    headerText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    headerText:SetPoint("TOPRIGHT", 0, -3)
    headerText:SetWidth(360)
    headerText:SetWordWrap(false)
    headerText:SetJustifyH("RIGHT")

    for _, slot in ipairs(SLOTS) do
        createSlot(panel, slot[1], slot[2], slot[3])
    end
    panel:SetScript("OnShow", refresh)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, itemID)
    if event == "PLAYER_LOGIN" then
        updateButton()
    elseif event == "ITEM_DATA_LOAD_RESULT" then
        if waiting[itemID] then
            waiting[itemID] = nil
            refreshSoon()
        end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        refreshSoon() -- Read after the bag addon processes the same event.
    end
end)
ns.registerModule("DressCode", "INV_Chest_Cloth_17", function(settings, page)
    local help = "Click the shirt to remove or restore all items on the preview."
    local _, description = page.checkbox(
        "allItems",
        "Show the All items button in the dressing room",
        help,
        function()
            updateButton()
        end
    )
    updateButton = function()
        -- Leatrix creates its All items action independently of the per-slot icons.
        local covered = Logic.hasDressup(ns.loadedGlobal("Leatrix_Plus", "LeaPlusDB"))
        ns.showDressCodeButton(settings.allItems and not covered)
        description:SetText(covered and "Leatrix Plus already provides this button." or help)
    end
    createViewer(page.frame)
    events:RegisterEvent("PLAYER_LOGIN")
    events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
end)

SLASH_DRESSCODE1 = "/dresscode"
SLASH_DRESSCODE2 = "/altgear"
SlashCmdList.DRESSCODE = function()
    if panel:IsVisible() then
        ns.hideToolbox()
    else
        ns.showToolbox("DressCode")
    end
end
