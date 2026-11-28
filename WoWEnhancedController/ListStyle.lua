local _, W = ...
local LS = { fonts = {} }
W.ListStyle = LS

local GOLD_LEFT = CreateColor(0.84, 0.64, 0.14, 0.78)
local GOLD_RIGHT = CreateColor(0.42, 0.30, 0.06, 0.14)
local HOVER_LEFT = CreateColor(0.76, 0.60, 0.18, 0.16)
local HOVER_RIGHT = CreateColor(0.40, 0.30, 0.08, 0.03)
local CAPTURE_LEFT = CreateColor(0.96, 0.74, 0.16, 0.88)
local CAPTURE_RIGHT = CreateColor(0.56, 0.38, 0.08, 0.28)

local function setVAlign(fs, align)
    if fs and fs.SetJustifyV then fs:SetJustifyV(align) end
end

function LS.Font(role, delta)
    local base = W.db and W.db.fontSize or 14
    local size = math.floor(W.Clamp(base + (delta or 0), 10, 22))
    local key = role .. size
    if not LS.fonts[key] then
        local source = _G[role] or GameFontNormal
        local font = CreateFont("WECList" .. key)
        font:CopyFontObject(source)
        local path, _, flags = source:GetFont()
        font:SetFont(path, size, flags)
        LS.fonts[key] = font
    end
    return LS.fonts[key]
end

function LS.TextWidth(fs, text, size)
    local measured = fs and W.Call(fs, "GetStringWidth")
    if type(measured) == "number" and measured > 0 then return measured end
    return #(text or "") * (size or (W.db and W.db.fontSize or 14)) * 0.56
end

function LS.ApplyGlyph(texture, atlas, size)
    if not atlas or atlas == "" then texture:Hide(); return 0 end
    texture:SetAtlas(atlas)
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
    local padding = info and info.width == 76 and info.height == 75 and 5 or 0
    texture:SetSize(size + padding * 2, size + padding * 2)
    texture:Show()
    return padding
end

function LS.BoxOutline(parent, layer, r, g, b, a, inset)
    local pad = inset or 0
    local edges = {}
    local function line()
        local t = parent:CreateTexture(nil, layer or "BORDER")
        t:SetColorTexture(r or 0.78, g or 0.62, b or 0.26, a or 0.92)
        return t
    end
    edges.top = line()
    edges.top:SetPoint("TOPLEFT", parent, "TOPLEFT", pad, -pad)
    edges.top:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -pad, -pad)
    edges.top:SetHeight(1)
    edges.bottom = line()
    edges.bottom:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", pad, pad)
    edges.bottom:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -pad, pad)
    edges.bottom:SetHeight(1)
    edges.left = line()
    edges.left:SetPoint("TOPLEFT", parent, "TOPLEFT", pad, -pad)
    edges.left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", pad, pad)
    edges.left:SetWidth(1)
    edges.right = line()
    edges.right:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -pad, -pad)
    edges.right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -pad, pad)
    edges.right:SetWidth(1)
    function edges:SetColor(nr, ng, nb, na)
        for _, key in ipairs({ "top", "bottom", "left", "right" }) do
            self[key]:SetColorTexture(nr, ng, nb, na or 1)
        end
    end
    function edges:SetShown(shown)
        for _, key in ipairs({ "top", "bottom", "left", "right" }) do
            self[key]:SetShown(shown)
        end
    end
    return edges
end

function LS.CreatePortrait(parent, iconPath, size, ringSize, x, y)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(ringSize, ringSize)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x or -6, y or 6)
    holder:EnableMouse(false)
    holder:SetFrameLevel(parent:GetFrameLevel() + 4)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(iconPath)
    icon:SetSize(size, size)
    icon:SetPoint("CENTER", holder, "CENTER", 0, 0)
    local mask = holder:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local ring = holder:CreateTexture(nil, "OVERLAY")
    ring:SetAtlas("Talents-Main-Ring-c60")
    ring:SetAllPoints(holder)
    holder.icon, holder.mask, holder.ring = icon, mask, ring
    return holder
end

