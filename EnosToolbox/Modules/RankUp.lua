local _, ns = ...
local Logic = ns.rankUpLogic
local db
-- action slots that hold the player's own spells: bars 1-6 plus class bonus bars
-- (pages 1-10), and MultiBar5-7 (pages 13-15). Pages 11-12 are override/possess bars.
local SLOT_RANGES = { { 1, 120 }, { 145, 180 } }
local BANK = Enum.SpellBookSpellBank.Player

local f = CreateFrame("Frame")
local pending = false -- a scan is queued (debounce)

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
                    print_(("%s: %s -> %s (slot %d)"):format(name, from or "?", to or "?", slot))
                end
            end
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
        queueScan(0)
    else
        print_("Enable RankUp in Eno's Toolbox first.")
    end
end

StaticPopupDialogs["ENOSTOOLBOX_RANKUP_IGNORE"] = {
    text = "Keep lower ranks of these spells. Separate spell names with commas.",
    button1 = "Save",
    button2 = "Cancel",
    hasEditBox = 1,
    editBoxWidth = 340,
    maxLetters = 0,
    OnShow = function(dialog)
        dialog:GetEditBox():SetText(Logic.formatIgnoreList(db.ignore))
    end,
    OnAccept = function(dialog)
        db.ignore = Logic.parseIgnoreList(dialog:GetEditBox():GetText())
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

ns.registerModule("RankUp", function(settings, category, layout)
    db = settings
    db.ignore = db.ignore or {}
    if db.enabled == nil then
        db.enabled = true
    end
    local setting = Settings.RegisterAddOnSetting(
        category,
        "ENOSTOOLBOX_RANKUP",
        "enabled",
        db,
        Settings.VarType.Boolean,
        "Upgrade action bar spells",
        Settings.Default.True
    )
    setting:SetValueChangedCallback(function()
        queueScan()
    end)
    Settings.CreateCheckbox(
        category,
        setting,
        "Use the highest rank you know at login, when you learn a spell and when talents change. Turning this off leaves your bars as they are."
    )
    layout:AddInitializer(CreateSettingsButtonInitializer("Ignored spells", "Edit list", function()
        StaticPopup_Show("ENOSTOOLBOX_RANKUP_IGNORE")
    end, "Keep deliberate downranks by spell name.", true))
    layout:AddInitializer(
        CreateSettingsButtonInitializer(
            "Action bars",
            "Scan now",
            scanNow,
            "Upgrade spells now. Waits until combat ends and your cursor is free.",
            true
        )
    )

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
        print_("ignoring " .. rest)
    elseif cmd == "unignore" and rest ~= "" then
        db.ignore[rest:lower()] = nil
        print_("no longer ignoring " .. rest)
    elseif cmd == "list" then
        local names = Logic.formatIgnoreList(db.ignore)
        print_(#names > 0 and names or "ignore list is empty")
    elseif cmd == "scan" then
        scanNow()
    elseif cmd == "" then
        ns.openOptions()
    else
        print_("/rankup scan | ignore <Spell Name> | unignore <Spell Name> | list")
    end
end
