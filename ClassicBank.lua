local addonName, ns = ...

local BankAPI = ns.BankAPI
local BagWindow = ns.BagWindow
local MainBankFrame = ns.MainBankFrame

ns.isBankOpen = false
ns.closingFromEvent = false

local bankFrameHooked = false
local toggleAllBagsHooked = false

local function ArePlayerBagsShown()
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
        return true
    end
    local maxFrames = NUM_CONTAINER_FRAMES or 13
    for i = 1, maxFrames do
        local cf = _G["ContainerFrame" .. i]
        if cf and cf:IsShown() then
            return true
        end
    end
    return false
end

local function HookToggleAllBags()
    if toggleAllBagsHooked or not ToggleAllBags then
        return
    end
    toggleAllBagsHooked = true
    hooksecurefunc("ToggleAllBags", function()
        if not ns.isBankOpen then
            return
        end
        local _, bankBags = BankAPI.DiscoverBankBags()
        if ArePlayerBagsShown() then
            BagWindow.OpenAll(bankBags)
        else
            BagWindow.CloseAll(false)
        end
        MainBankFrame.RefreshBagSlotHighlights()
    end)
end

local function SafeRegisterEvent(frame, eventName)
    local ok, err = pcall(frame.RegisterEvent, frame, eventName)
    return ok, err
end

local function HideDefaultBankVisuals(bf)
    bf:SetAlpha(0)
    bf:EnableMouse(false)
    bf:ClearAllPoints()
    bf:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -200, -100)
end

local function OpenBank()
    if BankFrame then
        HideDefaultBankVisuals(BankFrame)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if BankFrame and BankFrame:IsShown() then
                    HideDefaultBankVisuals(BankFrame)
                end
            end)
        end
    end
    if ns.isBankOpen then
        MainBankFrame.Refresh()
        BagWindow.RefreshAll()
        return
    end
    ns.isBankOpen = true
    MainBankFrame.Show()
end

local function CloseBank()
    if not ns.isBankOpen then
        return
    end
    ns.isBankOpen = false
    ns.closingFromEvent = true
    MainBankFrame.Hide()
    ns.closingFromEvent = false
end

local function SuppressDefaultBankFrame()
    HookToggleAllBags()
    if not BankFrame then
        return
    end
    HideDefaultBankVisuals(BankFrame)
    if not bankFrameHooked then
        bankFrameHooked = true
        BankFrame:HookScript("OnShow", function(self)
            HideDefaultBankVisuals(self)
            OpenBank()
        end)
        BankFrame:HookScript("OnHide", function()
            CloseBank()
        end)
    end
end

local function InitSavedVariables()
    ClassicBankDB = ClassicBankDB or {}
    ClassicBankDB.openBags = ClassicBankDB.openBags or {}
    ClassicBankDB.bagPositions = ClassicBankDB.bagPositions or {}
end

local function RefreshOpenBank()
    if not ns.isBankOpen then
        return
    end
    MainBankFrame.Refresh()
    BagWindow.RefreshAll()
end

local eventFrame = CreateFrame("Frame")
local eventsToRegister = {
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "BANKFRAME_OPENED",
    "BANKFRAME_CLOSED",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
    "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
    "BAG_UPDATE_DELAYED",
    "PLAYERBANKSLOTS_CHANGED",
    "PLAYERBANKBAGSLOTS_CHANGED",
    "BANK_TABS_CHANGED",
    "ITEM_LOCK_CHANGED",
    "PLAYER_MONEY",
}

for _, evt in ipairs(eventsToRegister) do
    SafeRegisterEvent(eventFrame, evt)
end

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            InitSavedVariables()
        elseif arg1 == "Blizzard_UIPanels_Game" then
            SuppressDefaultBankFrame()
        end
    elseif event == "PLAYER_LOGIN" then
        SuppressDefaultBankFrame()
    elseif event == "BANKFRAME_OPENED" then
        OpenBank()
    elseif event == "BANKFRAME_CLOSED" then
        CloseBank()
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
        if Enum and Enum.PlayerInteractionType and arg1 == Enum.PlayerInteractionType.Banker then
            OpenBank()
        end
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if Enum and Enum.PlayerInteractionType and arg1 == Enum.PlayerInteractionType.Banker then
            CloseBank()
        end
    elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERBANKBAGSLOTS_CHANGED" or event == "BANK_TABS_CHANGED" or event == "ITEM_LOCK_CHANGED" then
        RefreshOpenBank()
    elseif event == "PLAYER_MONEY" then
        if ns.isBankOpen then
            MainBankFrame.RefreshMoney()
        end
    end
end)

SLASH_CLASSICBANK1 = "/cbank"
SLASH_CLASSICBANK2 = "/classicbank"
SlashCmdList["CLASSICBANK"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "reset" then
        local _, bankBags = BankAPI.DiscoverBankBags()
        MainBankFrame.ResetPosition()
        BagWindow.ResetPositions(bankBags)
        print("|cff00ccffClassicBank:|r Window positions reset.")
    else
        print("|cff00ccffClassicBank:|r Use /cbank reset to reset all window positions.")
    end
end