function LS.CreateHeader(parent, titleText, iconPath, insetX, insetY)
    local ix, iy = insetX or 9, insetY or 8
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", ix, -iy)
    bar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -ix, -iy)
    bar:SetHeight(30)
    bar:EnableMouse(false)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAtlas("_UI-Frame-TitleTileBg")
    bg:SetAllPoints(bar)
    bg:SetVertexColor(0.65, 0.58, 0.50, 0.92)
    local shade = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    shade:SetColorTexture(0.05, 0.042, 0.036, 0.52)
    shade:SetAllPoints(bar)
    local divider = bar:CreateTexture(nil, "BORDER")
    divider:SetColorTexture(0.56, 0.43, 0.20, 0.78)
    divider:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    divider:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    divider:SetHeight(1)
    local title = bar:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(LS.Font("GameFontNormal", 1))
    title:SetPoint("LEFT", bar, "LEFT", 48, 0)
    title:SetPoint("RIGHT", bar, "RIGHT", -32, 0)
    title:SetJustifyH("CENTER")
    setVAlign(title, "MIDDLE")
    title:SetWordWrap(false)
    title:SetTextColor(0.95, 0.80, 0.36, 1)
    title:SetText(titleText or "")
    bar.title, bar.bg, bar.divider = title, bg, divider
    if iconPath then
        bar.portrait = LS.CreatePortrait(parent, iconPath, 44, 58, -10, 10)
    end
    return bar
end

function LS.CreateWindow(parent, iconPath, titleText, onClose)
    local frame = CreateFrame("Frame", nil, parent)
    frame:EnableMouse(true)
    local border = CreateFrame("Frame", nil, frame, "DialogBorderTranslucentTemplate")
    border:SetAllPoints(frame)
    border:EnableMouse(false)
    if border.Bg then border.Bg:SetColorTexture(0.075, 0.064, 0.052, 0.97) end
    frame.border = border
    frame.header = LS.CreateHeader(frame, titleText, iconPath, 9, 8)
    frame.title = frame.header.title
    if onClose then
        local close = CreateFrame("Button", nil, frame, "UIPanelCloseButtonNoScripts")
        close:SetSize(22, 22)
        close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
        close:SetFrameLevel(frame:GetFrameLevel() + 5)
        close:SetScript("OnClick", onClose)
        frame.closeButton = close
    end
    return frame
end

function LS.CreateInset(parent)
    local inset = CreateFrame("Frame", nil, parent)
    inset:EnableMouse(false)
    local bg = inset:CreateTexture(nil, "BACKGROUND")
    bg:SetColorTexture(0.052, 0.052, 0.058, 0.95)
    bg:SetAllPoints(inset)
    inset.bg = bg
    inset.outerBorder = LS.BoxOutline(inset, "BORDER", 0.015, 0.014, 0.012, 0.96, 0)
    inset.innerBorder = LS.BoxOutline(inset, "BORDER", 0.38, 0.30, 0.17, 0.88, 1)
    -- Subtle antique-gold corner brackets & centered top/bottom accents.
    local function accent(w, h, point, x, y)
        local t = inset:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(0.58, 0.46, 0.23, 0.74)
        t:SetSize(w, h)
        t:SetPoint(point, inset, point, x, y)
        return t
    end
    accent(10, 1, "TOPLEFT", 3, -3); accent(1, 10, "TOPLEFT", 3, -3)
    accent(10, 1, "TOPRIGHT", -3, -3); accent(1, 10, "TOPRIGHT", -3, -3)
    accent(10, 1, "BOTTOMLEFT", 3, 3); accent(1, 10, "BOTTOMLEFT", 3, 3)
    accent(10, 1, "BOTTOMRIGHT", -3, 3); accent(1, 10, "BOTTOMRIGHT", -3, 3)
    accent(28, 1, "TOP", 0, -2)
    accent(28, 1, "BOTTOM", 0, 2)
    return inset
end

