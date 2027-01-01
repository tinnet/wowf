local _, ns = ...
local Logic = ns.rankUpLogic
local db, refreshPicker
-- action slots that hold the player's own spells: bars 1-6 plus class bonus bars
-- (pages 1-10), and MultiBar5-7 (pages 13-15). Pages 11-12 are override/possess bars.
local SLOT_RANGES = { { 1, 120 }, { 145, 180 } }
local BANK = Enum.SpellBookSpellBank.Player

local f = CreateFrame("Frame")
local pending = false -- a scan is queued (debounce)
local reportCompletion = false -- manual requests can join a queued or deferred scan

local function print_(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99RankUp|r: " .. msg)
end

-- spell name -> spellID of the highest rank in the spellbook
local function buildBestRanks()
    local best = {}
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            local item = C_SpellBook.GetSpellBookItemInfo(slot, BANK)
            if
                item
                and item.itemType == Enum.SpellBookItemType.Spell
                and item.spellID
                and not item.isPassive
                and not C_SpellBook.IsSpellBookItemLowRank(slot, BANK)
            then
                best[item.name] = item.spellID
            end
        end
    end
    return best
end

local function scan()
    pending = false
    if not db.enabled then
        reportCompletion = false
        return
    end
    if InCombatLockdown() then
        -- only listen for leaving combat while a scan is waiting on it
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if GetCursorInfo() then
        -- don't clobber whatever the player is dragging; try again shortly
        pending = true
        C_Timer.After(1, scan)
        return
    end

    local best = buildBestRanks()
    local ignore = db.ignore
    local updated = 0

    for _, range in ipairs(SLOT_RANGES) do
        for slot = range[1], range[2] do
            local kind, id = GetActionInfo(slot)
            if kind == "spell" and id then
                local name = C_Spell.GetSpellName(id)
                local newID = name and best[name]
                if
                    newID
                    and newID ~= id
                    and not ignore[name:lower()]
                    and not C_ActionBar.IsHighestSpellRank(id)
                then
                    local from, to = C_Spell.GetSpellSubtext(id), C_Spell.GetSpellSubtext(newID)
                    C_Spell.PickupSpell(newID)
                    PlaceAction(slot)
                    ClearCursor()
                    updated = updated + 1
                    print_(("%s: %s -> %s (slot %d)"):format(name, from or "?", to or "?", slot))
                end
            end
        end
    end

    if reportCompletion then
        reportCompletion = false
        if updated == 0 then
            print_("Scan complete. No upgrades needed.")
        else
            print_(
                ("Scan complete. Updated %d action bar %s."):format(
                    updated,
                    updated == 1 and "slot" or "slots"
                )
            )
        end
    end
end

local function queueScan(delay)
    if pending or not db.enabled then
        return
    end
    pending = true
    C_Timer.After(delay or 0.5, scan)
end

f:SetScript("OnEvent", function(_, event)
    if event == "LEARNED_SPELL_IN_SKILL_LINE" or event == "CHARACTER_POINTS_CHANGED" then
        refreshPicker()
    end
    if event == "PLAYER_LOGIN" then
        queueScan(2)
    else
        if event == "PLAYER_REGEN_ENABLED" then
            f:UnregisterEvent("PLAYER_REGEN_ENABLED")
        end
        queueScan()
    end
end)

local function scanNow()
    if db.enabled then
        reportCompletion = true
        queueScan(0)
    else
        print_("Enable RankUp in Eno's Toolbox first.")
    end
end

local function initSpellRow(row, spell)
    if not row.check then
        row:SetHeight(30)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.check:SetSize(30, 30)
        row.check:SetPoint("LEFT")
        row.check:EnableMouse(false)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", row.check, "RIGHT", 3, 0)
        row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.label:SetPoint("LEFT", row.icon, "RIGHT", 7, 0)
        row.label:SetPoint("RIGHT", -4, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            local key = self.key
            db.ignore[key] = not db.ignore[key] or nil
            -- Keep the row under the pointer until the next search or reopen.
            self.check:SetChecked(db.ignore[key] == true)
        end)
    end
    row.key = spell.key
    row.label:SetText(spell.name)
    row.icon:SetTexture(
        C_Spell.GetSpellTexture(spell.id) or "Interface\\Icons\\INV_Misc_QuestionMark"
    )
    row.check:SetChecked(db.ignore[spell.key] == true)
end

local function createPicker(page, anchor)
    local frame = page.frame
    local heading = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    heading:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -20)
    heading:SetText("Never upgrade checked spells")
    local search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
    search:SetSize(206, 22)
    search:SetPoint("RIGHT", heading, "LEFT", page.width - 4, 0)

    local list = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    ---@cast list WowScrollBoxList
    list:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", -2, -12)
    list:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -18, 0)
    local bar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", list, "TOPRIGHT", 6, 0)
    bar:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(30)
    view:SetElementInitializer("Button", initSpellRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(list, bar, view)
    local empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("CENTER", list)
    empty:SetText("No matching spells")

    local best, ranked = {}, {}
    local function filter()
        local rows = Logic.choices(best, ranked, db.ignore, search:GetText())
        list:SetDataProvider(CreateDataProvider(rows))
        empty:SetShown(#rows == 0)
    end
    refreshPicker = function()
        if frame:IsVisible() then
            best = buildBestRanks()
            ranked = {}
            for _, id in pairs(best) do
                ranked[id] = Logic.hasRank(C_Spell.GetSpellSubtext(id))
            end
            filter()
        end
    end
    search:HookScript("OnTextChanged", filter)
    -- Subtext can be empty until the client loads the spell. Only redraw
    -- when a spell actually enters or leaves the ranked list.
    frame:SetScript("OnEvent", function(_, _, id)
        if ranked[id] ~= nil then
            local hasRank = Logic.hasRank(C_Spell.GetSpellSubtext(id))
            if ranked[id] ~= hasRank then
                ranked[id] = hasRank
                filter()
            end
        end
    end)
    frame:SetScript("OnShow", function()
        frame:RegisterEvent("SPELL_TEXT_UPDATE")
        refreshPicker()
    end)
    frame:SetScript("OnHide", function()
        frame:UnregisterEvent("SPELL_TEXT_UPDATE")
        search:ClearFocus()
        search:SetText("")
    end)
end

ns.registerModule("RankUp", "Spell_ChargePositive", function(settings, page)
    db = settings
    db.ignore = db.ignore or {}
    local anchor = page.checkbox(
        "enabled",
        "Upgrade action bar spells",
        "Use your highest rank at login, when learning spells and after talent changes. Turning this off leaves your bars as they are.",
        queueScan
    )
    createPicker(page, anchor)
    local scanButton = CreateFrame("Button", nil, page.frame, "UIPanelButtonTemplate")
    scanButton:SetSize(96, 22)
    scanButton:SetPoint("TOPRIGHT", 0, 4)
    scanButton:SetText("Scan now")
    scanButton:SetScript("OnClick", scanNow)

    f:RegisterEvent("PLAYER_LOGIN")
    f:RegisterEvent("LEARNED_SPELL_IN_SKILL_LINE")
    f:RegisterEvent("CHARACTER_POINTS_CHANGED")
end)

SLASH_RANKUP1 = "/rankup"
SlashCmdList.RANKUP = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "ignore" and rest ~= "" then
        db.ignore[rest:lower()] = true
        refreshPicker()
        print_("ignoring " .. rest)
    elseif cmd == "unignore" and rest ~= "" then
        db.ignore[rest:lower()] = nil
        refreshPicker()
        print_("no longer ignoring " .. rest)
    elseif cmd == "list" then
        local names = Logic.formatIgnoreList(db.ignore)
        print_(#names > 0 and names or "ignore list is empty")
    elseif cmd == "scan" then
        scanNow()
    elseif cmd == "" then
        ns.showToolbox("RankUp")
    else
        print_("/rankup scan | ignore <Spell Name> | unignore <Spell Name> | list")
    end
end
