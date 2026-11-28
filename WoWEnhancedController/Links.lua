local _, W = ...
local L = { sources = { "Bags", "Equipped", "Professions", "Recipes", "Quests" }, visibleRows = 12 }
W.Links = L

local SLOT_GLOBALS = {
    [1] = "HEADSLOT", [2] = "NECKSLOT", [3] = "SHOULDERSLOT", [4] = "SHIRTSLOT",
    [5] = "CHESTSLOT", [6] = "WAISTSLOT", [7] = "LEGSSLOT", [8] = "FEETSLOT",
    [9] = "WRISTSLOT", [10] = "HANDSSLOT", [11] = "FINGER0SLOT", [12] = "FINGER1SLOT",
    [13] = "TRINKET0SLOT", [14] = "TRINKET1SLOT", [15] = "BACKSLOT", [16] = "MAINHANDSLOT",
    [17] = "SECONDARYHANDSLOT", [18] = "RANGEDSLOT", [19] = "TABARDSLOT",
}

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if not ok or W.Secret(a) or W.Secret(b) or W.Secret(c) or W.Secret(d) or W.Secret(e) or W.Secret(f) then return end
    return a, b, c, d, e, f
end
local function bank() return Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player end
local function itemName(link) return link:match("%[(.-)%]") or W.L["Item"] end
local function linkColor(link)
    if type(link) ~= "string" then return end
    return link:match("|c(%x%x%x%x%x%x%x%x)")
end
local function itemSubType(link)
    if not C_Item or type(C_Item.GetItemInfoInstant) ~= "function" then return end
    local _, itemType, subType = call(C_Item.GetItemInfoInstant, link)
    if type(subType) == "string" and subType ~= "" then return subType end
    if type(itemType) == "string" and itemType ~= "" then return itemType end