function LS.CreateTabBar(parent, items, onSelect)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(28)
    bar:EnableMouse(false)
    bar.tabs = {}
    bar.leftGlyph = bar:CreateTexture(nil, "OVERLAY")
    bar.rightGlyph = bar:CreateTexture(nil, "OVERLAY")
    bar.leftFallback = bar:CreateFontString(nil, "OVERLAY")
    bar.leftFallback:SetFontObject(LS.Font("GameFontNormalSmall", -2))
    bar.leftFallback:SetTextColor(0.72, 0.66, 0.56, 0.9)
    bar.rightFallback = bar:CreateFontString(nil, "OVERLAY")
    bar.rightFallback:SetFontObject(LS.Font("GameFontNormalSmall", -2))
    bar.rightFallback:SetTextColor(0.72, 0.66, 0.56, 0.9)
    for i, item in ipairs(items) do
        local index = i
        local b = CreateFrame("Button", nil, bar)
        b:SetHeight(24)
        local label = b:CreateFontString(nil, "OVERLAY")
        label:SetFontObject(LS.Font("GameFontNormal", -1))
        label:SetPoint("LEFT", b, "LEFT", 6, 0)
        label:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        label:SetJustifyH("CENTER")
        setVAlign(label, "MIDDLE")
        label:SetWordWrap(false)
        b:SetFontString(label)
        b.fill = b:CreateTexture(nil, "BACKGROUND")
        b.fill:SetAllPoints(b)
        b.fill:SetColorTexture(0.20, 0.15, 0.06, 0.55)
        b.fill:Hide()
        b.hoverFill = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        b.hoverFill:SetAllPoints(b)
        b.hoverFill:SetColorTexture(0.85, 0.68, 0.24, 0.12)
        b.hoverFill:Hide()
        b.outline = LS.BoxOutline(b, "ARTWORK", 0.80, 0.63, 0.26, 0.95, 0)
        b.outline:SetShown(false)
        b.focus = b.fill
        b.tabIndex = index
        b.tabKey = item.key or item
        b.tabLabel = item.label or item
        local function activate()
            if onSelect then onSelect(index, b) end
        end
        b.action = activate
        b.run = activate
        b:SetScript("OnClick", function()
            if W.Input and GetTime and GetTime() - (W.Input.padAt or -1) < 0.15 then return end
            activate()
        end)
        b:SetScript("OnEnter", function()
            b.hovered = true
            b.hoverFill:Show()
            if not b.tabSelected and not b.tabFocused then
                label:SetTextColor(0.92, 0.87, 0.76, 1)
            end
        end)
        b:SetScript("OnLeave", function()
            b.hovered = false
            b.hoverFill:Hide()
            if not b.tabSelected and not b.tabFocused then
                label:SetTextColor(0.60, 0.56, 0.50, 1)
            end
        end)
        bar.tabs[i] = b
    end
    return bar
end

function LS.LayoutTabs(bar, selectedIndex, focusedIndex, maxWidth)
    local fontSize = W.db and W.db.fontSize or 14
    local font = LS.Font("GameFontNormal", -1)
    local count = #bar.tabs
    local glyphSize = 20
    local padX, gap = 12, 8
    local widths, total = {}, 0
    for i, b in ipairs(bar.tabs) do
        local text = W.L[b.tabLabel]
        local label = b:GetFontString()
        label:SetFontObject(font)
        b:SetText(text)
        widths[i] = math.max(44, math.ceil(LS.TextWidth(label, text, fontSize - 1)) + padX * 2)
        total = total + widths[i]
    end
    local bumperReserve = (glyphSize + 12) * 2
    local limit = math.max(120, (maxWidth or 620) - bumperReserve)
    local contentWidth = total + math.max(0, count - 1) * gap
    if contentWidth > limit then
        local scale = (limit - math.max(0, count - 1) * 4) / math.max(1, total)
        gap = 4
        total = 0
        for i = 1, count do
            widths[i] = math.max(36, math.floor(widths[i] * scale))
            total = total + widths[i]
        end
        contentWidth = total + math.max(0, count - 1) * gap
    end
    local height = math.max(24, fontSize + 10)
    bar:SetHeight(height + 4)
    local startX = math.floor(((maxWidth or 620) - contentWidth) / 2)
    local x = startX
    for i, b in ipairs(bar.tabs) do
        b:ClearAllPoints()
        b:SetPoint("LEFT", bar, "LEFT", x, 0)
        b:SetSize(widths[i], height)
        local active = i == selectedIndex
        local focused = i == focusedIndex
        b.tabSelected, b.tabFocused = active, focused
        local label = b:GetFontString()
        if focused then
            b.fill:SetColorTexture(0.68, 0.50, 0.12, 0.36)
            b.fill:Show()
            b.outline:SetColor(1.0, 0.84, 0.36, 1)
            b.outline:SetShown(true)
            label:SetTextColor(1.0, 0.96, 0.82, 1)
        elseif active then
            b.fill:SetColorTexture(0.20, 0.15, 0.06, 0.56)
            b.fill:Show()
            b.outline:SetColor(0.80, 0.63, 0.26, 0.95)
            b.outline:SetShown(true)
            label:SetTextColor(0.98, 0.92, 0.78, 1)
        else
            b.fill:Hide()
            b.outline:SetShown(false)
            if b.hovered then label:SetTextColor(0.92, 0.87, 0.76, 1)
            else label:SetTextColor(0.60, 0.56, 0.50, 1) end
        end
        b:Show()
        x = x + widths[i] + gap
    end
    local leftAtlas = W.Input and W.Input:TokenIcon("PADLSHOULDER")
    local rightAtlas = W.Input and W.Input:TokenIcon("PADRSHOULDER")
    if leftAtlas then
        local pad = LS.ApplyGlyph(bar.leftGlyph, leftAtlas, glyphSize)
        bar.leftGlyph:ClearAllPoints()
        bar.leftGlyph:SetPoint("RIGHT", bar, "LEFT", startX - 8 + pad, 0)
        bar.leftFallback:Hide()
    else
        bar.leftGlyph:Hide()
        bar.leftFallback:SetText(W.Input and W.Input:TokenLabel("PADLSHOULDER") or "LB")
        bar.leftFallback:ClearAllPoints()
        bar.leftFallback:SetPoint("RIGHT", bar, "LEFT", startX - 8, 0)
        bar.leftFallback:Show()
    end
    local rightX = startX + contentWidth
    if rightAtlas then
        local pad = LS.ApplyGlyph(bar.rightGlyph, rightAtlas, glyphSize)
        bar.rightGlyph:ClearAllPoints()
        bar.rightGlyph:SetPoint("LEFT", bar, "LEFT", rightX + 8 - pad, 0)
        bar.rightFallback:Hide()
    else
        bar.rightGlyph:Hide()
        bar.rightFallback:SetText(W.Input and W.Input:TokenLabel("PADRSHOULDER") or "RB")
        bar.rightFallback:ClearAllPoints()
        bar.rightFallback:SetPoint("LEFT", bar, "LEFT", rightX + 8, 0)
        bar.rightFallback:Show()
    end
