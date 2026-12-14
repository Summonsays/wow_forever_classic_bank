local _, ns = ...

local BankAPI = {}
ns.BankAPI = BankAPI

local function GetCContainer()
    return C_Container
end

function BankAPI.IsCamelotBankTabs()
    return Enum and Enum.BagIndex and Enum.BagIndex.Bank == nil and Enum.BagIndex.CharacterBankTab_1 ~= nil
end

function BankAPI.GetMainBankBagID()
    if Enum and Enum.BagIndex then
        if Enum.BagIndex.Bank ~= nil then
            return Enum.BagIndex.Bank
        end
        if Enum.BagIndex.CharacterBankTab_1 ~= nil then
            return Enum.BagIndex.CharacterBankTab_1
        end
    end
    return BANK_CONTAINER or -1
end

--- Discovers the main bank bag ID and all physical bank bag IDs in slot order.
--- Returns: mainBagID, array of { slotIndex = 1..N, bagID = number }
function BankAPI.DiscoverBankBags()
    local mainBagID = BankAPI.GetMainBankBagID()
    local bankBags = {}

    if Enum and Enum.BagIndex then
        -- Classic / standard BankBag_1..N
        for i = 1, 12 do
            local bagID = Enum.BagIndex["BankBag_" .. i]
            if bagID ~= nil then
                table.insert(bankBags, {
                    slotIndex = #bankBags + 1,
                    bagID = bagID,
                })
            end
        end

        -- Camelot / WoW: Forever uses CharacterBankTab_1 for the 48-slot main bank
        -- and CharacterBankTab_2..N for the equipped bank bag slots.
        if #bankBags == 0 and Enum.BagIndex.CharacterBankTab_2 ~= nil then
            local maxTotalTabs = 12
            if C_Bank and C_Bank.FetchMaxNumBankTabs and Enum.BankType and Enum.BankType.Character ~= nil then
                maxTotalTabs = C_Bank.FetchMaxNumBankTabs(Enum.BankType.Character) or maxTotalTabs
            end
            for i = 2, maxTotalTabs do
                local bagID = Enum.BagIndex["CharacterBankTab_" .. i]
                if bagID ~= nil then
                    table.insert(bankBags, {
                        slotIndex = #bankBags + 1,
                        bagID = bagID,
                    })
                end
            end
        end
    end

    if #bankBags == 0 then
        local maxSlots = NUM_BANKBAGSLOTS or 7
        local firstBagID = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) and (Enum.BagIndex.ReagentBag + 1) or 5
        for i = 1, maxSlots do
            table.insert(bankBags, {
                slotIndex = i,
                bagID = firstBagID + i - 1,
            })
        end
    end

    return mainBagID, bankBags
end

function BankAPI.GetNumSlots(bagID)
    local c = GetCContainer()
    if c and c.GetContainerNumSlots then
        return c.GetContainerNumSlots(bagID) or 0
    end
    if GetContainerNumSlots then
        return GetContainerNumSlots(bagID) or 0
    end
    return 0
end

function BankAPI.GetFreeSlots(bagID)
    local c = GetCContainer()
    if c and c.GetContainerNumFreeSlots then
        local freeSlots = c.GetContainerNumFreeSlots(bagID)
        return freeSlots or 0
    end
    if GetContainerNumFreeSlots then
        local freeSlots = GetContainerNumFreeSlots(bagID)
        return freeSlots or 0
    end
    return 0
end

--- Normalized item info table:
--- { icon, count, locked, quality, hyperlink, itemID, isFiltered }
function BankAPI.GetItemInfo(bagID, slotID)
    local c = GetCContainer()
    if c and c.GetContainerItemInfo then
        local info = c.GetContainerItemInfo(bagID, slotID)
        if not info then
            return nil
        end
        return {
            icon = info.iconFileID,
            count = info.stackCount or 1,
            locked = info.isLocked or false,
            quality = info.quality,
            hyperlink = info.hyperlink,
            itemID = info.itemID,
            isFiltered = info.isFiltered or false,
        }
    end

    if GetContainerItemInfo then
        local texture, itemCount, locked, quality, _, _, itemLink, isFiltered, _, itemID = GetContainerItemInfo(bagID, slotID)
        if not texture then
            return nil
        end
        return {
            icon = texture,
            count = itemCount or 1,
            locked = locked or false,
            quality = quality,
            hyperlink = itemLink,
            itemID = itemID,
            isFiltered = isFiltered or false,
        }
    end

    return nil
end

function BankAPI.PickupItem(bagID, slotID)
    local c = GetCContainer()
    if c and c.PickupContainerItem then
        c.PickupContainerItem(bagID, slotID)
    elseif PickupContainerItem then
        PickupContainerItem(bagID, slotID)
    end
