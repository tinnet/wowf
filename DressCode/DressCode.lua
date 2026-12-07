-- DressCode: what your alts are wearing. BagBrother (the engine under Bagnon and
-- Bagnonium) saves every character's equipped items when they log in and when gear
-- changes, but only uses them for item counts in tooltips. This shows them: characters on
-- the left, the picked one's 19 slots on the right, laid out like the character sheet.
--
-- Read-only: nothing is saved by DressCode itself. A character shows up after it has
-- logged in once with BagBrother enabled.
local _, ns = ...
local Logic = ns.Logic

local ROW_HEIGHT = 20
local SLOT_SIZE = 32
local SLOT_STEP = 38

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

local window, listBox, headerText, statusText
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
    local text = ("Level %s %s"):format(c.level or "?", class)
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
    button.level:SetText(itemLevel and ("Item level %d"):format(itemLevel) or "")
end

local function showGear()
    if selected then
        local color = classColor(selected.class)
        local you = selected.name == playerKey() and " |cff999999(you)|r" or ""
        headerText:SetText(
            color:WrapTextInColorCode(selected.name)
                .. you
                .. "\n|cffbbbbbb"
                .. describe(selected)
                .. ", as of their last login|r"
        )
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
local function refresh()
    if not (window and window:IsShown()) then
        return
    end
    local db = _G["BrotherBags"] -- BagBrother's saved variable
    if type(db) ~= "table" then
        characters, selected = {}, nil
        headerText:SetText("")
        statusText:SetText(
            "|cffff5555BagBrother isn't loaded: turn on Bagnon or Bagnonium (and BagBrother).|r"
        )
        listBox:SetDataProvider(CreateDataProvider({}))
        showGear()
        return
    end

    local previous = selected
    characters = Logic.characters(db)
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
    statusText:SetText(
        #characters == 0 and "No characters saved yet: log in on each one once."
            or ("%d characters. Missing one? Log in on it once."):format(#characters)
    )
    if #characters == 0 then
        headerText:SetText("")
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
    button:SetPoint("TOPLEFT", 196 + (column - 1) * 200, -78 - (row - 1) * SLOT_STEP)
    button.slot = slot
    button.emptyTexture = emptyTexture

    button.name = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    button.name:SetPoint("TOPLEFT", button, "TOPRIGHT", 6, -3)
    button.name:SetWidth(150)
    button.name:SetJustifyH("LEFT")
    button.name:SetWordWrap(false)
    button.level = button:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    button.level:SetPoint("TOPLEFT", button.name, "BOTTOMLEFT", 0, -3)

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

local function createWindow()
    window = CreateFrame("Frame", "DressCodeWindow", UIParent, "BasicFrameTemplateWithInset")
    window:SetSize(600, 500)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    tinsert(UISpecialFrames, "DressCodeWindow") -- Escape closes it

    local title = window.TitleText or window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not window.TitleText then
        title:SetPoint("TOP", 0, -5)
    end
    title:SetText("DressCode: what your characters wear")

    listBox = CreateFrame("Frame", nil, window, "WowScrollBoxList")
    listBox:SetPoint("TOPLEFT", 14, -32)
    listBox:SetPoint("BOTTOMLEFT", 14, 30)
    listBox:SetWidth(150)
    local bar = CreateFrame("EventFrame", nil, window, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", listBox, "TOPRIGHT", 6, 0)
    bar:SetPoint("BOTTOMLEFT", listBox, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(ROW_HEIGHT)
    view:SetElementInitializer("Button", initRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(listBox, bar, view)

    statusText = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    statusText:SetPoint("BOTTOMLEFT", 16, 12)

    headerText = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    headerText:SetPoint("TOPLEFT", 196, -34)
    headerText:SetPoint("RIGHT", -16, 0)
    headerText:SetJustifyH("LEFT")
    headerText:SetSpacing(4)

    for _, s in ipairs(SLOTS) do
        createSlot(window, s[1], s[2], s[3])
    end

    window:SetScript("OnShow", refresh)
end

local function toggle()
    if not window then
        createWindow()
    end
    window:SetShown(not window:IsShown())
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, itemID)
    if event == "ITEM_DATA_LOAD_RESULT" then
        if waiting[itemID] then
            waiting[itemID] = nil
            refreshSoon()
        end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        refreshSoon() -- BagBrother saves the change on the same event; read it after
    end
end)
events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")

-- also listed in the minimap's addon menu (AddonCompartmentFunc in the .toc)
function DressCode_Toggle()
    toggle()
end

SLASH_DRESSCODE1 = "/dresscode"
SLASH_DRESSCODE2 = "/altgear"
SlashCmdList.DRESSCODE = function()
    toggle()
end