end

function LS.DecorateRow(button)
    if button.IsObjectType and button:IsObjectType("Button") then
        if button.ClearNormalTexture then button:ClearNormalTexture() end
        if button.ClearPushedTexture then button:ClearPushedTexture() end
        if button.ClearHighlightTexture then button:ClearHighlightTexture() end
    end
    local hoverBg = button:CreateTexture(nil, "BACKGROUND")
    hoverBg:SetAllPoints(button)
    hoverBg:SetColorTexture(1, 1, 1, 1)
    hoverBg:SetGradient("HORIZONTAL", HOVER_LEFT, HOVER_RIGHT)
    hoverBg:Hide()
    local selectBg = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    selectBg:SetAllPoints(button)
    selectBg:SetColorTexture(1, 1, 1, 1)
    selectBg:SetGradient("HORIZONTAL", GOLD_LEFT, GOLD_RIGHT)
    selectBg:Hide()
    local captureBg = button:CreateTexture(nil, "BACKGROUND", nil, 2)
    captureBg:SetAllPoints(button)
    captureBg:SetColorTexture(1, 1, 1, 1)
    captureBg:SetGradient("HORIZONTAL", CAPTURE_LEFT, CAPTURE_RIGHT)
    captureBg:Hide()
    local pointer = button:CreateTexture(nil, "OVERLAY", nil, 4)
    pointer:SetAtlas("gamepad-largecursor")
    pointer:SetSize(18, 28)
    pointer:SetPoint("RIGHT", button, "LEFT", 3, 0)
    pointer:Hide()
    button.hoverBg, button.selectBg, button.captureBg, button.pointer = hoverBg, selectBg, captureBg, pointer
    button.focus = selectBg
    return button
end

function LS.PaintRow(row, selected, hovered, capturing)
    local h = row:GetHeight()
    if row.pointer then
        local ph = math.max(22, math.min(34, math.floor((h > 0 and h or 28) * 0.96)))
        row.pointer:SetSize(math.floor(ph * 0.64), ph)
        row.pointer:SetShown(selected == true or capturing == true)
    end
    if row.captureBg then row.captureBg:SetShown(capturing == true) end
    if row.selectBg then row.selectBg:SetShown(selected == true and not capturing) end
    if row.hoverBg then row.hoverBg:SetShown(hovered == true and not selected and not capturing) end
end

function LS.CreatePromptBar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(32)
    bar:EnableMouse(true)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetColorTexture(0.055, 0.047, 0.040, 0.96)
    bg:SetAllPoints(bar)
    bar.bg = bg
    bar.outerBorder = LS.BoxOutline(bar, "BORDER", 0.02, 0.016, 0.014, 0.96, 0)
    bar.innerBorder = LS.BoxOutline(bar, "BORDER", 0.52, 0.40, 0.19, 0.90, 1)
    bar.items = {}
    return bar
