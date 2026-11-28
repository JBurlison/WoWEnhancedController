local _, W = ...
local Q = { revision = 0 }
W.QuickMove = Q

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if not ok or W.Secret(a) or W.Secret(b) or W.Secret(c) or W.Secret(d) or W.Secret(e) or W.Secret(f) then return end
    return a, b, c, d, e, f
end
local function visible(frame) return W.Call(frame, "IsVisible") == true end
local function within(frame, owner)
    if not owner then return false end
    for _ = 1, 12 do
        if not frame then return false end
        if frame == owner then return true end
        frame = W.Call(frame, "GetParent")
    end
    return false
end
local function same(a, b)
    if not a or not b then return false end
    for _, key in ipairs({ "button", "owner", "kind", "bag", "slot", "guid", "link", "count", "mail", "cod", "bankType", "revision" }) do
        if a[key] ~= b[key] then return false end
    end
    return true
end

function Q:Owner()
    local bank = self.bankOpen and visible(BankFrame)
    local mail = self.mailOpen and visible(MailFrame)
    -- Never let another service change the meaning of UseContainerItem.
    if bank and mail then return end
    return bank and BankFrame or mail and MailFrame or nil
end
function Q:Available()
    return W.db and W.db.enabled and W.db.quickMove and not W.Combat() and self:Owner()
        and not (W.Blocker and W.Blocker()) and not W.Focus()
        and not (W.Keyboard.frame and W.Keyboard.frame:IsShown())
        and not (W.Radial.frame and W.Radial.frame:IsShown())
        and not (W.Launcher and W.Launcher:IsShown())
        and not (W.MacroEditor and W.MacroEditor.frame and W.MacroEditor.frame:IsShown())
        and not (SettingsPanel and SettingsPanel:IsShown())
        and not call(GetCursorInfo) and call(SpellIsTargeting) ~= true
        and not visible(MerchantFrame) and not visible(TradeFrame)
        and not visible(AuctionHouseFrame) and not visible(AuctionFrame)
        and not (self:Owner() == MailFrame and self.mailLocked)
end

function Q:PadKey()
    local first, second = call(GetBindingKey, "WEC_QUICK_MOVE")
    for _, key in ipairs({ first, second }) do
        if W.ControlBindings and W.ControlBindings.IsPad(key) then return key end
    end
    local key = W.db and W.db.quickMoveButton
    if key == nil then key = "PAD3" end
    if type(key) == "string" and key ~= "" and W.ControlBindings and W.ControlBindings.IsPad(key)
        and not key:match("^PADD") then
        return key
    end
    return nil
end

