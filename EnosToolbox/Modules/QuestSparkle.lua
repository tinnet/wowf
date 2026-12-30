-- Let the client draw both effects. The icon follows the game's interact target.
local _, ns = ...
local db
local f = CreateFrame("Frame")
local queued = false
local SPARKLE = "outlineModeShowLootEffectWhenDisabled"
local ICON = "SoftTargetIconGameObject"
local resetters = {
    graphicsquality = true,
    raidgraphicsquality = true,
    graphicsoutlinemode = true,
    raidgraphicsoutlinemode = true,
    [SPARKLE:lower()] = true,
    [ICON:lower()] = true,
}

local function sync(name, enabled)
    local current = C_CVar.GetCVar(name)
    if not current then
        return
    end
    if enabled then
        db.previous[name] = db.previous[name] or current
        if current ~= "1" then
            C_CVar.SetCVar(name, "1")
        end
    elseif db.previous[name] then
        if current == "1" and db.previous[name] ~= current then
            C_CVar.SetCVar(name, db.previous[name])
        end
        db.previous[name] = nil
    end
end

local function apply()
    queued = false
    if InCombatLockdown() then
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    f:UnregisterEvent("PLAYER_REGEN_ENABLED")

    -- One-time cleanup for the retired lockbox overlay. Respect subsequent edits.
    if db.lockboxBackup then
        for name, forced in pairs({
            SoftTargetInteractRange = "20",
            SoftTargetNameplateInteract = "1",
        }) do
            if db.lockboxBackup[name] and C_CVar.GetCVar(name) == forced then
                C_CVar.SetCVar(name, db.lockboxBackup[name])
            end
        end
        db.lockboxBackup = nil
    end
    sync(SPARKLE, db.sparkle)
    sync(ICON, db.icon)
end

f:SetScript("OnEvent", function(_, event, name)
    if event == "CVAR_UPDATE" then
        -- Graphics presets change several CVars together.
        if name and resetters[name:lower()] and not queued then
            queued = true
            C_Timer.After(1, apply)
        end
    else
        apply()
    end
end)

ns.registerModule("QuestSparkle", "INV_Enchant_ShardBrilliantLarge", function(settings, page)
    db = settings
    db.previous = db.previous or {}
    page.checkbox(
        "sparkle",
        "Keep quest sparkles on",
        "Keep the game's loot sparkle on after graphics changes. Turning this off restores your previous setting.",
        apply
    )
    page.checkbox(
        "icon",
        "Keep object interaction icons on",
        "Show the icon for the object selected by the Interact Key. Enable Interact Key in Controls to use it. Turning this off restores your previous setting.",
        apply
    )
    f:RegisterEvent("PLAYER_LOGIN")
    f:RegisterEvent("CVAR_UPDATE")
end)
