-- CrateExpectations: a small crate in the corner of every item a Waylaid Crate takes, on
-- any of Blizzard's item buttons (bags, bank, merchant, loot, mail, trade, guild bank,
-- auction house), and a tooltip line saying which shipments take it.
local _, ns = ...
local Logic = ns.crateLogic
local db

local ICON = "Interface\\Icons\\INV_Crate_01"
-- GlobalStrings' "Use:" in the client's language (not in the UI source or the annotations)
local USE = rawget(_G, "ITEM_SPELL_TRIGGER_ONUSE") or "Use:"

local index = {} -- item name -> { { shipment, count } }
local wanted = {} -- itemID -> that list, or false; nil while the name isn't loaded
local marks = setmetatable({}, { __mode = "k" }) -- button -> our mark frame
local shown = setmetatable({}, { __mode = "k" }) -- button -> itemID it last showed

-- What the crates take of this item, false if nothing, nil until its name has loaded.
local function lookup(itemID)
    local known = wanted[itemID]
    if known ~= nil then
        return known
    end
    local name = C_Item.GetItemNameByID(itemID)
    if not name then
        C_Item.RequestLoadItemDataByID(itemID)
        return nil
    end
    known = index[name] or false
    wanted[itemID] = known
    return known
end

local function newMark(button)
    local mark = CreateFrame("Frame", nil, button)
    mark:SetFrameLevel(button:GetFrameLevel() + 5)
    local edge = mark:CreateTexture(nil, "OVERLAY", nil, 6)
    edge:SetAllPoints()
    edge:SetColorTexture(0, 0, 0, 0.9)
    local icon = mark:CreateTexture(nil, "OVERLAY", nil, 7)
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    marks[button] = mark
    return mark
end

local function place(mark, button)
    local host = button.icon or button.Icon or button
    local size = math.max(8, math.floor((host:GetWidth() or 0) * db.size / 100 + 0.5))
    local corner = db.corner
    mark:SetSize(size, size)
    mark:ClearAllPoints()
    mark:SetPoint(
        corner,
        host,
        corner,
        corner:find("LEFT") and 1 or -1,
        corner:find("TOP") and -1 or 1
    )
end

local function mark(button, itemIDOrLink)
    if not db or type(button) ~= "table" or not button.GetObjectType then
        return
    end
    if button.IsForbidden and button:IsForbidden() then
        return
    end
    local itemID
    local kind = type(itemIDOrLink)
    if kind == "number" or kind == "string" then
        itemID = C_Item.GetItemInfoInstant(itemIDOrLink)
    end
    shown[button] = itemID
    local want = itemID and db.marks and lookup(itemID)
    local m = marks[button]
    if not want then
        if m then
            m:Hide()
        end
        return
    end
    m = m or newMark(button)
    place(m, button)
    m:Show()
end

-- Rebuilds the index and redraws every button we've marked or looked at.
local function refresh()
    index = Logic.index(Logic.SHIPMENTS, db.learned)
    wipe(wanted)
    for button, itemID in pairs(shown) do
        mark(button, itemID)
    end
end

-- A crate's tooltip lists its bundles: save any we didn't know.
local function learn(data)
    local lines = {}
    for i, line in ipairs(data.lines or {}) do
        local text = line.leftText
        if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
            lines[i] = Logic.plain(text)
        else
            lines[i] = ""
        end
    end
    local bundles = Logic.parseBundles(lines, USE)
    if #bundles == 0 or lines[1] == "" then
        return
    end
    local shipment = Logic.shipmentName(lines[1])
    local merged, changed = Logic.merge(db.learned[shipment], bundles)
    if changed then
        db.learned[shipment] = merged
        refresh()
    end
end

local function onTooltip(tooltip, data)
    if not db or not data or (tooltip.IsForbidden and tooltip:IsForbidden()) then
        return
    end
    learn(data)
    if not db.tooltip or type(data.id) ~= "number" then
        return
    end
    local list = lookup(data.id)
    if list then
        tooltip:AddLine("Waylaid Crate: " .. Logic.describe(list), 0.9, 0.7, 0.3, true)
    end
end

-- Preview the same mark used on item buttons, without needing an open bag.
local function createControls(frame, anchor)
    local preview = CreateFrame("Frame", nil, frame)
    preview:SetSize(60, 60)
    preview:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 32, -26)
    local icon = preview:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture("Interface\\Icons\\INV_Ore_Copper_01")
    local sample = newMark(preview)

    local function changed()
        for button, m in pairs(marks) do
            if m:IsShown() then
                place(m, button)
            end
        end
    end
    local function selected(corner)
        return db.corner == corner
    end
    local function selectCorner(corner)
        db.corner = corner
        changed()
    end
    local corner = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    corner:SetPoint("TOPLEFT", preview, "TOPRIGHT", 28, -4)
    corner:SetText("Corner")
    local menu = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
    menu:SetSize(184, 25)
    menu:SetPoint("LEFT", corner, "LEFT", 82, 0)
    menu:SetupMenu(function(_, root)
        root:CreateRadio("Top left", selected, selectCorner, "TOPLEFT")
        root:CreateRadio("Top right", selected, selectCorner, "TOPRIGHT")
        root:CreateRadio("Bottom left", selected, selectCorner, "BOTTOMLEFT")
        root:CreateRadio("Bottom right", selected, selectCorner, "BOTTOMRIGHT")
    end)

    local size = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    size:SetPoint("TOPLEFT", corner, "TOPLEFT", 0, -38)
    size:SetText("Size")
    local slider = CreateFrame("Frame", nil, frame, "MinimalSliderWithSteppersTemplate")
    ---@cast slider MinimalSliderWithSteppersTemplate
    slider:SetSize(184, 24)
    slider:SetPoint("LEFT", size, "LEFT", 82, 0)
    slider:Init(db.size, 20, 70, 10, {
        [MinimalSliderWithSteppersMixin.Label.Right] = function(value)
            return value .. "%"
        end,
    })
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(value)
        db.size = value
        changed()
    end)
    place(sample, preview)
end

ns.registerModule("CrateExpectations", "INV_Crate_01", function(settings, page)
    db = settings
    db.learned = db.learned or {}
    db.corner = db.corner or "BOTTOMLEFT"
    db.size = db.size or 40
    page.checkbox(
        "marks",
        "Mark items used in Waylaid Crates",
        "Show a small crate on ingredient icons in Blizzard's bags, bank, merchant, loot, mail, trade and auction windows.",
        refresh
    )
    local anchor = page.checkbox(
        "tooltip",
        "Show shipments in item tooltips",
        "List the shipments that accept the item and how many you need. Hover a crate to learn its bundles.",
        function() end
    )
    createControls(page.frame, anchor)
    refresh()
    page.frame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    page.frame:SetScript("OnEvent", function(_, _, id)
        for button, itemID in pairs(shown) do
            if itemID == id then
                mark(button, itemID)
            end
        end
    end)
end)

-- Nearly every item button goes through SetItemButtonQuality when it shows an item (or
-- nothing); the merchant calls the button's own method instead.
hooksecurefunc("SetItemButtonQuality", function(button, _, itemIDOrLink)
    mark(button, itemIDOrLink)
end)
hooksecurefunc("MerchantFrameItem_UpdateQuality", function(item, link)
    if item then
        mark(item.ItemButton, link)
    end
end)

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onTooltip)

SLASH_CRATEEXPECTATIONS1 = "/crates"
SlashCmdList.CRATEEXPECTATIONS = function()
    ns.showToolbox("CrateExpectations")
end
