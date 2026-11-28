local _, W = ...
local O, B, L = W.Options, W.ControlBindings, W.L
local devices = { "key", "pad" }
local height, visible = 29, 11

local SECTIONS = {
    { scope = "general", title = "General shortcuts", description = "Available through the game's keybindings." },
    { scope = "text", title = "Controller keyboard", description = "While the controller keyboard has focus." },
    { scope = "wheel", title = "Healing wheel", description = "While the healing wheel is open." },
}

local function available(f)
    return f:IsVisible() and not W.Combat() and not W.Blocker() and not W.Focus() and not W.Input.active
end

local function tokenName(token)
    if token == "" then return NOT_BOUND or L["Unbound"] end
    if B.IsPad(token) then return W.Input:TokenLabel(token) end
    if GetBindingText then return GetBindingText(token, "KEY_") or token end
    return token
end

local function sectionRows(f, scope)
    local out = {}
    for _, row in ipairs(f.rows) do
        if row.scope == scope then out[#out + 1] = row end
    end
    return out
end

local function selectRow(f, row, col)
    f.selected = row
    f.lastAction = row
    f.column = col or f.column
    f.footerIndex = nil
    f.tabFocused = false
    O.bindingCapture = false
    O.bindingHeld = nil
end

local function selectTab(f, index, focusTab)
    local section = SECTIONS[index]
    if not section then return end
    local changed = f.tabIndex ~= index
    f.tabIndex = index
    f.activeScope = section.scope
    f.footerIndex = nil
    f.tabFocused = focusTab == true
    O.bindingCapture = false
    O.bindingHeld = nil
    if changed or not f.selected or f.selected.scope ~= section.scope then
        f.offset = 0
        local list = sectionRows(f, section.scope)
        f.selected = list[1]
        f.lastAction = list[1]
        f.navDirty = true
    end
    O.PaintBindings()
end

local function startCapture(f, row, col)
    if not available(f) then return end
    if row.scope ~= f.activeScope then
        for i, section in ipairs(SECTIONS) do
            if section.scope == row.scope then
                f.tabIndex, f.activeScope, f.offset, f.navDirty = i, row.scope, 0, true
                break
            end
        end
    end
    selectRow(f, row, col)
    O.bindingCapture = true
    O.PaintBindings()
end

local function save(f, token)
    local row = f.lastAction
    if not row or not available(f) then return end
    local ok, err = B.Assign(row.scope, row.data, devices[f.column], token)
    O.bindingCapture = not ok
    O.PaintBindings(err)
end

local function scroll(f, offset)
    if O.bindingCapture then return end
    f.offset = W.Clamp(offset, 0, math.max(0, #f.visible - visible))
    O.bindingHeld = nil
    O.PaintBindings(nil, true)
end

local function rowButton(row, column)
    return row and row.cells and row.cells[column]
end

local function linkButtons(button, direction, target)
    SmartNavigation_AddJumpNavigationOverride(button, SMART_NAV_INPUT_DIRECTION[direction], target)
end

local function updateLinks(f)
    if not O.NativeNavigation() or W.Combat() then return end
    if f.navDirty or f.navColumn ~= f.column or f.navTab ~= f.tabIndex then
        local firstRow = f.visible[1]
        local activeTab = f.tabs[f.tabIndex]
        for i, tab in ipairs(f.tabs) do
            linkButtons(tab, "UP", true)
            linkButtons(tab, "DOWN", rowButton(firstRow, f.column) or f.footer[1])
            linkButtons(tab, "RIGHT", f.tabs[i + 1] or true)
            if i > 1 then linkButtons(tab, "LEFT", f.tabs[i - 1]) end
        end
        for i, row in ipairs(f.visible) do
            for col, b in ipairs(row.cells) do
                linkButtons(b, "UP", i > 1 and rowButton(f.visible[i - 1], col) or activeTab or true)
                linkButtons(b, "DOWN", rowButton(f.visible[i + 1], col) or f.footer[1])
                linkButtons(b, "RIGHT", row.cells[col + 1] or f.footer[1])
                if col == 2 then linkButtons(b, "LEFT", row.cells[1]) end
            end
        end
        for i, b in ipairs(f.footer) do
            linkButtons(b, "RIGHT", f.footer[i + 1] or true)
            if i > 1 then linkButtons(b, "LEFT", f.footer[i - 1]) end
        end
        f.navDirty = nil
        f.navColumn = f.column
        f.navTab = f.tabIndex
    end
    local previous = rowButton(f.selected, f.column) or f.tabs[f.tabIndex]
    if previous ~= f.footerReturn then
        for _, b in ipairs(f.footer) do linkButtons(b, "UP", previous) end
        f.footerReturn = previous
    end
end

local function syncCapture(f)
    if O.bindingCapture and O.NativeNavigation() and available(f) then
        if not f.boundSignature then
            local keys = {}
            for _, token in ipairs(W.KeyboardBindings:Tokens()) do keys[token] = true end
            W.BindMenuControls(f, "SettingsCapture", keys, {}, "capture")
        end
    elseif f.boundSignature then
        W.ReleaseMenuControls(f)
    end
    W.Input:RefreshWindowCapture(f)
end

local function paintCell(cell, token, col, activeRow, activeCell, capturing)
    local LS = W.ListStyle
    local fontSize = W.db and W.db.fontSize or 14
    local label = cell:GetFontString()
    local text = capturing and (col == 1 and L["Press a key..."] or L["Press a button..."]) or tokenName(token)
    label:SetFontObject(LS.Font(token == "" and not capturing and "GameFontDisable" or "GameFontHighlightSmall", -1))
    cell:SetText(text)
    if capturing then
        label:SetTextColor(1.0, 0.96, 0.76, 1)
    elseif token == "" then
        label:SetTextColor(activeRow and 0.64 or 0.48, activeRow and 0.58 or 0.45, activeRow and 0.48 or 0.41, 1)
    elseif activeCell or activeRow then
        label:SetTextColor(1.0, 0.94, 0.72, 1)
    else
        label:SetTextColor(0.94, 0.80, 0.34, 1)
    end

    local padAtlas = col == 2 and not capturing and token ~= "" and W.Input and W.Input:TokenIcon(token) or nil
    if padAtlas and cell.padIcon then
        local glyphSize = math.max(16, math.min(20, fontSize + 4))
        local pad = LS.ApplyGlyph(cell.padIcon, padAtlas, glyphSize)
        local textW = math.min(cell:GetWidth() - glyphSize - 16, math.ceil(LS.TextWidth(label, text, fontSize - 1)))
        local groupW = glyphSize + 5 + textW
        local leftX = math.max(6, math.floor((cell:GetWidth() - groupW) / 2))
        cell.padIcon:ClearAllPoints()
        cell.padIcon:SetPoint("LEFT", cell, "LEFT", leftX - pad, 0)
        label:ClearAllPoints()
        label:SetPoint("LEFT", cell, "LEFT", leftX + glyphSize + 5, 0)
        label:SetPoint("RIGHT", cell, "RIGHT", -6, 0)
        label:SetJustifyH("LEFT")
    else
        if cell.padIcon then cell.padIcon:Hide() end
        label:ClearAllPoints()
        label:SetPoint("LEFT", cell, "LEFT", 6, 0)
        label:SetPoint("RIGHT", cell, "RIGHT", -6, 0)
        label:SetJustifyH("CENTER")
    end

    if capturing then
        cell.glow:SetColorTexture(0.92, 0.66, 0.10, 0.36)
        cell.glow:Show()
        cell.outline:SetColor(1.0, 0.86, 0.32, 1)
        cell.outline:SetShown(true)
    elseif activeCell then
        cell.glow:SetColorTexture(0.94, 0.75, 0.22, 0.20)
        cell.glow:Show()
        cell.outline:SetColor(0.98, 0.82, 0.32, 0.96)
        cell.outline:SetShown(true)
    elseif cell.hovered then
        cell.glow:SetColorTexture(0.84, 0.66, 0.20, 0.10)
        cell.glow:Show()
        cell.outline:SetColor(0.76, 0.60, 0.24, 0.50)
        cell.outline:SetShown(true)
    else
        cell.glow:Hide()
        cell.outline:SetShown(false)
    end
end

local function paintFooterButton(b, focused, enabled)
    local LS = W.ListStyle
    local label = b:GetFontString()
    label:SetFontObject(LS.Font("GameFontNormal", -1))
    b:SetEnabled(enabled)
    if not enabled then
        label:SetTextColor(0.45, 0.42, 0.38, 1)
        b.fill:Hide()
        b.outline:SetShown(false)
    elseif focused then
        label:SetTextColor(1.0, 0.96, 0.80, 1)
        b.fill:SetColorTexture(0.72, 0.54, 0.14, 0.38)
        b.fill:Show()
        b.outline:SetColor(1.0, 0.84, 0.35, 1)
        b.outline:SetShown(true)
    elseif b.hovered then
        label:SetTextColor(1.0, 0.90, 0.54, 1)
        b.fill:SetColorTexture(0.78, 0.60, 0.16, 0.18)
        b.fill:Show()
        b.outline:SetColor(0.80, 0.63, 0.26, 0.75)
        b.outline:SetShown(true)
    else
        label:SetTextColor(0.95, 0.80, 0.26, 1)
        b.fill:Hide()
        b.outline:SetColor(0.56, 0.44, 0.20, 0.55)
        b.outline:SetShown(true)
    end
end

function O.PaintBindings(message, keepOffset)
    local f = O.bindingEditor
    if not f then return end
    local LS = W.ListStyle
    local fontSize = W.db and W.db.fontSize or 14
    height = math.max(29, math.ceil(fontSize * 1.95))
    visible = math.max(1, math.floor(328 / height))

    f.header.title:SetFontObject(LS.Font("GameFontNormal", 1))
    f.header.title:SetText(L["Controller bindings"])
    for _, colHeader in ipairs(f.colHeaders) do
        colHeader:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    end

    f.visible = sectionRows(f, f.activeScope)
    local selected = 1
    for i, row in ipairs(f.visible) do
        if row == f.selected then selected = i; break end
    end
    if f.visible[selected] then
        f.selected = f.visible[selected]
        if not f.lastAction or f.lastAction.scope ~= f.activeScope then f.lastAction = f.selected end
    end

    if not keepOffset and not f.footerIndex and not f.tabFocused then
        -- Keep both neighbors visible so native Smart Navigation can focus
        -- the next logical row at either edge of the viewport.
        f.offset = W.Clamp(f.offset, selected - visible + 1, selected - 2)
    end
    local maxOffset = math.max(0, #f.visible - visible)
    f.offset = W.Clamp(f.offset, 0, maxOffset)

    local cursor = O.NativeNavigation() and SmartNavigation:GetCurrentButton()
    local cursorRow = f.navigationRows[cursor]
    local scrollTarget
    if keepOffset and not f.footerIndex and not f.tabFocused then
        local first, last = f.offset + 1, math.min(#f.visible, f.offset + visible)
        if cursorRow then
            for i, row in ipairs(f.visible) do if row == cursorRow then selected = i; break end end
            if first > 1 then first = first + 1 end
            if last < #f.visible then last = last - 1 end
        end
        local row = f.visible[W.Clamp(selected, first, last)]
        local column = f.column
        if cursorRow and cursorRow.cells then column = cursor == cursorRow.cells[1] and 1 or 2 end
        if row then selectRow(f, row, column) end
        if cursorRow then scrollTarget = rowButton(row, f.column) end
    end

    local focusedTab = f.tabFocused and (not cursor or cursor == f.tabs[f.tabIndex]) and f.tabIndex or nil
    LS.LayoutTabs(f.tabBar, f.tabIndex, focusedTab, 620)

    local displayed = {}
    local shownCount = 0
    local rowWidth = maxOffset > 0 and 584 or 602
    local captionFont = LS.Font("GameFontHighlight", -1)
    for i = f.offset + 1, math.min(#f.visible, f.offset + visible) do
        local row = f.visible[i]
        displayed[row] = true
        shownCount = shownCount + 1
        local y = -(36 + (i - f.offset - 1) * height)
        row:SetSize(rowWidth, height)
        if row.layoutY ~= y then
            row.layoutY = y
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", f.inset, "TOPLEFT", 10, y)
        end
        if not row:IsShown() then row:Show() end
        local activeRow = row == f.selected and not f.footerIndex and not f.tabFocused
        local rowCursor = not cursor or cursor == row.cells[1] or cursor == row.cells[2]
        local rowFocused = activeRow and (O.bindingCapture or rowCursor)
        local rowCapturing = activeRow and O.bindingCapture
        LS.PaintRow(row, rowFocused, row.hovered, rowCapturing)
        row.caption:SetFontObject(captionFont)
        row.caption:SetHeight(height)
        if rowFocused then row.caption:SetTextColor(1.0, 0.97, 0.88, 1)
        else row.caption:SetTextColor(0.86, 0.82, 0.74, 1) end
        for col, device in ipairs(devices) do
            local b = row.cells[col]
            b:SetSize(142, height - 2)
            local token = B.Get(row.scope, row.data, device)
            local activeCell = activeRow and f.column == col and (O.bindingCapture or not cursor or cursor == b)
            local capturingCell = activeRow and f.column == col and O.bindingCapture
            paintCell(b, token, col, rowFocused, activeCell, capturingCell)
        end
    end
    for _, row in ipairs(f.rows) do
        if not displayed[row] and row:IsShown() then row:Hide() end
    end

    updateLinks(f)

    local hasAction = f.lastAction ~= nil and not O.bindingCapture
    for i, b in ipairs(f.footer) do
        local focused = i == f.footerIndex and (not cursor or cursor == b)
        local enabled = i ~= 1 or hasAction
        paintFooterButton(b, focused, enabled)
    end

    -- Refresh legend glyphs and dynamically fit footer controls on footerBar
    local glyphSize = math.max(16, math.min(20, fontSize + 4))
    local rightX = 628 - 10
    local footerWidths = {}
    for i = #f.footer, 1, -1 do
        local b = f.footer[i]
        local text = b:GetText()
        local w = math.max(i == 2 and 120 or 86, math.ceil(LS.TextWidth(b:GetFontString(), text, fontSize - 1)) + 22)
        footerWidths[i] = w
        b:ClearAllPoints()
        b:SetSize(w, math.max(26, fontSize + 12))
        b:SetPoint("RIGHT", f.footerBar, "LEFT", rightX, 0)
        rightX = rightX - w - 8
    end
    local legendLimit = rightX - 6
    if f.legendDpad then
        local lx = 12
        local dpadAtlas = W.Input and W.Input:SymbolIcon("dpad")
        local dpadLabel = L["Select"]
        f.legendDpadLabel:SetFontObject(LS.Font("GameFontNormalSmall", -1))
        f.legendDpadLabel:SetText(dpadLabel)
        local dw = math.ceil(LS.TextWidth(f.legendDpadLabel, dpadLabel, fontSize - 1))
        if lx + glyphSize + 6 + dw <= legendLimit then
            if dpadAtlas then
                local pad = LS.ApplyGlyph(f.legendDpad, dpadAtlas, glyphSize)
                f.legendDpad:ClearAllPoints()
                f.legendDpad:SetPoint("LEFT", f.footerBar, "LEFT", lx - pad, 0)
            else
                f.legendDpad:Hide()
            end
            f.legendDpadLabel:ClearAllPoints()
            f.legendDpadLabel:SetPoint("LEFT", f.footerBar, "LEFT", lx + (dpadAtlas and glyphSize + 5 or 0), 0)
            f.legendDpadLabel:Show()
            lx = lx + (dpadAtlas and glyphSize + 5 or 0) + dw + 12
        else
            f.legendDpad:Hide(); f.legendDpadLabel:Hide()
        end
        local primaryAtlas = W.Input and W.Input:Icon("primary")
        local primaryLabel = L["Rebind"]
        f.legendPrimaryLabel:SetFontObject(LS.Font("GameFontNormalSmall", -1))
        f.legendPrimaryLabel:SetText(primaryLabel)
        local pw = math.ceil(LS.TextWidth(f.legendPrimaryLabel, primaryLabel, fontSize - 1))
        if lx + glyphSize + 6 + pw <= legendLimit then
            if primaryAtlas then
                local pad = LS.ApplyGlyph(f.legendPrimary, primaryAtlas, glyphSize)
                f.legendPrimary:ClearAllPoints()
                f.legendPrimary:SetPoint("LEFT", f.footerBar, "LEFT", lx - pad, 0)
            else
                f.legendPrimary:Hide()
            end
            f.legendPrimaryLabel:ClearAllPoints()
            f.legendPrimaryLabel:SetPoint("LEFT", f.footerBar, "LEFT", lx + (primaryAtlas and glyphSize + 5 or 0), 0)
            f.legendPrimaryLabel:Show()
        else
            f.legendPrimary:Hide(); f.legendPrimaryLabel:Hide()
        end
    end

    f.scrollSync = true
    f.scroll:SetHeight(visible * height)
    f.scroll:SetVisibleExtentPercentage(#f.visible > 0 and math.min(1, visible / #f.visible) or 1)
    f.scroll:SetPanExtentPercentage(maxOffset > 0 and 1 / maxOffset or 1)
    f.scroll:SetScrollPercentage(maxOffset > 0 and f.offset / maxOffset or 0, true)
    f.scroll:SetShown(maxOffset > 0)
    f.scrollSync = nil

    f.rangeText:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    if #f.visible > 0 then
        local first = f.offset + 1
        local last = math.min(#f.visible, f.offset + shownCount)
        f.rangeText:SetText(L.Format("%d-%d of %d", first, last, #f.visible))
    else
        f.rangeText:SetText(L.Format("%d-%d of %d", 0, 0, 0))
    end

    local hint = O.bindingCapture and (f.column == 1 and L["Press a keyboard key. Escape cancels."] or L["Press a gamepad button. Escape cancels."])
    if not hint and f.lastAction then
        local id = f.lastAction.data[1]
        local wheelMode = id:match("^CLICK WoWEnhancedControllerWheelInput:(%a+)$")
        if wheelMode then hint = "/click WoWEnhancedControllerWheel" .. wheelMode
        else hint = L[f.lastAction.section.description] end
    end
    f.status:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    if message then f.status:SetTextColor(1.0, 0.56, 0.32, 1)
    elseif O.bindingCapture then f.status:SetTextColor(1.0, 0.86, 0.34, 1)
    else f.status:SetTextColor(0.80, 0.74, 0.62, 1) end
    f.status:SetText(message or hint or L["Select a binding to change it."])

    syncCapture(f)
    if scrollTarget and scrollTarget ~= cursor then O.FocusCanvasControl(scrollTarget) end
end

local function actionRow(f, section, data)
    local LS = W.ListStyle
    local row = CreateFrame("Frame", nil, f.inset)
    row:SetSize(584, height)
    LS.DecorateRow(row)
    row.scope, row.section, row.data, row.cells = section.scope, section, data, {}

    local caption = row:CreateFontString(nil, "OVERLAY")
    caption:SetFontObject(LS.Font("GameFontHighlight", -1))
    caption:SetPoint("LEFT", row, "LEFT", 12, 0)
    caption:SetWidth(262)
    caption:SetJustifyH("LEFT")
    if caption.SetJustifyV then caption:SetJustifyV("MIDDLE") end
    caption:SetWordWrap(false)
    caption:SetText(_G["BINDING_NAME_" .. data[1]] or L[data[2]])
    row.caption = caption

    for col = 1, 2 do
        local column = col
        local b = CreateFrame("Button", nil, row)
        b:SetSize(142, height - 2)
        b:SetPoint("LEFT", row, "LEFT", 280 + (column - 1) * 150, 0)
        local label = b:CreateFontString(nil, "OVERLAY")
        label:SetFontObject(LS.Font("GameFontHighlightSmall", -1))
        label:SetPoint("LEFT", b, "LEFT", 6, 0)
        label:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        label:SetJustifyH("CENTER")
        if label.SetJustifyV then label:SetJustifyV("MIDDLE") end
        label:SetWordWrap(false)
        b:SetFontString(label)
        b.glow = b:CreateTexture(nil, "BACKGROUND", nil, 3)
        b.glow:SetAllPoints(b)
        b.glow:SetColorTexture(0.94, 0.75, 0.22, 0.20)
        b.glow:Hide()
        b.outline = LS.BoxOutline(b, "OVERLAY", 0.98, 0.82, 0.32, 0.96, 0)
        b.outline:SetShown(false)
        b.focus = b.glow
        if column == 2 then
            b.padIcon = b:CreateTexture(nil, "OVERLAY")
            b.padIcon:Hide()
        end
        local function act() startCapture(f, row, column) end
        b.action = act
        b:SetScript("OnClick", function()
            if W.Input and GetTime and GetTime() - (W.Input.padAt or -1) < 0.15 then return end
            act()
        end)
        b:SetScript("OnEnter", function()
            b.hovered = true
            row.hovered = true
            if not O.bindingCapture then
                LS.PaintRow(row, f.selected == row and not f.footerIndex and not f.tabFocused, true, false)
                local token = B.Get(row.scope, row.data, devices[column])
                paintCell(b, token, column, f.selected == row, f.selected == row and f.column == column and not f.footerIndex and not f.tabFocused, false)
            end
        end)
        b:SetScript("OnLeave", function()
            b.hovered = false
            row.hovered = row.cells[1].hovered or row.cells[2].hovered
            if not O.bindingCapture then
                LS.PaintRow(row, f.selected == row and not f.footerIndex and not f.tabFocused, row.hovered, false)
                local token = B.Get(row.scope, row.data, devices[column])
                paintCell(b, token, column, f.selected == row, f.selected == row and f.column == column and not f.footerIndex and not f.tabFocused, false)
            end
        end)
        row.cells[column] = b
    end

    f.rows[#f.rows + 1] = row
end

local function move(f, dx, dy)
    if f.tabFocused then
        if dx ~= 0 then
            selectTab(f, ((f.tabIndex - 1 + (dx > 0 and 1 or -1)) % #SECTIONS) + 1, true)
            return
        elseif dy > 0 and #f.visible > 0 then
            selectRow(f, f.visible[1], f.column)
            O.PaintBindings()
        end
        return
    end
    if f.footerIndex then
        if dy < 0 then
            f.footerIndex = nil
        elseif dx ~= 0 then
            f.footerIndex = W.Clamp(f.footerIndex + dx, 1, #f.footer)
        end
    elseif dx ~= 0 then
        if dx > 0 and f.column == 2 then
            f.footerIndex = 1
        else
            f.column = W.Clamp(f.column + dx, 1, 2)
        end
    else
        for i, row in ipairs(f.visible) do
            if row == f.selected then
                if i + dy > #f.visible then
                    f.footerIndex = 1
                elseif i + dy < 1 then
                    f.tabFocused = true
                else
                    selectRow(f, f.visible[i + dy])
                end
                break
            end
        end
    end
    O.PaintBindings()
end

local function input(f, token, pad)
    if not available(f) then return end
    local swap = W.Input:Style() == "Nintendo" and W.db.swapNintendo
    local primary, back = swap and "PAD2" or "PAD1", swap and "PAD1" or "PAD2"
    if O.bindingCapture then
        if token == "ESCAPE" or pad and token == back then
            O.bindingCapture = false
            O.PaintBindings()
            return
        end
        if pad ~= (f.column == 2) then return end
        if not pad then
            token = (IsAltKeyDown and IsAltKeyDown() and "ALT-" or "")
                .. (IsControlKeyDown and IsControlKeyDown() and "CTRL-" or "")
                .. (IsShiftKeyDown and IsShiftKeyDown() and "SHIFT-" or "") .. token
        end
        save(f, token)
        return
    end
    if token == "PADLSHOULDER" or token == "PADRSHOULDER" then
        selectTab(f, ((f.tabIndex - 1 + (token == "PADRSHOULDER" and 1 or -1)) % #SECTIONS) + 1, f.tabFocused)
    elseif token == "PADDUP" or token == "UP" then move(f, 0, -1)
    elseif token == "PADDDOWN" or token == "DOWN" then move(f, 0, 1)
    elseif token == "PADDLEFT" or token == "LEFT" then move(f, -1, 0)
    elseif token == "PADDRIGHT" or token == "RIGHT" then move(f, 1, 0)
    elseif token == back or token == "ESCAPE" then O.Open()
    elseif token == "DELETE" and f.lastAction then save(f, "")
    elseif token == primary or token == "ENTER" then
        if f.footerIndex then
            f.footer[f.footerIndex].action()
        elseif f.tabFocused then
            selectTab(f, f.tabIndex, false)
        elseif f.selected then
            startCapture(f, f.selected, f.column)
        end
    end
end

function O.CreateBindingEditor(canvas)
    local LS = W.ListStyle
    local f = CreateFrame("Frame", nil, canvas)
    f:SetPoint("TOP", canvas, "TOP", 0, -4)
    f:SetSize(636, 558)
    f:SetFrameStrata("HIGH")
    O.bindingEditor = f
    f.rows, f.navigationRows, f.column, f.offset, f.navDirty = {}, {}, 1, 0, true
    f.tabIndex, f.activeScope, f.tabFocused = 1, SECTIONS[1].scope, false

    f.header = LS.CreateHeader(f, L["Controller bindings"], nil, 4, 2)
    f.portrait = LS.CreatePortrait(f, "Interface\\AddOns\\WoWEnhancedController\\Media\\Icon.tga", 24, 34, 8, -1)

    local tabSpecs = {}
    for _, sec in ipairs(SECTIONS) do tabSpecs[#tabSpecs + 1] = { key = sec.scope, label = sec.title } end
    f.tabBar = LS.CreateTabBar(f, tabSpecs, function(index)
        if available(f) then selectTab(f, index, false) end
    end)
    f.tabBar:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -38)
    f.tabBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -38)
    f.tabs = f.tabBar.tabs

    f.inset = LS.CreateInset(f)
    f.inset:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -74)
    f.inset:SetSize(628, 370)

    local function colLabel(textValue, x, w, align)
        local fs = f.inset:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(LS.Font("GameFontNormalSmall", -1))
        fs:SetPoint("TOPLEFT", f.inset, "TOPLEFT", x, -9)
        fs:SetSize(w, 20)
        fs:SetJustifyH(align)
        if fs.SetJustifyV then fs:SetJustifyV("MIDDLE") end
        fs:SetTextColor(0.80, 0.69, 0.46, 1)
        fs:SetText(textValue)
        return fs
    end
    f.colHeaders = {
        colLabel(L["Action"], 22, 260, "LEFT"),
        colLabel(L["Keyboard"], 290, 142, "CENTER"),
        colLabel(L["Gamepad"], 440, 142, "CENTER"),
    }
    local colRule = f.inset:CreateTexture(nil, "BORDER")
    colRule:SetColorTexture(0.44, 0.34, 0.19, 0.72)
    colRule:SetPoint("TOPLEFT", f.inset, "TOPLEFT", 10, -32)
    colRule:SetPoint("TOPRIGHT", f.inset, "TOPRIGHT", -10, -32)
    colRule:SetHeight(1)

    for _, row in ipairs(B.general) do actionRow(f, SECTIONS[1], row) end
    for _, id in ipairs(W.Input.actionOrder) do actionRow(f, SECTIONS[2], { id, id }) end
    for _, row in ipairs(B.wheel) do actionRow(f, SECTIONS[3], row) end
    f.selected = sectionRows(f, f.activeScope)[1]
    f.lastAction = f.selected

    f.scroll = CreateFrame("EventFrame", nil, f.inset, "MinimalScrollBar")
    f.scroll:SetPoint("TOPRIGHT", f.inset, "TOPRIGHT", -8, -36)
    f.scroll:SetHeight(visible * height)
    f.scroll:Init(1, 1)
    f.scroll:RegisterCallback(ScrollBarMixin.Event.OnScroll, function(_, p)
        if not f.scrollSync then scroll(f, math.floor(math.max(0, #f.visible - visible) * p + 0.5)) end
    end, f)
    local wheelHandler = function(_, delta) scroll(f, f.offset - delta) end
    f:EnableMouseWheel(true); f:SetScript("OnMouseWheel", wheelHandler)
    f.inset:EnableMouseWheel(true); f.inset:SetScript("OnMouseWheel", wheelHandler)

    f.rangeText = f:CreateFontString(nil, "OVERLAY")
    f.rangeText:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    f.rangeText:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -452)
    f.rangeText:SetSize(124, 38)
    f.rangeText:SetJustifyH("LEFT")
    if f.rangeText.SetJustifyV then f.rangeText:SetJustifyV("MIDDLE") end
    f.rangeText:SetTextColor(0.66, 0.61, 0.52, 1)

    f.status = f:CreateFontString(nil, "OVERLAY")
    f.status:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    f.status:SetPoint("TOPLEFT", f, "TOPLEFT", 142, -450)
    f.status:SetSize(486, 42)
    f.status:SetJustifyH("RIGHT")
    if f.status.SetJustifyV then f.status:SetJustifyV("MIDDLE") end
    f.status:SetWordWrap(true)

    local footerBar = LS.CreatePromptBar(f)
    footerBar:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -502)
    footerBar:SetSize(628, 42)
    f.footerBar = footerBar

    -- Passive controller legend on left side of footer bar
    f.legendDpad = footerBar:CreateTexture(nil, "OVERLAY")
    f.legendDpad:SetPoint("LEFT", footerBar, "LEFT", 14, 0)
    f.legendDpadLabel = footerBar:CreateFontString(nil, "OVERLAY")
    f.legendDpadLabel:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    f.legendDpadLabel:SetPoint("LEFT", footerBar, "LEFT", 38, 0)
    f.legendDpadLabel:SetTextColor(0.84, 0.72, 0.34, 1)
    f.legendPrimary = footerBar:CreateTexture(nil, "OVERLAY")
    f.legendPrimary:SetPoint("LEFT", footerBar, "LEFT", 104, 0)
    f.legendPrimaryLabel = footerBar:CreateFontString(nil, "OVERLAY")
    f.legendPrimaryLabel:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    f.legendPrimaryLabel:SetPoint("LEFT", footerBar, "LEFT", 128, 0)
    f.legendPrimaryLabel:SetTextColor(0.84, 0.72, 0.34, 1)

    local function reset()
        if not available(f) then return end
        local scope = f.activeScope
        if scope == "text" then
            W.db.actionBindings = nil; W.db.textKeys = nil
        elseif scope == "wheel" then
            W.db.radial.controls = nil
        else
            local ok, err = B.ResetGeneral()
            if not ok then O.PaintBindings(err); return end
        end
        O.bindingCapture = false
        O.Apply()
        O.PaintBindings()
    end

    f.footer = {}
    local footerSpecs = {
        { "Unbind", 112, function() if f.lastAction then save(f, "") end end },
        { "Reset section", 150, reset },
        { "Done", 104, O.Open },
    }
    local fx = 236
    for i, entry in ipairs(footerSpecs) do
        local index = i
        local b = CreateFrame("Button", nil, footerBar)
        b:SetSize(entry[2], 28)
        b:SetPoint("LEFT", footerBar, "LEFT", fx, 0)
        fx = fx + entry[2] + 10
        local label = b:CreateFontString(nil, "OVERLAY")
        label:SetFontObject(LS.Font("GameFontNormal", -1))
        label:SetAllPoints(b)
        label:SetJustifyH("CENTER")
        if label.SetJustifyV then label:SetJustifyV("MIDDLE") end
        label:SetWordWrap(false)
        b:SetFontString(label)
        b:SetText(L[entry[1]])
        b.fill = b:CreateTexture(nil, "BACKGROUND")
        b.fill:SetAllPoints(b)
        b.fill:Hide()
        b.outline = LS.BoxOutline(b, "ARTWORK", 0.56, 0.44, 0.20, 0.55, 0)
        b.focus = b.fill
        b.action = entry[3]
        b:SetScript("OnClick", function()
            if W.Input and GetTime and GetTime() - (W.Input.padAt or -1) < 0.15 then return end
            if b:IsEnabled() then entry[3]() end
        end)
        b:SetScript("OnEnter", function()
            b.hovered = true
            paintFooterButton(b, f.footerIndex == index, b:IsEnabled())
        end)
        b:SetScript("OnLeave", function()
            b.hovered = false
            paintFooterButton(b, f.footerIndex == index, b:IsEnabled())
        end)
        b.OnSmartNavDeselect = function()
            b.fill:Hide()
            if f.footerIndex == index then f.footerIndex = nil end
        end
        b.OnSmartNavSelect = function()
            if available(f) and not O.bindingCapture then
                f.footerIndex = index
                f.tabFocused = false
                O.PaintBindings()
            end
        end
        f.footer[index] = b
    end

    for i, tab in ipairs(f.tabs) do
        local index = i
        if index == 1 and O.NativeNavigation() and SmartNavigation_SetDirectionBufferThreshold then
            SmartNavigation_SetDirectionBufferThreshold(tab, SMART_NAV_INPUT_DIRECTION.LEFT, 1)
        end
        tab.OnSmartNavDeselect = function()
            if f.tabFocused and f.tabIndex == index then f.tabFocused = false end
        end
        tab.OnSmartNavSelect = function()
            if available(f) and not O.bindingCapture then
                selectTab(f, index, true)
            end
        end
    end

    for _, row in ipairs(f.rows) do
        for col, b in ipairs(row.cells) do
            f.navigationRows[b] = row
            -- A horizontal step past the first column should hit the native
            -- Settings left edge rather than a header or footer on a diagonal.
            if col == 1 and O.NativeNavigation() and SmartNavigation_SetDirectionBufferThreshold then
                SmartNavigation_SetDirectionBufferThreshold(b, SMART_NAV_INPUT_DIRECTION.LEFT, 1)
            end
            b.OnSmartNavDeselect = function()
                b.glow:Hide()
                b.outline:SetShown(false)
            end
            b.OnSmartNavSelect = function()
                if available(f) and not O.bindingCapture then
                    selectRow(f, row, col)
                    O.PaintBindings()
                end
            end
        end
    end

    function f:Down(token)
        if self.waitForUp and self.waitForUp[token] then return end
        if not available(f) or O.NativeNavigation() and not O.bindingCapture then return true end
        if not O.bindingHeld then
            O.bindingHeld = { token = token, row = f.selected, tab = f.tabIndex, capture = O.bindingCapture }
        end
        return false
    end
    function f:Up(token)
        if self.waitForUp and self.waitForUp[token] then self.waitForUp[token] = nil; return end
        local held = O.bindingHeld; O.bindingHeld = nil
        if not held or held.token ~= token or held.row ~= f.selected or held.tab ~= f.tabIndex or held.capture ~= O.bindingCapture then
            return true
        end
        input(f, token, true)
        return false
    end
    f:SetScript("OnGamePadButtonDown", function(_, token)
        if f.menuKeys and f.menuKeys[token] then return true end
        return f:Down(token)
    end)
    f:SetScript("OnGamePadButtonUp", function(_, token)
        if f.menuKeys and f.menuKeys[token] then return true end
        return f:Up(token)
    end)
    f:EnableKeyboard(true); f:SetPropagateKeyboardInput(true)
    f:SetScript("OnKeyDown", function(_, token)
        if W.Combat() then return end
        local nativeCursor = O.NativeNavigation() and W.ControllerMode() and SmartNavigation:GetCurrentButton()
        local consume = available(f) and (O.bindingCapture or not nativeCursor and
            (token == "UP" or token == "DOWN" or token == "LEFT" or token == "RIGHT" or token == "ENTER" or token == "DELETE"))
        f:SetPropagateKeyboardInput(not consume)
        if O.bindingCapture and (token:match("SHIFT$") or token:match("CTRL$") or token:match("ALT$") or token:match("META$")) then return end
        if consume and not f.keyHeld then f.keyHeld = token; input(f, token, false) end
    end)
    f:SetScript("OnKeyUp", function(_, token)
        if f.keyHeld == token then f.keyHeld = nil end
        if not W.Combat() then f:SetPropagateKeyboardInput(true) end
    end)
    f:RegisterEvent("UPDATE_BINDINGS"); f:RegisterEvent("PLAYER_REGEN_DISABLED")
    local function resetInput()
        O.bindingHeld = nil; O.bindingCapture = false; f.keyHeld = nil
        if f.boundSignature then W.ReleaseMenuControls(f) end
    end
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then resetInput() end
        if f:IsVisible() then O.PaintBindings() end
    end)
    W.Input:TrackWindow(f, resetInput, false,
        function() return O.bindingCapture or not O.NativeNavigation() end)
end
