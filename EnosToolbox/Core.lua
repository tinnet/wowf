local ADDON, ns = ...
ns.title = "Eno's Toolbox"
ns.icon = "Interface\\Icons\\INV_Misc_EngGizmos_19"
local modules = {}

function ns.registerModule(name, icon, init, perCharacter)
    modules[#modules + 1] = { name = name, icon = icon, init = init, perCharacter = perCharacter }
end

function ns.loadedGlobal(addon, key)
    local _, loaded = C_AddOns.IsAddOnLoaded(addon)
    return loaded and _G[key]
end

-- The minimap and slash commands never open Blizzard's panel manager.
function ns.openOptions()
    ns.showToolbox()
end

EnosToolbox_Compartment = ns.openOptions
SLASH_ENOSTOOLBOX1 = "/eno"
SlashCmdList.ENOSTOOLBOX = ns.openOptions

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, _, addon)
    if addon ~= ADDON then
        return
    end
    self:UnregisterEvent("ADDON_LOADED")
    EnosToolboxDB = EnosToolboxDB or {}
    EnosToolboxCharDB = EnosToolboxCharDB or {}
    local db = EnosToolboxDB
    ns.initOptions(db, modules)
    ns.initMinimap(db)
end)