function Q:Describe(button, includeMailAttachments)
    if not self:Available() or not visible(button) or W.Call(button, "IsForbidden") == true
        or W.Call(button, "IsEnabled") == false then return end
    local owner = self:Owner()
    local entry = { button = button, owner = owner, revision = self.revision }
    local slot = W.Call(button, "GetID")
    -- Mail frames natively bind PAD3 to Send / Reply in Forever, so controller
    -- shortcuts stay off mail attachment slots and only attach from bags.
    if owner == MailFrame and includeMailAttachments then
        for _, candidate in ipairs(OpenMailFrame and OpenMailFrame.OpenMailAttachments or {}) do
            if candidate == button and visible(OpenMailFrame) then
                entry.kind, entry.mail, entry.slot = "inbox", InboxFrame and InboxFrame.openMailID, slot
                if W.Secret(entry.mail) or type(entry.mail) ~= "number" or entry.mail < 1 then return end
                entry.link = call(GetInboxItemLink, entry.mail, slot)
                local _, _, icon, count = call(GetInboxItem, entry.mail, slot)
                local _, _, _, _, _, cod = call(GetInboxHeaderInfo, entry.mail)
                entry.icon, entry.count, entry.cod = icon, count, cod
                entry.label = "To bags"
                if type(entry.link) == "string" and type(count) == "number" and type(OpenMailAttachment_OnClick) == "function" then return entry end
                return
            end
        end
        for _, candidate in ipairs(SendMailFrame and SendMailFrame.SendMailAttachments or {}) do
            if candidate == button and visible(SendMailFrame) then
                entry.kind, entry.slot = "outgoing", slot
                entry.link = call(GetSendMailItemLink, slot)
                local _, _, icon, count = call(GetSendMailItem, slot)
                entry.icon, entry.count, entry.label = icon, count, "To bags"
                if type(entry.link) == "string" and type(count) == "number" and type(ClickSendMailItemButton) == "function" then return entry end
                return
            end
        end
    end
    if not C_Container or type(C_Container.UseContainerItem) ~= "function" then return end
    local bankItem = owner == BankFrame and within(button, BankFrame)
        and type(button.GetBankTabID) == "function" and type(button.GetContainerSlotID) == "function"
    if bankItem then
        entry.bag, entry.slot = W.Call(button, "GetBankTabID"), W.Call(button, "GetContainerSlotID")
    elseif not W.Secret(button.buttonContext) and button.buttonContext == "ButtonContext_ContainerFrameItemButton" then
        entry.bag, entry.slot = W.Call(button, "GetBagID"), slot
        local constants = Constants and Constants.InventoryConstants
        local maxBag = constants and constants.NumBagSlots
        if type(maxBag) ~= "number" or type(entry.bag) ~= "number" or entry.bag < 0
            or entry.bag > maxBag + (constants.NumReagentBagSlots or 0) then return end
    else return end
    if type(entry.bag) ~= "number" or type(entry.slot) ~= "number" or entry.slot < 1 then return end
    local info = call(C_Container.GetContainerItemInfo, entry.bag, entry.slot)
    if not info or W.Secret(info.isLocked) or info.isLocked or W.Secret(info.hyperlink)
        or W.Secret(info.stackCount) or W.Secret(info.iconFileID) then return end
    entry.link, entry.count, entry.icon = info.hyperlink, info.stackCount, info.iconFileID
    local location = ItemLocation and call(ItemLocation.CreateFromBagAndSlot, ItemLocation, entry.bag, entry.slot)
    entry.guid = location and C_Item and call(C_Item.GetItemGUID, location)
    if type(entry.guid) ~= "string" or type(entry.link) ~= "string" or type(entry.count) ~= "number" then return end
    entry.kind = bankItem and "withdraw" or owner == BankFrame and "deposit" or "attach"
    entry.label = bankItem and "To bags" or owner == BankFrame and "To bank" or "To mail"
    if owner == BankFrame then
        entry.bankType = W.Call(BankFrame, "GetActiveBankType")
        if entry.bankType == nil or not C_Bank or call(C_Bank.CanUseBank, entry.bankType) ~= true then return end
    elseif type(MailFrameTab_OnClick) ~= "function" then return end
    return entry
end

function Q:Current(includeMailAttachments)
    if W.ControllerMode() then
        return self:Describe(W.Call(SmartNavigation, "GetCurrentButton"), includeMailAttachments)
    end
    local foci = call(GetMouseFoci)
    if type(foci) == "table" then
        for _, focus in ipairs(foci) do
            local entry = self:Describe(focus, includeMailAttachments)
            if entry then return entry end
        end
    else
        local entry = self:Describe(W.Call(GameTooltip, "GetOwner"), includeMailAttachments)
        if entry then return entry end
    end
end

function Q:ReleaseShortcut()
    self.boundKey, self.waitForUp = nil, nil
    if self.inputOwner and not W.Combat() then ClearOverrideBindings(self.inputOwner) end
end
function Q:BindShortcut(key, force)
    if not key or W.Combat() then self:ReleaseShortcut(); return false end
    if not self.inputOwner then
        self.inputOwner, self.inputButton = W.CreateControllerInput("QuickMove", function()
            self:Clear()
        end, function(_, token, down)
            self:OnShortcut(token, down)
        end)
        if not self.inputOwner then return false end
    end
    if self.boundKey == key and not force then return true end
    ClearOverrideBindings(self.inputOwner)
    local ok, installed = pcall(SetOverrideBindingClick, self.inputOwner, true, key, self.inputButton:GetName(), key)
    if not ok or installed == false then self:ReleaseShortcut(); return false end
    local button = key:match("(PAD[%w]+)$") or key
    if self.boundKey ~= key then
        self.waitForUp = IsKeyDown and IsKeyDown(button) and key or nil
    end
    self.boundKey = key
    return true
end
function Q:Clear()
    self.selected, self.held = nil, nil
    self:ReleaseShortcut()
    if self.prompt then self.prompt:Hide() end
end

