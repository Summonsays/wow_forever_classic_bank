local _, ns = ...

local BankAPI = ns.BankAPI
local SlotButton = ns.SlotButton

local BagWindow = {}
ns.BagWindow = BagWindow

local windowsByBagID = {}

local COLUMNS = 4
local SLOT_SIZE = 37
local SLOT_SPACING = 5
local PADDING_X = 12
local HEADER_HEIGHT = 36
local PADDING_BOTTOM = 12

local BACKDROP_INFO = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileEdge = true,
    tileSize = 32,
    edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
}

local function GetSavedOpenState(bagID)
    if not ClassicBankDB or not ClassicBankDB.openBags then
        return false
    end
    return ClassicBankDB.openBags[bagID] == true
end

local function SetSavedOpenState(bagID, isOpen)
    if not ClassicBankDB then
        return
    end
    ClassicBankDB.openBags = ClassicBankDB.openBags or {}
    ClassicBankDB.openBags[bagID] = isOpen and true or false
end

local function SaveWindowPosition(frame)
    if not ClassicBankDB then
        return
    end
    ClassicBankDB.bagPositions = ClassicBankDB.bagPositions or {}
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    if point then
        ClassicBankDB.bagPositions[frame.bagID] = {
            point = point,
            relativePoint = relativePoint,
            x = x,
            y = y,
        }
    end
end

local function ApplyDefaultPosition(frame, slotIndex)
    frame:ClearAllPoints()
    local anchor = ns.MainBankFrame and ns.MainBankFrame.frame
    if anchor and anchor:IsShown() then
        -- Tile bags neatly in two columns to the right of the main bank frame
        local col = (slotIndex - 1) % 2
        local row = math.floor((slotIndex - 1) / 2)
        local xOffset = 10 + col * (frame:GetWidth() + 8)
        local yOffset = -row * (math.min(frame:GetHeight(), 220) + 8)
        frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", xOffset, yOffset)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 200 + (slotIndex - 1) * 20, 0)
    end
end

local function RestoreWindowPosition(frame)
    local pos = ClassicBankDB and ClassicBankDB.bagPositions and ClassicBankDB.bagPositions[frame.bagID]
    if pos and pos.point then
        frame:ClearAllPoints()
        frame:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or 0)
    else
        ApplyDefaultPosition(frame, frame.slotIndex or 1)
    end
end

local function CreateBagFrame(bagID, slotIndex)
    local frameName = "ClassicBankBagFrame" .. slotIndex
    local frame = CreateFrame("Frame", frameName, UIParent, "BackdropTemplate")
    frame.bagID = bagID
    frame.slotIndex = slotIndex
    frame.buttons = {}

    frame:SetBackdrop(BACKDROP_INFO)
    frame:SetBackdropColor(0.169, 0.153, 0.133, 0.98)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveWindowPosition(self)
    end)
    frame:Hide()

    -- Classic circular bag icon in top-left
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -10)
    local mask = frame:CreateMaskTexture()
    mask:SetAllPoints(icon)
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    icon:AddMaskTexture(mask)
    frame.BagIcon = icon

    -- Bag title
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    title:SetPoint("RIGHT", frame, "TOPRIGHT", -32, -22)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    frame.TitleText = title

    -- Close button
    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetSize(24, 24)
    closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -6)
    closeBtn:SetScript("OnClick", function()
        BagWindow.Close(bagID)
    end)

    frame:SetScript("OnHide", function()
        if ns.MainBankFrame then
            ns.MainBankFrame.RefreshBagSlotHighlights()
        end
    end)

    windowsByBagID[bagID] = frame
    return frame
end

local function GetOrCreateFrame(bagID, slotIndex)
    local frame = windowsByBagID[bagID]
    if not frame then
        frame = CreateBagFrame(bagID, slotIndex)
    else
        frame.slotIndex = slotIndex
    end
    return frame
end

