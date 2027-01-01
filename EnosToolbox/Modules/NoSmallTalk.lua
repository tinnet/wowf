-- NoSmallTalk: when an NPC's chat window has exactly one option and no quests (the
-- vendor's "Let me browse your goods", a flight master, a trainer), pick it right away.
-- The game already does this for some NPCs (selectOptionWhenOnlyOption); this covers
-- the rest. Hold Shift while talking to them to get the window as usual.
-- Left alone: quest-marked options ("(Quest)", they can start events or fights),
-- options you can't pick, and ones that cost or give something. Options asking for gold
-- still ask. ForceGossip is ignored: Forever sets it on plain vendors with greeting text.
-- /nosmalltalk says why the last window wasn't skipped.

local _, ns = ...
local db
local QUESTY = Enum.GossipOptionRecFlags.QuestLabelPrepend
    + Enum.GossipOptionRecFlags.PlayMovieLabelPrepend

local lastPicked -- option picked in this conversation, so a page that leads back to itself stops
local lastReason = "no NPC window seen yet"

-- The option to pick, or nil and why not.
local function onlyOption()
    local available = C_GossipInfo.GetNumAvailableQuests()
    local active = C_GossipInfo.GetNumActiveQuests()
    if available > 0 or active > 0 then
        return nil, ("it has quests (%d to take, %d in progress)"):format(available, active)
    end
    local options = C_GossipInfo.GetOptions()
    if #options ~= 1 then
        return nil, ("it has %d options"):format(#options)
    end
    local option = options[1]
    local about = ('"%s": status %s, flags %s, %d rewards, game picks it itself: %s'):format(
        option.name,
        tostring(option.status),
        tostring(option.flags),
        #option.rewards,
        tostring(option.selectOptionWhenOnlyOption)
    )
    if option.selectOptionWhenOnlyOption then
        return nil, "the game picks it itself; " .. about
    elseif option.status ~= Enum.GossipOptionStatus.Available then
        return nil, "the option isn't available; " .. about
    elseif bit.band(option.flags, QUESTY) ~= 0 then
        return nil, "the option is quest-marked; " .. about
    elseif #option.rewards > 0 then
        return nil, "the option has rewards; " .. about
    end
    return option, "picked " .. about
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event)
    if event == "GOSSIP_CLOSED" then
        lastPicked = nil
        return
    end
    local other = ns.conflicts("gossip")
    if other then
        lastReason = "gossip automation is on in " .. other
        return
    end
    if IsShiftKeyDown() then
        lastReason = "Shift was held"
        return
    end
    local option, reason = onlyOption()
    lastReason = reason
    if not option then
        return
    end
    local key = option.gossipOptionID or option.name
    if key == lastPicked then
        lastReason = "it led back to the option just picked; " .. reason
        return
    end
    lastPicked = key
    if option.gossipOptionID then
        C_GossipInfo.SelectOption(option.gossipOptionID)
    else
        C_GossipInfo.SelectOptionByIndex(option.orderIndex)
    end
end)

ns.registerModule("NoSmallTalk", "Spell_Holy_Silence", function(settings, page)
    db = settings
    if db.enabled == nil then
        db.enabled = false
    end
    local status = page.frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    status:SetWidth(page.width)
    status:SetJustifyH("LEFT")
    local function refresh()
        local other = ns.conflicts("gossip")
        if not db.enabled then
            status:SetText("NoSmallTalk is off for this character.")
        elseif other then
            status:SetText("NoSmallTalk paused. Gossip automation is on in " .. other .. ".")
        else
            status:SetText("NoSmallTalk is active.")
        end
    end
    local function sync()
        if db.enabled then
            f:RegisterEvent("GOSSIP_SHOW")
            f:RegisterEvent("GOSSIP_CLOSED")
        else
            lastPicked = nil
            f:UnregisterAllEvents()
        end
        refresh()
    end
    local anchor = page.checkbox(
        "enabled",
        "Skip single-option NPC greetings on this character",
        "Pick the only available option when there are no quests. Hold Shift to read the greeting. NoSmallTalk leaves quest, movie and reward options alone.",
        sync
    )
    status:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -20)
    local note = page.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    note:SetWidth(page.width)
    note:SetJustifyH("LEFT")
    note:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -12)
    note:SetText(
        "Checks Polestar, Leatrix Plus and Forever++ before each greeting. Reload after changing Leatrix Plus. Use /nosmalltalk to check the last greeting."
    )
    local ticker
    page.frame:SetScript("OnShow", function()
        refresh()
        ticker = C_Timer.NewTicker(1, refresh)
    end)
    page.frame:SetScript("OnHide", function()
        ticker:Cancel()
    end)
    sync()
end, true)

SLASH_NOSMALLTALK1 = "/nosmalltalk"
SlashCmdList.NOSMALLTALK = function()
    local other = ns.conflicts("gossip")
    local message = not db.enabled and "off for this character"
        or other and ("paused for " .. other)
        or ("last NPC window: " .. lastReason)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99NoSmallTalk|r " .. message)
end
