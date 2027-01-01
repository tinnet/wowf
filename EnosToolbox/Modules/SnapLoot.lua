-- SnapLoot: when the game decides to auto loot (auto loot setting on, or the
-- auto-loot modifier held), take every slot in one go on LOOT_READY instead of
-- waiting for the default loot frame to work through them.
-- Left to the game: locked slots (group loot rolls), bind-on-pickup
-- confirmations, and anything that doesn't fit in your bags (the loot window
-- then stays open as usual).

local _, ns = ...
local db

-- Check at loot time so load order, profile switches and live toggles don't
-- leave a stale decision. Never load another addon or write its settings.
local function loadedGlobal(addon, key)
    local _, loaded = C_AddOns.IsAddOnLoaded(addon)
    return loaded and _G[key]
end

local function conflicts()
    return ns.snapLootLogic.conflicts(
        loadedGlobal("Polestar", "Polestar"),
        loadedGlobal("Leatrix_Plus", "LeaPlusDB"),
        loadedGlobal("ForeverPlusPlus", "ForeverPlusPlusAPI")
    )
end

-- LOOT_READY can fire twice for the same loot window; act once per window
-- (reset on LOOT_CLOSED; the timeout only guards against a missed close).
local handledAt

local function onLootReady(autoloot)
    if not db.enabled or not autoloot or conflicts() then
        return
    end
    local now = GetTime()
    if handledAt and now - handledAt < 2 then
        return
    end
    handledAt = now
    for slot = GetNumLootItems(), 1, -1 do
        local locked = select(6, GetLootSlotInfo(slot))
        if not locked then
            LootSlot(slot)
        end
    end
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, autoloot)
    if event == "LOOT_READY" then
        onLootReady(autoloot)
    else
        handledAt = nil
    end
end)

ns.registerModule("SnapLoot", "INV_Misc_Coin_01", function(settings, page)
    db = settings
    local frame = page.frame
    local status = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    status:SetWidth(page.width)
    status:SetJustifyH("LEFT")
    local autoLoot = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    autoLoot:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -18)

    local function refresh()
        local other = conflicts()
        if not db.enabled then
            status:SetText("SnapLoot is off.")
        elseif other then
            status:SetText("SnapLoot paused. Fast loot is enabled in " .. other .. ".")
        else
            status:SetText("SnapLoot is active.")
        end
        -- Read only. Writing this CVar can taint the game's interact key.
        local on = C_CVar.GetCVarBool("autoLootDefault")
        autoLoot:SetText("Auto Loot (Options > Controls): " .. (on and "On" or "Off"))
    end

    local anchor = page.checkbox(
        "enabled",
        "Use SnapLoot when available",
        "Take all items at once when auto loot applies. SnapLoot steps aside while Polestar, Leatrix Plus or Forever++ has fast loot enabled.",
        refresh
    )
    status:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -20)

    -- Only refresh the display while this page is visible.
    local ticker
    frame:SetScript("OnShow", function()
        refresh()
        ticker = C_Timer.NewTicker(1, refresh)
    end)
    frame:SetScript("OnHide", function()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
    end)
    f:RegisterEvent("LOOT_READY")
    f:RegisterEvent("LOOT_CLOSED")
end)
