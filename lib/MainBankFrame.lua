local _, ns = ...

local BankAPI = ns.BankAPI
local SlotButton = ns.SlotButton
local BagWindow = ns.BagWindow

local MainBankFrame = {}
ns.MainBankFrame = MainBankFrame

local MAIN_COLS = 8
local SLOT_SIZE = 37
local SLOT_SPACING = 6
local BAG_BTN_SIZE = 34
local BAG_BTN_SPACING = 6
local GRID_LEFT = 18
local GRID_TOP = -50

StaticPopupDialogs["CLASSICBANK_PURCHASE_SLOT"] = {
    text = "Purchase the next bank bag slot for %s?",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        BankAPI.PurchaseNextSlot()
    end,
    timeout = 0,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function PromptPurchaseNextSlot()
    local numPurchased, isFull = BankAPI.GetPurchasedBagSlotCount()
    if isFull then
        return
    end
    local cost = BankAPI.GetNextSlotCost(numPurchased)
    if GetMoney() >= cost then
        StaticPopup_Show("CLASSICBANK_PURCHASE_SLOT", BankAPI.FormatCoin(cost))
    else
        UIErrorsFrame:AddMessage(ERR_NOT_ENOUGH_MONEY or "Not enough money.", 1, 0.1, 0.1)
    end
end

local function SaveMainPosition(frame)
    if not ClassicBankDB then
        return
    end
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    if point then
        ClassicBankDB.mainPosition = {
            point = point,
            relativePoint = relativePoint,
            x = x,
            y = y,
        }
    end
end

local function RestoreMainPosition(frame)
    local pos = ClassicBankDB and ClassicBankDB.mainPosition
    frame:ClearAllPoints()
    if pos and pos.point then
        frame:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or 0)
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -104)
    end
end

local function CreateBagSlotButton(parent, slotIndex)
    local btn = CreateFrame("CheckButton", "ClassicBankBagSlot" .. slotIndex, parent)
    btn:SetSize(BAG_BTN_SIZE, BAG_BTN_SIZE)
    btn.slotIndex = slotIndex
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    btn.EmptyBG = bg

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    btn.Icon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(BAG_BTN_SIZE + 20, BAG_BTN_SIZE + 20)
    border:SetPoint("CENTER")
    border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    border:SetBlendMode("ADD")
    border:SetVertexColor(1, 0.85, 0.2, 0.85)
    border:Hide()
    btn.ActiveBorder = border

    local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    highlight:SetBlendMode("ADD")

    local lockOverlay = btn:CreateTexture(nil, "OVERLAY")
    lockOverlay:SetAllPoints()
    lockOverlay:SetColorTexture(0.65, 0.08, 0.08, 0.45)
    lockOverlay:Hide()
    btn.LockOverlay = lockOverlay

    btn:SetScript("OnClick", function(self)
        local numPurchased = BankAPI.GetPurchasedBagSlotCount()
        if self.slotIndex > numPurchased then
            if self.slotIndex == numPurchased + 1 then
                PromptPurchaseNextSlot()
            end
            return
        end

        local invID = self.invID
        if CursorHasItem() and invID then
            if PutItemInBag then
                PutItemInBag(invID)
            else
                PickupInventoryItem(invID)
            end
            return
        end

        if self.bagID and BankAPI.GetNumSlots(self.bagID) > 0 then
            BagWindow.Toggle(self.bagID, self.slotIndex)
        end
    end)

    btn:SetScript("OnDragStart", function(self)
        local numPurchased = BankAPI.GetPurchasedBagSlotCount()
        if self.slotIndex <= numPurchased and self.invID then
            PickupInventoryItem(self.invID)
        end
    end)

    btn:SetScript("OnReceiveDrag", function(self)
        local numPurchased = BankAPI.GetPurchasedBagSlotCount()
        if self.slotIndex <= numPurchased and self.invID then
            if PutItemInBag then
                PutItemInBag(self.invID)
            else
                PickupInventoryItem(self.invID)
            end
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local numPurchased = BankAPI.GetPurchasedBagSlotCount()

        if self.slotIndex <= numPurchased then
            local hasBag = self.invID and GetInventoryItemTexture("player", self.invID) ~= nil
            if hasBag then
                GameTooltip:SetInventoryItem("player", self.invID)
                GameTooltip:AddLine("Click to open or close bag", 0.2, 1, 0.2)
            else
                GameTooltip:AddLine("Bank Bag Slot " .. self.slotIndex, 1, 1, 1)
                GameTooltip:AddLine("Place a bag here to expand bank storage.", 0.8, 0.8, 0.8, true)
            end
        elseif self.slotIndex == numPurchased + 1 then
            local cost = BankAPI.GetNextSlotCost(numPurchased)
            GameTooltip:AddLine("Locked Bank Bag Slot", 1, 0.2, 0.2)
            GameTooltip:AddLine("Click to purchase for: " .. BankAPI.FormatCoin(cost), 1, 0.82, 0)
        else
            GameTooltip:AddLine("Locked Bank Bag Slot", 1, 0.2, 0.2)
            GameTooltip:AddLine("Purchase previous bank slots first.", 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return btn
end

function MainBankFrame.Init()
    if MainBankFrame.frame then
        return MainBankFrame.frame
    end

    local ok, frame = pcall(CreateFrame, "Frame", "ClassicBankFrame", UIParent, "BasicFrameTemplateWithInset")
    if not ok or not frame then
        frame = CreateFrame("Frame", "ClassicBankFrame", UIParent, "BackdropTemplate")
    end

    MainBankFrame.frame = frame
    frame:SetSize(320, 355)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveMainPosition(self)
    end)
    frame:Hide()

    if frame.TitleText then
        frame.TitleText:SetText(BANK or "Bank")
    elseif frame.SetTitle then
        frame:SetTitle(BANK or "Bank")
    end

    -- Match Blizzard's warm charcoal background (#2B2722) and tighten Inset under title bar
    if frame.Bg then
        frame.Bg:Hide()
    end

    local lightBg = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    lightBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -20)
    lightBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
    lightBg:SetColorTexture(0.169, 0.153, 0.133, 0.98)
    frame.LightBG = lightBg

    if frame.Inset then
        frame.Inset:ClearAllPoints()
        frame.Inset:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -24)
        frame.Inset:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
        if frame.Inset.Bg then
            frame.Inset.Bg:Hide()
        end
    end

    -- Register for Escape-to-close
    if UISpecialFrames then
        table.insert(UISpecialFrames, "ClassicBankFrame")
    end

    frame:SetScript("OnHide", function()
        BagWindow.CloseAll(true)
        if ns.isBankOpen and not ns.closingFromEvent then
            ns.isBankOpen = false
            if CloseBankFrame then
                CloseBankFrame()
            end
        end
    end)

    -- Sub-header / section label for main bank items
    local slotsLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    slotsLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_LEFT, -32)
    slotsLabel:SetText("Bank Storage")
    frame.SlotsLabel = slotsLabel

    -- Container for main bank slots
    frame.slotButtons = {}

    -- Bag Slots label
    local bagLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.BagLabel = bagLabel

    -- Bag slot buttons row
    frame.bagSlotButtons = {}

    -- Purchase bag slot row (Classic "Slot Cost + Purchase" UI)
    local purchaseLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    purchaseLabel:SetText("Next Bag Slot:")
    frame.PurchaseLabel = purchaseLabel

    local purchaseCostText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.PurchaseCostText = purchaseCostText

    local purchaseBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    purchaseBtn:SetSize(80, 22)
    purchaseBtn:SetText(PURCHASE or "Purchase")
    purchaseBtn:SetScript("OnClick", function()
        PromptPurchaseNextSlot()
    end)
    frame.PurchaseBtn = purchaseBtn

    return frame