end
local function guid(kind, bag, slot)
    if not ItemLocation or not C_Item then return end
    local location = kind == "bag" and call(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
        or kind == "equipped" and call(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
    return location and call(C_Item.GetItemGUID, location)
end
local function profession(index)
    local name, icon, skill, maxSkill, _, offset = call(GetProfessionInfo, index)
    if type(name) ~= "string" or type(offset) ~= "number" or not bank() then return end
    local slot = offset + 1
    local link = C_SpellBook and (call(C_SpellBook.GetSpellBookItemTradeSkillLink, slot, bank()) or call(C_SpellBook.GetSpellBookItemLink, slot, bank()))
    if type(link) == "string" and link ~= "" then
        return { kind = "profession", index = index, slot = slot, name = name, icon = icon, link = link,
            skill = type(skill) == "number" and skill or nil, maxSkill = type(maxSkill) == "number" and maxSkill or nil }
    end
end
local function recipeProfession()
    if not ProfessionsFrame or W.Call(ProfessionsFrame, "IsShown") ~= true then return end
    local info = C_TradeSkillUI and call(C_TradeSkillUI.GetBaseProfessionInfo)
    if type(info) ~= "table" or W.Secret(info.professionID) or type(info.professionID) ~= "number" or info.professionID <= 0 then return end
    local profName = not W.Secret(info.professionName) and type(info.professionName) == "string" and info.professionName or nil
    return info.professionID, profName
end
local function questIndex(id)
    return call(C_QuestLog and C_QuestLog.GetLogIndexForQuestID, id) or call(GetQuestLogIndexByID, id)
end
local function objectives(id, index)
    local result = {}
    local details = call(C_QuestLog and C_QuestLog.GetQuestObjectives, id)
    local count = math.max(call(GetNumQuestLeaderBoards, index) or 0, details and #details or 0)
    for i = 1, count do
        local text, _, finished = call(GetQuestLogLeaderBoard, i, index)
        local info = details and details[i]
        if info and not W.Secret(info) and not W.Secret(info.text) and not W.Secret(info.finished) then
            if not text or text == "" then text, finished = info.text, info.finished end
            local have, need = info.numFulfilled, info.numRequired
            if type(text) == "string" and not W.Secret(have) and not W.Secret(need) and type(have) == "number"
                and type(need) == "number" and need > 1 and not text:find("%d+%s*/%s*%d+") then
                text = have .. "/" .. need .. " " .. text
            end
        end
        if type(text) == "string" and text ~= "" then
            text = text:gsub("^(.-):%s*(%d+%s*/%s*%d+)%s*$", "%2 %1")
            result[#result + 1] = { index = i, text = text, finished = finished }
        end
    end
    return result
end
local function questRows()
    local rows, seen = {}, {}
    local tracked = call(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID)
    local function add(id, index)
        if type(id) ~= "number" or id <= 0 or seen[id] or not index or index <= 0 then return end
        local link = call(GetQuestLink, id)
        if type(link) ~= "string" or link == "" then return end
        seen[id] = true
        local title = itemName(link)
        local objs = objectives(id, index)
        local doneCount = 0
        for _, obj in ipairs(objs) do if obj.finished then doneCount = doneCount + 1 end end
        rows[#rows + 1] = { kind = "quest", id = id, name = title, link = link,
            tracked = tracked == id, doneCount = doneCount, totalObjectives = #objs }
        for _, obj in ipairs(objs) do
            rows[#rows + 1] = { kind = "objective", id = id, objective = obj.index, name = obj.text,
                title = title, link = link, finished = obj.finished }
        end
    end
    if tracked and tracked > 0 then add(tracked, questIndex(tracked)) end
    local log = C_QuestLog
    for i = 1, call(log and log.GetNumQuestLogEntries) or 0 do
        local info = call(log.GetInfo, i)
        if info and not W.Secret(info.isHeader) and not info.isHeader and not W.Secret(info.isHidden) and not info.isHidden and not W.Secret(info.questID) then
            add(info.questID, i)
        end
    end
    return rows
end

function L:VisibleRows()
    local size = W.db and W.db.fontSize or 14
    local count = size >= 18 and 10 or 12
    self.visibleRows = count
    return count
end

-- Inventory and trade links already identify the chosen item/recipe. Quest
-- objectives and the tracked shortcut must resolve against the live log.
function L:Message(ref)
    -- Older saved quest titles contain only their native hyperlink.
    local id = ref.id
    if ref.kind ~= "tracked" and ref.kind ~= "objective" and ref.kind ~= "quest" then
        id = ref.kind == "link" and ref.link and tonumber(ref.link:match("|Hquest:(%d+)"))
        if not id then return ref.link end
    end
    if ref.kind == "tracked" then id = call(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID) end
    local index = type(id) == "number" and id > 0 and questIndex(id)
    local link = index and index > 0 and call(GetQuestLink, id)
    if type(link) ~= "string" or link == "" then
        if ref.kind == "link" or ref.kind == "quest" then return ref.link end
        return
    end
    local lines = {}
    for _, obj in ipairs(objectives(id, index)) do
        if ref.kind == "objective" and ref.objective == obj.index then return link, { obj.text } end
        if ref.kind ~= "objective" and not obj.finished then lines[#lines + 1] = obj.text end
    end
    if ref.kind ~= "objective" then return link, lines end
end
function L:Assignment(entry)
    if entry.kind == "objective" then
        return { kind = "objective", id = entry.id, objective = entry.objective, name = entry.title .. " — " .. entry.name }
    end
    if entry.kind == "quest" then return { kind = "quest", id = entry.id, name = entry.name, link = entry.link } end
    return { kind = "link", link = entry.link, name = entry.name }
end
function L:Collect(source)
    local rows = {}
    if source == "Quests" then return questRows()
    elseif source == "Bags" and C_Container then
        local constants = Constants and Constants.InventoryConstants
        local count = constants and constants.NumBagSlots
        if type(count) ~= "number" then return rows end
        count = count + (constants.NumReagentBagSlots or 0)
        for bag = 0, count do
            local slots = call(C_Container.GetContainerNumSlots, bag)
            for slot = 1, type(slots) == "number" and slots or 0 do
                local link = call(C_Container.GetContainerItemLink, bag, slot)
                if type(link) == "string" and link ~= "" then
                    local info = call(C_Container.GetContainerItemInfo, bag, slot)
                    rows[#rows + 1] = { kind = "bag", bag = bag, slot = slot, link = link, name = itemName(link),
                        subType = itemSubType(link),
                        icon = info and not W.Secret(info.iconFileID) and info.iconFileID or nil,
                        count = info and not W.Secret(info.stackCount) and info.stackCount or nil, guid = guid("bag", bag, slot) }
                end
            end
        end
    elseif source == "Equipped" and type(INVSLOT_FIRST_EQUIPPED) == "number" and type(INVSLOT_LAST_EQUIPPED) == "number" then
        for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
            local link = call(GetInventoryItemLink, "player", slot)
            if type(link) == "string" and link ~= "" then
                local slotGlobal = SLOT_GLOBALS[slot]
                rows[#rows + 1] = { kind = "equipped", slot = slot, link = link, name = itemName(link),
                    slotLabel = slotGlobal and _G[slotGlobal] or itemSubType(link),
                    icon = call(GetInventoryItemTexture, "player", slot), guid = guid("equipped", nil, slot) }
            end
        end
    elseif source == "Professions" and type(GetProfessions) == "function" then
        -- GetProfessions has seven nullable return positions; ipairs would skip
        -- a secondary profession after an empty primary position.
        local ok, p1, p2, p3, p4, p5, p6, p7 = pcall(GetProfessions)
        if ok then
            local indices = { p1, p2, p3, p4, p5, p6, p7 }
            for i = 1, 7 do
                local index = indices[i]
                if not W.Secret(index) and type(index) == "number" then local entry = profession(index); if entry then rows[#rows + 1] = entry end end
            end
        end
    elseif source == "Recipes" and C_TradeSkillUI then
        local owner, profName = recipeProfession()
        local ids = owner and call(C_TradeSkillUI.GetAllRecipeIDs)
        if type(ids) == "table" then for _, id in ipairs(ids) do
            if not W.Secret(id) then
                local info = call(C_TradeSkillUI.GetRecipeInfo, id)
                local link = call(C_TradeSkillUI.GetRecipeLink, id)
                if type(info) == "table" and not W.Secret(info.learned) and info.learned and not W.Secret(info.name)
                    and type(info.name) == "string" and type(link) == "string" and link ~= "" then
                    rows[#rows + 1] = { kind = "recipe", id = id, profession = owner, professionName = profName,
                        name = info.name, link = link, icon = not W.Secret(info.icon) and info.icon or nil }
                end
            end
        end end
    end
    return rows
end
function L:Current(entry)
    if entry.kind == "objective" then return self:Message(entry) ~= nil end
    if entry.kind == "quest" then
        local index = questIndex(entry.id)
        return index and index > 0 and call(GetQuestLink, entry.id) == entry.link
    elseif entry.kind == "bag" then
        if call(C_Container.GetContainerItemLink, entry.bag, entry.slot) ~= entry.link then return false end
        return not entry.guid or guid("bag", entry.bag, entry.slot) == entry.guid
    elseif entry.kind == "equipped" then
        if call(GetInventoryItemLink, "player", entry.slot) ~= entry.link then return false end
        return not entry.guid or guid("equipped", nil, entry.slot) == entry.guid
    elseif entry.kind == "profession" then
        local current = profession(entry.index)
        return current and current.slot == entry.slot and current.link == entry.link
    elseif entry.kind == "recipe" and C_TradeSkillUI and recipeProfession() == entry.profession then
        local info = call(C_TradeSkillUI.GetRecipeInfo, entry.id)
        return info and not W.Secret(info.learned) and info.learned and call(C_TradeSkillUI.GetRecipeLink, entry.id) == entry.link
    end
    return false
end
function L:HideTooltip()
    if self.tooltipOwner and GameTooltip and W.Call(GameTooltip, "GetOwner") == self.tooltipOwner then GameTooltip:Hide() end
    self.tooltipOwner = nil
end
function L:Eligible(k)
    if k.linking and k.linking.draft then
        return k.composing == k.linking.draft and k.session == k.linking.session and (not k.session or W.Contexts.Valid(k.session))
            and W.Focus() == k:InputOwner() and k.frame:IsShown() and not W.Combat()
    end
    return k.linking and k.session == k.linking.session and W.Contexts.Valid(k.session) and k.session.context.chat
        and W.Call(k.session.target, "HasFocus") == true and not W.Combat() and k.frame:IsShown()
end
function L:Tooltip(k, button)
    self:HideTooltip()
    local entry = button and button.linkEntry
    if not self:Eligible(k) or not entry or not self:Current(entry) or not GameTooltip then return end
    GameTooltip:SetOwner(button, "ANCHOR_NONE")
    self.tooltipOwner = button
    GameTooltip:ClearAllPoints()
    local anchor = self.chrome or k.content
    local flipLeft = false
    if anchor and anchor.GetRight and UIParent and UIParent.GetWidth then
        local right = W.Call(anchor, "GetRight")
        local scale = W.Call(anchor, "GetEffectiveScale") or 1
        local screen = W.Call(UIParent, "GetWidth")
        if type(right) == "number" and type(screen) == "number" and right * scale + 260 > screen then
            flipLeft = true
        end
    end
    if flipLeft then
        GameTooltip:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -8, -4)
    else
        GameTooltip:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, -4)
    end
    local ok
    if entry.kind == "bag" then ok = pcall(GameTooltip.SetBagItem, GameTooltip, entry.bag, entry.slot)
    elseif entry.kind == "equipped" then ok = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", entry.slot)
    elseif entry.kind == "profession" then ok = pcall(GameTooltip.SetSpellBookItem, GameTooltip, entry.slot, bank())
    else ok = pcall(GameTooltip.SetHyperlink, GameTooltip, entry.link) end
    if ok then GameTooltip:Show() else self:HideTooltip() end
end
function L:Open(k, forAssignment)
    if W.Combat() then return end
    if forAssignment then
        if not k.composing or W.Focus() ~= k:InputOwner() or (k.session and not W.Contexts.Valid(k.session)) then return end
    elseif not k.session or not k.session.context.chat or k.composing or k.assigning or not W.Contexts.Valid(k.session)
        or W.Call(k.session.target, "HasFocus") ~= true then return end
    k:Sync()
    self:VisibleRows()
    k.linking = { session = k.session, draft = forAssignment and k.composing, text = k.editor.text, cursor = k.editor.cursor, anchor = k.editor.anchor,
        source = 1, offset = 0, index = 1, row = k.selectedRow, col = k.selectedCol, view = k.view }
    k.selectedRow, k.selectedCol = 2, 1
    W.Input:ResetHeld(); k:Draw()
end
function L:Close(k)
    local state = k.linking
    self:HideTooltip(); self:HideControls(); k.linking = nil
    if state then k.view, k.selectedRow, k.selectedCol = state.view, state.row, state.col end
    W.Input:ResetHeld(); k:Draw(); k:FocusField()
end
function L:Insert(k, entry)
    if not self:Eligible(k) then self:HideTooltip(); return end
    local state = k.linking
    if state.mouseGeneration and (state.mouseGeneration ~= k.generation or state.mouseEntry ~= entry) then
        state.mouseGeneration, state.mouseEntry = nil, nil
        k:Status(W.L["That link changed. Choose it again."]); return
    end
    state.mouseGeneration, state.mouseEntry = nil, nil
    if not self:Current(entry) then state.dirty = true; k:Status(W.L["That link changed. Choose it again."]); return end
    if state.draft then
        self:Close(k); k:SetQuickLink(self:Assignment(entry)); return
    end
    if k.editor.text ~= state.text or k.editor.cursor ~= state.cursor or k.editor.anchor ~= state.anchor then
        self:Close(k); k:Status(W.L["Chat changed. Open the link list again."]); return
    end
    local message = self:Message(entry)
    if not message then k:Status(W.L["That link changed. Choose it again."]); return end
    local ok, changed = W.NativeField.Insert(k, message)
    if not ok or not changed then k:Status(W.L["The chat field could not insert this link."]); return end
    if entry.kind == "quest" or entry.kind == "objective" then
        W.AttachQuestProgress(k.session, message, self:Assignment(entry))
    end
    self:Close(k)
end

function L:SetSource(k, index, focusTab)
    local state = k.linking
    if not state or not self:Eligible(k) then return end
    local target = ((index - 1) % #self.sources) + 1
    if state.source == target and not focusTab then return end
    state.source, state.offset, state.index = target, 0, 1
    if focusTab then
        k.selectedRow, k.selectedCol = 1, target
    else
        k.selectedRow, k.selectedCol = 2, 1
    end
    k:Draw()
end

function L:StepSource(k, delta)
    local state = k.linking
    if not state or not self:Eligible(k) then return end
    local onTab = k.focused and k.focused.linkTab ~= nil
    self:SetSource(k, state.source + delta, onTab)
end

local function formatEntryLabel(entry)
    local escaped = W.Escape(entry.name)
    if entry.kind == "objective" then
        local hex = entry.finished and "ff8c867c" or "ffd8d1c4"
        return "|c" .. hex .. escaped .. "|r"
    end
    local hex = linkColor(entry.link) or (entry.kind == "quest" and "ffffff00" or "fff2ece0")
    return "|c" .. hex .. "[" .. escaped .. "]|r"
end

local function formatEntryMeta(entry)
    if entry.kind == "bag" then
        local parts = {}
        if type(entry.count) == "number" and entry.count > 1 then
            parts[#parts + 1] = tostring(entry.count) .. "x"
        end
        if entry.subType then
            parts[#parts + 1] = W.Escape(entry.subType)
        elseif entry.bag == 0 then
            parts[#parts + 1] = W.L["Backpack"]
        elseif type(entry.bag) == "number" then
            parts[#parts + 1] = W.L.Format("Bag %d", entry.bag)
        end
        return table.concat(parts, " · ")
    elseif entry.kind == "equipped" then
        return entry.slotLabel and W.Escape(entry.slotLabel) or ""
    elseif entry.kind == "profession" then
        if entry.skill and entry.maxSkill and entry.maxSkill > 0 then
            return entry.skill .. " / " .. entry.maxSkill
        end
        return ""
    elseif entry.kind == "recipe" then
        return entry.professionName and W.Escape(entry.professionName) or ""
    elseif entry.kind == "quest" then
        local parts = {}
        if entry.tracked then parts[#parts + 1] = W.L["Tracked"] end
        if entry.totalObjectives and entry.totalObjectives > 0 then
            parts[#parts + 1] = (entry.doneCount or 0) .. "/" .. entry.totalObjectives
        end
        return table.concat(parts, " · ")
    elseif entry.kind == "objective" then
        return entry.title and W.Escape(entry.title) or ""
    end
    return ""
end

function L:EnsureUI(k)
    if self.chrome then return end
    local LS = W.ListStyle
    local chrome = LS.CreateWindow(k.content, "Interface\\Icons\\INV_Scroll_03", W.L["Link in chat"], function()
        if k.linking then self:Close(k) end
    end)
    chrome:SetPoint("TOPLEFT", k.content, "TOPLEFT", 0, 0)
    self.chrome = chrome

    local tabSpecs = {}
    for _, name in ipairs(self.sources) do tabSpecs[#tabSpecs + 1] = { key = name, label = name } end
    local tabBar = LS.CreateTabBar(chrome, tabSpecs, function(index)
        self:SetSource(k, index, false)
    end)
    tabBar:SetPoint("TOPLEFT", chrome, "TOPLEFT", 14, -40)
    tabBar:SetPoint("TOPRIGHT", chrome, "TOPRIGHT", -14, -40)
    for i, b in ipairs(tabBar.tabs) do
        b.linkManaged = true
        b.linkTab = i
        b.basePrompt = {}
        b:HookScript("OnMouseDown", function() self:PointerFocus(k, b, true) end)
        b:HookScript("OnMouseUp", function() k.mouseEditing = nil end)
        b:HookScript("OnEnter", function()
            if k.linking and b.row then k:Select(b.row, b.col) end
        end)
    end
    self.tabBar = tabBar

    local inset = LS.CreateInset(chrome)
    inset:SetPoint("TOPLEFT", chrome, "TOPLEFT", 14, -72)
    inset:SetPoint("TOPRIGHT", chrome, "TOPRIGHT", -14, -72)
    inset:EnableMouseWheel(true)
    inset:SetScript("OnMouseWheel", function(_, delta)
        if self:Eligible(k) then self:Scroll(k, k.linking.offset - delta) end
    end)
    self.inset = inset

    self.rowButtons = {}
    for i = 1, 12 do
        local b = CreateFrame("Button", nil, inset)
        LS.DecorateRow(b)
        b.linkManaged = true
        b.basePrompt = {}
        b.linkIcon = b:CreateTexture(nil, "ARTWORK")
        b.linkIcon:SetSize(20, 20)
        b.linkIcon:SetPoint("LEFT", b, "LEFT", 14, 0)
        b.linkLabel = b:CreateFontString(nil, "OVERLAY")
        b.linkLabel:SetFontObject(LS.Font("GameFontHighlight", -1))
        b.linkLabel:SetJustifyH("LEFT")
        if b.linkLabel.SetJustifyV then b.linkLabel:SetJustifyV("MIDDLE") end
        b.linkLabel:SetWordWrap(false)
        b:SetFontString(b.linkLabel)
        b.linkMeta = b:CreateFontString(nil, "OVERLAY")
        b.linkMeta:SetFontObject(LS.Font("GameFontNormalSmall", -2))
        b.linkMeta:SetJustifyH("RIGHT")
        if b.linkMeta.SetJustifyV then b.linkMeta:SetJustifyV("MIDDLE") end
        b.linkMeta:SetWordWrap(false)
        b.linkMeta:SetTextColor(0.58, 0.55, 0.50, 1)
        b.linkCount = b.linkMeta
        local function activate(btn)
            if W.Input and GetTime and GetTime() - (W.Input.padAt or -1) < 0.15 then return end
            if k.linking and btn.linkEntry and btn.generation == k.generation then
                self:Insert(k, btn.linkEntry)
            end
        end
        b.action = activate
        b.run = function()
            if k.linking and b.linkEntry then self:Insert(k, b.linkEntry) end
        end
        b:SetScript("OnClick", activate)
        b:SetScript("OnMouseDown", function()
            self:PointerFocus(k, b, true)
            if k.linking and b.linkEntry then
                k.linking.mouseGeneration, k.linking.mouseEntry = k.generation, b.linkEntry
            end
        end)
        b:SetScript("OnMouseUp", function() k.mouseEditing = nil end)
        b:SetScript("OnEnter", function()
            b.hovered = true
            if k.linking and b.row then
                k:Select(b.row, b.col)
            else
                LS.PaintRow(b, k.focused == b, true, false)
            end
        end)
        b:SetScript("OnLeave", function()
            b.hovered = false
            LS.PaintRow(b, k.focused == b, false, false)
            if self.tooltipOwner == b then self:HideTooltip() end
        end)
        b:SetScript("OnHide", function()
            b.hovered = false
            if self.tooltipOwner == b then self:HideTooltip() end
        end)
        b:EnableMouseWheel(true)
        b:SetScript("OnMouseWheel", function(_, delta)
            if self:Eligible(k) then self:Scroll(k, k.linking.offset - delta) end
        end)
        self.rowButtons[i] = b
    end

    self.emptyText = inset:CreateFontString(nil, "OVERLAY")
    self.emptyText:SetFontObject(LS.Font("GameFontNormal", 0))
    self.emptyText:SetPoint("CENTER", inset, "CENTER", 0, 0)
    self.emptyText:SetJustifyH("CENTER")
    self.emptyText:SetWordWrap(true)
    self.emptyText:SetTextColor(0.68, 0.64, 0.56, 1)
    self.emptyText:Hide()

    self.stickBadge = inset:CreateTexture(nil, "OVERLAY")
    self.stickBadge:Hide()

    self.rangeText = chrome:CreateFontString(nil, "OVERLAY")
    self.rangeText:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    self.rangeText:SetJustifyH("LEFT")
    if self.rangeText.SetJustifyV then self.rangeText:SetJustifyV("MIDDLE") end
    self.rangeText:SetWordWrap(false)
    self.rangeText:SetTextColor(0.66, 0.62, 0.54, 1)

    self.statusText = chrome:CreateFontString(nil, "OVERLAY")
    self.statusText:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    self.statusText:SetJustifyH("RIGHT")
    if self.statusText.SetJustifyV then self.statusText:SetJustifyV("MIDDLE") end
    self.statusText:SetWordWrap(false)
    self.statusText:SetTextColor(0.84, 0.76, 0.58, 1)

    self.promptBar = LS.CreatePromptBar(k.content)
end

function L:PaintChromeState(k)
    if not self.chrome or not k.linking then return end
    local state = k.linking
    local focusedTab = k.focused and k.focused.linkTab or nil
    W.ListStyle.LayoutTabs(self.tabBar, state.source, focusedTab, 632)
    for _, b in ipairs(self.rowButtons) do
        if b:IsShown() then
            W.ListStyle.PaintRow(b, k.focused == b, b.hovered, false)
        end
    end
    local entries = state.entries or {}
    local visible = self:VisibleRows()
    local scrollable = #entries > visible
    local primaryAtlas = W.Input and W.Input:Icon("primary")
    local backAtlas = W.Input and W.Input:Icon("back")
    local dpadAtlas = W.Input and W.Input:SymbolIcon("dpad")
    local rstickAtlas = W.Input and W.Input:SymbolIcon("rstick")
    local items = {
        { atlas = dpadAtlas, fallback = W.L["D-pad"], label = W.L["Select"] },
    }
    if scrollable then
        items[#items + 1] = { atlas = rstickAtlas, fallback = "R", label = W.L["Scroll"] }
    end
    local hasRow = k.focused and k.focused.linkEntry ~= nil
    items[#items + 1] = {
        atlas = primaryAtlas,
        fallback = W.Input and W.Input:Hint("primary") or "",
        label = state.draft and W.L["Assign"] or W.L["Insert"],
        disabled = not hasRow,
        onClick = hasRow and function() self:Insert(k, k.focused.linkEntry) end or nil,
    }
    items[#items + 1] = {
        atlas = backAtlas,
        fallback = W.Input and W.Input:Hint("back") or "",
        label = W.L["Close"],
        onClick = function() self:Close(k) end,
    }
    W.ListStyle.PaintPromptBar(self.promptBar, items, 660, true)
end

function L:SelectChanged(k, b)
    if b.linkIndex and k.linking then k.linking.index = b.linkIndex end
    self:PaintChromeState(k)
    self:Tooltip(k, b)
end

function L:Draw(k, message)
    local state = k.linking
    local LS = W.ListStyle
    self:EnsureUI(k)
    self:HideTooltip(); k.quickVisible = false
    if k.quickDecoration then k.quickDecoration:Hide() end
    if k.inputBorder then k.inputBorder:Hide() end
    k.destination:Hide(); k.focusButton:Hide()

    local visible = self:VisibleRows()
    local fontSize = W.db and W.db.fontSize or 14
    local rowHeight = math.max(26, math.ceil(fontSize * 1.75))
    local iconSize = math.max(18, math.min(24, fontSize + 4))
    local width = 660
    local insetPadTop, insetPadBottom = 8, 8
    local listHeight = visible * rowHeight
    local insetHeight = listHeight + insetPadTop + insetPadBottom
    local footerHeight = math.max(22, fontSize + 8)
    local chromeHeight = 72 + insetHeight + footerHeight + 14

    self.chrome:SetSize(width, chromeHeight)
    self.chrome:Show()
    self.chrome.title:SetFontObject(LS.Font("GameFontNormal", 1))
    self.chrome.title:SetText(W.L["Link in chat"])
    self.inset:SetHeight(insetHeight)

    local entries = self:Collect(self.sources[state.source])
    state.entries, state.dirty = entries, nil
    local maxOffset = math.max(0, #entries - visible)
    state.offset = W.Clamp(state.offset or 0, 0, maxOffset)
    state.index = W.Clamp(state.index or 1, 1, math.max(1, #entries))

    -- Row 1 in k.rows = source tabs.
    local tabRow = {}
    for i, tab in ipairs(self.tabBar.tabs) do
        tab.row, tab.col, tab.generation = 1, i, k.generation
        tabRow[i] = tab
    end
    k.rows[1] = tabRow

    local rowWidth = width - 28 - (maxOffset > 0 and 26 or 12)
    local rowFont = LS.Font("GameFontHighlight", -1)
    local metaFont = LS.Font("GameFontNormalSmall", -2)
    local shownCount = 0
    for i = 1, #self.rowButtons do
        local b = self.rowButtons[i]
        local entryIndex = i <= visible and (state.offset + i) or nil
        local entry = entryIndex and entries[entryIndex] or nil
        if entry then
            shownCount = shownCount + 1
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", self.inset, "TOPLEFT", 6, -(insetPadTop + (i - 1) * rowHeight))
            b:SetSize(rowWidth, rowHeight)
            b.linkEntry, b.linkIndex, b.generation = entry, entryIndex, k.generation
            b.row, b.col = #k.rows + 1, 1
            b.linkLabel:SetFontObject(rowFont)
            b.linkMeta:SetFontObject(metaFont)
            local metaText = formatEntryMeta(entry)
            local metaWidth = metaText ~= "" and math.min(220, math.ceil(LS.TextWidth(b.linkMeta, metaText, fontSize - 2)) + 8) or 0
            b.linkMeta:SetText(metaText)
            b.linkMeta:ClearAllPoints()
            b.linkMeta:SetPoint("RIGHT", b, "RIGHT", -10, 0)
            b.linkMeta:SetSize(math.max(1, metaWidth), rowHeight)
            b.linkMeta:SetShown(metaText ~= "")

            local indent = entry.kind == "objective" and 26 or 14
            b.linkIcon:ClearAllPoints()
            b.linkIcon:SetPoint("LEFT", b, "LEFT", indent, 0)
            b.linkIcon:SetSize(iconSize, iconSize)
            if entry.kind == "quest" then
                b.linkIcon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
                b.linkIcon:SetTexCoord(0, 1, 0, 1)
                b.linkIcon:Show()
            elseif entry.kind == "objective" then
                if entry.finished then
                    b.linkIcon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
                    b.linkIcon:SetTexCoord(0, 1, 0, 1)
                else
                    -- UI-PaperOverlay-Bullet from Forever SharedUIPanelTemplates.xml
                    b.linkIcon:SetTexture("Interface\\EncounterJournal\\UI-EncounterJournalTextures")
                    b.linkIcon:SetTexCoord(0.974609375, 1.0, 0.7509765625, 0.763671875)
                end
                b.linkIcon:SetSize(math.max(12, iconSize - 6), math.max(12, iconSize - 6))
                b.linkIcon:Show()
            elseif entry.icon then
                b.linkIcon:SetTexture(entry.icon)
                b.linkIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                b.linkIcon:Show()
            else
                b.linkIcon:Hide()
            end
            local textLeft = indent + (b.linkIcon:IsShown() and (iconSize + 8) or 4)
            b.linkLabel:ClearAllPoints()
            b.linkLabel:SetPoint("LEFT", b, "LEFT", textLeft, 0)
            b.linkLabel:SetPoint("RIGHT", b, "RIGHT", -(metaWidth + 18), 0)
            b.linkLabel:SetHeight(rowHeight)
            b.linkLabel:SetText(formatEntryLabel(entry))
            LS.PaintRow(b, false, false, false)
            b:Show()
            k.rows[#k.rows + 1] = { b }
        else
            b.linkEntry, b.linkIndex, b.row, b.col = nil, nil, nil, nil
            b:Hide()
        end
    end

    if #entries == 0 then
        local emptyMsg = self.sources[state.source] == "Recipes"
            and W.L["Open a profession to list its learned recipes."]
            or W.L["No linkable entries available."]
        self.emptyText:SetFontObject(LS.Font("GameFontNormal", 0))
        self.emptyText:SetWidth(width - 80)
        self.emptyText:SetText(emptyMsg)
        self.emptyText:Show()
    else
        self.emptyText:Hide()
    end

    self:SyncScrollBar(k, rowHeight, #entries, insetPadTop)

    local footerY = -(72 + insetHeight + 2)
    self.rangeText:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    self.rangeText:ClearAllPoints()
    self.rangeText:SetPoint("TOPLEFT", self.chrome, "TOPLEFT", 18, footerY)
    self.rangeText:SetSize(180, footerHeight)
    if #entries > 0 then
        local first = state.offset + 1
        local last = math.min(#entries, state.offset + shownCount)
        self.rangeText:SetText(W.L.Format("%d-%d of %d", first, last, #entries))
    else
        self.rangeText:SetText(W.L.Format("%d-%d of %d", 0, 0, 0))
    end

    self.statusText:SetFontObject(LS.Font("GameFontNormalSmall", -1))
    self.statusText:ClearAllPoints()
    self.statusText:SetPoint("TOPRIGHT", self.chrome, "TOPRIGHT", -18, footerY)
    self.statusText:SetSize(width - 216, footerHeight)
    local statusMsg = message or (state.draft and W.L["Select a link for this shortcut."] or "")
    self.statusText:SetText(W.Escape(statusMsg))

    self.promptBar:ClearAllPoints()
    self.promptBar:SetPoint("TOP", self.chrome, "BOTTOM", 0, -4)
    self.promptBar:Show()

    local totalHeight = chromeHeight + 4 + math.max(30, fontSize + 16)
    k:SizeToRows(totalHeight)

    if #entries == 0 then
        k.selectedRow, k.selectedCol = 1, state.source
    elseif k.selectedRow == 1 then
        k.selectedCol = state.source
    else
        k.selectedRow = W.Clamp(k.selectedRow, 2, #k.rows)
        k.selectedCol = 1
    end
    k:Select(k.selectedRow, k.selectedCol)
end

function L:RowPrompt() end

function L:Move(k, dx, dy)
    local state, focused = k.linking, k.focused
    if not state then return end
    local visible = self:VisibleRows()
    if dx ~= 0 then
        if focused and focused.linkTab then
            self:SetSource(k, state.source + (dx > 0 and 1 or -1), true)
        else
            self:StepSource(k, dx > 0 and 1 or -1)
        end
        return
    end
    if dy == 0 then return end
    if focused and focused.linkTab then
        if dy > 0 and #state.entries > 0 then
            k:Select(2, 1)
        end
        return
    end
    if focused and focused.linkIndex then
        local index = focused.linkIndex + (dy > 0 and 1 or -1)
        if index >= 1 and index <= #state.entries then
            state.index = index
            if index <= state.offset then
                state.offset = index - 1
                k.selectedRow, k.selectedCol = 2, 1
                k:Draw()
            elseif index > state.offset + visible then
                state.offset = index - visible
                k.selectedRow, k.selectedCol = visible + 1, 1
                k:Draw()
            else
                k:Select(index - state.offset + 1, 1)
            end
            return
        elseif dy < 0 then
            k:Select(1, state.source)
            return
        end
    end
    if #state.entries > 0 then
        k:Select(2, 1)
    else
        k:Select(1, state.source)
    end
end

function L:PointerFocus(k, surface, held)
    if not k.linking or (k.session and not W.Contexts.Valid(k.session)) or W.Combat() then return end
    local focus = W.Focus()
    local owner = k:InputOwner()
    if not owner or (focus and focus ~= owner) then return end
    if held then k.mouseEditing = surface end
    k:FocusField()
end

function L:Scroll(k, offset)
    if not self:Eligible(k) then return end
    local state = k.linking
    local visible = self:VisibleRows()
    offset = math.floor(W.Clamp(offset, 0, math.max(0, #state.entries - visible)) + 0.5)
    if offset == state.offset then return end
    state.offset = offset
    state.index = W.Clamp(state.index, offset + 1, math.min(#state.entries, offset + visible))
    k.selectedRow, k.selectedCol = state.index - offset + 1, 1
    k:Draw()
end

function L:SyncScrollBar(k, height, count, padTop)
    local visible = self:VisibleRows()
    if not self.scrollBar then
        local bar = CreateFrame("EventFrame", nil, self.inset or k.content, "MinimalScrollBar")
        self.scrollBar = bar
        bar:Init(1, 1)
        bar:RegisterCallback(ScrollBarMixin.Event.OnScroll, function(_, percentage)
            if self.scrollSync or not k.linking then return end
            self:PointerFocus(k, bar)
            if not self:Eligible(k) then return end
            self.nativeScrolling = true
            self:Scroll(k, percentage * math.max(0, #k.linking.entries - self:VisibleRows()))
            self.nativeScrolling = nil
        end, self)
        for _, part in ipairs({ bar.Back, bar.Forward, bar.Track, bar.Track.Thumb }) do
            part:HookScript("OnMouseDown", function() self:PointerFocus(k, part, true) end)
            part:HookScript("OnMouseUp", function() k.mouseEditing = nil end)
        end
        k.content:EnableMouseWheel(true)
        k.content:SetScript("OnMouseWheel", function(_, delta)
            if self:Eligible(k) then self:Scroll(k, k.linking.offset - delta) end
        end)
    end
    local bar, maximum = self.scrollBar, math.max(0, count - visible)
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", self.inset, "TOPRIGHT", -8, -(padTop or 8))
    bar:SetHeight(height * visible)
    self.scrollSync = true
    bar:SetVisibleExtentPercentage(count > 0 and math.min(1, visible / count) or 1)
    bar:SetPanExtentPercentage(maximum > 0 and 1 / maximum or 1)
    if not self.nativeScrolling then bar:SetScrollPercentage(maximum > 0 and k.linking.offset / maximum or 0, true) end
    self.scrollSync = nil
    bar:SetShown(maximum > 0)
    if self.stickBadge then
        local stickAtlas = maximum > 0 and W.Input and W.Input:SymbolIcon("rstick")
        if stickAtlas then
            W.ListStyle.ApplyGlyph(self.stickBadge, stickAtlas, 16)
            self.stickBadge:ClearAllPoints()
            self.stickBadge:SetPoint("TOP", bar, "TOP", 0, -20)
        else
            self.stickBadge:Hide()
        end
    end
end

function L:HideControls()
    if self.scrollBar then self.scrollBar:UnregisterUpdate(); self.scrollBar:Hide() end
    if self.stickBadge then self.stickBadge:Hide() end
    if self.chrome then self.chrome:Hide() end
    if self.promptBar then self.promptBar:Hide() end
end

function L:Tick(k)
    if not k.linking then return end
    if not self:Eligible(k) then self:HideTooltip(); return end
    if k.linking.dirty then k:Draw()
    elseif self.tooltipOwner and self.tooltipOwner == k.focused and W.Call(GameTooltip, "GetOwner") == self.tooltipOwner then self:Tooltip(k, k.focused) end
end

function L:OnEvent(event)
    local k = W.Keyboard
    if k.linking and self.sources[k.linking.source] == "Quests" and
        (event == "QUEST_LOG_UPDATE" or event == "QUEST_WATCH_UPDATE" or event == "SUPER_TRACKING_CHANGED") then
        k.linking.dirty = true; self:HideTooltip()
    end
    if k.linking and (event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" or event == "SPELLS_CHANGED"
        or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_CLOSE") then
        k.linking.dirty = true; self:HideTooltip()
    end
end