end

function BankAPI.UseItem(bagID, slotID)
    local c = GetCContainer()
    if c and c.UseContainerItem then
        c.UseContainerItem(bagID, slotID)
    elseif UseContainerItem then
        UseContainerItem(bagID, slotID)
    end
end

function BankAPI.SplitItem(bagID, slotID, amount)
    local c = GetCContainer()
    if c and c.SplitContainerItem then
        c.SplitContainerItem(bagID, slotID, amount)
    elseif SplitContainerItem then
        SplitContainerItem(bagID, slotID, amount)
    end
end

function BankAPI.GetBagName(bagID, slotIndex)
    local invID = BankAPI.GetBagInventoryID(bagID, slotIndex)
    if invID and GetInventoryItemLink then
        local link = GetInventoryItemLink("player", invID)
        if link then
            local itemName = (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(link)) or (GetItemInfo and GetItemInfo(link))
            if itemName and itemName ~= "" then
                return itemName
            end
        end
    end

    local c = GetCContainer()
    if c and c.GetBagName then
        return c.GetBagName(bagID)
    end
    if GetBagName then
        return GetBagName(bagID)
    end
    return nil
end

function BankAPI.GetBagInventoryID(bagID, slotIndex)
    local c = GetCContainer()
    if c and c.ContainerIDToInventoryID then
        local invID = c.ContainerIDToInventoryID(bagID)
        if invID then
            return invID
        end
    end
    if ContainerIDToInventoryID then
        local invID = ContainerIDToInventoryID(bagID)
        if invID then
            return invID
        end
    end
    if BankButtonIDToInvSlotID and slotIndex then
        return BankButtonIDToInvSlotID(slotIndex, 1)
    end
    return nil
end

function BankAPI.GetPurchasedBagSlotCount()
    if GetNumBankSlots then
        local numSlots, isFull = GetNumBankSlots()
        return numSlots or 0, isFull or false
    end

    if BankAPI.IsCamelotBankTabs() and C_Bank and C_Bank.FetchNumPurchasedBankTabs and Enum.BankType and Enum.BankType.Character ~= nil then
        local purchasedTabs = C_Bank.FetchNumPurchasedBankTabs(Enum.BankType.Character) or 1
        local maxTabs = (C_Bank.FetchMaxNumBankTabs and C_Bank.FetchMaxNumBankTabs(Enum.BankType.Character)) or 9
        -- CharacterBankTab_1 is the built-in main bank; tabs 2..maxTabs are extra bag slots
        local purchasedBags = math.max(0, purchasedTabs - 1)
        return purchasedBags, purchasedTabs >= maxTabs
    end

    local _, bankBags = BankAPI.DiscoverBankBags()
    return #bankBags, true
end

function BankAPI.GetNextSlotCost(currentPurchasedCount)
    if GetBankSlotCost then
        return GetBankSlotCost(currentPurchasedCount) or 0
    end
    if C_Bank and C_Bank.FetchNextPurchasableBankTabData and Enum and Enum.BankType and Enum.BankType.Character ~= nil then
        local tabData = C_Bank.FetchNextPurchasableBankTabData(Enum.BankType.Character)
        if tabData and tabData.tabCost then
            return tabData.tabCost
        end
    end
    return 0
end

function BankAPI.PurchaseNextSlot()
    if PurchaseSlot then
        PurchaseSlot()
    elseif C_Bank and C_Bank.PurchaseBankTab and Enum and Enum.BankType and Enum.BankType.Character ~= nil then
        C_Bank.PurchaseBankTab(Enum.BankType.Character)
    end
end

function BankAPI.FormatCoin(copper)
    copper = tonumber(copper) or 0
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper)
    end
    if GetCoinTextureString then
        return GetCoinTextureString(copper)
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local cop = copper % 100
    local parts = {}
    if gold > 0 then
        table.insert(parts, gold .. "|cffffd700g|r")
    end
    if silver > 0 or gold > 0 then
        table.insert(parts, silver .. "|cffc7c7cfs|r")
    end
    table.insert(parts, cop .. "|cffeda55fc|r")
    return table.concat(parts, " ")
end

function BankAPI.SetTooltipForSlot(bagID, slotID)
    GameTooltip:ClearLines()
    if Enum and Enum.BagIndex and Enum.BagIndex.Bank ~= nil and bagID == Enum.BagIndex.Bank and BankButtonIDToInvSlotID then
        local hasItem = GameTooltip:SetBagItem(bagID, slotID)
        if not hasItem and GameTooltip:NumLines() == 0 then
            GameTooltip:SetInventoryItem("player", BankButtonIDToInvSlotID(slotID))
        end
    else
        GameTooltip:SetBagItem(bagID, slotID)
    end
end
