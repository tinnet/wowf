-- KindHands: a button that shows who to buff next and with what; click it to cast.
-- Out of combat only (it hides when a fight starts). It looks at, in order: your
-- friendly target, you, people who just buffed you (option), your party or raid,
-- and with "leveling mode" anyone the game has a unit for nearby (nameplates,
-- mouseover, soft target). A buff counts as there whenever it's there at all.
-- The same button can be bound to a key or clicked from a macro; it then decides on
-- the press, so it's never stale.
-- Classes with nothing to give (Warrior, Rogue) get a /thank for whoever buffed them
-- instead (option).
-- This file reads the game; the choosing itself is in Logic.lua (tested in tests/).
local ADDON, ns = ...
local Logic = ns.Logic
local BUFFS = Logic.BUFFS
local BANK = Enum.SpellBookSpellBank.Player
local BUTTON = "KindHandsButton"
local ICON = "Interface\\Icons\\Spell_Holy_SealOfSacrifice"
local TICK = 0.5 -- seconds between looks while the button is out

local playerClass
local db
local ranks -- buff's rank 1 ID -> the ranks you know, lowest level first; nil = rebuild
local plates = {} -- nameplate unit tokens, from NAME_PLATE_UNIT_ADDED/REMOVED

local function say(msg)
    UIErrorsFrame:AddExternalErrorMessage("KindHands: " .. msg)
end

