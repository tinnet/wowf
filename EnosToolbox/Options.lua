local ADDON, ns = ...
local window, db
local pages = {}
local WIDTH = 760
local CONTENT_LEFT, CONTENT_RIGHT = 204, 38
local CONTENT_WIDTH = WIDTH - CONTENT_LEFT - CONTENT_RIGHT
local version = C_AddOns.GetAddOnMetadata(ADDON, "Version")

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
        page.name:SetFontObject(selected and "GameFontHighlight" or "GameFontNormal")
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
    nav:SetSize(158, 34)
    nav:SetPoint("TOPLEFT", 20, -46 - (index - 1) * 37)
    local hover = nav:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetAtlas("Options_List_Hover")
    local selection = nav:CreateTexture(nil, "BACKGROUND")
    selection:SetAllPoints()
    selection:SetAtlas("Options_List_Active")
    local icon = nav:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", 10, 0)
    icon:SetTexture("Interface\\Icons\\" .. module.icon)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local name = label(nav, "GameFontHighlight", module.name)
    name:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    nav:SetScript("OnClick", function()
        selectPage(module.name)
    end)

    local frame = CreateFrame("Frame", nil, window)
    frame:SetPoint("TOPLEFT", CONTENT_LEFT, -52)
    frame:SetPoint("BOTTOMRIGHT", -CONTENT_RIGHT, 66)
    local title = label(frame, "GameFontNormalLarge", module.name)
    title:SetPoint("TOPLEFT")
    local last = frame:CreateTexture(nil, "ARTWORK")
    last:SetColorTexture(0.59, 0.46, 0.17, 1)
    last:SetSize(CONTENT_WIDTH, 1)
    last:SetPoint("TOPLEFT", 0, -26)
    local store = module.perCharacter and EnosToolboxCharDB or db
    local settings = store[module.name] or {}
    store[module.name] = settings
    local page = { frame = frame, selection = selection, name = name, width = CONTENT_WIDTH }
    pages[module.name] = page

    function page.checkbox(key, text, help, changed)
        if settings[key] == nil then
            settings[key] = true
        end
        local check = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        check:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -4, -10)
        check.Text:ClearAllPoints()
        check.Text:SetPoint("LEFT", check, "RIGHT", 4, 1)
        check.Text:SetFontObject("GameFontNormal")
        check.Text:SetText(text)
        check:SetHitRectInsets(0, -check.Text:GetStringWidth() - 4, 0, 0)
        check:SetChecked(settings[key])
        check:SetScript("OnClick", function(self)
            settings[key] = self:GetChecked()
            changed()
        end)
        local desc = label(frame, "GameFontHighlight", help)
        desc:SetJustifyH("LEFT")
        desc:SetWidth(CONTENT_WIDTH - 32)
        desc:SetPoint("TOPLEFT", check.Text, "BOTTOMLEFT", 0, -3)
        desc:SetSpacing(2)
        -- Keep subsequent controls aligned to the page despite the text indent.
        last = frame:CreateTexture(nil, "BACKGROUND")
        last:SetSize(1, 1)
        last:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", -32, 0)
        return last, desc
    end

    module.init(settings, page)
end

function ns.initOptions(settings, modules)
    db = settings
    -- Borrow the Options artwork without registering as a managed UI panel.
    window = CreateFrame("Frame", "EnosToolboxWindow", UIParent, "SettingsFrameTemplate")
    ---@cast window SettingsFrameTemplate
    window:Hide()
    window:SetSize(WIDTH, math.max(474, 110 + #modules * 37))
    window.NineSlice.Text:SetText(ns.title)
    window.ClosePanelButton:SetScript("OnClick", ns.hideToolbox)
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
    local inset = window:CreateTexture(nil, "OVERLAY", nil, 2)
    inset:SetAtlas("Options_InnerFrame")
    inset:SetPoint("TOPLEFT", 17, -34)
    inset:SetPoint("BOTTOMRIGHT", -17, 46)
    local close = button(window, "Close", ns.hideToolbox)
    close:SetSize(96, 22)
    close:SetPoint("BOTTOMRIGHT", -16, 16)
    label(window, "GameFontHighlightSmall", "Version " .. version):SetPoint("BOTTOMLEFT", 24, 20)
    for index, module in ipairs(modules) do
        createPage(module, index)
    end
    if not pages[db.selectedModule] then
        db.selectedModule = modules[1].name
    end
    registerLauncher()
end
