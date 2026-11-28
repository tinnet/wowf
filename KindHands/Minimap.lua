-- KindHands minimap button: click shows or hides the buff button, right-click opens
-- the options. Drag around the rim; the first run picks a gap (same as SpaceFish's).
local ADDON, ns = ...
local ICON = "Interface\\Icons\\Spell_Holy_SealOfSacrifice"

local db
local minimapButton

local function placeMinimapButton()
    local a = math.rad(db.minimapAngle or 220)
    local r = Minimap:GetWidth() / 2 + 10
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

-- Angles (degrees) of other small frames on the minimap's rim.
local function occupiedAngles()
    local mx, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    local r = Minimap:GetWidth() / 2 * ms
    local angles = {}
    for _, parent in ipairs({ Minimap, MinimapCluster }) do
        for _, child in ipairs({ parent:GetChildren() }) do
            local cx, cy = child:GetCenter()
            if child ~= minimapButton and child:IsShown() and cx then
                local cs = child:GetEffectiveScale()
                local dx, dy = cx * cs - mx * ms, cy * cs - my * ms
                local dist = math.sqrt(dx * dx + dy * dy)
                local size = math.max(child:GetSize()) * cs
                if size < r and dist > r * 0.75 and dist < r * 1.6 then
                    angles[#angles + 1] = math.deg(math.atan2(dy, dx))
                end
            end
        end
    end
    return angles
end

local function autoPlaceMinimapButton()
    local taken = occupiedAngles()
    local bestAngle, bestGap = 220, -1
    for step = 0, 71 do
        local a = (220 + step * 5) % 360
        local gap = 180
        for _, t in ipairs(taken) do
            gap = math.min(gap, math.abs((a - t + 180) % 360 - 180))
        end
        if gap > bestGap then
            bestAngle, bestGap = a, gap
        end
    end
    db.minimapAngle = bestAngle
    placeMinimapButton()
end

local function createMinimapButton()
    local b = CreateFrame("Button", "KindHandsMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    local function onDragUpdate()
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        db.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx))
        placeMinimapButton()
    end
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", onDragUpdate)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.openOptions()
        else
            ns.togglePrompt()
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("KindHands")
        GameTooltip:AddLine("Click: show or hide the buff button.", 1, 1, 1)
        GameTooltip:AddLine("Right-click: options.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move.", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    minimapButton = b
    placeMinimapButton()
end

-- also listed in the minimap's addon menu (AddonCompartmentFunc in the .toc)
function KindHands_Compartment(_, mouse)
    if mouse == "RightButton" then
        ns.openOptions()
    else
        ns.togglePrompt()
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg)
    if event == "PLAYER_LOGIN" then
        if not db.minimapAngle then
            -- first run: wait for other addons to place their buttons, then avoid them
            C_Timer.After(2, autoPlaceMinimapButton)
        end
    elseif arg == ADDON then
        self:UnregisterEvent("ADDON_LOADED")
        db = ns.db
        createMinimapButton()
        self:RegisterEvent("PLAYER_LOGIN")
    end
end)
