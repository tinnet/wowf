-- Auctionator's public API quotes individual items, but doesn't list its keys.
-- Only read the live database while this character's browser is in use.
local _, ns = ...
local Logic = ns.priceLogic
local panel, search, status, list, details, tooltip, history, summary
local previous, nextPage, pageText
local settings, selected, source
local PAGE_SIZE = 11
local rows, results = {}, {}
local page = 1

local function database()
    local atr = ns.loadedGlobal("Auctionator", "Auctionator")
    if type(atr) ~= "table" or type(atr.Database) ~= "table" then
        return
    end
    local db = atr.Database.db
    if type(db) == "table" and not db.serialized then
        return db, atr
    end
end

local function money(value)
    return type(value) == "number" and GetMoneyString(value, true) or "-"
end

local function text(parent, font, value)
    local label = parent:CreateFontString(nil, "ARTWORK", font)
    label:SetText(value or "")
    return label
end

local function button(parent, caption, width, click)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(caption)
    b:SetScript("OnClick", click)
    return b
end

local function itemName(item)
    return item.group.name .. item.suffix
end

-- Detail view uses the full page width for the price and volume columns.
local function historyRow(row, data)
    if not row.cols then
        row:SetHeight(20)
        row.cols = {}
        for i, x in ipairs({ 4, 202, 360, 486 }) do
            local label = text(row, "GameFontHighlightSmall")
            label:SetPoint(i == 1 and "LEFT" or "RIGHT", row, "LEFT", x, 0)
            row.cols[i] = label
        end
    end
    for i, label in ipairs(row.cols) do
        label:SetFontObject(data.heading and "GameFontNormal" or "GameFontHighlightSmall")
        label:SetText(data[i])
    end
end