local function chat(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99KindHands|r: " .. msg)
end

-- issecretvalue only exists on clients with secret values; treat those as unknown.
local function plain(value)
    if issecretvalue and issecretvalue(value) then
        return nil
    end
    return value
end

local function buildRanks()
    local wanted = {} -- spell name -> its buff's rank 1 ID
    for _, entry in ipairs(BUFFS[playerClass] or {}) do
        local name = C_Spell.GetSpellName(entry.id)
        if name then
            wanted[name] = entry.id
        end
    end
    local found = {}
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            local item = C_SpellBook.GetSpellBookItemInfo(slot, BANK)
            local key = item
                and item.itemType == Enum.SpellBookItemType.Spell
                and item.spellID
                and wanted[item.name]
            if key then
                local list = found[key] or {}
                found[key] = list
                list[#list + 1] = {
                    id = item.spellID,
                    level = C_SpellBook.GetSpellBookItemLevelLearned(slot, BANK) or 0,
                }
            end
        end
    end
    for _, list in pairs(found) do
        table.sort(list, function(a, b)
            return a.level < b.level
        end)
    end
    return found
end

-- Spell name -> the watched ID it stands for (buffs and their `also`); with ranks.
local watchedNames

local function buildWatchedNames()
    local names = {}
    for _, id in ipairs(Logic.watchedIDs(playerClass)) do
        local name = C_Spell.GetSpellName(id)
        if name then
            names[name] = id
        end
    end
    return names
end

-- Reading a secret aura (someone in combat, even while you aren't) is a Lua error,
-- "Auras cannot be accessed when secret", not a secret value (2026-11-29).
local function auraSecret(unit, i)
    return C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret(unit, i, "HELPFUL")
end

-- The unit as plain data for Logic (see the field list there), or nil while its
-- auras are secret. Walks all buffs instead of looking up by name: a name lookup
-- returns only one of two same-named auras (two Paladins' Wisdom), which could hide
-- yours.
local function readUnit(unit, isMe)
    local data = {
        class = plain(select(2, UnitClass(unit))),
        power = plain(select(2, UnitPowerType(unit))),
        level = plain(UnitLevel(unit)) or 0,
        isMe = isMe,
        has = {},
        mine = {},
    }
    for i = 1, 40 do
        if auraSecret(unit, i) then
            return nil
        end
        local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
        if not aura then
            break
        end
        local id = watchedNames[plain(aura.name) or ""]
        if id then
            data.has[id] = true
            local source = plain(aura.sourceUnit)
            if source and UnitIsUnit(source, "player") then
                data.mine[id] = true
            end
        end
    end
    return data
end

-- Whether the unit is close enough for the spell. Units out of sight (UnitIsVisible
-- false) are far away; for those the range check may not answer at all.
local function inRange(id, unit)
    return UnitIsVisible(unit) and plain(C_Spell.IsSpellInRange(id, unit)) ~= false
end

-- The rank to cast on the unit, or nil. Second return: true when it lacks something
-- of yours but is out of range for all of it.
-- guid -> { [buff's rank 1 ID] = GetTime() until which it counts as there }: the game
-- refused it with "A more powerful spell is already active". Something else holds it
-- off that KindHands doesn't know by name (a scroll, a campfire-style buff, ...), so
-- the button would offer it forever. Learned from the refusal instead of a list.
local refused = {}
local REFUSED_FOR = 600
local lastPress -- { guid, id, at } of the button's last cast, for UI_ERROR_MESSAGE

-- Counts refused buffs as there, so Logic skips them.
local function withRefused(data, guid)
    local now = GetTime()
    for id, untilAt in pairs(guid and refused[guid] or {}) do
        if untilAt > now then
            data.has[id] = true
        else
            refused[guid][id] = nil
        end
    end
    return data
end

local function pickFor(unit, isMe)
    local data = readUnit(unit, isMe)
    if not data then
        return nil -- can't see their buffs right now
    end
    data = withRefused(data, plain(UnitGUID(unit)))
    local options = Logic.candidates(playerClass, data, ranks, db.onlySuitable, db.kingsFirst)
    for _, rank in ipairs(options) do
        if isMe or inRange(rank.id, unit) then
            return rank
        end
    end
    return nil, #options > 0
end

-- Alive, online, friendly. Range is pickFor's business, so it can say who's too far.
-- Not on a flight path: they're gone before a cast lands (UnitOnTaxi takes any unit
-- in the API docs; whether it answers for other players is unchecked).
local function canBuff(unit)
    return UnitExists(unit)
        and UnitIsConnected(unit)
        and not UnitIsDeadOrGhost(unit)
        and not plain(UnitOnTaxi(unit))
        and UnitCanAssist("player", unit)
end

-- Someone outside your group: a player, and buffing them won't flag you for PvP.
local function strangerOK(unit)
    return UnitIsPlayer(unit) and not (UnitIsPVP(unit) and not UnitIsPVP("player"))
end

-- The name a /target line finds them by. On Forever UnitName's second return is a
-- surname, joined with a space (Manners' Core.lua, JoinName; not checked by us).
function ns.targetName(unit)
    -- UnitNameUnmodified, as Blizzard's own NameUtil.GetUnmodifiedUnitFullName: the
    -- surname vanished from UnitName on 2026-12-01 (`/target Alphonze` for "Alphonze
    -- Elric" found nobody), maybe with a surname display setting.
    local name, second
    for _, get in ipairs({ UnitNameUnmodified, UnitName }) do
        local rawName, rawSecond = get(unit)
        name, second = plain(rawName), plain(rawSecond)
        if name and (name:find(" ", 1, true) or second and second ~= "") then
            break
        end
    end
    if name and second and second ~= "" and not name:find(" ", 1, true) then
        return name .. " " .. second
    end
    return name
end

-- guid -> GetTime() until which a by-name press couldn't find them (Buffers.lua)
ns.skip = {}
-- Who the button showed last from "nearby", tried first while they still lack a buff,
-- so a busy street doesn't make it jump between people.
local stickyGUID

-- Group, target and you are cast on by unit. Anyone else (a nameplate, mouseover,
-- soft target) by name: the game doesn't resolve those units for a cast on Forever
-- (clicking did nothing; Manners' Prompt/Macro.lua says the same).
local function castByUnit(unit)
    return unit == "player"
        or unit == "target"
        or unit:match("^party%d") ~= nil
        or unit:match("^raid%d") ~= nil
end

local function prepare()
    ranks = ranks or buildRanks()
    watchedNames = watchedNames or buildWatchedNames()
end

-- Who to look at, best first: { unit, why, report (say when out of range), stranger }.
local function sources()
    local list = {}
    local function add(unit, why, report, stranger)
        list[#list + 1] = { unit = unit, why = why, report = report, stranger = stranger }
    end
    add("target", "your target", true)
    if db.buffSelf then
        add("player", "you")
    end
    if db.buffBuffers then
        for _, b in ipairs(ns.buffers()) do
            local unit = plain(UnitTokenFromGUID(b.guid))
            if unit then
                add(unit, "buffed you", true, true)
            end
        end
    end
    local n = GetNumGroupMembers()
    if IsInRaid() then
        for i = 1, n do
            add("raid" .. i, "raid", true)
        end
    else
        for i = 1, math.min(n - 1, 4) do
            add("party" .. i, "party", true)
        end
    end
    if db.leveling then
        local sticky = stickyGUID and plain(UnitTokenFromGUID(stickyGUID))
        if sticky then
            add(sticky, "nearby", false, true)
        end
        -- nameplates in a fixed order (pairs' order changes as plates come and go)
        local sorted = {}
        for unit in pairs(plates) do
            sorted[#sorted + 1] = unit
        end
        table.sort(sorted, function(a, b)
            return (tonumber(a:match("%d+")) or 0) < (tonumber(b:match("%d+")) or 0)
        end)
        for _, unit in ipairs(sorted) do
            add(unit, "nearby", false, true)
        end
        add("softfriend", "nearby", false, true)
        add("mouseover", "nearby", false, true)
    end
    return list
end

-- Whether the button thanks people instead of buffing them: your class has no buffs.
function ns.thanksMode()
    return not BUFFS[playerClass] and db.thankBuffers
end

local thanked = {} -- guid -> GetTime() of your last thanks
-- Someone the game has no unit for is only offered this long after their buff: they've
-- probably walked off, and an emote only reaches people close by.
local THANK_BY_NAME_FOR = 60

-- Who the next press thanks: a choice like pick()'s, with `thanks` and no rank; or nil.
local function pickThanks()
    for _, b in ipairs(Logic.toThank(ns.buffers(), thanked)) do
        local unit = plain(UnitTokenFromGUID(b.guid))
        local near
        if unit then
            near = UnitIsVisible(unit)
        else
            near = GetTime() - b.at < THANK_BY_NAME_FOR
        end
        if near then
            return {
                thanks = true,
                unit = unit,
                guid = b.guid,
                who = b.name,
                targetName = b.targetName,
                class = b.class,
                why = "buffed you",
            }
        end
    end
end

-- What the next press casts: { rank, unit, guid, who, targetName, class, why, byName,
-- buffer }, byName = cast by a /target macro (no usable unit; buffer: someone who
-- buffed you, without any unit); or nil and the names of those who lack something of yours but are
-- out of range.
local function pick()
    if ns.thanksMode() then
        return pickThanks(), {}
    end
    prepare()
    local far, done, now = {}, {}, GetTime()
    for guid, untilAt in pairs(ns.skip) do
        if untilAt < now then
            ns.skip[guid] = nil
        end
    end
    for _, s in ipairs(sources()) do
        local unit = s.unit
        local isMe = unit == "player"
        local guid = UnitExists(unit) and plain(UnitGUID(unit))
        if
            guid
            and not done[guid]
            and (isMe or not UnitIsUnit(unit, "player"))
            and canBuff(unit)
            and (not s.stranger or strangerOK(unit) and not ns.skip[guid])
        then
            done[guid] = true
            local rank, tooFar = pickFor(unit, isMe)
            if rank then
                if s.why == "nearby" then
                    stickyGUID = guid
                end
                return {
                    rank = rank,
                    unit = unit,
                    guid = guid,
                    who = UnitName(unit),
                    targetName = ns.targetName(unit),
                    class = plain(select(2, UnitClass(unit))),
                    why = s.why,
                    byName = not castByUnit(unit),
                }
            elseif tooFar and s.report then
                far[#far + 1] = UnitName(unit) or unit
            end
        end
    end
    -- People who buffed you and have no unit now: by name, from what they had when
    -- they buffed you. Only with no target of your own, which a failed /targetexact
    -- would leave in place with the cast aimed at it.
    if db.buffBuffers and not UnitExists("target") then
        for _, b in ipairs(ns.buffers()) do
            if
                not b.gone
                and b.seen
                and not ns.skip[b.guid]
                and not plain(UnitTokenFromGUID(b.guid))
            then
                local seen = withRefused(b.seen, b.guid)
                local rank =
                    Logic.candidates(playerClass, seen, ranks, db.onlySuitable, db.kingsFirst)[1]
                if rank then
                    return {
                        rank = rank,
                        byName = true,
                        buffer = b,
                        guid = b.guid,
                        who = b.name,
                        targetName = b.targetName,
                        class = b.seen.class,
                        why = "buffed you",
                    }
                end
            end
        end
    end
    return nil, far
end

-- Whether you know any buff the button could cast, given the "Also buff myself" option.
local function canGiveAnything()
    for _, entry in ipairs(BUFFS[playerClass] or {}) do
        if ranks[entry.id] and (db.buffSelf or entry.who ~= "self") then
            return true
        end
    end
    return false
end

-- Why there's nothing to cast.
local function nothingToCast(far)
    if ns.thanksMode() then
        return "nobody to thank"
    elseif not BUFFS[playerClass] then
        return "no buffs for your class"
    elseif not canGiveAnything() then
        return "you don't know any buff to give yet"
    elseif #far > 0 then
        return "out of range: " .. table.concat(far, ", ")
    end
    return "everyone in reach has your buffs"
end

-- "Arcane Intellect(Rank 2)", as /cast wants a rank; the plain name for spells
-- without ranks.
local function castName(id)
    local name = C_Spell.GetSpellName(id)
    local rank = plain(C_Spell.GetSpellSubtext(id))
    if name and rank and rank ~= "" then
        return name .. "(" .. rank .. ")"
    end
    return name
end

-- For Buffers.lua
function ns.readUnit(unit)
    prepare()
    return readUnit(unit, false)
end
function ns.watchedID(spellID)
    prepare()
    return watchedNames[C_Spell.GetSpellName(spellID) or ""]
end
ns.say, ns.plain = say, plain

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------
local button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
button:SetSize(36, 36)
button:SetFrameStrata("MEDIUM")
button:SetClampedToScreen(true)
button:SetMovable(true)
button:RegisterForClicks("LeftButtonUp")
button:RegisterForDrag("RightButton")
button:SetAttribute("useOnKeyDown", false) -- act on release, same for keys and /click
button:Hide()

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
local whoText = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
whoText:SetPoint("BOTTOMLEFT", button, "RIGHT", 6, 1)
local spellText = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
spellText:SetPoint("TOPLEFT", button, "RIGHT", 6, -1)

local current -- what the button shows: pick()'s choice, or nil
local fighting = false -- from PLAYER_REGEN_DISABLED, a moment before InCombatLockdown()

local function describe(choice)
    if choice.thanks then
        return "Thank"
    end
    local spell = C_Spell.GetSpellName(choice.rank.id) or "?"
    local rank = plain(C_Spell.GetSpellSubtext(choice.rank.id))
    if rank and rank ~= "" then
        spell = spell .. " (" .. rank .. ")"
    end
    return spell
end

local function show(choice)
    current = choice
    if not choice then
        button:Hide()
        return
    end
    icon:SetTexture(choice.thanks and ICON or C_Spell.GetSpellTexture(choice.rank.id))
    icon:SetDesaturated(not choice.thanks and not C_Spell.IsSpellUsable(choice.rank.id))
    local color = choice.class and C_ClassColor.GetClassColor(choice.class)
    local who = choice.who or "?"
    whoText:SetText(color and color:WrapTextInColorCode(who) or who)
    spellText:SetText(describe(choice) .. "  |cff999999" .. choice.why .. "|r")
    button:Show()
    if GameTooltip:GetOwner() == button then
        button:GetScript("OnEnter")(button)
    end
end

-- Whether the button may be out now (it's always clickable from a key or macro).
local function wanted()
    return db.showButton
        and not fighting
        and not InCombatLockdown()
        and not UnitIsDeadOrGhost("player")
        and not UnitOnTaxi("player")
end

local function refresh()
    if wanted() then
        show((pick()))
    elseif not InCombatLockdown() then
        show(nil)
    end
end

button:SetScript("PreClick", function(self)
    -- first: changing a secure button's attributes in combat is blocked
    if InCombatLockdown() then
        say("can't pick buffs in combat")
        return
    end
    self:SetAttribute("type", nil)
    local choice, far = pick()
    if wanted() then
        show(choice)
    end
    if not choice then
        say(nothingToCast(far))
    elseif choice.thanks then
        -- what typing "/thank Name" runs (ChatFrameEditBox.lua); your target stays
        C_ChatInfo.PerformEmote("THANK", choice.unit or choice.targetName or choice.who)
        thanked[choice.guid] = GetTime()
    elseif choice.byName then
        -- before the click: the macro's cast fires UNIT_SPELLCAST_SENT right away
        ns.beforeByName({
            guid = choice.guid,
            name = choice.who,
            targetName = choice.targetName,
            buffer = choice.buffer,
        })
        -- Manners' shape, the one it found to work on Forever: /target, a plain
        -- /cast (no [@...] conditionals), then hand your target back.
        self:SetAttribute("type", "macro")
        self:SetAttribute(
            "macrotext",
            ("/target %s\n/cast %s\n%s"):format(
                choice.targetName or choice.who,
                castName(choice.rank.id),
                UnitExists("target") and "/targetlasttarget" or "/cleartarget"
            )
        )
    else
        self:SetAttribute("type", "spell")
        self:SetAttribute("spell", choice.rank.id)
        self:SetAttribute("unit", choice.unit)
    end
    self.pressed = choice
end)

-- Clear after each cast so nothing stale is cast if the next press is in combat.
button:SetScript("PostClick", function(self)
    if InCombatLockdown() then
        return
    end
    self:SetAttribute("type", nil)
    local c = self.pressed
    if c and c.thanks then
        refresh() -- on to the next one, or hide
    elseif c then
        -- for UI_ERROR_MESSAGE: who and what, should the game refuse it
        lastPress = { guid = c.guid, id = ns.watchedID(c.rank.id), at = GetTime() }
    end
    if c and c.byName then
        ns.afterByName()
    end
    self.pressed = nil
end)

button:SetScript("OnDragStart", function(self)
    if not InCombatLockdown() then
        self:StartMoving()
    end
end)
button:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint()
    db.point, db.relativePoint, db.x, db.y = point, relativePoint, x, y
end)

button:SetScript("OnEnter", function(self)
    if not current then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(describe(current))
    GameTooltip:AddLine(
        (current.thanks and "%s (%s)" or "on %s (%s)"):format(current.who or "?", current.why),
        1,
        1,
        1
    )
    if current.byName then
        GameTooltip:AddLine(
            "Targets them by name for the cast, then gives your target back.",
            0.7,
            0.7,
            0.7
        )
    end
    GameTooltip:AddLine("Right-drag to move.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
button:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

C_Timer.NewTicker(TICK, function()
    if db then
        refresh()
    end
end)

function ns.togglePrompt()
    ns.showSetting:SetValue(not db.showButton)
    refresh()
    chat(db.showButton and "button shown" or "button hidden (a key or macro still works)")
end

BINDING_HEADER_KINDHANDS = "KindHands"
_G["BINDING_NAME_CLICK " .. BUTTON .. ":LeftButton"] = "Buff next missing"

---------------------------------------------------------------------------
-- Slash command, macro
---------------------------------------------------------------------------
local MACRO_NAME = "KindHands"
local MACRO_ICON = "Spell_Holy_SealOfSacrifice"
local MACRO_BODY = "/click " .. BUTTON

-- Account-wide macro (each character still casts its own class's buffs), put on
-- the cursor to drop on a bar. Reuses an existing one, fixing its text if needed.
local function makeMacro()
    local index = GetMacroIndexByName(MACRO_NAME)
    if index == 0 then
        local account = GetNumMacros()
        if account >= Constants.MacroConsts.MAX_ACCOUNT_MACROS then
            chat("your account macros are full; delete one or use /click " .. BUTTON)
            return
        end
        index = CreateMacro(MACRO_NAME, MACRO_ICON, MACRO_BODY, false)
    elseif GetMacroBody(index) ~= MACRO_BODY then
        EditMacro(index, MACRO_NAME, MACRO_ICON, MACRO_BODY)
    end
    PickupMacro(index)
    chat("macro on your cursor: click an action bar slot to place it")
end

local function status()
    local choice, far = pick()
    if ns.thanksMode() then
        chat(choice and "next press thanks " .. (choice.who or "?") .. "." or "nobody to thank.")
        return
    end
    local next_ = choice
            and ("%s on %s (%s)"):format(describe(choice), choice.who or "?", choice.why)
        or ("nothing (" .. nothingToCast(far) .. ")")
    chat("next press casts " .. next_ .. ".")
    chat("/kindhands toggle shows or hides the button; /kindhands macro makes a macro for a bar.")
end

SLASH_KINDHANDS1 = "/kindhands"
SlashCmdList.KINDHANDS = function(msg)
    msg = msg:lower():match("^%s*(.-)%s*$")
    if InCombatLockdown() then
        chat("not in combat")
    elseif msg == "macro" then
        makeMacro()
    elseif msg == "toggle" then
        ns.togglePrompt()
    elseif msg == "options" then
        ns.openOptions()
    else
        status()
    end
end

---------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------
local category

local function checkbox(variable, key, label, default, tooltip)
    local setting = Settings.RegisterAddOnSetting(
        category,
        variable,
        key,
        db,
        Settings.VarType.Boolean,
        label,
        default and Settings.Default.True or Settings.Default.False
    )
    Settings.CreateCheckbox(category, setting, tooltip)
    return setting
end

local function registerSettings()
    category = Settings.RegisterVerticalLayoutCategory("KindHands")
    ns.showSetting = checkbox(
        "KINDHANDS_SHOW_BUTTON",
        "showButton",
        "Show the button",
        true,
        "Shows who to buff next out of combat; click it to cast. Off: only a key "
            .. "binding or macro casts (/click KindHandsButton). Also: click the minimap button."
    )
    checkbox(
        "KINDHANDS_ONLY_SUITABLE",
        "onlySuitable",
        "Only buffs that suit them",
        true,
        "On: only buffs that suit them: mana buffs for mana users, Might for melee, "
            .. "Wisdom for casters (Might for casters too until you learn Wisdom). "
            .. "Off: once they have what suits them, give them anything else of yours they "
            .. "lack, e.g. Arcane Intellect on a Warrior passing by."
    )
    if select(2, UnitClass("player")) == "PALADIN" then
        checkbox(
            "KINDHANDS_KINGS_FIRST",
            "kingsFirst",
            "Blessing of Kings first",
            false,
            "On: Kings to everyone first; Might or Wisdom to who already has Kings from "
                .. "another Paladin. "
                .. "Off: Might for melee (you too), Wisdom for casters; Kings for who already "
                .. "has that from another Paladin, or before you know it. Might's flat attack "
                .. "power beats Kings' 10% stats for melee at almost every level."
        )
    end
    if not BUFFS[select(2, UnitClass("player"))] then
        checkbox(
            "KINDHANDS_THANK_BUFFERS",
            "thankBuffers",
            "Thank people who buff you",
            true,
            "Your class has no buffs to give, so the button shows who buffed you in the last "
                .. "5 minutes and a click does /thank at them. The game only says who buffed "
                .. "you when it has a unit for them: friendly player nameplates help. "
                .. "Off: the button stays hidden on this class."
        )
    end
    checkbox(
        "KINDHANDS_BUFF_SELF",
        "buffSelf",
        "Also buff myself",
        true,
        "On: when your target has everything (or you have no friendly target), buff "
            .. "yourself before anyone else, including self-only buffs like Inner Fire. "
            .. "Off: only ever buff others."
    )
    checkbox(
        "KINDHANDS_BUFF_BUFFERS",
        "buffBuffers",
        "Buff back people who buff you",
        true,
        "Players who buffed you in the last 5 minutes come right after you. When the "
            .. "game has no unit for them any more (and you have no target), the press "
            .. "targets them by name, casts and clears the target. The game only says who "
            .. "buffed you when it has a unit for them: friendly player nameplates help."
    )
    checkbox(
        "KINDHANDS_LEVELING",
        "leveling",
        "Leveling mode: anyone nearby",
        false,
        "Also offer any player nearby who lacks your buffs, after your group: whoever has "
            .. "a nameplate, your mouseover and soft target. Turn on friendly player "
            .. "nameplates (Shift+V by default) so the game sees them. Players flagged for "
            .. "PvP are skipped unless you are flagged too."
    )
    Settings.RegisterAddOnCategory(category)
end

function ns.openOptions()
    if not InCombatLockdown() then
        Settings.OpenToCategory(category:GetID())
    end
end

local function place()
    button:ClearAllPoints()
    button:SetPoint(
        db.point or "CENTER",
        UIParent,
        db.relativePoint or "CENTER",
        db.x or 0,
        db.y or -180
    )
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg, message)
    if event == "UI_ERROR_MESSAGE" then
        local p = lastPress
        if
            p
            and p.guid
            and p.id
            and message == SPELL_FAILED_AURA_BOUNCED -- "A more powerful spell is already active"
            and GetTime() - p.at < 1
        then
            lastPress = nil
            refused[p.guid] = refused[p.guid] or {}
            refused[p.guid][p.id] = GetTime() + REFUSED_FOR
            refresh()
        end
    elseif event == "SPELLS_CHANGED" then
        ranks = nil -- rebuilt on the next look
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        plates[arg] = true
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        plates[arg] = nil
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- the last moment before the lockdown: hide now, back after the fight
        fighting = true
        button:SetAttribute("type", nil)
        show(nil)
    elseif event == "PLAYER_REGEN_ENABLED" then
        fighting = false
        refresh()
    elseif arg == ADDON then
        self:UnregisterEvent("ADDON_LOADED")
        KindHandsDB = KindHandsDB or {}
        db = KindHandsDB
        ns.db = db
        -- the old buff back window kept its minimap angle here
        if db.window then
            db.minimapAngle = db.minimapAngle or db.window.minimapAngle
            db.window = nil
        end
        registerSettings()
        place()
        playerClass = select(2, UnitClass("player"))
        self:RegisterEvent("SPELLS_CHANGED")
        self:RegisterEvent("NAME_PLATE_UNIT_ADDED")
        self:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("UI_ERROR_MESSAGE")
    end
end)
