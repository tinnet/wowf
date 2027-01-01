-- These spell failure sounds are separate from the game's Error Speech setting.
local _, ns = ...
local Logic = ns.noFizzleLogic
local files = {
    [569772] = {}, -- Holy
    [569773] = {}, -- Fire
    [569774] = {}, -- Nature
    [569775] = {}, -- Frost
    [569776] = {}, -- Shadow
}

ns.registerModule("NoFizzle", "Spell_Nature_Purge", function(settings, page)
    local status = page.frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    status:SetWidth(page.width)
    status:SetJustifyH("LEFT")
    local ready, applying, queued = false, false, false

    local function sync()
        queued = false
        if not ready then
            return
        end
        local leatrix = ns.loadedGlobal("Leatrix_Plus", "LeaPlusDB")
        local ours, others = 0, 0
        for id, file in pairs(files) do
            local owner = Logic.owner(settings.enabled, leatrix, id, file.observed)
            applying = true
            if owner == "toolbox" then
                if not file.ours then
                    MuteSoundFile(id)
                end
                ours = ours + 1
            elseif owner == "other" then
                others = others + 1
            elseif file.ours then
                UnmuteSoundFile(id)
            end
            applying = false
            file.ours = owner == "toolbox"
        end
        if not settings.enabled then
            status:SetText("NoFizzle is off.")
        elseif ours == 0 then
            local source = type(leatrix) == "table"
                and leatrix.MuteGameSounds == "On"
                and leatrix.MuteFizzle == "On"
            status:SetText(
                source and "NoFizzle paused. Leatrix Plus mutes spell fizzles."
                    or "NoFizzle paused. Another addon mutes spell fizzles."
            )
        elseif others > 0 then
            status:SetText(("NoFizzle mutes %d sounds. Other addons handle the rest."):format(ours))
        else
            status:SetText("NoFizzle is active.")
        end
    end

    local anchor = page.checkbox(
        "enabled",
        "Mute spell fizzles",
        "Silence the Holy, Fire, Nature, Frost and Shadow sounds when a cast fails. Voice lines still follow the game's Error Speech setting.",
        sync
    )
    status:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -20)

    -- Leatrix keeps edits private until logout and reapplies its whole mute
    -- table even for unrelated changes. Wait for the batch to finish.
    local function observe(sound, muted)
        if applying then
            return
        end
        local file = files[tonumber(sound)]
        if not file then
            return
        end
        file.observed = muted
        file.ours = false
        if ready and not queued then
            queued = true
            C_Timer.After(0, sync)
        end
    end
    hooksecurefunc("MuteSoundFile", function(sound)
        observe(sound, true)
    end)
    hooksecurefunc("UnmuteSoundFile", function(sound)
        observe(sound, false)
    end)
    page.frame:RegisterEvent("PLAYER_LOGIN")
    page.frame:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_LOGIN")
        C_Timer.After(0, function()
            ready = true
            sync()
        end)
    end)
end)
