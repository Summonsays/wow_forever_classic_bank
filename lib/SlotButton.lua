local _, ns = ...

local BankAPI = ns.BankAPI
local SlotButton = {}
ns.SlotButton = SlotButton

local SLOT_SIZE = 37

local function CreateRawItemButton(name, parent)
    local ok, btn = pcall(CreateFrame, "ItemButton", name, parent)
    if ok and btn then
        return btn
    end
    return CreateFrame("Button", name, parent, "ItemButtonTemplate")
end

local function SetTextureHelper(btn, texture)
    if SetItemButtonTexture then
        SetItemButtonTexture(btn, texture)
        return
    end
    local icon = btn.icon or btn.Icon or (btn:GetName() and _G[btn:GetName() .. "IconTexture"])
    if icon then
        icon:SetTexture(texture)
        icon:SetShown(texture ~= nil)
    end
end

local function SetCountHelper(btn, count)
    if SetItemButtonCount then
        SetItemButtonCount(btn, count)
        return
    end
    local countText = btn.Count or (btn:GetName() and _G[btn:GetName() .. "Count"])
    if countText then
        if count and count > 1 then
            countText:SetText(count)
            countText:Show()
        else
            countText:Hide()
        end
    end
end

local function SetDesaturatedHelper(btn, locked)
    if SetItemButtonDesaturated then
        SetItemButtonDesaturated(btn, locked)
        return
    end
    local icon = btn.icon or btn.Icon or (btn:GetName() and _G[btn:GetName() .. "IconTexture"])
    if icon then
        icon:SetDesaturated(locked and true or false)
    end
end

local function SetQualityHelper(btn, quality, hyperlink)
    if SetItemButtonQuality then
        SetItemButtonQuality(btn, quality, hyperlink)
        return
    end
    local border = btn.IconBorder
    if not border then
        return
    end
    if quality and quality >= (Enum and Enum.ItemQuality and Enum.ItemQuality.Uncommon or 2) and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
        local color = ITEM_QUALITY_COLORS[quality]
        border:SetVertexColor(color.r, color.g, color.b)
        border:Show()
    else
        border:Hide()
    end
end

function SlotButton.Create(parent, name)
    local btn = CreateRawItemButton(name, parent)
    btn:SetSize(SLOT_SIZE, SLOT_SIZE)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    -- Classic textured empty slot backdrop + native UI-Quickslot2 border (pixel-snapping disabled to avoid row clipping)
    if not btn.ClassicEmptyBG then
        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        bg:SetAlpha(0.9)
        if bg.SetSnapToPixelGrid then
            bg:SetSnapToPixelGrid(false)
            bg:SetTexelSnappingBias(0)
        end
        btn.ClassicEmptyBG = bg
    end

    local normalTex = btn.NormalTexture or (btn.GetNormalTexture and btn:GetNormalTexture())
    if normalTex then
        normalTex:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        normalTex:ClearAllPoints()
        normalTex:SetSize(62, 62)
        normalTex:SetPoint("CENTER")
        if normalTex.SetSnapToPixelGrid then
            normalTex:SetSnapToPixelGrid(false)
            normalTex:SetTexelSnappingBias(0)
        end
    end

    btn.SplitStack = function(self, split)
        if self.bagID ~= nil and self.slotID ~= nil then
            BankAPI.SplitItem(self.bagID, self.slotID, split)
        end
    end

    btn:SetScript("OnClick", function(self, mouseButton)
        if self.bagID == nil or self.slotID == nil then
            return
        end

        local info = BankAPI.GetItemInfo(self.bagID, self.slotID)
        if info and info.hyperlink then
            local chatActive = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
            if (chatActive and IsModifiedClick("CHATLINK")) or IsModifiedClick("DRESSUP") then
                if HandleModifiedItemClick and HandleModifiedItemClick(info.hyperlink) then
                    return
                end
            end

            if (IsModifiedClick("SPLITSTACK") or (IsShiftKeyDown() and mouseButton == "RightButton")) and info.count > 1 then
                if StackSplitFrame and StackSplitFrame.OpenStackSplitFrame then
                    StackSplitFrame:OpenStackSplitFrame(info.count, self, "BOTTOMRIGHT", "TOPRIGHT")
                    if StackSplitFrame.SetFrameStrata then
                        StackSplitFrame:SetFrameStrata("DIALOG")
                    end
                    if StackSplitFrame.Raise then
                        StackSplitFrame:Raise()
                    end
                    return
                elseif OpenStackSplitFrame then
                    OpenStackSplitFrame(info.count, self, "BOTTOMRIGHT", "TOPRIGHT")
                    return
                end
            end
        end

        if mouseButton == "LeftButton" then
            BankAPI.PickupItem(self.bagID, self.slotID)
        elseif mouseButton == "RightButton" then
            BankAPI.UseItem(self.bagID, self.slotID)
        end
    end)

    btn:SetScript("OnDragStart", function(self)
        if self.bagID ~= nil and self.slotID ~= nil then
            BankAPI.PickupItem(self.bagID, self.slotID)
        end
    end)

    btn:SetScript("OnReceiveDrag", function(self)
        if self.bagID ~= nil and self.slotID ~= nil then
            BankAPI.PickupItem(self.bagID, self.slotID)
        end
    end)

    btn:SetScript("OnEnter", function(self)
        if self.bagID == nil or self.slotID == nil then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        BankAPI.SetTooltipForSlot(self.bagID, self.slotID)
        GameTooltip:Show()
        if (IsModifiedClick("COMPAREITEMS") or (GetCVarBool and GetCVarBool("alwaysCompareItems"))) and GameTooltip_ShowCompareItem then
            GameTooltip_ShowCompareItem(GameTooltip)
        end
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
        if ResetCursor then
            ResetCursor()
        end
    end)

    return btn
end

function SlotButton.Update(btn, bagID, slotID)
    btn.bagID = bagID
    btn.slotID = slotID

    local info = BankAPI.GetItemInfo(bagID, slotID)
    if info then
        SetTextureHelper(btn, info.icon)
        SetCountHelper(btn, info.count)
        SetDesaturatedHelper(btn, info.locked)
        SetQualityHelper(btn, info.quality, info.hyperlink)
        if btn.ClassicEmptyBG then
            btn.ClassicEmptyBG:Hide()
        end
    else
        SetTextureHelper(btn, nil)
        SetCountHelper(btn, 0)
        SetDesaturatedHelper(btn, false)
        SetQualityHelper(btn, nil, nil)
        if btn.ClassicEmptyBG then
            btn.ClassicEmptyBG:Show()
        end
    end
end
