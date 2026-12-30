local ADDON, ns = ...
ns.title = "Eno's Toolbox"
local category
local modules = {}

-- Modules share one options page, each with a section and its own saved settings.
function ns.registerModule(name, init)
    modules[#modules + 1] = { name = name, init = init }
end

function ns.openOptions()
    if category then
        Settings.OpenToCategory(category:GetID())
    end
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
    local db = EnosToolboxDB
    local layout
    category, layout = Settings.RegisterVerticalLayoutCategory(ns.title)
    for _, module in ipairs(modules) do
        db[module.name] = db[module.name] or {}
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(module.name))
        module.init(db[module.name], category, layout)
    end
    Settings.RegisterAddOnCategory(category)
    ns.initMinimap(db)
end)
