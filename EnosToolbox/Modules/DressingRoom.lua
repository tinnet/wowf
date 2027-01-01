-- An "All items" button in the game's own dressing room (the window Ctrl-clicking an item
-- opens): takes everything off the model, so the next item you Ctrl-click shows on its own.
-- Clicked again with nothing on, it puts back what was showing before, including items you
-- were trying on. Blizzard's Reset button still goes back to your own gear.
--
-- It's a child of the Reset button because Blizzard hides that one when the dressing room
-- shows a mount or pet. It sits in the model's corner, not the bottom row: that row has no
-- room left when the window is minimized.
local _, ns = ...
local NOTHING = Constants.Transmog.NoTransmogID

local takenOff = {} -- slot ID -> ItemTransmogInfo, from the last time we took it all off

-- What the model has on: slot ID -> ItemTransmogInfo, without the empty slots.
local function itemsOn(actor)
    local items = {}
    for slot, info in pairs(actor:GetItemTransmogInfoList() or {}) do
        if info.appearanceID ~= NOTHING then
            items[slot] = info
        end
    end
    return items
end

local button
function ns.showDressCodeButton(show)
    if button then
        button:SetShown(show)
        return
    end
    if not show then
        return
    end
    button = CreateFrame("Button", "DressCodeAllItemsButton", DressUpFrame.ResetButton)
    button:SetSize(30, 30)
    button:SetPoint("BOTTOMRIGHT", DressUpFrame.ModelScene, "BOTTOMRIGHT", -6, 6)
    button:SetNormalTexture("Interface\\Icons\\INV_Shirt_01")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    local function showTooltip()
        local actor = DressUpFrame.ModelScene:GetPlayerActor()
        if not actor then
            return
        end
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText("All items")
        if next(itemsOn(actor)) then
            GameTooltip:AddLine("Click to take everything off", 1, 1, 1)
        elseif next(takenOff) then
            GameTooltip:AddLine("Click to put everything back on", 1, 1, 1)
        end
        GameTooltip:Show()
    end

    button:SetScript("OnClick", function()
        local actor = DressUpFrame.ModelScene:GetPlayerActor()
        if not actor then
            return
        end
        local on = itemsOn(actor)
        if next(on) then
            takenOff = on
            actor:Undress()
        else
            -- in slot order, so the main hand goes on before the off hand
            for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
                if takenOff[slot] then
                    -- same arguments as Blizzard's DressUpItemTransmogInfoList
                    actor:SetItemTransmogInfo(takenOff[slot], slot, slot ~= INVSLOT_MAINHAND)
                end
            end
        end
        PlaySound(SOUNDKIT.GS_TITLE_OPTION_OK)
        showTooltip()
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end
