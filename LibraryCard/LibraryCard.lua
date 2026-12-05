-- LibraryCard: records where the mage spell Study works and where it fails.
--
-- Study only works "in a library", and no one agrees on which places count. Each cast
-- (success, or failure with the game's error text) is saved with the map, position, zone
-- and subzone, account-wide, so the libraries can be pinned down. It also notes where
-- C_Spell.IsSpellUsable flips for Study: if that follows the library rule, it finds
-- libraries just by walking through them.
local _, ns = ...
local Logic = ns.Logic

local STUDY = 1302508 -- Study (wowhead.com/forever/spell=1302508)
local FEATHER = 17056 -- Light Feather, its reagent
local MAX_FLIPS = 200

local db -- LibraryCardDB
local lastError, lastErrorAt
local lastUsable

local function say(msg)
    print("|cff8fb3ffLibraryCard|r: " .. msg)
end

local function secret(v)
    return issecretvalue and issecretvalue(v) or false
end

-- where the player is now
local function here()
    local map = C_Map.GetBestMapForUnit("player")
    local x, y
    if map then
        local pos = C_Map.GetPlayerMapPosition(map, "player")
        if pos then
            x, y = pos:GetXY()
        end
    end
    return {
        t = time(),
        char = UnitName("player"),
        map = map,
        x = x,
        y = y,
        zone = GetRealZoneText() or "",
        sub = GetSubZoneText() or "",
        minimap = GetMinimapZoneText() or "",
        indoors = IsIndoors() and true or false,
    }
end

local function where(rec)
    local c = Logic.coords(rec.x, rec.y)
    return Logic.placeName(rec) .. (c ~= "" and (" (" .. c .. ")") or "")
end

local function record(ok)
    local rec = here()
    rec.ok = ok
    db.casts[#db.casts + 1] = rec
    if ok then
        say("Study worked at " .. where(rec) .. ".")
        return
    end
    -- the error can come just before or just after UNIT_SPELLCAST_FAILED
    local at = GetTime()
    C_Timer.After(0.3, function()
        if lastErrorAt and math.abs(lastErrorAt - at) < 1 then
            rec.err = lastError
            -- one error per failure: a quick second failure doesn't inherit it
            lastError, lastErrorAt = nil, nil
        end
        say("Study failed at " .. where(rec) .. ": " .. (rec.err or "no error message") .. ".")
    end)
end

-- Note where Study's usability changes. Without feathers it's never usable, so then
-- there's nothing to learn and nothing is noted.
local function checkUsable()
    if not C_SpellBook.IsSpellKnown(STUDY) then
        return
    end
    local usable = C_Spell.IsSpellUsable(STUDY) and true or false
    if usable == lastUsable then
        return
    end
    local first = lastUsable == nil
    lastUsable = usable
    if C_Item.GetItemCount(FEATHER) == 0 then
        return
    end
    local rec = here()
    rec.usable = usable
    rec.first = first or nil
    table.insert(db.flips, rec)
    while #db.flips > MAX_FLIPS do
        table.remove(db.flips, 1)
    end
    if not first then
        say(("Study became %s at %s."):format(usable and "usable" or "unusable", where(rec)))
    end
end

local function list()
    local places = Logic.places(db.casts)
    if #places == 0 then
        say("no Study casts recorded yet.")
        return
    end
    say(("%d Study casts recorded:"):format(#db.casts))
    for _, p in ipairs(places) do
        local c = Logic.coords(p.x, p.y)
        local line = ("  %s%s, map %s: |cff40ff40%d worked|r, |cffff6060%d failed|r"):format(
            p.name,
            c ~= "" and (" (" .. c .. ")") or "",
            tostring(p.map),
            p.ok,
            p.fail
        )
        print(line)
        for err, n in pairs(p.errors) do
            print(("    %dx %s"):format(n, err))
        end
    end
    if #db.flips > 0 then
        say(("%d usability changes noted (/librarycard flips)."):format(#db.flips))
    end
end

local function flips()
    if #db.flips == 0 then
        say("no usability changes noted yet.")
        return
    end
    for _, rec in ipairs(db.flips) do
        print(
            ("  %s %s%s at %s"):format(
                date("%m-%d %H:%M", rec.t),
                rec.usable and "|cff40ff40usable|r" or "|cffff6060unusable|r",
                rec.first and " (at login)" or "",
                where(rec)
            )
        )
    end
end

SLASH_LIBRARYCARD1 = "/librarycard"
SlashCmdList.LIBRARYCARD = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "flips" then
        flips()
    elseif msg == "reset" then
        db.casts, db.flips = {}, {}
        say("cleared.")
    else
        list()
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        LibraryCardDB = LibraryCardDB or {}
        db = LibraryCardDB
        db.casts = db.casts or {}
        db.flips = db.flips or {}
        if select(2, UnitClass("player")) ~= "MAGE" then
            return
        end
        self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        self:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
        self:RegisterEvent("UI_ERROR_MESSAGE")
        self:RegisterEvent("SPELL_UPDATE_USABLE")
        self:RegisterEvent("ZONE_CHANGED")
        self:RegisterEvent("ZONE_CHANGED_INDOORS")
        self:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        checkUsable()
    elseif event == "UI_ERROR_MESSAGE" then
        local _, message = ...
        if not secret(message) then
            lastError, lastErrorAt = message, GetTime()
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_FAILED" then
        local _, _, spellID = ...
        if not secret(spellID) and spellID == STUDY then
            record(event == "UNIT_SPELLCAST_SUCCEEDED")
        end
    else
        checkUsable()
    end
end)
