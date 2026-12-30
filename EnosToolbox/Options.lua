local ADDON, ns = ...
local window, db
local pages = {}

local function label(parent, font, text)
    local line = parent:CreateFontString(nil, "ARTWORK", font)
    line:SetText(text)
    return line
end

local function button(parent, text, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(124, 26)
    b:SetText(text)
    b:SetScript("OnClick", action)
    return b
end

-- Only this launcher lives inside Options > AddOns.
local function registerLauncher()
    local panel = CreateFrame("Frame")
    panel:Hide()
    local title = label(panel, "GameFontNormalHuge", ns.title)
    title:SetScale(2)
    title:SetPoint("CENTER", panel, "CENTER", 16, 48)
    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.icon)
    icon:SetSize(54, 54)
    icon:SetPoint("RIGHT", title, "LEFT", -12, 0)
    local version = C_AddOns.GetAddOnMetadata(ADDON, "Version")
    label(panel, "GameFontHighlight", "Version: " .. version):SetPoint("CENTER", 0, 36)
    label(panel, "GameFontHighlightLarge", "Open directly with /eno"):SetPoint("CENTER", 0, 6)
    local open = button(panel, "Open Options", function()
        SettingsPanel:Close(true)
        if not SettingsPanel:IsShown() then
            ns.openOptions()
        end
    end)
    open:SetScale(1.6)
    open:SetSize(168, 24)
    open:SetPoint("CENTER", panel, "CENTER", 0, -30)
    local category = Settings.RegisterCanvasLayoutCategory(panel, ns.title)
    Settings.RegisterAddOnCategory(category)
end

local function selectPage(name)
    db.selectedModule = name
    for key, page in pairs(pages) do
        local selected = key == name
        page.frame:SetShown(selected)
        page.selection:SetShown(selected)
        page.name:SetFontObject(selected and "GameFontNormal" or "GameFontHighlight")
    end
end

function ns.hideToolbox()
    window:Hide()
end

function ns.showToolbox(name)
    selectPage(pages[name] and name or db.selectedModule)
    window:Show()
    window:Raise()
end

local function createPage(module, index)
    local nav = CreateFrame("Button", nil, window)
    nav:SetSize(164, 38)
    nav:SetPoint("TOPLEFT", 12, -36 - (index - 1) * 40)
    nav:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local selection = nav:CreateTexture(nil, "BACKGROUND")
    selection:SetAllPoints()
    selection:SetColorTexture(0.8, 0.52, 0.1, 0.26)
    local icon = nav:CreateTexture(nil, "ARTWORK")
    icon:SetSize(26, 26)
    icon:SetPoint("LEFT", 6, 0)
    icon:SetTexture("Interface\\Icons\\" .. module.icon)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local name = label(nav, "GameFontHighlight", module.name)
    name:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    nav:SetScript("OnClick", function()
        selectPage(module.name)
    end)

    local frame = CreateFrame("Frame", nil, window)
    frame:SetPoint("TOPLEFT", 202, -44)
    frame:SetPoint("BOTTOMRIGHT", -24, 24)
    local last = label(frame, "GameFontNormalLarge", module.name)
    last:SetPoint("TOPLEFT")
    local settings = db[module.name] or {}
    db[module.name] = settings
    local page = { frame = frame, selection = selection, name = name }
    pages[module.name] = page

    local function describe(control, text)
        local desc = label(frame, "GameFontHighlight", text)
        desc:SetJustifyH("LEFT")
        desc:SetPoint("TOPLEFT", control, "BOTTOMLEFT", 2, -4)
        desc:SetWidth(394)
        desc:SetSpacing(3)
        last = desc
    end

    function page.checkbox(key, text, help, changed)
        if settings[key] == nil then
            settings[key] = true
        end
        local check = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        check:SetSize(26, 26)
        check:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -2, -15)
        check.Text:SetFontObject("GameFontNormal")
        check.Text:SetText(text)
        check:SetHitRectInsets(0, -check.Text:GetStringWidth(), 0, 0)
        check:SetChecked(settings[key])
        check:SetScript("OnClick", function(self)
            settings[key] = self:GetChecked()
            changed()
        end)
        describe(check, help)
        return last
    end

    function page.action(text, help, action)
        local b = button(frame, text, action)
        b:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -2, -18)
        describe(b, help)
    end

    module.init(settings, page)
end

function ns.initOptions(settings, modules)
    db = settings
    window = CreateFrame("Frame", "EnosToolboxWindow", UIParent, "BasicFrameTemplateWithInset")
    window:Hide()
    window:SetSize(620, math.max(346, 60 + #modules * 40))
    window.TitleText:SetText(ns.title)
    window:SetFrameStrata("HIGH")
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetPoint("CENTER", UIParent, "CENTER", db.x or 0, db.y or 0)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        db.x, db.y = x - cx, y - cy
    end)
    tinsert(UISpecialFrames, "EnosToolboxWindow")
    local divider = window:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(0.75, 0.62, 0.36, 0.45)
    divider:SetWidth(1)
    divider:SetPoint("TOPLEFT", 181, -33)
    divider:SetPoint("BOTTOMLEFT", 181, 16)
    for index, module in ipairs(modules) do
        createPage(module, index)
    end
    if not pages[db.selectedModule] then
        db.selectedModule = modules[1].name
    end
    registerLauncher()
end