function Q:Activate(entry, includeMailAttachments)
    if not same(entry, self:Describe(entry and entry.button, includeMailAttachments)) then return false end
    if entry.kind == "inbox" then
        -- This native helper keeps the client's COD alert/confirmation flow.
        OpenMailAttachment_OnClick(entry.button, entry.slot)
    elseif entry.kind == "outgoing" then
        ClickSendMailItemButton(entry.slot, true)
    elseif entry.kind == "attach" then
        if not visible(SendMailFrame) then
            MailFrameTab_OnClick(nil, 2)
            -- Native OnShow focuses the recipient. This action began with no
            -- text focus; release only that automatic focus before rechecking.
            if W.Focus() == SendMailNameEditBox then W.Call(SendMailNameEditBox, "ClearFocus") end
        end
        if not visible(SendMailFrame) or not same(entry, self:Describe(entry.button, includeMailAttachments)) then return false end
        C_Container.UseContainerItem(entry.bag, entry.slot)
    elseif entry.kind == "deposit" then
        local location = ItemLocation:CreateFromBagAndSlot(entry.bag, entry.slot)
        if call(BankUtil_IsAccountBankDepositRefundable, location) then
            if not StaticPopup_Show or not Item then return false end
            StaticPopup_Show("ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM", nil, nil,
                { itemToDeposit = Item:CreateFromItemGUID(entry.guid), targetItemLocation = nil })
        else
            C_Container.UseContainerItem(entry.bag, entry.slot, nil, entry.bankType, false)
        end
    else
        C_Container.UseContainerItem(entry.bag, entry.slot)
    end
    self.revision = self.revision + 1
    self:Clear()
    return true
end
function Q:Press(down, origin, token)
    local includeMail = origin == "binding" and not W.ControllerMode()
    if down then
        if self.held then return end -- Ignore key repeat and overlapping presses.
        local entry = self:Current(includeMail)
        if entry then self.held = { entry = entry, origin = origin, token = token, controller = W.ControllerMode(), includeMail = includeMail } end
        return
    end
    local held = self.held
    self.held = nil
    if not held or held.origin ~= origin or held.token ~= token or held.controller ~= W.ControllerMode()
        or not same(held.entry, self:Current(held.includeMail)) then return false end
    return self:Activate(held.entry, held.includeMail)
end
function Q:OnShortcut(token, down)
    if not token or token ~= self.boundKey then return end
    if self.waitForUp == token then
        if not down then self.waitForUp = nil end
        return
    end
    if not W.ControllerMode() then self:Clear(); return end
    return self:Press(down, "shortcut", token)
end
function Q:Binding(state)
    return self:Press(state == "down", "binding")
end