end

function MainBankFrame.RefreshMoney()
    local frame = MainBankFrame.frame
    if frame and frame.PurchaseBtn and frame.PurchaseBtn:IsShown() then
        local numPurchased, isFull = BankAPI.GetPurchasedBagSlotCount()
        if not isFull then
            local cost = BankAPI.GetNextSlotCost(numPurchased)
            frame.PurchaseBtn:SetEnabled(GetMoney() >= cost)
        end
    end
end

function MainBankFrame.RefreshBagSlotHighlights()
    local frame = MainBankFrame.frame
    if not frame or not frame:IsShown() then
        return
    end

    for _, btn in ipairs(frame.bagSlotButtons) do
        if btn:IsShown() and btn.bagID then
            local hasBag = BankAPI.GetNumSlots(btn.bagID) > 0
            local isOpen = hasBag and BagWindow.IsOpen(btn.bagID)
            btn:SetChecked(isOpen)
            if btn.ActiveBorder then
                btn.ActiveBorder:SetShown(isOpen)
            end
        end
    end
end

function MainBankFrame.Refresh()
    local frame = MainBankFrame.Init()
    local mainBagID, bankBags = BankAPI.DiscoverBankBags()
    local numMainSlots = BankAPI.GetNumSlots(mainBagID)
    local freeMainSlots = BankAPI.GetFreeSlots(mainBagID)

    if frame.SlotsLabel then
        frame.SlotsLabel:SetText(string.format("Bank Storage (%d/%d)", math.max(0, numMainSlots - freeMainSlots), numMainSlots))
    end

    -- Layout main bank slots
    local mainRows = math.max(1, math.ceil(numMainSlots / MAIN_COLS))
    for slot = 1, numMainSlots do
        local btn = frame.slotButtons[slot]
        if not btn then
            btn = SlotButton.Create(frame, "ClassicBankSlot" .. slot)
            frame.slotButtons[slot] = btn
        end

        local idx = slot - 1
        local col = idx % MAIN_COLS
        local row = math.floor(idx / MAIN_COLS)
        btn:ClearAllPoints()
        btn:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            GRID_LEFT + col * (SLOT_SIZE + SLOT_SPACING),
            GRID_TOP - row * (SLOT_SIZE + SLOT_SPACING)
        )
        SlotButton.Update(btn, mainBagID, slot)
        btn:Show()
    end

    for slot = numMainSlots + 1, #frame.slotButtons do
        frame.slotButtons[slot]:Hide()
    end

    -- Position bag slots bar below main grid
    local gridHeight = mainRows * SLOT_SIZE + math.max(0, mainRows - 1) * SLOT_SPACING
    local bagSectionY = GRID_TOP - gridHeight - 16

    frame.BagLabel:ClearAllPoints()
    frame.BagLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_LEFT, bagSectionY)
    frame.BagLabel:SetText("Bag Slots (Click to open individually)")

    local bagRowY = bagSectionY - 18
    local numPurchased, isFull = BankAPI.GetPurchasedBagSlotCount()
    for i, bagInfo in ipairs(bankBags) do
        local bagBtn = frame.bagSlotButtons[i]
        if not bagBtn then
            bagBtn = CreateBagSlotButton(frame, i)
            frame.bagSlotButtons[i] = bagBtn
        end

        bagBtn.bagID = bagInfo.bagID
        bagBtn.slotIndex = bagInfo.slotIndex
        bagBtn.invID = BankAPI.GetBagInventoryID(bagInfo.bagID, bagInfo.slotIndex)

        bagBtn:ClearAllPoints()
        bagBtn:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            GRID_LEFT + (i - 1) * (BAG_BTN_SIZE + BAG_BTN_SPACING),
            bagRowY
        )

        local isPurchased = (i <= numPurchased)
        local tex = bagBtn.invID and GetInventoryItemTexture("player", bagBtn.invID)
        if isPurchased then
            bagBtn.LockOverlay:Hide()
            if tex then
                bagBtn.Icon:SetTexture(tex)
                bagBtn.Icon:Show()
                bagBtn.EmptyBG:Hide()
            else
                bagBtn.Icon:Hide()
                bagBtn.EmptyBG:Show()
            end
        else
            bagBtn.Icon:Hide()
            bagBtn.EmptyBG:Show()
            bagBtn.LockOverlay:Show()
        end
        bagBtn:Show()
    end

    for i = #bankBags + 1, #frame.bagSlotButtons do
        frame.bagSlotButtons[i]:Hide()
    end

    -- Purchase row below bag slots (when more slots can be purchased)
    local nextY = bagRowY - BAG_BTN_SIZE - 10
    if not isFull then
        local cost = BankAPI.GetNextSlotCost(numPurchased)
        frame.PurchaseLabel:ClearAllPoints()
        frame.PurchaseLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", GRID_LEFT, nextY - 4)
        frame.PurchaseLabel:Show()

        frame.PurchaseCostText:ClearAllPoints()
        frame.PurchaseCostText:SetPoint("LEFT", frame.PurchaseLabel, "RIGHT", 6, 0)
        frame.PurchaseCostText:SetText(BankAPI.FormatCoin(cost))
        frame.PurchaseCostText:Show()

        frame.PurchaseBtn:ClearAllPoints()
        frame.PurchaseBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -GRID_LEFT, nextY)
        frame.PurchaseBtn:SetEnabled(GetMoney() >= cost)
        frame.PurchaseBtn:Show()

        nextY = nextY - 28
    else
        frame.PurchaseLabel:Hide()
        frame.PurchaseCostText:Hide()
        frame.PurchaseBtn:Hide()
    end

    -- Compute dynamic frame size
    local mainGridWidth = MAIN_COLS * SLOT_SIZE + (MAIN_COLS - 1) * SLOT_SPACING
    local bagsRowWidth = #bankBags * BAG_BTN_SIZE + math.max(0, #bankBags - 1) * BAG_BTN_SPACING
    local contentWidth = math.max(mainGridWidth, bagsRowWidth)
    local totalWidth = GRID_LEFT * 2 + contentWidth
    local totalHeight = math.abs(nextY) + 12

    frame:SetSize(totalWidth, totalHeight)
    MainBankFrame.RefreshMoney()
    MainBankFrame.RefreshBagSlotHighlights()
end

function MainBankFrame.Show()
    local frame = MainBankFrame.Init()
    RestoreMainPosition(frame)
    frame:Show()
    MainBankFrame.Refresh()

    local _, bankBags = BankAPI.DiscoverBankBags()
    BagWindow.RestoreOpenBags(bankBags)
    MainBankFrame.RefreshBagSlotHighlights()
end

function MainBankFrame.Hide()
    if MainBankFrame.frame and MainBankFrame.frame:IsShown() then
        MainBankFrame.frame:Hide()
    end
    BagWindow.CloseAll(true)
end

function MainBankFrame.ResetPosition()
    if ClassicBankDB then
        ClassicBankDB.mainPosition = nil
    end
    if MainBankFrame.frame then
        RestoreMainPosition(MainBankFrame.frame)
    end
end