local function showDetails(item)
    local db, atr = database()
    local entry = db and db[item.key]
    if not atr or type(entry) ~= "table" then
        status:SetText("This price is no longer available.")
        return
    end
    selected = item
    search:ClearFocus()
    list:Hide()
    details:Show()
    local group = item.group
    local days = Logic.history(entry)
    local epoch = type(atr.Constants) == "table" and tonumber(atr.Constants.SCAN_DAY_0)
        or time({ year = 2020, month = 1, day = 1, hour = 0 })
    local age = days[1] and math.floor((time() - epoch) / 86400) - days[1].day
    local when = not age and ""
        or age <= 0 and "today"
        or age == 1 and "yesterday"
        or age .. " days ago"
    local sell = select(11, C_Item.GetItemInfo(group.itemID))
    summary.icon:SetTexture(group.icon)
    summary.name:SetText(itemName(item))
    local r, g, b = C_Item.GetItemQualityColor(group.quality or 1)
    summary.name:SetTextColor(r, g, b)
    summary.key:SetText("Item " .. group.itemID .. "   |   Auctionator key " .. item.key)
    summary.price:SetText("Last seen   " .. money(entry.m) .. "   |cffaaaaaa" .. when .. "|r")
    summary.vendor:SetText("Vendor   " .. money(sell))
    local data = {}
    local postings = _G["AUCTIONATOR_POSTING_HISTORY"]
    local posts = type(postings) == "table" and postings[item.key]
    if type(posts) == "table" and #posts > 0 then
        data[#data + 1] = { heading = true, "Your posts", "Each", "", "Quantity" }
        for i = #posts, 1, -1 do
            local post = posts[i]
            if type(post) == "table" then
                data[#data + 1] = {
                    type(post.time) == "number" and date("%b %d", post.time) or "?",
                    money(post.price),
                    "",
                    tostring(post.quantity or ""),
                }
            end
        end
    end
    data[#data + 1] = { heading = true, "Day", "Lowest", "Highest low", "Available" }
    for _, day in ipairs(days) do
        data[#data + 1] = {
            date("%b %d", epoch + day.day * 86400),
            money(day.low),
            money(day.high),
            tostring(day.available or ""),
        }
    end
    if #days == 0 then
        data[#data + 1] = { "No history", "", "", "" }
    end
    history:SetDataProvider(CreateDataProvider(data))
    tooltip:SetOwner(panel, "ANCHOR_NONE")
    tooltip:ClearAllPoints()
    local host = panel:GetParent()
    if host:GetRight() + 330 > UIParent:GetWidth() then
        tooltip:SetPoint("TOPRIGHT", host, "TOPLEFT", -4, 0)
    else
        tooltip:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
    end
    tooltip:SetItemByID(group.itemID)
    tooltip:Show()
end

-- Only the visible page gets widgets, money strings and item colors.
local function render()
    local pages = math.max(1, math.ceil(#results / PAGE_SIZE))
    page = math.min(pages, math.max(1, page))
    previous:SetEnabled(page > 1)
    nextPage:SetEnabled(page < pages)
    pageText:SetText(("%d / %d"):format(page, pages))
    for i, row in ipairs(rows) do
        local item = results[(page - 1) * PAGE_SIZE + i]
        row.item = item
        row:SetShown(item ~= nil)
        if item then
            row.icon:SetTexture(item.group.icon)
            row.label:SetText(itemName(item))
            local r, g, b = C_Item.GetItemQualityColor(item.group.quality or 1)
            row.label:SetTextColor(r, g, b)
            local entry = source[item.key]
            row.price:SetText(money(type(entry) == "table" and entry.m))
            row.mark:SetShown(item == selected)
        end
    end
end

local function back()
    tooltip:Hide()
    details:Hide()
    list:Show()
    render()
end

-- A scan can replace the database or add new keys. Snapshot only the keys,
-- then distribute item requests, variant preparation and searches over frames.
local groups, waiting, pending, build, filter
local dirty = true
local retryAt, reorderAt
local function beginSearch()
    if build or not groups then
        return
    end
    filter = { query = Logic.query(search:GetText()), cursor = 1, results = {} }
end

local function resolve(group, success)
    local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(group.itemID)
    if not name and success == nil then
        waiting[group.itemID] = group
        pending = pending + 1
        C_Item.RequestLoadItemDataByID(group.itemID)
        return
    end
    group.icon, group.quality = icon or 134400, quality
    Logic.prepare(group, name or ("Item %d"):format(group.itemID))
    groups[#groups + 1] = group
end

local function sortAndSearch()
    reorderAt = nil
    table.sort(groups, Logic.byName)
    beginSearch()
end

local function clearIndex()
    source, build, filter, groups, waiting, selected = nil, nil, nil, nil, nil, nil
    dirty, results, retryAt, reorderAt = true, {}, nil, nil
end

local function start()
    if not panel:IsVisible() or not settings.enabled then
        return
    end
    local db, atr = database()
    retryAt = nil
    if not db or not atr then
        if source then
            clearIndex()
            back()
        end
        status:SetText(
            _G["Auctionator"] and "Auctionator data unavailable."
                or "Enable Auctionator to see prices."
        )
        retryAt = GetTime() + 2
        return
    end
    if source == db and not dirty then
        return
    end
    source, dirty = db, false
    groups, waiting, pending, results = {}, {}, 0, {}
    selected, filter, reorderAt = nil, nil, nil
    page = 1
    back()
    local labels = type(atr.Utilities) == "table" and atr.Utilities.SuffixLabels
    build = {
        keys = {},
        byID = {},
        queue = {},
        cursor = 1,
        labels = type(labels) == "table" and labels or {},
    }
    for key, entry in pairs(db) do
        if type(entry) == "table" and type(entry.m) == "number" then
            build.keys[#build.keys + 1] = key
        end
    end
    status:SetText("Reading Auctionator prices…")
end

local function update()
    if not settings.enabled then
        return
    end
    if retryAt then
        if GetTime() >= retryAt then
            start()
        end
    elseif build then
        local b = build
        if b.keys then
            local stop = math.min(b.cursor + 1199, #b.keys)
            for i = b.cursor, stop do
                Logic.addKey(b.queue, b.byID, b.keys[i], b.labels)
            end
            b.cursor = stop + 1
            if stop == #b.keys then
                b.keys, b.byID, b.cursor = nil, nil, 1
            end
        else
            local stop = math.min(b.cursor + 95, #b.queue)
            for i = b.cursor, stop do
                resolve(b.queue[i])
            end
            b.cursor = stop + 1
            status:SetText(("Loading items   %d / %d"):format(stop, #b.queue))
            if stop == #b.queue then
                build = nil
                sortAndSearch()
            end
        end
    elseif filter then
        local stop = math.min(filter.cursor + 799, #groups)
        for i = filter.cursor, stop do
            Logic.appendMatches(filter.results, groups[i], filter.query)
        end
        filter.cursor = stop + 1
        if stop == #groups then
            results = filter.results
            filter = nil
            render()
            local count = #results == 0 and "No matches" or ("%d matches"):format(#results)
            status:SetText(count .. (pending > 0 and (" · %d loading"):format(pending) or ""))
        end
    elseif reorderAt and GetTime() >= reorderAt then
        sortAndSearch()
    end
end

local function turn(delta)
    page = page + delta
    render()
end

local function createResults()
    search = CreateFrame("EditBox", nil, list, "SearchBoxTemplate")
    search:SetSize(290, 22)
    search:SetPoint("TOPLEFT", 4, -2)
    search:HookScript("OnTextChanged", function()
        page = 1
        beginSearch()
    end)
    text(list, "GameFontDisableSmall", "Item name or ID"):SetPoint("LEFT", search, "RIGHT", 12, 0)
    text(list, "GameFontNormal", "Item"):SetPoint("TOPLEFT", 4, -34)
    text(list, "GameFontNormal", "Last price"):SetPoint("TOPRIGHT", -8, -34)
    for i = 1, PAGE_SIZE do
        local row = CreateFrame("Button", nil, list)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 0, -51 - (i - 1) * 22)
        row:SetPoint("RIGHT")
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(0, 0, 0, i % 2 == 1 and 0.24 or 0.08)
        row.mark = row:CreateTexture(nil, "BORDER")
        row.mark:SetAllPoints()
        row.mark:SetAtlas("Options_List_Active")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(19, 19)
        row.icon:SetPoint("LEFT", 4, 0)
        row.price = text(row, "GameFontHighlight")
        row.price:SetPoint("RIGHT", -8, 0)
        row.label = text(row, "GameFontHighlight")
        row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.label:SetPoint("RIGHT", row.price, "LEFT", -10, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            if IsModifiedClick() then
                local link = select(2, C_Item.GetItemInfo(self.item.group.itemID))
                if link and HandleModifiedItemClick(link) then
                    return
                end
            end
            showDetails(self.item)
        end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetItemByID(self.item.group.itemID)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        rows[i] = row
    end
    status = text(list, "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 4, 5)
    previous = button(list, "Previous", 78, function()
        turn(-1)
    end)
    previous:SetPoint("BOTTOMRIGHT", -176, 0)
    nextPage = button(list, "Next", 68, function()
        turn(1)
    end)
    nextPage:SetPoint("BOTTOMRIGHT")
    pageText = text(list, "GameFontNormalSmall")
    pageText:SetPoint("CENTER", previous, "RIGHT", 54, 0)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        turn(delta > 0 and -1 or 1)
    end)
end

local function createDetails()
    local returnButton = button(details, "Back to results", 112, back)
    returnButton:SetPoint("TOPRIGHT")
    summary = {}
    summary.icon = details:CreateTexture(nil, "ARTWORK")
    summary.icon:SetSize(40, 40)
    summary.icon:SetPoint("TOPLEFT", 0, -2)
    summary.name = text(details, "GameFontNormalLarge")
    summary.name:SetPoint("TOPLEFT", 50, -2)
    summary.name:SetWidth(345)
    summary.name:SetJustifyH("LEFT")
    summary.name:SetWordWrap(false)
    summary.key = text(details, "GameFontDisableSmall")
    summary.key:SetPoint("TOPLEFT", 50, -26)
    summary.price = text(details, "GameFontHighlight")
    summary.price:SetPoint("TOPLEFT", 0, -56)
    summary.vendor = text(details, "GameFontHighlight")
    summary.vendor:SetPoint("TOPRIGHT", 0, -56)
    history = CreateFrame("Frame", nil, details, "WowScrollBoxList")
    history:SetPoint("TOPLEFT", 0, -90)
    history:SetPoint("BOTTOMRIGHT", -18, 0)
    local bar = CreateFrame("EventFrame", nil, details, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", history, "TOPRIGHT", 6, 0)
    bar:SetPoint("BOTTOMLEFT", history, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(20)
    view:SetElementInitializer("Frame", historyRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(history, bar, view)
    tooltip =
        CreateFrame("GameTooltip", "NotGameTooltipPriceIsRight", details, "GameTooltipTemplate")
    tooltip:SetClampedToScreen(true)
end

local function sync()
    details:Hide()
    tooltip:Hide()
    list:SetShown(settings.enabled)
    if settings.enabled then
        panel:RegisterEvent("AUCTION_HOUSE_CLOSED")
        panel:RegisterEvent("ITEM_DATA_LOAD_RESULT")
        panel:SetScript("OnUpdate", update)
        render()
        start()
    else
        panel:UnregisterAllEvents()
        panel:SetScript("OnUpdate", nil)
        clearIndex()
        render()
        history:SetDataProvider(CreateDataProvider({}))
    end
end

ns.registerModule("PriceIsRight", "INV_Misc_Coin_02", function(db, pageInfo)
    settings, panel = db, pageInfo.frame
    if settings.enabled == nil then
        settings.enabled = false
    end
    local enabled = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    enabled:SetPoint("TOPLEFT", pageInfo.width - 195, 7)
    enabled.Text:SetText("Enable on this character")
    enabled.Text:SetFontObject("GameFontNormal")
    enabled:SetHitRectInsets(0, -enabled.Text:GetStringWidth(), 0, 0)
    enabled:SetChecked(settings.enabled)
    local hint = text(
        panel,
        "GameFontHighlight",
        "Enable PriceIsRight to search Auctionator’s saved prices by item name or ID and see price history and your listings."
    )
    hint:SetWidth(pageInfo.width - 40)
    hint:SetPoint("TOP", 0, -70)
    hint:SetSpacing(4)
    list = CreateFrame("Frame", nil, panel)
    details = CreateFrame("Frame", nil, panel)
    for _, view in ipairs({ list, details }) do
        view:SetPoint("TOPLEFT", 0, -36)
        view:SetPoint("BOTTOMRIGHT")
    end
    createResults()
    createDetails()
    enabled:SetScript("OnClick", function(self)
        settings.enabled = self:GetChecked()
        hint:SetShown(not settings.enabled)
        sync()
    end)
    hint:SetShown(not settings.enabled)
    panel:SetScript("OnShow", function()
        if settings.enabled then
            back()
            start()
        end
    end)
    panel:SetScript("OnHide", function()
        search:ClearFocus()
        tooltip:Hide()
    end)
    panel:SetScript("OnEvent", function(_, event, id, success)
        if event == "AUCTION_HOUSE_CLOSED" then
            dirty = true
            start()
        elseif waiting and waiting[id] then
            local group = waiting[id]
            waiting[id] = nil
            pending = pending - 1
            resolve(group, success == true)
            reorderAt = reorderAt or GetTime() + 0.5
        end
    end)
    sync()
end, true)

SLASH_PRICEISRIGHT1 = "/pir"
SLASH_PRICEISRIGHT2 = "/priceisright"
SlashCmdList.PRICEISRIGHT = function(msg)
    msg = msg:match("^%s*(.-)%s*$")
    if msg == "" and panel:IsVisible() then
        ns.hideToolbox()
        return
    end
    ns.showToolbox("PriceIsRight")
    if msg ~= "" then
        search:SetText(msg)
    end
    if settings.enabled then
        back()
        search:SetFocus()
    end
end