function BagWindow.Refresh(bagID)
    local frame = windowsByBagID[bagID]
    if not frame or not frame:IsShown() then
        return
    end

    local numSlots = BankAPI.GetNumSlots(bagID)
    if numSlots <= 0 then
        frame:Hide()
        SetSavedOpenState(bagID, false)
        return
    end

    -- Update header icon & name
    local invID = BankAPI.GetBagInventoryID(bagID, frame.slotIndex)
    local bagTex = invID and GetInventoryItemTexture("player", invID)
    frame.BagIcon:SetTexture(bagTex or "Interface\\Icons\\INV_Misc_Bag_08")

    local bagName = BankAPI.GetBagName(bagID, frame.slotIndex) or ("Bank Bag " .. (frame.slotIndex or ""))
    local freeSlots = BankAPI.GetFreeSlots(bagID)
    frame.TitleText:SetText(string.format("%s (%d/%d)", bagName, numSlots - freeSlots, numSlots))

    local rows = math.ceil(numSlots / COLUMNS)
    local cols = math.min(numSlots, COLUMNS)
    local width = PADDING_X * 2 + cols * SLOT_SIZE + math.max(0, cols - 1) * SLOT_SPACING
    local height = HEADER_HEIGHT + PADDING_BOTTOM + rows * SLOT_SIZE + math.max(0, rows - 1) * SLOT_SPACING
    frame:SetSize(math.max(width, 190), height)

    -- Create/update item buttons in Classic right-to-left or top-left-to-bottom-right grid
    for slot = 1, numSlots do
        local btn = frame.buttons[slot]
        if not btn then
            btn = SlotButton.Create(frame, frame:GetName() .. "Item" .. slot)
            frame.buttons[slot] = btn
        end

        local idx = slot - 1
        local col = idx % COLUMNS
        local row = math.floor(idx / COLUMNS)
        btn:ClearAllPoints()
        btn:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            PADDING_X + col * (SLOT_SIZE + SLOT_SPACING),
            -(HEADER_HEIGHT + row * (SLOT_SIZE + SLOT_SPACING))
        )
        SlotButton.Update(btn, bagID, slot)
        btn:Show()
    end

    for slot = numSlots + 1, #frame.buttons do
        frame.buttons[slot]:Hide()
    end
end

function BagWindow.Open(bagID, slotIndex)
    if BankAPI.GetNumSlots(bagID) <= 0 then
        return false
    end
    local frame = GetOrCreateFrame(bagID, slotIndex)
    SetSavedOpenState(bagID, true)
    -- Size before RestoreWindowPosition so default tiling knows dimensions
    local numSlots = BankAPI.GetNumSlots(bagID)
    local rows = math.ceil(numSlots / COLUMNS)
    local cols = math.min(numSlots, COLUMNS)
    local width = PADDING_X * 2 + cols * SLOT_SIZE + math.max(0, cols - 1) * SLOT_SPACING
    local height = HEADER_HEIGHT + PADDING_BOTTOM + rows * SLOT_SIZE + math.max(0, rows - 1) * SLOT_SPACING
    frame:SetSize(math.max(width, 190), height)

    RestoreWindowPosition(frame)
    frame:Show()
    BagWindow.Refresh(bagID)
    if ns.MainBankFrame then
        ns.MainBankFrame.RefreshBagSlotHighlights()
    end
    return true
end

function BagWindow.Close(bagID)
    SetSavedOpenState(bagID, false)
    local frame = windowsByBagID[bagID]
    if frame and frame:IsShown() then
        frame:Hide()
    end
    if ns.MainBankFrame then
        ns.MainBankFrame.RefreshBagSlotHighlights()
    end
end

function BagWindow.Toggle(bagID, slotIndex)
    local frame = windowsByBagID[bagID]
    if frame and frame:IsShown() then
        BagWindow.Close(bagID)
    else
        BagWindow.Open(bagID, slotIndex)
    end
end

function BagWindow.IsOpen(bagID)
    local frame = windowsByBagID[bagID]
    return frame ~= nil and frame:IsShown()
end

function BagWindow.RestoreOpenBags(bankBags)
    for _, bagInfo in ipairs(bankBags) do
        if GetSavedOpenState(bagInfo.bagID) and BankAPI.GetNumSlots(bagInfo.bagID) > 0 then
            BagWindow.Open(bagInfo.bagID, bagInfo.slotIndex)
        else
            local frame = windowsByBagID[bagInfo.bagID]
            if frame then
                frame:Hide()
            end
        end
    end
end

function BagWindow.OpenAll(bankBags)
    for _, bagInfo in ipairs(bankBags) do
        if BankAPI.GetNumSlots(bagInfo.bagID) > 0 then
            BagWindow.Open(bagInfo.bagID, bagInfo.slotIndex)
        end
    end
end

function BagWindow.CloseAll(preserveSavedState)
    for bagID, frame in pairs(windowsByBagID) do
        if not preserveSavedState then
            SetSavedOpenState(bagID, false)
        end
        if frame:IsShown() then
            frame:Hide()
        end
    end
end

function BagWindow.RefreshAll()
    for bagID, frame in pairs(windowsByBagID) do
        if frame:IsShown() then
            BagWindow.Refresh(bagID)
        end
    end
end

function BagWindow.ResetPositions(bankBags)
    if ClassicBankDB then
        ClassicBankDB.bagPositions = {}
    end
    for _, bagInfo in ipairs(bankBags) do
        local frame = windowsByBagID[bagInfo.bagID]
        if frame and frame:IsShown() then
            ApplyDefaultPosition(frame, bagInfo.slotIndex)
        end
    end
end
