-- KindHands: who just buffed you, for "Buff back people who buff you" and, on classes
-- without buffs, "Thank people who buff you".
-- Watches your own buffs (UNIT_AURA on you) and remembers the players who cast
-- one of a minute or more, for a few minutes. KindHands.lua offers them while the
-- game has a unit for them (target, group, mouseover, a nameplate), and by name
-- while it doesn't.
--
-- Who buffed you comes from the aura's sourceUnit: the game only names a caster that
-- has a unit token right then. A stranger without one comes back as nobody and isn't
-- remembered. Friendly player nameplates make strangers visible.
local _, ns = ...
local plain = ns.plain
local MIN_DURATION = 60 -- seconds; shorter auras (Renew, shields, procs) aren't buffs
local KEEP = 300 -- seconds a buffer stays on the list after their last buff

-- guid -> { guid, name, targetName, class, at, seen, gone }. seen: them as readUnit read them
-- when they buffed you (for buffing back by name). gone: a by-name press couldn't
-- target them; skipped until the game has a unit for them again or they buff again.
local buffers = {}
local expires = {} -- auraInstanceID -> expirationTime, to notice rebuffs (refreshes)
local sent = {} -- castGUID -> spellID of your by-name casts, until they land
local pending -- the last by-name press: { at, name, targetName, guid, buffer, sent }

-- Buffers still worth a look, most recent first.
function ns.buffers()
    local now, list = GetTime(), {}
    for guid, b in pairs(buffers) do
        if now - b.at > KEEP then
            buffers[guid] = nil
        else
            list[#list + 1] = b
        end
    end
    table.sort(list, function(a, b)
        return a.at > b.at
    end)
    return list
end

-- One new or refreshed aura on you.
local function noticed(aura)
    local duration = plain(aura.duration)
    if not (plain(aura.isHelpful) and duration and duration >= MIN_DURATION) then
        return
    end
    local source = plain(aura.sourceUnit)
    if not source or not UnitIsPlayer(source) or UnitIsUnit(source, "player") then
        return -- nobody the game named, your own, or an NPC
    end
    local guid = plain(UnitGUID(source))
    local who = plain(UnitName(source))
    if not (guid and who) then
        return
    end
    buffers[guid] = {
        guid = guid,
        name = who,
        targetName = ns.targetName(source),
        class = plain(select(2, UnitClass(source))),
        at = GetTime(),
        -- what they have and their level now, for buffing back once the game has
        -- no unit for them any more
        seen = ns.readUnit(source),
    }
end

local stale = false -- missed changes while the payload or auras were secret (combat)

-- Remembers every aura's expiration, so a rebuff (same aura, later expiration) is seen.
local function seed()
    wipe(expires)
    for i = 1, 40 do
        if C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret("player", i, "HELPFUL") then
            stale = true -- try again at the next readable update
            return
        end
        local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
        if not aura then
            break
        end
        local id = plain(aura.auraInstanceID)
        if id then
            expires[id] = plain(aura.expirationTime)
        end
    end
end

local function secret(value)
    return issecretvalue and issecretvalue(value) or false
end

local function onAura(info)
    -- In combat the payload's fields are secret and can't even be tested (Lua error,
    -- seen 2026-11-28). Nobody gets noticed then anyway (sourceUnit is secret too);
    -- start over from what's there at the next readable update.
    if
        secret(info.isFullUpdate)
        or secret(info.addedAuras)
        or secret(info.updatedAuraInstanceIDs)
        or secret(info.removedAuraInstanceIDs)
    then
        stale = true
        return
    end
    if info.isFullUpdate then
        seed() -- don't know what changed; everything already there counts as old
        return
    end
    if stale then
        -- expirations from before the fight are out of date; this update's own
        -- additions still count below
        stale = false
        seed()
    end
    if not (ns.db and (ns.db.buffBuffers or ns.thanksMode())) then
        return
    end
    for _, aura in ipairs(info.addedAuras or {}) do
        local id = plain(aura.auraInstanceID)
        if id then
            expires[id] = plain(aura.expirationTime)
        end
        noticed(aura)
    end
    for _, id in ipairs(info.updatedAuraInstanceIDs or {}) do
        local aura = not (C_Secrets and C_Secrets.ShouldUnitAuraInstanceBeSecret("player", id))
            and C_UnitAuras.GetAuraDataByAuraInstanceID("player", id)
        local ends = aura and plain(aura.expirationTime)
        if ends then
            local before = expires[id]
            expires[id] = ends
            if before and ends > before + 1 then
                noticed(aura)
            end
        end
    end
    for _, id in ipairs(info.removedAuraInstanceIDs or {}) do
        expires[id] = nil
    end
end

local function named(target)
    for _, b in pairs(buffers) do
        if target == b.name or target == b.targetName then
            return b
        end
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, _, a, b, c)
    if event == "UNIT_AURA" then
        onAura(a)
    elseif event == "UNIT_SPELLCAST_SENT" then
        local target, castGUID, spellID = plain(a), plain(b), plain(c)
        if
            pending
            and (
                plain(UnitGUID("target")) == pending.guid -- mid-macro, they're the target
                or target and (target == pending.name or target == pending.targetName)
            )
        then
            pending.sent = true -- the by-name cast did go out
        end
        if castGUID and target and named(target) then
            sent[castGUID] = { buffer = named(target), spellID = spellID }
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- Your buff on them landed: count it as theirs, so the next by-name press
        -- (from what they had when they buffed you) doesn't cast it again.
        local cast = sent[plain(a) or ""]
        if cast then
            sent[a] = nil
            local id = cast.buffer.seen and ns.watchedID(cast.spellID)
            if id then
                cast.buffer.seen.has[id] = true
                cast.buffer.seen.mine[id] = true
            end
        end
    end
end)
events:RegisterUnitEvent("UNIT_AURA", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")

-- A by-name press, armed in PreClick: the macro's cast fires UNIT_SPELLCAST_SENT
-- during the click itself (a synchronous event), which marks `pending.sent`.
-- who: { guid, name, targetName, buffer }
function ns.beforeByName(who)
    who.at = GetTime()
    pending = who
end

-- After the click: no cast went out means /target didn't find them. Then they're
-- skipped for a while, so the button moves on to someone else.
function ns.afterByName()
    local who = pending
    if not who then
        return
    end
    C_Timer.After(0.5, function()
        if pending ~= who then
            return -- another press since
        end
        pending = nil
        if who.sent then
            return
        end
        if who.buffer then
            who.buffer.gone = true
        end
        ns.skip[who.guid] = GetTime() + 30
        ns.say(("couldn't target %s: not nearby?"):format(who.targetName or who.name))
    end)
end
