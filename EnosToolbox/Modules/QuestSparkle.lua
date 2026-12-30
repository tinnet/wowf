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

ns.registerModule("QuestSparkle", function(settings, category)
    db = settings
    db.previous = db.previous or {}
    local function checkbox(key, label, tooltip)
        if db[key] == nil then
            db[key] = true
        end
        local setting = Settings.RegisterAddOnSetting(
            category,
            "ENOSTOOLBOX_" .. key:upper(),
            key,
            db,
            Settings.VarType.Boolean,
            label,
            Settings.Default.True
        )
        setting:SetValueChangedCallback(apply)
        Settings.CreateCheckbox(category, setting, tooltip)
    end
    checkbox(
        "sparkle",
        "Keep quest sparkles on",
        "Keep the game's loot sparkle on after graphics changes. Turning this off restores your previous setting."
    )
    checkbox(
        "icon",
        "Keep object interaction icons on",
        "Keep the game's icon on for the object selected by the Interact Key. Enable Interact Key in Controls to use it. Turning this off restores your previous setting."
    )
    f:RegisterEvent("PLAYER_LOGIN")
    f:RegisterEvent("CVAR_UPDATE")
end)