end

function LS.PaintPromptBar(bar, specs, maxWidth, fitWidth)
    local font = LS.Font("GameFontNormal", -1)
    local fontSize = W.db and W.db.fontSize or 14
    local glyphSize = math.max(18, math.min(22, fontSize + 5))
    local gap = 16
    local widths, total = {}, 0
    for i, item in ipairs(specs) do
        local b = bar.items[i]
        if not b then
            b = CreateFrame("Button", nil, bar)
            b.hoverBg = b:CreateTexture(nil, "BACKGROUND")
            b.hoverBg:SetAllPoints(b)
            b.hoverBg:SetColorTexture(0.84, 0.64, 0.14, 0.18)
            b.hoverBg:Hide()
            b.glyph = b:CreateTexture(nil, "OVERLAY")
            b.fallback = b:CreateFontString(nil, "OVERLAY")
            b.fallback:SetFontObject(LS.Font("GameFontHighlightSmall", -1))
            b.label = b:CreateFontString(nil, "OVERLAY")
            b.label:SetFontObject(font)
            b:SetFontString(b.label)
            b:SetScript("OnClick", function()
                if W.Input and GetTime and GetTime() - (W.Input.padAt or -1) < 0.15 then return end
                if b.onClick and b:IsEnabled() then b.onClick() end
            end)
            b:SetScript("OnEnter", function() if b.onClick and b:IsEnabled() then b.hoverBg:Show() end end)
            b:SetScript("OnLeave", function() b.hoverBg:Hide() end)
            bar.items[i] = b
        end
        b.onClick = item.onClick
        b:EnableMouse(item.onClick ~= nil)
        b:SetEnabled(item.disabled ~= true)
        b.hoverBg:Hide()
        b.label:SetFontObject(font)
        b.label:SetText(item.label or "")
        setVAlign(b.label, "MIDDLE")
        b.label:SetJustifyH("LEFT")
        b.label:SetWordWrap(false)
        if item.disabled then b.label:SetTextColor(0.45, 0.42, 0.38, 1)
        else b.label:SetTextColor(0.95, 0.80, 0.26, 1) end
        local iconW = 0
        if item.atlas then
            local pad = LS.ApplyGlyph(b.glyph, item.atlas, glyphSize)
            b.glyph:ClearAllPoints()
            b.glyph:SetPoint("LEFT", b, "LEFT", 4 - pad, 0)
            b.fallback:Hide()
            iconW = glyphSize + 6
        elseif item.fallback and item.fallback ~= "" then
            b.glyph:Hide()
            b.fallback:SetFontObject(LS.Font("GameFontHighlightSmall", -1))
            b.fallback:SetTextColor(0.88, 0.84, 0.74, 1)
            b.fallback:SetText(item.fallback)
            b.fallback:ClearAllPoints()
            b.fallback:SetPoint("LEFT", b, "LEFT", 4, 0)
            b.fallback:Show()
            iconW = math.ceil(LS.TextWidth(b.fallback, item.fallback, fontSize - 2)) + 6
        else
            b.glyph:Hide(); b.fallback:Hide()
        end
        local textW = math.ceil(LS.TextWidth(b.label, item.label, fontSize - 1))
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b, "LEFT", 4 + iconW, 0)
        b.label:SetSize(textW + 4, 24)
        widths[i] = 8 + iconW + textW + 4
        total = total + widths[i]
        b:Show()
    end
    for i = #specs + 1, #bar.items do bar.items[i]:Hide() end
    local contentW = total + math.max(0, #specs - 1) * gap
    local barW = fitWidth and math.min(maxWidth or 620, contentW + 24) or (maxWidth or 620)
    if contentW > barW - 16 and #specs > 1 then
        gap = math.max(4, math.floor((barW - 16 - total) / (#specs - 1)))
        contentW = total + (#specs - 1) * gap
    end
    bar:SetSize(barW, math.max(30, fontSize + 16))
    local x = math.max(8, math.floor((barW - contentW) / 2))
    for i = 1, #specs do
        local b = bar.items[i]
        b:ClearAllPoints()
        b:SetPoint("LEFT", bar, "LEFT", x, 0)
        b:SetSize(widths[i], bar:GetHeight() - 6)
        x = x + widths[i] + gap
    end
end