function Q:Paint(entry, key)
    local prompt = self.prompt
    local fontSize = W.db and W.db.fontSize or 14
    local iconSize = math.max(18, math.floor(fontSize * 1.45 + 0.5))
    local padX, rightPad, gap = 10, 10, 7
    local height = math.max(28, iconSize + 8, fontSize + 14)
    prompt:ClearAllPoints()
    prompt:SetPoint("TOP", entry.button, "BOTTOM", 0, -2)
    prompt.text:SetFontObject(W.Theme.Font("GameFontHighlight"))
    prompt.text:SetTextColor(1, 1, 1, 1)
    local text = W.L[entry.label]
    prompt.text:SetText(text)
    local textWidth = math.ceil(W.Call(prompt.text, "GetStringWidth") or (#text * fontSize * 0.55))
    local atlas = W.Input:TokenIcon(key)
    if atlas then
        local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
        -- Match native InputIconTextureMixin's 5-unit compensation for 76x75 canvases.
        local padding = info and info.width == 76 and info.height == 75 and 5 or 0
        prompt.icon:SetAtlas(atlas)
        prompt.icon:ClearAllPoints()
        prompt.icon:SetPoint("LEFT", prompt, "LEFT", padX - padding, 0)
        prompt.icon:SetSize(iconSize + padding * 2, iconSize + padding * 2)
        prompt.icon:Show()
        prompt.keyLabel:Hide()
        prompt.text:ClearAllPoints()
        prompt.text:SetPoint("LEFT", prompt, "LEFT", padX + iconSize + gap, 0)
        prompt:SetSize(padX + iconSize + gap + textWidth + rightPad, height)
    else
        prompt.icon:Hide()
        local keyText = "[" .. W.Input:TokenLabel(key) .. "]"
        prompt.keyLabel:SetFontObject(W.Theme.Font("GameFontHighlightSmall"))
        prompt.keyLabel:SetTextColor(1, 1, 1, 1)
        prompt.keyLabel:SetText(keyText)
        local keyWidth = math.ceil(W.Call(prompt.keyLabel, "GetStringWidth") or (#keyText * 7))
        prompt.keyLabel:ClearAllPoints()
        prompt.keyLabel:SetPoint("LEFT", prompt, "LEFT", padX, 0)
        prompt.keyLabel:Show()
        prompt.text:ClearAllPoints()
        prompt.text:SetPoint("LEFT", prompt, "LEFT", padX + keyWidth + gap, 0)
        prompt:SetSize(padX + keyWidth + gap + textWidth + rightPad, height)
    end
    prompt:Show()
end

function Q:EnsureHooks()
    if self.hookedNav then return end
    if SmartNavigation and type(SmartNavigation.SelectButton) == "function" and type(hooksecurefunc) == "function" then
        self.hookedNav = true
        hooksecurefunc(SmartNavigation, "SelectButton", function()
            if self.bankOpen or self.mailOpen then self:Refresh(true) end
        end)
    end
end

function Q:Refresh(forceBind)
    if not self.prompt then return end
    self:EnsureHooks()
    if not self:Available() or not W.ControllerMode() then
        if self.selected or self.boundKey or self.prompt:IsShown() then self:Clear() end
        return
    end
    local key = self:PadKey()
    local entry = key and self:Current(false) or nil
    if not entry then
        if self.selected or self.boundKey or self.prompt:IsShown() then self:Clear() end
        return
    end
    local prev = self.selected
    local targetChanged = not prev or prev.button ~= entry.button or prev.owner ~= entry.owner or prev.kind ~= entry.kind
    if not self:BindShortcut(key, forceBind or targetChanged) then
        self:Clear()
        return
    end
    self.selected = entry
    self:Paint(entry, key)
end
function Q:OnEvent(event)
    if event == "INPUT_DEVICE_INTERFACE_TRANSITION" or event == "UPDATE_BINDINGS" or event == "GAME_PAD_ACTIVE_CHANGED" then
        self.held, self.waitForUp = nil, nil
        self:Refresh(true)
        return
    end
    self.revision = self.revision + 1
    self:Clear()
    if event == "BANKFRAME_OPENED" then self.bankOpen = true
    elseif event == "BANKFRAME_CLOSED" then self.bankOpen = false
    elseif event == "MAIL_SHOW" then self.mailOpen, self.mailLocked = true, false
    elseif event == "MAIL_CLOSED" then self.mailOpen, self.mailLocked = false, false
    elseif event == "MAIL_LOCK_SEND_ITEMS" then self.mailLocked = true
    elseif event == "MAIL_UNLOCK_SEND_ITEMS" then self.mailLocked = false
    elseif event == "PLAYER_LEAVING_WORLD" then self.bankOpen, self.mailOpen = false, false end
    local active = self.bankOpen or self.mailOpen or false
    self.driver:SetShown(active)
    if active and event ~= "PLAYER_REGEN_DISABLED" and event ~= "GAME_PAD_DISCONNECTED" then
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() if self.bankOpen or self.mailOpen then self:Refresh(true) end end)
        end
    end
end
function Q:Init()
    self.bankOpen, self.mailOpen = visible(BankFrame), visible(MailFrame)
    local prompt = CreateFrame("Frame", "WoWEnhancedControllerQuickMove", UIParent)
    self.prompt = prompt
    prompt:Hide(); prompt:SetClampedToScreen(true); prompt:EnableMouse(false)
    prompt:SetFrameStrata("TOOLTIP"); prompt:SetFrameLevel(50)
    if type(SmartNavigation_MarkFrameIgnored) == "function" then pcall(SmartNavigation_MarkFrameIgnored, prompt) end
    prompt.bg = prompt:CreateTexture(nil, "BACKGROUND")
    prompt.bg:SetAllPoints()
    prompt.bg:SetColorTexture(0.04, 0.04, 0.05, 0.86)
    prompt.icon = prompt:CreateTexture(nil, "OVERLAY")
    prompt.keyLabel = W.Theme.Label(prompt, "", "GameFontHighlightSmall")
    prompt.keyLabel:Hide()
    prompt.text = W.Theme.Label(prompt, "", "GameFontHighlight")
    prompt.text:SetWordWrap(false)
    prompt.text:SetJustifyH("LEFT")
    self:EnsureHooks()
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("Gamepad.RefreshFrameFocus", function()
            if (self.bankOpen or self.mailOpen) and C_Timer and C_Timer.After then
                C_Timer.After(0, function() if self.bankOpen or self.mailOpen then self:Refresh(true) end end)
            end
        end, self)
    end
    local driver = CreateFrame("Frame")
    self.driver = driver
    driver:SetScript("OnEvent", function(_, event) self:OnEvent(event) end)
    local elapsed = 0
    driver:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 0.1 then elapsed = 0; self:Refresh() end
    end)
    for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE",
        "MAIL_SEND_INFO_UPDATE", "MAIL_LOCK_SEND_ITEMS", "MAIL_UNLOCK_SEND_ITEMS", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED",
        "PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
        "PLAYER_LEAVING_WORLD", "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_DISCONNECTED", "INPUT_DEVICE_INTERFACE_TRANSITION", "UPDATE_BINDINGS" }) do
        pcall(driver.RegisterEvent, driver, event)
    end
    driver:SetShown(self.bankOpen or self.mailOpen)
end

BINDING_NAME_WEC_QUICK_MOVE = W.L["Quick move bank / mail item"]
