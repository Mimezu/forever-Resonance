local _, R = ...
local UI = {}
R.UI = UI
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CHECK = "Interface\\Buttons\\UI-CheckBox-Check"

-- One grid for every style. Window inner edges (inside the native border):
-- x 16..width-8, y -16..-(height-12). Content keeps 12px from those edges.
-- The native border draws a title bar from -16 to a line at -39: the title
-- sits centred in it, the tagline and toolbar in the band below it.
local TITLE_Y = -27.5        -- centre of the title bar
local HEADER = 76            -- band under the title bar ends here
local BAND_Y = -57.5         -- centre of that band (-39..-76)
local TOP = -90              -- content starts here
local LEFT = 28
local GAP = 8                -- between controls in a row or column
local GUTTER = 22            -- scroll bar lane, reserved only while scrolling
local MAIN_W, MAIN_H = 1040, 708
local LIST_W = 248           -- left column: 28..276
local EDITOR_X, EDITOR_W, EDITOR_H = 292, 728, 562 -- 292..1020, down to -644
local PAD = 20               -- editor inner margin
local ROW_STEP, SECTION_STEP = 48, 30
local LAYER_STEP, CARD_TOP, CARD_BOTTOM, CARD_GAP = 48, 62, 12, 12

local function singleLine(label)
    label:SetWordWrap(false)
    label:SetMaxLines(1)
end
local function frame(parent, width, height, style, name)
    local f = CreateFrame("Frame", name, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(width, height)
    R.Theme:Surface(f, style)
    -- Panel changes can close UISpecialFrames, including while opening the
    -- spellbook to drag an action. Handle Escape locally instead.
    if name then
        -- SetPropagateKeyboardInput is blocked for addons in combat, and a keyboard-enabled
        -- frame that cannot propagate swallows every key. So keyboard and propagation are
        -- switched on together, only out of combat (OnShow tries again).
        local function propagate(self)
            if not (InCombatLockdown and InCombatLockdown()) then
                self:EnableKeyboard(true)
                self:SetPropagateKeyboardInput(true)
            end
        end
        propagate(f)
        f:SetScript("OnShow", propagate)
        f:SetScript("OnKeyDown", function(self, key)
            if InCombatLockdown and InCombatLockdown() then return end
            self:SetPropagateKeyboardInput(key ~= "ESCAPE")
            if key == "ESCAPE" then
                self:Hide()
                -- Consume only this Escape. Left at false, a window reopened in
                -- combat (where OnShow cannot reset it) would swallow every key.
                if C_Timer and C_Timer.After then C_Timer.After(0, function() propagate(self) end) end
            end
        end)
    end
    return f
end
local function text(parent, value, x, y, width, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    t:SetPoint("TOPLEFT", x, y)
    if width then t:SetWidth(width) end
    t:SetJustifyH("LEFT")
    t:SetText(value)
    if font == "GameFontDisableSmall" then t:SetTextColor(R.Theme:Color("muted")) end
    return t
end
local function button(parent, value, x, y, width, callback)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 25)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(value)
    local label = b:GetFontString()
    label:ClearAllPoints()
    label:SetPoint("LEFT", 8, 0)
    label:SetPoint("RIGHT", -8, 0)
    singleLine(label)
    R.Theme:Button(b)
    b:SetScript("OnClick", callback)
    return b
end
local function closeButton(parent, callback)
    local b = R.Theme:CloseButton(parent)
    b:SetScript("OnClick", callback)
    return b
end
-- x and width describe the visible box; InputBoxTemplate draws its left cap
-- 5px outside the frame.
local function edit(parent, x, y, width, value)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width - 5, 25)
    e:SetPoint("TOPLEFT", x + 5, y)
    e:SetAutoFocus(false)
    e:SetMaxLetters(200)
    e:SetText(value or "")
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    R.Theme:Edit(e)
    return e
end
local function tooltip(owner, message)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(type(message) == "function" and message() or message, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function placeholder(field, label)
    local hint = text(field, label, 3, -7, field:GetWidth() - 10, "GameFontDisableSmall")
    singleLine(hint)
    field:HookScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
    hint:SetShown(field:GetText() == "")
end
local function dialogHeading(owner, title, subtitle)
    -- Native border art is on a child frame. Keep titles above it like the main header.
    local heading = CreateFrame("Frame", nil, owner)
    heading:SetPoint("TOPLEFT")
    heading:SetPoint("TOPRIGHT")
    heading:SetHeight(HEADER)
    heading:SetFrameLevel(owner:GetFrameLevel() + 3)
    heading:EnableMouse(false)
    local label = heading:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("CENTER", heading, "TOP", 4, TITLE_Y)
    label:SetText(title)
    heading.subtitle = heading:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    heading.subtitle:SetPoint("LEFT", heading, "TOPLEFT", LEFT, BAND_Y)
    heading.subtitle:SetWidth(owner:GetWidth() - 2 * LEFT)
    heading.subtitle:SetJustifyH("LEFT")
    heading.subtitle:SetTextColor(R.Theme:Color("muted"))
    heading.subtitle:SetText(subtitle)
    singleLine(heading.subtitle)
    return heading
end
local function scroll(parent, x, y, width, height, step)
    local s = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    s:SetPoint("TOPLEFT", x, y)
    s:SetSize(width, height)
    local child = CreateFrame("Frame", nil, s)
    child:SetSize(width, 1)
    s:SetScrollChild(child)
    s.content, s.fullWidth = child, width
    R.Theme:Scroll(s, step)
    return s, child
end
local function clampScroll(s)
    s:SetVerticalScroll(math.min(s:GetVerticalScroll(), math.max(0, s:GetVerticalScrollRange())))
end
-- Content uses the full width until it overflows; then the scroll bar takes
-- its lane on the right. Returns the content width.
local function fitScroll(s, contentHeight)
    local width = s.fullWidth
    if contentHeight > s:GetHeight() + 0.5 then width = width - GUTTER end
    s:SetWidth(width)
    s.content:SetSize(width, math.max(1, contentHeight))
    clampScroll(s)
    return width
end

-- Popup list under (or above) a button. `current` marks the active value.
function UI:Menu(anchor, entries, selected, current, above)
    if not self.menu then
        local m = frame(UIParent, 235, 260, "menu")
        m:SetFrameStrata("TOOLTIP")
        m:EnableMouse(true)
        m:EnableMouseWheel(true)
        m.rows = {}
        for i = 1, 9 do
            local b = button(m, "", 6, -6 - (i - 1) * 27, 223, function(self)
                local entry = m.entries[m.offset + self.index]
                m:Hide()
                if entry then m.callback(entry.value) end
            end)
            b:GetFontString():SetJustifyH("LEFT")
            b:GetFontString():SetPoint("RIGHT", -26, 0)
            b.check = b:CreateTexture(nil, "OVERLAY")
            b.check:SetSize(18, 18)
            b.check:SetPoint("RIGHT", -6, 0)
            b.check:SetTexture(CHECK)
            b.index = i
            m.rows[i] = b
        end
        function m:Refresh()
            for i, row in ipairs(self.rows) do
                local entry = self.entries[self.offset + i]
                row:SetShown(entry ~= nil)
                if entry then
                    row:SetText(entry.label)
                    local current = self.current ~= nil and entry.value == self.current
                    row.check:SetShown(current)
                    R.Theme:Select(row, current)
                end
            end
            self:SetHeight(math.min(9, #self.entries) * 27 + 12)
        end
        m:SetScript("OnMouseWheel", function(self, delta)
            self.offset = math.max(0, math.min(math.max(0, #self.entries - 9), self.offset - delta))
            self:Refresh()
        end)
        self.menu = m
    end
    local m = self.menu
    m.entries, m.callback, m.current, m.offset = entries, selected, current, 0
    for index, entry in ipairs(entries) do
        -- Open scrolled so the current choice is visible.
        if current ~= nil and entry.value == current then m.offset = math.max(0, math.min(index - 1, #entries - 9)) end
    end
    m:ClearAllPoints()
    if above then m:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 2)
    else m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2) end
    m:SetClampedToScreen(true)
    m:Refresh()
    m:Show()
end

-- Footer line: a transient message for a few seconds, otherwise the set in use.
function R:FooterLine()
    local shared = UI.SharedBadge and UI.SharedBadge()
    return "Sound set: " .. (self:CurrentSet() or "") .. (shared and ("  ·  " .. shared) or "")
end
function UI:UpdateFooter()
    if not self.status then return end
    if self.message then
        self.status:SetText(self.message)
        self.status:SetTextColor(1, 1, 1)
    else
        self.status:SetText(R:FooterLine())
        self.status:SetTextColor(R.Theme:Color("muted"))
    end
end

function R:Status(message)
    if message == "" then message = nil end
    UI.message = message
    if UI.messageTimer then UI.messageTimer:Cancel(); UI.messageTimer = nil end
    if message and C_Timer and C_Timer.NewTimer then
        UI.messageTimer = C_Timer.NewTimer(6, function()
            UI.messageTimer, UI.message = nil, nil
            UI:UpdateFooter()
        end)
    end
    UI:UpdateFooter()
    if self.UI.libraryStatus and self.UI.library and self.UI.library:IsShown() then
        self.UI.libraryStatus:SetText(message or "")
    end
end

function UI:UpdateModal()
    local open = (self.library and self.library:IsShown()) or (self.sets and self.sets:IsShown())
        or (self.settings and self.settings:IsShown())
    if open and not self.modalShield then
        local shield = CreateFrame("Frame", nil, self.main)
        shield:SetAllPoints()
        shield:SetFrameLevel(self.main:GetFrameLevel() + 20)
        shield:EnableMouse(true)
        shield:EnableMouseWheel(true)
        local dim = shield:CreateTexture(nil, "BACKGROUND")
        -- Match the window's leather fill; its outer frame bounds include
        -- transparent native-border padding that must not darken the world.
        dim:SetPoint("TOPLEFT", 16, -16)
        dim:SetPoint("BOTTOMRIGHT", -8, 12)
        dim:SetColorTexture(0, 0, 0, 0.22)
        self.modalShield = shield
    end
    if self.modalShield then self.modalShield:SetShown(open and true or false) end
end

local function rankEntries(card)
    local entries = {}
    for id, rank in pairs(card.ranks) do
        entries[#entries + 1] = { value = id, label = (rank.label ~= "" and rank.label or "Spell") .. " · " .. id,
            order = tonumber(rank.label:match("%d+")) or 0 }
    end
    table.sort(entries, function(a, b) return a.order == b.order and a.value < b.value or a.order < b.order end)
    table.insert(entries, 1, { value = false, label = "Shared sounds (all ranks)" })
    return entries
end

function UI:ActionRow(index)
    local row = self.actionRows[index]
    if row then return row end
    row = CreateFrame("Button", nil, self.actionContent)
    row:SetSize(LIST_W - 8, 46)
    row:SetHighlightTexture(WHITE)
    row:GetHighlightTexture():SetVertexColor(0.25, 0.5, 0.6, 0.18)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetColorTexture(0.12, 0.21, 0.27, 0.9)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(32, 32)
    row.icon:SetPoint("LEFT", 7, 0)
    R.Theme:Action(row)
    row.title = text(row, "", 48, -7)
    row.title:SetPoint("TOPRIGHT", -8, -7)
    singleLine(row.title)
    row.detail = text(row, "", 48, -25, nil, "GameFontDisableSmall")
    row.detail:SetPoint("TOPRIGHT", -8, -25)
    singleLine(row.detail)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function(self) UI.dragging = self.card end)
    row:SetScript("OnDragStop", function()
        local moving = UI.dragging
        UI.dragging = nil
        if not moving then return end
        for _, target in ipairs(UI.actionRows) do
            if target:IsShown() and MouseIsOver(target) then R:MoveCard(moving, target.card); return end
        end
        for _, target in ipairs(UI.sectionRows) do
            if target:IsShown() and MouseIsOver(target) then moving.section = target.section; R:RefreshUI(); return end
        end
    end)
    row:SetScript("OnReceiveDrag", function(self)
        if UI.dragging then R:MoveCard(UI.dragging, self.card); UI.dragging = nil
        else R:DropAction(self.card.section) end
    end)
    row:SetScript("OnMouseUp", function(self)
        if UI.dragging and UI.dragging ~= self.card then
            R:MoveCard(UI.dragging, self.card); UI.dragging = nil
        end
    end)
    row:SetScript("OnClick", function(self)
        if GetCursorInfo() then R:DropAction(self.card.section); return end
        R.selected, R.selectedRank = self.card, nil
        UI.editorScroll:SetVerticalScroll(0)
        R:RefreshUI()
    end)
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.card.kind == "item" then GameTooltip:SetItemByID(self.card.itemID)
        else GameTooltip:SetSpellByID(self.card.spellID) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.actionRows[index] = row
    return row
end

-- Layer controls are anchored from the right, so the row follows its card's width.
function UI:LayerRow(index)
    local row = self.layerRows[index]
    if row then return row end
    row = frame(self.editorContent, 640, 44, "row")
    row.remove = button(row, "Remove", 0, -9, 76, function()
        table.remove(R:GetConfig(row.card, row.rank, true)[row.moment], row.layerIndex)
        R:RefreshUI()
    end)
    row.remove:ClearAllPoints()
    row.remove:SetPoint("TOPRIGHT", -8, -9)
    row.toggle = button(row, "On", 0, -9, 52, function()
        local layer = R:GetConfig(row.card, row.rank, true)[row.moment][row.layerIndex]
        layer.enabled = layer.enabled == false
        R:RefreshUI()
    end)
    row.toggle:ClearAllPoints()
    row.toggle:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
    tooltip(row.toggle, "Turn this layer on or off without removing it.")
    local unit = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    unit:SetText("ms")
    unit:SetTextColor(R.Theme:Color("muted"))
    unit:SetWidth(16)
    unit:SetJustifyH("LEFT")
    unit:SetPoint("RIGHT", row.toggle, "LEFT", -10, 0)
    row.delay = edit(row, 0, -9, 56)
    row.delay:ClearAllPoints()
    row.delay:SetPoint("RIGHT", unit, "LEFT", -4, 0)
    row.delay:SetMaxLetters(5)
    row.delay:SetNumeric(true)
    row.delay:SetJustifyH("CENTER")
    tooltip(row.delay, "Delay before this layer plays, in milliseconds (0–30000).")
    local function commit(self, userInput)
        if not userInput then return end
        local value = tonumber(self:GetText())
        if not value or value < 0 or value > 30000 then
            R:Status("Delay must be between 0 and 30000 ms.")
            return
        end
        local layers = R:GetConfig(row.card, row.rank, true)[row.moment]
        if layers[row.layerIndex] then layers[row.layerIndex].delay = math.floor(value) end
        -- (the delay travels in your shared setup)
        if R.PartyDirty then R:PartyDirty() end
    end
    row.delay:SetScript("OnTextChanged", commit)
    row.delay:SetScript("OnEditFocusLost", function(self)
        local layer = R:GetConfig(row.card, row.rank)[row.moment][row.layerIndex]
        if layer then self:SetText(tostring(layer.delay)) end
    end)
    row.delay:SetScript("OnEnterPressed", function(self) self:ClearFocus(); R:RefreshUI() end)
    row.preview = button(row, "Play", 0, -9, 56, function()
        local layer = R:GetConfig(row.card, row.rank)[row.moment][row.layerIndex]
        R:Preview(layer.sound)
    end)
    row.preview:ClearAllPoints()
    -- 5px input cap + the usual 6px gap.
    row.preview:SetPoint("RIGHT", row.delay, "LEFT", -11, 0)
    row.sound = button(row, "", 8, -9, 300, function(self)
        local target, rank, moment, index = row.card, row.rank, row.moment, row.layerIndex
        UI:OpenLibrary(function(sound)
            local config = R:GetConfig(target, rank, true)
            if config[moment][index] then config[moment][index].sound = sound.key end
            R:RefreshUI()
        end)
    end)
    row.sound:SetPoint("RIGHT", row.preview, "LEFT", -6, 0)
    row.sound:GetFontString():SetJustifyH("LEFT")
    tooltip(row.sound, function()
        local layer = R:GetConfig(row.card, row.rank)[row.moment][row.layerIndex]
        return R:SoundLabel(layer and layer.sound) .. "\nClick to change this sound."
    end)
    self.layerRows[index] = row
    return row
end

function UI:PlayMoment(card, rank, moment)
    R:StopPreview()
    R.previewGroup = R:PlayLayers(R:GetConfig(card, rank)[moment])
end

function UI:ToggleCard(card)
    card.enabled = not card.enabled
    R:StopAll(); R:RefreshUI()
end

function UI:MomentCard(moment)
    local header = self.momentHeaders[moment]
    if header then return header end
    header = CreateFrame("Frame", nil, self.editorContent)
    header:SetSize(EDITOR_W - 2 * PAD, CARD_TOP + CARD_BOTTOM)
    R.Theme:ChallengeCard(header)
    local title = text(header, R.MomentLabels[moment], 14, -14, 200, "GameFontNormalLarge")
    title:SetTextColor(R.Theme:Color("cardTitle"))
    local description = text(header, moment == "cast" and "When the action succeeds"
        or moment == "casting" and "While casting; stops when the cast ends."
        or "While channeling; stops when the channel ends.", 14, -39, 420, "GameFontDisableSmall")
    description:SetTextColor(R.Theme:Color("cardText"))
    local add = button(header, "+ Sound", 0, -12, 100, function()
        local target, targetRank = R.selected, R.selectedRank
        if #R:GetConfig(target, targetRank)[moment] >= 16 then R:Status("Use up to 16 layers per moment."); return end
        UI:OpenLibrary(function(sound)
            table.insert(R:GetConfig(target, targetRank, true)[moment], { sound = sound.key, delay = 0, enabled = true })
            R:RefreshUI()
        end)
    end)
    R.Theme:Primary(add)
    add:ClearAllPoints()
    add:SetPoint("TOPRIGHT", -14, -12)
    header.play = button(header, "Play layers", 0, -12, 100, function() UI:PlayMoment(R.selected, R.selectedRank, moment) end)
    header.play:ClearAllPoints()
    header.play:SetPoint("RIGHT", add, "LEFT", -6, 0)
    self.momentHeaders[moment] = header
    return header
end

function UI:CreateMain()
    R.Theme:Use(R.DB.skin)
    local f = frame(UIParent, MAIN_W, MAIN_H, "window", "ResonanceForeverEditor")
    R.Theme:Header(f, HEADER)
    R.Theme:Divider(f, LEFT + LIST_W + 3, TOP, EDITOR_H)
    self.main = f
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetScale(math.min(1, UIParent:GetWidth() / 1080, UIParent:GetHeight() / 740))
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER)
    header:SetFrameLevel(f:GetFrameLevel() + 3)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local point, _, relative, x, y = f:GetPoint()
        R.DB.window = { point, relative, x, y }
    end)
    if R.DB.window then
        local p = R.DB.window
        f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("CENTER", header, "TOP", 4, TITLE_Y)
    title:SetText("Resonance")
    local tagline = header:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    tagline:SetPoint("LEFT", header, "TOPLEFT", LEFT, BAND_Y)
    tagline:SetTextColor(R.Theme:Color("muted"))
    tagline:SetText("Your actions. Your sounds.")
    closeButton(header, function() f:Hide() end)
    -- Toolbar: centred in the band under the title bar, ending on the editor's edge.
    self.enable = button(header, "", 0, 0, 108, function()
        R.Profile.enabled = not R.Profile.enabled
        if not R.Profile.enabled then R:StopAll() end
        R:RefreshUI()
    end)
    tooltip(self.enable, "Turn all Resonance sounds on or off.")
    local libraryButton = button(header, "Sound library", 0, 0, 122, function() UI:OpenLibrary() end)
    local setsButton = button(header, "Sound sets", 0, 0, 108, function() UI:OpenSets() end)
    local settingsButton = button(header, "Settings", 0, 0, 90, function() UI:OpenSettings() end)
    local stopButton = button(header, "Stop", 0, 0, 64, function() R:StopAll() end)
    tooltip(stopButton, "Stop sounds Resonance is playing.")
    stopButton:ClearAllPoints()
    stopButton:SetPoint("TOPRIGHT", -(MAIN_W - EDITOR_X - EDITOR_W), BAND_Y + 12.5)
    local neighbor = stopButton
    for _, control in ipairs({ setsButton, libraryButton, self.enable, settingsButton }) do
        control:ClearAllPoints()
        control:SetPoint("RIGHT", neighbor, "LEFT", -6, 0)
        neighbor = control
    end

    -- Left column: drop slot, search, action list, new section.
    local drop = frame(f, LIST_W, 66)
    drop:SetPoint("TOPLEFT", LEFT, TOP)
    drop:EnableMouse(true)
    text(drop, "+  Drop an action here", 14, -15, LIST_W - 28, "GameFontNormal")
    text(drop, "Spell · ability · usable item", 14, -38, LIST_W - 28, "GameFontDisableSmall")
    drop:SetScript("OnReceiveDrag", function() R:DropAction() end)
    drop:SetScript("OnMouseUp", function() if GetCursorInfo() then R:DropAction() end end)
    self.search = edit(f, LEFT, TOP - 74, LIST_W)
    self.search:SetScript("OnTextChanged", function() R:RefreshUI() end)
    placeholder(self.search, "Search actions…")
    tooltip(self.search, "Filter your actions by name or section.")
    -- (the list runs down to the editor's bottom edge; + Section is its last row)
    local listWell = frame(f, LIST_W, EDITOR_H - 107)
    listWell:SetPoint("TOPLEFT", LEFT, TOP - 107)
    listWell:SetFrameLevel(f:GetFrameLevel())
    self.actionScroll, self.actionContent = scroll(f, LEFT + 4, TOP - 111, LIST_W - 8, EDITOR_H - 115, ROW_STEP)
    self.actionScroll:SetFrameLevel(f:GetFrameLevel() + 3)
    self.actionRows, self.sectionRows, self.foldRows, self.layerRows, self.momentHeaders = {}, {}, {}, {}, {}
    self.sectionEditing = nil
    -- One name field, inline: a new section (+ Section) or a renamed one
    local field = edit(self.actionContent, 0, 0, LIST_W - 8)
    field:SetMaxLetters(48)
    field:SetFrameLevel(self.actionScroll:GetFrameLevel() + 6)
    field:Hide()
    field:SetScript("OnEnterPressed", function() UI:CommitSectionName() end)
    field:SetScript("OnEscapePressed", function() UI:CancelSectionName() end)
    field:SetScript("OnEditFocusLost", function() if UI.sectionEditing then UI:CancelSectionName() end end)
    self.sectionField = field

    -- Editor.
    self.editor = frame(f, EDITOR_W, EDITOR_H)
    self.editor:SetPoint("TOPLEFT", EDITOR_X, TOP)
    local right = EDITOR_W - PAD
    self.empty = CreateFrame("Frame", nil, self.editor)
    self.empty:SetPoint("TOPLEFT", PAD, -18)
    self.empty:SetSize(EDITOR_W - 2 * PAD, 200)
    self.emptyTitle = text(self.empty, "Build your first action", 0, 0, 570, "GameFontNormalLarge")
    self.emptyBody = text(self.empty, "", 0, -34, 560, "GameFontHighlight")
    self.emptyBody:SetSpacing(6)
    text(self.empty, "Changes save automatically.", 0, -86, 560, "GameFontDisableSmall")
    self.title = text(self.editor, "", PAD, -18, 540, "GameFontNormalLarge")
    singleLine(self.title)
    self.cardEnable = button(self.editor, "", right - 116, -14, 116, function() UI:ToggleCard(R.selected) end)
    tooltip(self.cardEnable, "Turn this action's sounds on or off.")
    self.metadata = text(self.editor, "", PAD, -46, EDITOR_W - 2 * PAD, "GameFontDisableSmall")
    -- Two rows of three columns: 210 | 262 | rest, 8px apart.
    local col2, col3 = PAD + 210 + GAP, PAD + 210 + GAP + 262 + GAP
    local col3W = right - col3
    self.mode = button(self.editor, "", PAD, -70, 210, function(self)
        UI:Menu(self, {
            { label = "Automatic detection", value = "auto" }, { label = "Instant", value = "instant" },
            { label = "Cast time", value = "casting" }, { label = "Channel", value = "channel" },
        }, function(value) R.selected.mode = value; R:RefreshUI() end, R.selected.mode)
    end)
    tooltip(self.mode, "How this action is cast. Automatic detection reads it from the spell.")
    self.section = button(self.editor, "", col2, -70, 262, function(self)
        local entries = {}
        for _, section in ipairs(R.Profile.sections) do
            if R:SectionHere(section) then entries[#entries + 1] = { label = section, value = section } end
        end
        UI:Menu(self, entries, function(value) R.selected.section = value; R:RefreshUI() end, R.selected.section)
    end)
    self.delete = button(self.editor, "Remove action", col3, -70, col3W, function()
        UI.removed = R.selected
        R.selected, R.selectedRank = nil, nil
        R:RemoveCard(UI.removed)
    end)
    self.perRank = button(self.editor, "", PAD, -103, 210, function()
        R.selected.perRank = not R.selected.perRank
        R.selectedRank = nil
        R:RefreshUI()
    end)
    tooltip(self.perRank, "Customize individual ranks. Disabling this uses shared sounds and preserves your overrides.")
    self.rank = button(self.editor, "", col2, -103, 262, function(self)
        UI:Menu(self, rankEntries(R.selected), function(value) R.selectedRank = value or nil; R:RefreshUI() end,
            R.selectedRank or false)
    end)
    self.resetRank = button(self.editor, "Reset to shared", col3, -103, col3W, function()
        R.selected.overrides[R.selectedRank] = nil
        R:RefreshUI()
    end)
    self.inheritance = text(self.editor, "", PAD, -138, EDITOR_W - 2 * PAD, "GameFontDisableSmall")
    self.editorScroll, self.editorContent = scroll(self.editor, PAD, -160, EDITOR_W - 2 * PAD, 390, LAYER_STEP)

    -- Footer: status or active profile on the left; Undo (when available) and style on the right.
    local footerY = TOP - EDITOR_H - 20
    self.style = button(f, "", MAIN_W - 20 - 150, footerY + 11, 150, function(self)
        local entries = {}
        for _, skin in ipairs(R.Theme.Skins) do entries[#entries + 1] = { label = skin.label, value = skin.id } end
        UI:Menu(self, entries, function(value) UI:SetSkin(value) end, R.Theme.skin, true)
    end)
    self.style:SetHeight(22)
    tooltip(self.style, "Choose the window style. Your actions and sounds are not affected.")
    self.undo = button(f, "Undo removal", MAIN_W - 20 - 150 - 6 - 130, footerY + 11, 130, function()
        local card = UI.removed
        if card then
            if UI.UndoClash(card) then R:Status("That action already exists."); return end
            -- (its section may be gone: the first one takes it)
            local section
            for _, name in ipairs(R.Profile.sections) do if name == card.section then section = name end end
            card.section = section or R.Profile.sections[1]
            table.insert(R.Profile.cards, card)
            R.selected, UI.removed = card, nil
            R:Changed()
        end
    end)
    self.undo:SetHeight(22)
    self.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    self.status:SetPoint("LEFT", f, "TOPLEFT", LEFT, footerY)
    self.status:SetWidth(MAIN_W - 20 - 150 - 6 - 130 - 16 - LEFT)
    self.status:SetJustifyH("LEFT")
    singleLine(self.status)
    f:SetScript("OnHide", function()
        R:StopPreview()
        if UI.menu then UI.menu:Hide() end
        if UI.library then UI.library:Hide() end
        if UI.sets then UI.sets:Hide() end
        if UI.settings then UI.settings:Hide() end
    end)
end

-- A removed action can come back only if no action now has its item, one of
-- its spells or (ranked) its name: else two actions would share them.
function UI.UndoClash(card)
    if card.kind == "item" and R.ByItem[card.itemID] then return true end
    if card.ranked and R.RankedNames[card.name] then return true end
    if R.BySpell[card.spellID] then return true end
    for id in pairs(card.ranks) do if R.BySpell[id] then return true end end
    return false
end

-- Switching style rebuilds the windows; the old frames stay hidden. Their
-- keycap and minimap toggle let go (a style change otherwise kept them).
function UI:SetSkin(id)
    R.DB.skin = R.Theme:Use(id)
    local shown = self.main and self.main:IsShown()
    if self.main then self.main:Hide() end
    if self.menu then self.menu:Hide() end
    if self.keycap then R:ForgetKeycap(self.keycap) end
    if self.minimapRefresh then R:ForgetMinimapChanged(self.minimapRefresh) end
    self.keycap, self.minimapRefresh = nil, nil
    self.main, self.library, self.sets, self.settings, self.menu, self.modalShield = nil, nil, nil, nil, nil, nil
    self:CreateMain()
    if shown then
        self.main:Show()
        R:RefreshUI()
    end
end

-- The list's rows past the actions: section headings (a "..." menu), the
-- + Section row, and the folds (other classes' and characters' actions)
local OPEN_SIGN, SHUT_SIGN = "Interface\\Buttons\\UI-MinusButton-Up", "Interface\\Buttons\\UI-PlusButton-Up"

function UI:SectionRow(index)
    local heading = self.sectionRows[index]
    if heading then return heading end
    heading = CreateFrame("Button", nil, self.actionContent)
    heading:SetSize(LIST_W - 8, 28)
    R.Theme:Section(heading)
    heading.label = text(heading, "", 8, -8, nil, "GameFontNormalSmall")
    heading.label:SetPoint("TOPRIGHT", -34, -8)
    singleLine(heading.label)
    heading.more = button(heading, "...", 0, -3, 28, function(b) UI:SectionMenu(b, heading.section) end)
    heading.more:SetHeight(22)
    heading.more:ClearAllPoints()
    heading.more:SetPoint("RIGHT", -3, 0)
    tooltip(heading.more, "Section")
    -- (a card dropped on a heading moves there; a spell from the spellbook joins it)
    local function drop(self)
        if UI.dragging then
            UI.dragging.section = self.section; UI.dragging = nil; R:RefreshUI()
            return true
        end
    end
    heading:SetScript("OnReceiveDrag", function(self) if not drop(self) then R:DropAction(self.section) end end)
    heading:SetScript("OnMouseUp", drop)
    self.sectionRows[index] = heading
    return heading
end

function UI:FoldRow(index)
    local fold = self.foldRows[index]
    if fold then return fold end
    fold = CreateFrame("Button", nil, self.actionContent)
    fold:SetSize(LIST_W - 8, 28)
    R.Theme:Section(fold)
    fold.sign = fold:CreateTexture(nil, "ARTWORK")
    fold.sign:SetSize(14, 14)
    fold.sign:SetPoint("RIGHT", -8, 0)
    fold.label = text(fold, "", 8, -8, nil, "GameFontDisableSmall")
    fold.label:SetPoint("TOPRIGHT", -26, -8)
    singleLine(fold.label)
    fold:SetScript("OnClick", function(self)
        R.DB.folds = type(R.DB.folds) == "table" and R.DB.folds or {}
        R.DB.folds[self.key] = not R.DB.folds[self.key] or nil
        R:RefreshUI()
    end)
    self.foldRows[index] = fold
    return fold
end

function UI:AddSectionRow()
    if self.addSection and self.addSection:GetParent() == self.actionContent then return self.addSection end
    local b = CreateFrame("Button", nil, self.actionContent)
    b:SetSize(LIST_W - 8, 26)
    b:SetHighlightTexture(WHITE)
    b:GetHighlightTexture():SetVertexColor(1, 0.8, 0.4, 0.06)
    b.label = text(b, "+ Section", 8, -7, nil, "GameFontDisableSmall")
    b:SetScript("OnClick", function() UI:EditSectionName("add") end)
    self.addSection = b
    return b
end

-- The fold open (account-wide, per fold)
function UI.FoldOpen(key)
    return type(R.DB.folds) == "table" and R.DB.folds[key] == true
end

-- The inline name field over a row: "add" (+ Section) or "rename" (a heading)
function UI:EditSectionName(kind, section, over)
    self.sectionEditing = { kind = kind, section = section }
    local field = self.sectionField
    field:ClearAllPoints()
    local anchor = over or self.addSection
    field:SetPoint("TOPLEFT", anchor, "TOPLEFT", 5, -1)
    field:SetWidth((anchor and anchor:GetWidth() or (LIST_W - 8)) - 5)
    field:SetText(kind == "rename" and section or "")
    field:Show()
    field:SetFocus()
    field:HighlightText()
end

function UI:CancelSectionName()
    self.sectionEditing = nil
    self.sectionField:Hide()
    self.sectionField:ClearFocus()
end

function UI:CommitSectionName()
    local editing = self.sectionEditing
    if not editing then return end
    local name = self.sectionField:GetText()
    local ok, err
    if editing.kind == "rename" then ok, err = R:RenameSection(editing.section, name)
    elseif name:match("%S") then ok, err = R:AddSection(name)
    else ok = true end
    if not ok then R:Status(err); return end
    self:CancelSectionName()
    R:RefreshUI()
end

-- A heading's "...": Rename, Move up, Move down, Only <me> / Everyone, Delete
function UI:SectionMenu(anchor, section)
    local first = R.Profile.sections[1] == section
    local entries = { { label = "Rename", value = "rename" } }
    if not first then
        if R:CanMoveSection(section, -1) then entries[#entries + 1] = { label = "Move up", value = "up" } end
        if R:CanMoveSection(section, 1) then entries[#entries + 1] = { label = "Move down", value = "down" } end
        local only = R:SectionOnly(section)
        entries[#entries + 1] = only and { label = "Everyone", value = "everyone" }
            or { label = "Only " .. R:CharacterLabel(R.CharacterKey), value = "only" }
        entries[#entries + 1] = { label = "|cffff7a5cDelete|r", value = "delete" }
    end
    UI:Menu(anchor, entries, function(value)
        if value == "rename" then
            for _, heading in ipairs(UI.sectionRows) do
                if heading:IsShown() and heading.section == section then UI:EditSectionName("rename", section, heading) end
            end
        elseif value == "up" or value == "down" then R:MoveSection(section, value == "up" and -1 or 1)
        elseif value == "only" or value == "everyone" then R:SetSectionOnly(section, value == "only")
        elseif value == "delete" then
            local ok, err = R:DeleteSection(section)
            R:Status(ok and ("Deleted " .. section .. " · actions kept") or err)
        end
    end)
end

local EDITOR_PARTS = { "title", "cardEnable", "metadata", "mode", "section", "delete", "perRank", "rank", "resetRank", "inheritance", "editorScroll" }
local MODE_LABELS = { instant = "Instant", casting = "Cast time", channel = "Channel" }
function R:RefreshUI()
    if not UI.main or not UI.main:IsShown() then return end
    UI.enable:SetText(self.Profile.enabled and "Sounds: on" or "Sounds: off")
    UI.undo:SetShown(UI.removed ~= nil)
    UI.undo:SetEnabled(UI.removed ~= nil)
    UI.style:SetText("Style: " .. R.Theme:Label(R.Theme.skin))
    UI:UpdateFooter()
    local query = UI.search:GetText():lower()
    local y, rowIndex = 0, 0
    for _, row in ipairs(UI.actionRows) do row:Hide() end
    for _, row in ipairs(UI.sectionRows) do row:Hide() end
    for _, row in ipairs(UI.foldRows) do row:Hide() end
    local mine, folds = self:ListCards(query)
    local function place(card, dimmed)
        rowIndex = rowIndex + 1
        local row = UI:ActionRow(rowIndex)
        local selected = card == self.selected
        row.card = card
        row:SetPoint("TOPLEFT", 0, -y)
        row.icon:SetTexture(card.icon)
        row.icon:SetDesaturated(dimmed or not card.enabled)
        row.title:SetText(card.name)
        row.detail:SetText((card.enabled and "" or "Muted · ") .. (card.kind == "item" and "Item" or card.perRank and "Per-rank sounds" or "Shared sounds"))
        row.bg:SetShown(selected)
        if row.accent then row.accent:SetShown(selected) end
        R.Theme:Select(row, selected)
        row:SetAlpha(dimmed and 0.45 or 1)
        row:Show()
        y = y + ROW_STEP
    end
    -- This character's sections (everyone's, and its own only)
    local headingIndex = 0
    for _, section in ipairs(self.Profile.sections) do
        if self:SectionHere(section) then
            headingIndex = headingIndex + 1
            local heading = UI:SectionRow(headingIndex)
            heading.section = section
            heading:SetPoint("TOPLEFT", 0, -y)
            heading.label:SetText(self:SectionOnly(section) and (section .. "  |cff9e9e9e· Only " .. self:CharacterLabel(self.CharacterKey) .. "|r") or section)
            heading:Show()
            y = y + SECTION_STEP
            for _, card in ipairs(mine) do
                if card.section == section then place(card, false) end
            end
        end
    end
    local add = UI:AddSectionRow()
    add:SetPoint("TOPLEFT", 0, -y)
    add:Show()
    y = y + 30
    -- The rest, dimmed, folded by class or by character (a fold opens on a click)
    for i, fold in ipairs(folds) do
        local row = UI:FoldRow(i)
        local open = UI.FoldOpen(fold.key)
        row.key = fold.key
        row:SetPoint("TOPLEFT", 0, -y)
        row.label:SetText(fold.label .. " · " .. #fold.cards)
        row.sign:SetTexture(open and OPEN_SIGN or SHUT_SIGN)
        row:Show()
        y = y + SECTION_STEP
        if open then
            for _, card in ipairs(fold.cards) do place(card, true) end
        end
    end
    local listWidth = fitScroll(UI.actionScroll, y)
    for _, row in ipairs(UI.actionRows) do row:SetWidth(listWidth) end
    for _, heading in ipairs(UI.sectionRows) do heading:SetWidth(listWidth) end
    for _, row in ipairs(UI.foldRows) do row:SetWidth(listWidth) end
    add:SetWidth(listWidth)
    local card = self.selected
    local hasActions = #self.Profile.cards > 0
    UI.empty:SetShown(card == nil)
    UI.emptyTitle:SetText(hasActions and "Choose an action" or "Build your first action")
    UI.emptyBody:SetText(hasActions and "Select an action on the left to edit its sounds.\nYou can also drag in another spell, ability, or usable item."
        or "Drag a spell, ability, or usable item into the slot on the left.\nThen add sounds to its Cast, Casting, or Channeling moments.")
    for _, key in ipairs(EDITOR_PARTS) do
        UI[key]:SetShown(card ~= nil)
    end
    if not card then return end
    UI.title:SetText(card.name)
    UI.cardEnable:SetText(card.enabled and "Action: on" or "Action: off")
    local rankCount = 0
    for _ in pairs(card.ranks) do rankCount = rankCount + 1 end
    UI.metadata:SetText(card.kind == "item" and "Usable item · Sounds follow its activation spell"
        or ("Spell · " .. rankCount .. (rankCount == 1 and " rank available" or " ranks available")))
    local detected = self:GetMode(card, self.selectedRank)
    UI.mode:SetText((card.mode == "auto" and "Auto: " or "Type: ") .. (MODE_LABELS[detected] or "Instant"))
    UI.section:SetText("Section: " .. card.section)
    UI.perRank:SetShown(card.kind == "spell")
    UI.perRank:SetText(card.perRank and "Customize ranks: on" or "Customize ranks: off")
    UI.rank:SetShown(card.kind == "spell" and card.perRank)
    local rank = self.selectedRank and card.ranks[self.selectedRank]
    UI.rank:SetText(rank and ((rank.label ~= "" and rank.label or "Spell") .. " · " .. self.selectedRank) or "Shared sounds (all ranks)")
    UI.resetRank:SetShown(card.perRank and self.selectedRank ~= nil)
    UI.resetRank:SetEnabled(self.selectedRank ~= nil and card.overrides[self.selectedRank] ~= nil)
    UI.inheritance:SetText(self.selectedRank and (card.overrides[self.selectedRank] and "This rank has its own sounds." or "Inheriting shared sounds. Editing creates an override.")
        or (card.kind == "spell" and "Shared across ranks. Enable rank customization to make exceptions." or "Plays when the item's activation spell is cast."))
    for _, row in ipairs(UI.layerRows) do row:Hide() end
    for _, header in pairs(UI.momentHeaders) do header:Hide() end
    local config = self:GetConfig(card, self.selectedRank)
    y, rowIndex = 0, 0
    for _, moment in ipairs(self.Moments) do
        if moment == "cast" or moment == detected then
            local header = UI:MomentCard(moment)
            header:SetPoint("TOPLEFT", 0, -y)
            header:SetHeight(CARD_TOP + CARD_BOTTOM + #config[moment] * LAYER_STEP)
            header.play:SetEnabled(#config[moment] > 0)
            header:Show()
            local rowY = y + CARD_TOP
            for layerIndex, layer in ipairs(config[moment]) do
                rowIndex = rowIndex + 1
                local row = UI:LayerRow(rowIndex)
                local on = layer.enabled ~= false
                row.card, row.rank, row.moment, row.layerIndex = card, self.selectedRank, moment, layerIndex
                row:SetPoint("TOPLEFT", 14, -rowY)
                row.sound:SetText(self:SoundLabel(layer.sound))
                row.sound:SetAlpha(on and 1 or 0.5)
                row.delay:SetText(tostring(layer.delay))
                row.toggle:SetText(on and "On" or "Off")
                row:Show()
                rowY = rowY + LAYER_STEP
            end
            y = rowY + CARD_BOTTOM + CARD_GAP
        end
    end
    local cardWidth = fitScroll(UI.editorScroll, math.max(0, y - CARD_GAP))
    for _, header in pairs(UI.momentHeaders) do header:SetWidth(cardWidth) end
    for _, row in ipairs(UI.layerRows) do row:SetWidth(cardWidth - 28) end
end

-- Library grid: content 28..880; rows 852 wide.
local LIB_W, LIB_H, LIB_RIGHT = 900, 652, 880
local LIB_ROWS, LIB_ROW_STEP = 8, 48
local STATE_COLORS = { Played = { 0.55, 0.82, 0.50 }, ["No playback"] = { 0.90, 0.48, 0.36 } }

function UI:CreateLibrary()
    local f = frame(self.main, LIB_W, LIB_H, "window", "ResonanceForeverLibrary")
    R.Theme:Header(f, HEADER)
    self.library = f
    f:SetPoint("CENTER")
    f:SetFrameLevel(self.main:GetFrameLevel() + 30)
    f:EnableMouse(true)
    self.libraryHeading = dialogHeading(f, "Sound library", "Browse sounds, preview them, and save your favorites.")
    closeButton(self.libraryHeading, function() f:Hide() end)
    self.librarySearch = edit(f, LEFT, TOP, 320)
    self.librarySearch:SetScript("OnTextChanged", function() UI.libraryPage = 0; UI:RefreshLibrary() end)
    placeholder(self.librarySearch, "Search sounds…")
    self.categoryButton = button(f, "All categories", 356, TOP, 224, function(self)
        local entries = { { label = "All categories", value = "all" }, { label = "Added by you", value = "custom" } }
        for _, cat in ipairs(R.SoundCategories) do
            if cat.id ~= "favorites" then entries[#entries + 1] = { label = cat.label, value = cat.id } end
        end
        UI:Menu(self, entries, function(value)
            UI.category, UI.libraryPage = value, 0
            UI.categoryButton:SetText(value == "all" and "All categories" or value == "custom" and "Added by you" or R.SoundCategoryByID[value].label)
            UI:RefreshLibrary()
        end, UI.category or "all")
    end)
    self.favoriteFilter = button(f, "Favorites: off", 588, TOP, 130, function(self)
        UI.favoritesOnly = not UI.favoritesOnly; UI.libraryPage = 0
        self:SetText(UI.favoritesOnly and "Favorites: on" or "Favorites: off")
        UI:RefreshLibrary()
    end)
    tooltip(self.favoriteFilter, "Show only sounds you saved as favorites.")
    self.playableFilter = button(f, "Played only: off", 726, TOP, LIB_RIGHT - 726, function(self)
        UI.playableOnly = not UI.playableOnly; UI.libraryPage = 0
        self:SetText(UI.playableOnly and "Played only: on" or "Played only: off")
        UI:RefreshLibrary()
    end)
    tooltip(self.playableFilter, "Show only sounds that played on this client build.")
    self.soundRows = {}
    for i = 1, LIB_ROWS do
        local row = frame(f, LIB_RIGHT - LEFT, 44, "row")
        row:SetPoint("TOPLEFT", LEFT, TOP - 35 - (i - 1) * LIB_ROW_STEP)
        row.label = text(row, "", 10, -7, 480)
        row.detail = text(row, "", 10, -25, 480, "GameFontDisableSmall")
        singleLine(row.label)
        singleLine(row.detail)
        row:EnableMouse(true)
        tooltip(row, function() return row.sound.label .. "\n" .. (row.sound.detail or "") .. "\n" .. row.sound.key end)
        row.choose = button(row, "Choose", 0, -10, 100, function()
            if UI.onChooseSound then local callback = UI.onChooseSound; f:Hide(); callback(row.sound) end
        end)
        row.choose:ClearAllPoints()
        row.choose:SetPoint("TOPRIGHT", -10, -10)
        row.preview = button(row, "Play", 0, -10, 64, function() R:Preview(row.sound.key); UI:RefreshLibrary() end)
        row.star = button(row, "", 0, -10, 84, function()
            R.DB.favorites[row.sound.key] = not R.DB.favorites[row.sound.key] or nil
            UI:RefreshLibrary()
        end)
        row.star:ClearAllPoints()
        row.star:SetPoint("RIGHT", row.preview, "LEFT", -6, 0)
        tooltip(row.star, "Save or remove this sound from your favorites.")
        row.edit = button(row, "Edit", 0, -10, 64, function()
            UI:EditCustomSound(UI.editingKey ~= row.sound.key and row.sound.key or nil)
        end)
        row.edit:ClearAllPoints()
        row.edit:SetPoint("RIGHT", row.star, "LEFT", -6, 0)
        row.state = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.state:SetWidth(84)
        row.state:SetJustifyH("CENTER")
        singleLine(row.state)
        self.soundRows[i] = row
    end
    self.libraryEmpty = text(f, "No sounds match these filters.\nTry a different search or turn off a filter.", 60, -240, 780, "GameFontHighlight")
    self.libraryEmpty:SetJustifyH("CENTER")
    self.libraryEmpty:SetSpacing(8)
    local pagerY = TOP - 35 - LIB_ROWS * LIB_ROW_STEP - 6
    self.libraryCount = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    self.libraryCount:SetPoint("LEFT", f, "TOPLEFT", LEFT, pagerY - 12.5)
    self.libraryCount:SetTextColor(R.Theme:Color("muted"))
    self.previousPage = button(f, "Previous", LIB_RIGHT - 84 * 3 - 16, pagerY, 84, function() UI.libraryPage = math.max(0, UI.libraryPage - 1); UI:RefreshLibrary() end)
    self.nextPage = button(f, "Next", LIB_RIGHT - 84 * 2 - 8, pagerY, 84, function() UI.libraryPage = UI.libraryPage + 1; UI:RefreshLibrary() end)
    local stop = button(f, "Stop", LIB_RIGHT - 84, pagerY, 84, function() R:StopPreview() end)
    tooltip(stop, "Stop the sound preview.")
    -- Add your own sound.
    R.Theme:Line(f, LEFT, pagerY - 37, LIB_RIGHT - LEFT)
    local fieldY = pagerY - 61
    text(f, "Sound type", LEFT, fieldY + 16, 88, "GameFontDisableSmall")
    text(f, "Sound ID", 124, fieldY + 16, 106, "GameFontDisableSmall")
    text(f, "Name (optional)", 238, fieldY + 16, 470, "GameFontDisableSmall")
    self.customType = button(f, "File ID", LEFT, fieldY, 88, function(self)
        UI.customKind = UI.customKind == "kit" and "file" or "kit"
        self:SetText(UI.customKind == "kit" and "Kit ID" or "File ID")
    end)
    tooltip(self.customType, "Switch between a FileDataID and a SoundKit ID.")
    self.customID = edit(f, 124, fieldY, 106)
    self.customID:SetNumeric(true)
    self.customID:SetMaxLetters(10)
    self.customName = edit(f, 238, fieldY, 482)
    placeholder(self.customID, "123456")
    placeholder(self.customName, "Name your sound")
    tooltip(self.customID, "Add a client FileDataID or SoundKit ID to your library.")
    tooltip(self.customName, "A name for your custom sound.")
    local actionW = (LIB_RIGHT - 728 - 6) / 2
    self.renameSound = button(f, "Rename", 728, fieldY, actionW, function()
        local key = UI.editingKey
        if R:RenameCustomSound(key, UI.customName:GetText()) then R:Status("Renamed.") end
        UI:EditCustomSound(nil)
    end)
    self.removeSound = button(f, "Remove", 728 + actionW + 6, fieldY, actionW, function()
        local label = R:SoundLabel(UI.editingKey)
        if R:RemoveCustomSound(UI.editingKey) then R:Status("Removed " .. label .. ".") end
        UI:EditCustomSound(nil)
    end)
    tooltip(self.removeSound, "Actions using it keep playing it.")
    self.addSound = button(f, "Add to library", 728, fieldY, LIB_RIGHT - 728, function()
        local sound, err = R:AddCustomSound(UI.customKind or "file", UI.customID:GetText(), UI.customName:GetText())
        if not sound then R:Status(err); return end
        UI.category, UI.favoritesOnly, UI.playableOnly, UI.libraryPage = "all", false, false, 0
        UI.categoryButton:SetText("All categories")
        UI.favoriteFilter:SetText("Favorites: off")
        UI.playableFilter:SetText("Played only: off")
        UI.librarySearch:SetText(tostring(sound.id))
        UI.customID:ClearFocus(); UI.customName:ClearFocus()
        UI:RefreshLibrary()
    end)
    R.Theme:Primary(self.addSound)
    self.libraryStatus = text(f, "", LEFT, fieldY - 37, LIB_RIGHT - LEFT, "GameFontHighlightSmall")
    singleLine(self.libraryStatus)
    f:SetScript("OnHide", function()
        R:StopPreview()
        if UI.menu then UI.menu:Hide() end
        if UI.editingKey then UI:EditCustomSound(nil) end
        UI:UpdateModal()
    end)
    self:EditCustomSound(nil)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        UI.libraryPage = math.max(0, UI.libraryPage - delta); UI:RefreshLibrary()
    end)
end

-- The add form doubles as the edit form for a sound added by you.
function UI:EditCustomSound(key)
    R:EnsureLibrary()
    local sound = key and R.SoundByKey[key]
    if sound and not R:IsCustomSound(key) then sound = nil end
    local wasEditing = self.editingKey ~= nil
    self.editingKey = sound and key or nil
    self.customType:SetEnabled(not sound)
    self.customID:SetEnabled(not sound)
    self.addSound:SetShown(not sound)
    self.renameSound:SetShown(sound ~= nil)
    self.removeSound:SetShown(sound ~= nil)
    if sound then
        self.customKind = sound.kind
        self.customType:SetText(sound.kind == "kit" and "Kit ID" or "File ID")
        self.customID:SetText(tostring(sound.id))
        self.customName:SetText(sound.label)
        self.customName:SetFocus()
    elseif wasEditing then
        self.customID:SetText("")
        self.customName:SetText("")
        self.customName:ClearFocus()
    end
    self:RefreshLibrary()
end

-- The filtered list is kept while the search, category and library are the same
-- (paging, previews); the Favorites and Played filters filter every time.
function UI:LibraryResults()
    local query = self.librarySearch:GetText()
    if self.favoritesOnly or self.playableOnly then
        self.libraryCache = nil
        return R:SoundResults(query, self.category, self.favoritesOnly, self.playableOnly)
    end
    R:EnsureLibrary()
    local cache = self.libraryCache
    if not (cache and cache.query == query and cache.category == self.category and cache.stamp == R.libraryStamp) then
        cache = { query = query, category = self.category, stamp = R.libraryStamp, results = R:SoundResults(query, self.category) }
        self.libraryCache = cache
    end
    return cache.results
end

function UI:RefreshLibrary()
    if not self.library then return end
    local results = self:LibraryResults()
    local pages = math.max(1, math.ceil(#results / LIB_ROWS))
    local choosing = self.onChooseSound ~= nil
    self.libraryPage = math.min(self.libraryPage or 0, pages - 1)
    self.libraryEmpty:SetShown(#results == 0)
    self.previousPage:SetEnabled(self.libraryPage > 0)
    self.nextPage:SetEnabled(self.libraryPage < pages - 1)
    for i, row in ipairs(self.soundRows) do
        local sound = results[self.libraryPage * LIB_ROWS + i]
        row:SetShown(sound ~= nil)
        if sound then
            row.sound = sound
            row.label:SetText(sound.label)
            row.detail:SetText(sound.detail or sound.category or "")
            local check = R.DB.soundChecks[sound.key]
            local state = check and check.build == R.build and (check.played and "Played" or "No playback") or "Untried"
            row.state:SetText(state)
            if STATE_COLORS[state] then row.state:SetTextColor(unpack(STATE_COLORS[state]))
            else row.state:SetTextColor(R.Theme:Color("muted")) end
            row.star:SetText(R.DB.favorites[sound.key] and "Saved" or "Favorite")
            local own = sound.category == "custom" and R:IsCustomSound(sound.key)
            row.edit:SetShown(own)
            row.edit:SetText(self.editingKey == sound.key and "Cancel" or "Edit")
            row.state:ClearAllPoints()
            row.state:SetPoint("RIGHT", own and row.edit or row.star, "LEFT", -10, 0)
            row.choose:SetEnabled(choosing)
            row.choose:SetShown(choosing)
            -- Browse mode drops Choose; the other controls close up to the edge.
            row.preview:ClearAllPoints()
            if choosing then row.preview:SetPoint("RIGHT", row.choose, "LEFT", -6, 0)
            else row.preview:SetPoint("TOPRIGHT", -10, -10) end
            local width = LIB_RIGHT - LEFT - 10 - 64 - 6 - 84 - 10 - 84 - 10 - (choosing and 106 or 0) - (own and 70 or 0) - 10
            row.label:SetWidth(width)
            row.detail:SetWidth(width)
        end
    end
    self.libraryCount:SetText(#results .. " sounds · page " .. (self.libraryPage + 1) .. "/" .. pages)
end

function UI:OpenLibrary(callback)
    if self.sets then self.sets:Hide() end
    if self.settings then self.settings:Hide() end
    if not self.library then self:CreateLibrary() end
    self.onChooseSound = callback
    self.library:Show()
    self:UpdateModal()
    self.libraryHeading.subtitle:SetText(callback and "Preview a sound, then choose it for this layer."
        or "Browse and preview sounds. Use + Sound on an action to assign one.")
    self.libraryStatus:SetText("Untried sounds have not been previewed on this client build.")
    self:RefreshLibrary()
end

-- Sound sets: what this character uses, every set with the characters on it,
-- and the safety copies. (GamepadCompanion's Profiles page, one kind.)
--
--  Left (28..328)                  Right (344..920)
--  This character                  Sets                       ‹ 1/2 ›  Import
--    Alberich  Paladin               Alberich   In use here
--    Sound set [Alberich]            Used by Alberich, Mime · 6 actions
--    Shared with Mime  Make my own   Mime copy             Use here Duplicate Rename Share Delete
--    New characters [Alberich]       Unused · 4 actions
--  Safety copies
--    Mime · deleted · 3 h  Restore as copy
--
-- A row selected shows its actions in the row: Use here, Duplicate, Rename,
-- Share, and Delete only when no character uses it (nor new characters).
-- Rename, Share and Import open a sheet over the list. Pad: rows and buttons
-- are in the ring; A on a row opens its actions, B closes them (or the sheet).
local SETS_W, SETS_H = 940, 600
local SETS_LW, SETS_RX = 300, 344
local SETS_RW = SETS_W - 20 - SETS_RX     -- 576: ends on 920
local SETS_BOTTOM = SETS_H - 48           -- content ends at -552
local SET_ROWS, SET_ROW_STEP, SET_ROW_H = 8, 50, 46
local KEPT_ROWS, KEPT_STEP = 4, 44
local WARN = "|cffff7a5c"
local SET_ACTIONS = {
    { key = "use", label = "Use here", w = 80 },
    { key = "duplicate", label = "Duplicate", w = 84 },
    { key = "rename", label = "Rename", w = 72 },
    { key = "share", label = "Share", w = 62 },
    { key = "delete", label = WARN .. "Delete|r", w = 64 },
}
local KEPT_WHY = { deleted = "deleted" }

local function classHex(class)
    local c = class and type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class]
    if type(c) ~= "table" then return nil end
    if type(c.colorStr) == "string" then return c.colorStr end
    if type(c.r) ~= "number" then return nil end
    return string.format("ff%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end
local function classColored(name, class)
    local hex = classHex(class)
    return hex and ("|c" .. hex .. name .. "|r") or name
end
function UI.ClassName(class)
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE or nil
    if names and type(names[class]) == "string" then return names[class] end
    if type(class) ~= "string" then return "" end
    return class:sub(1, 1) .. class:sub(2):lower()
end

-- "Used by Alberich, Mime" (three names, then +n), else "New characters" or "Unused"
function UI.UsedBy(name)
    local users = R:SetUsers(name)
    if #users == 0 then return R.DB.shared == name and "New characters" or "Unused" end
    local parts = {}
    for i = 1, math.min(3, #users) do parts[i] = classColored(users[i].name, users[i].class) end
    local s = "Used by " .. table.concat(parts, ", ")
    if #users > 3 then s = s .. " +" .. (#users - 3) end
    return s
end

-- The badge: "Shared with Mime" (two names at most), "Shared · 3"; nil: its own
function UI.SharedBadge()
    local others = R:SharedWith()
    if #others == 0 then return nil end
    if #others > 2 then return "Shared · " .. #others end
    return "Shared with " .. table.concat(others, ", ")
end

-- What a set's row offers: Use here unless in use here; Delete only when unused
function UI.SetActionsFor(name)
    local here = R:CurrentSet() == name
    return { use = not here, duplicate = true, rename = true, share = true, delete = not R:SetInUse(name) }
end

local function ago(at)
    local s = math.max(0, (type(time) == "function" and time() or (os and os.time and os.time()) or 0) - (tonumber(at) or 0))
    if s < 60 then return "now" end
    if s < 3600 then return math.floor(s / 60) .. " min" end
    if s < 86400 then return math.floor(s / 3600) .. " h" end
    return math.floor(s / 86400) .. " d"
end

local function setsSay(text, warn)
    if UI.setStatus then UI.setStatus:SetText(warn and (WARN .. text .. "|r") or (text or "")) end
end

-- The page that shows a name, the name selected
local function showSet(name)
    for i, n in ipairs(R:SetNames()) do
        if n == name then UI.setsPage = math.floor((i - 1) / SET_ROWS) + 1 end
    end
end

---------------------------------------------------------------------------
-- The actions (the window's buttons, and the tests' way in)
---------------------------------------------------------------------------
function UI:UseSet(name)
    local ok, err = R:UseSet(name)
    setsSay(ok and ("Using " .. name) or err, not ok)
    self:RefreshSets()
    return ok
end

function UI:MakeOwnSet()
    local made, err = R:MakeOwnSet()
    if made then self.setsSelected = nil; showSet(made) end
    setsSay(made and ("Made: " .. made) or err, not made)
    self:RefreshSets()
    return made
end

function UI:DuplicateSet(name)
    local made, err = R:DuplicateSet(name)
    if made then self.setsSelected = made; showSet(made) end
    setsSay(made and ("Made: " .. made) or err, not made)
    self:RefreshSets()
    return made
end

function UI:RenameSet(old, new)
    local ok, err = R:RenameSet(old, new)
    if ok then
        local name = R.SetNameOf(new)
        if self.setsSelected == old then self.setsSelected = name end
        showSet(name)
        setsSay("Renamed")
        self:RefreshSets()
        R:RefreshUI()
    else setsSay(err, true) end
    return ok
end

function UI:DeleteSet(name)
    local ok, err = R:DeleteSet(name)
    if ok and self.setsSelected == name then self.setsSelected = nil end
    setsSay(ok and "Deleted · safety copy kept" or err, not ok)
    self:RefreshSets()
    return ok
end

function UI:RestoreSet(index)
    local made, err = R:RestoreKept(index)
    if made then self.setsSelected = made; showSet(made) end
    setsSay(made and ("Made: " .. made) or err, not made)
    self:RefreshSets()
    return made
end

function UI:ImportSet(text)
    local made, err = R:ImportSet(text)
    if made then self.setsSelected = made; showSet(made) end
    setsSay(made and ("Added: " .. made) or err, not made)
    self:RefreshSets()
    return made
end

function UI:SetShared(name)
    local ok, err = R:SetShared(name)
    setsSay(ok and ("New characters: " .. name) or err, not ok)
    self:RefreshSets()
    return ok
end

-- The pad's ring on a control (Pad.lua sets setsPadFocus)
local function setsFocus(control)
    if control and UI.setsPadFocus then UI.setsPadFocus(control) end
end

function UI:SelectSet(name)
    self.setsLastRow = name
    if self.setsSelected == name then self.setsSelected = nil else self.setsSelected = name end
    self:RefreshSets()
    if self.setsSelected == name then
        for _, row in ipairs(self.setRows) do
            if row.name == name then
                for _, a in ipairs(SET_ACTIONS) do
                    local b = row.actions[a.key]
                    if b:IsShown() then setsFocus(b); return end
                end
            end
        end
    end
end

-- B: the sheet closes, else the open actions; true when something closed
function UI:SetsBack()
    if self.setSheet and self.setSheet:IsShown() then
        self:CloseSetSheet()
        return true
    end
    if not self.setsSelected then return false end
    local name = self.setsSelected
    self.setsSelected = nil
    self:RefreshSets()
    for _, row in ipairs(self.setRows) do if row.name == name and row:IsShown() then setsFocus(row) end end
    return true
end

---------------------------------------------------------------------------
-- The sheet over the list: Rename (a name), Share (text to copy), Import (paste)
---------------------------------------------------------------------------
function UI:OpenSetSheet(kind, name)
    local sheet = self.setSheet
    sheet.kind, sheet.name = kind, name
    self.setListCard:Hide()
    sheet:Show()
    local rename = kind == "rename"
    sheet.title:SetText(kind == "rename" and ("Rename " .. name) or kind == "share" and ("Share " .. name) or "Import")
    sheet.nameField:SetShown(rename)
    sheet.box:SetShown(not rename)
    sheet.confirm:SetShown(kind ~= "share")
    sheet.confirm:SetText(rename and "Rename" or "Add")
    sheet.cancel:SetText(kind == "share" and "Done" or "Cancel")
    if rename then
        sheet.nameField:SetText(name)
        sheet.nameField:SetFocus()
        sheet.nameField:HighlightText()
    elseif kind == "share" then
        sheet.text:SetText(R:ExportSet(name) or "")
        sheet.text:SetFocus()
        sheet.text:HighlightText()
    else
        sheet.text:SetText("")
        sheet.text:SetFocus()
    end
    setsFocus(kind == "share" and sheet.cancel or sheet.confirm)
end

function UI:CloseSetSheet()
    local sheet = self.setSheet
    if not sheet then return end
    sheet.nameField:ClearFocus()
    sheet.text:ClearFocus()
    sheet:Hide()
    self.setListCard:Show()
    self:RefreshSets()
    for _, row in ipairs(self.setRows) do
        if row.name == sheet.name and row:IsShown() then setsFocus(row.actions.use:IsShown() and row.actions.use or row) end
    end
end

function UI:ConfirmSetSheet()
    local sheet = self.setSheet
    if sheet.kind == "rename" then
        if self:RenameSet(sheet.name, sheet.nameField:GetText()) then sheet.name = R.SetNameOf(sheet.nameField:GetText()); self:CloseSetSheet() end
    elseif sheet.kind == "import" then
        local made = self:ImportSet(sheet.text:GetText())
        if made then sheet.name = made; self:CloseSetSheet() end
    else
        self:CloseSetSheet()
    end
end

---------------------------------------------------------------------------
-- Building (once, on first open)
---------------------------------------------------------------------------
-- A button that opens a picker, its name left aligned
local function plate(parent, x, y, width, callback)
    local b = button(parent, "", x, y, width, callback)
    b:GetFontString():SetJustifyH("LEFT")
    return b
end

local function setNameEntries()
    local entries = {}
    for _, name in ipairs(R:SetNames()) do entries[#entries + 1] = { label = name, value = name } end
    return entries
end

function UI:BuildSetsMine(f)
    local card = frame(f, SETS_LW, 220)
    card:SetPoint("TOPLEFT", LEFT, TOP)
    local inner = SETS_LW - 28
    text(card, "This character", 14, -14, inner, "GameFontNormal")
    self.setWho = text(card, "", 14, -38, inner)
    singleLine(self.setWho)
    text(card, "Sound set", 14, -66, inner, "GameFontDisableSmall")
    self.setPicker = plate(card, 14, -82, inner, function(b)
        UI:Menu(b, setNameEntries(), function(name)
            if name ~= R:CurrentSet() then UI:UseSet(name) end
        end, R:CurrentSet())
    end)
    tooltip(self.setPicker, "Sound set")
    self.setBadge = text(card, "", 14, -120, inner - 112 - GAP, "GameFontNormalSmall")
    singleLine(self.setBadge)
    self.makeOwn = button(card, "Make my own", SETS_LW - 14 - 112, -114, 112, function() UI:MakeOwnSet() end)
    tooltip(self.makeOwn, "A copy for this character")
    R.Theme:Line(card, 14, -150, inner)
    text(card, "New characters", 14, -164, inner, "GameFontDisableSmall")
    self.sharedPicker = plate(card, 14, -180, inner, function(b)
        UI:Menu(b, setNameEntries(), function(name) UI:SetShared(name) end, R.DB.shared)
    end)
    tooltip(self.sharedPicker, "New characters start with")
end

function UI:BuildSetsKept(f)
    local top = TOP - 220 - 12
    local card = frame(f, SETS_LW, SETS_BOTTOM + top)
    card:SetPoint("TOPLEFT", LEFT, top)
    text(card, "Safety copies", 14, -14, 150, "GameFontNormal")
    self.keptNext = button(card, ">", SETS_LW - 14 - 26, -9, 26, function() UI.keptPage = UI.keptPage + 1; UI:RefreshSets() end)
    self.keptPageText = text(card, "", SETS_LW - 14 - 26 - 44, -15, 44, "GameFontDisableSmall")
    self.keptPageText:SetJustifyH("CENTER")
    self.keptPrev = button(card, "<", SETS_LW - 14 - 26 - 44 - 26, -9, 26, function() UI.keptPage = UI.keptPage - 1; UI:RefreshSets() end)
    self.keptRows = {}
    for i = 1, KEPT_ROWS do
        local row = CreateFrame("Frame", nil, card)
        row:SetPoint("TOPLEFT", 14, -40 - (i - 1) * KEPT_STEP)
        row:SetSize(SETS_LW - 28, KEPT_STEP - 4)
        row:EnableMouse(true)
        row.name = text(row, "", 0, -4, SETS_LW - 28 - 124 - GAP)
        singleLine(row.name)
        row.detail = text(row, "", 0, -22, SETS_LW - 28 - 124 - GAP, "GameFontDisableSmall")
        singleLine(row.detail)
        row.restore = button(row, "Restore as copy", SETS_LW - 28 - 124, -7, 124, function()
            if row.index then UI:RestoreSet(row.index) end
        end)
        tooltip(row.restore, "A new set; none replaced")
        tooltip(row, function() return row.fullName or "" end)
        self.keptRows[i] = row
    end
    self.keptEmpty = text(card, "None yet", 14, -44, SETS_LW - 28, "GameFontDisableSmall")
end

function UI:SetRow(card, index)
    local row = CreateFrame("Button", nil, card)
    row:SetSize(SETS_RW - 24, SET_ROW_H)
    row:SetPoint("TOPLEFT", 12, -52 - (index - 1) * SET_ROW_STEP)
    row:SetHighlightTexture(WHITE)
    row:GetHighlightTexture():SetVertexColor(0.25, 0.5, 0.6, 0.18)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetColorTexture(0.12, 0.21, 0.27, 0.9)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(32, 32)
    row.icon:SetPoint("LEFT", 7, 0)
    R.Theme:Action(row)
    row.title = text(row, "", 48, -7, SETS_RW - 24 - 56)
    singleLine(row.title)
    row.detail = text(row, "", 48, -25, SETS_RW - 24 - 56, "GameFontDisableSmall")
    singleLine(row.detail)
    row.actions = {}
    for _, a in ipairs(SET_ACTIONS) do
        local b
        b = button(row, a.label, 0, -10.5, a.w, function()
            local name = row.name
            if not name then return end
            if a.key == "use" then UI:UseSet(name)
            elseif a.key == "duplicate" then UI:DuplicateSet(name)
            elseif a.key == "rename" then UI:OpenSetSheet("rename", name)
            elseif a.key == "share" then UI:OpenSetSheet("share", name)
            elseif a.key == "delete" then
                UI:Menu(b, { { label = WARN .. "Delete " .. name .. "|r", value = true }, { label = "Cancel", value = false } },
                    function(yes) if yes then UI:DeleteSet(name) end end)
            end
        end)
        b:SetFrameLevel(row:GetFrameLevel() + 2)
        b:Hide()
        row.actions[a.key] = b
    end
    R.Theme:Primary(row.actions.use)
    tooltip(row.actions.delete, "A safety copy is kept")
    tooltip(row.actions.share, "Text to paste")
    tooltip(row, function() return row.name or "" end)
    row:SetScript("OnClick", function() if row.name then UI:SelectSet(row.name) end end)
    return row
end

function UI:BuildSetsList(f)
    local card = frame(f, SETS_RW, SETS_BOTTOM + TOP)
    card:SetPoint("TOPLEFT", SETS_RX, TOP)
    self.setListCard = card
    text(card, "Sets", 14, -14, 120, "GameFontNormal")
    self.importSet = button(card, "Import", SETS_RW - 14 - 90, -9, 90, function() UI:OpenSetSheet("import") end)
    tooltip(self.importSet, "Paste a shared set")
    self.setsNext = button(card, ">", SETS_RW - 14 - 90 - GAP - 26, -9, 26, function()
        UI.setsPage, UI.setsSelected = UI.setsPage + 1, nil; UI:RefreshSets()
    end)
    self.setsPageText = text(card, "", SETS_RW - 14 - 90 - GAP - 26 - 44, -15, 44, "GameFontDisableSmall")
    self.setsPageText:SetJustifyH("CENTER")
    self.setsPrev = button(card, "<", SETS_RW - 14 - 90 - GAP - 26 - 44 - 26, -9, 26, function()
        UI.setsPage, UI.setsSelected = UI.setsPage - 1, nil; UI:RefreshSets()
    end)
    R.Theme:Line(card, 12, -44, SETS_RW - 24)
    self.setRows = {}
    for i = 1, SET_ROWS do self.setRows[i] = self:SetRow(card, i) end

    -- The sheet: over the list while it's open
    local sheet = frame(f, SETS_RW, SETS_BOTTOM + TOP)
    sheet:SetPoint("TOPLEFT", SETS_RX, TOP)
    sheet:SetFrameLevel(card:GetFrameLevel() + 6)
    sheet:EnableMouse(true)
    sheet:Hide()
    self.setSheet = sheet
    sheet.title = text(sheet, "", 14, -14, SETS_RW - 28, "GameFontNormal")
    singleLine(sheet.title)
    sheet.nameField = edit(sheet, 14, -48, SETS_RW - 28)
    sheet.nameField:SetMaxLetters(48)
    sheet.nameField:SetScript("OnEnterPressed", function() UI:ConfirmSetSheet() end)
    local boxH = SETS_BOTTOM + TOP - 48 - 14 - 25 - 14
    local box = frame(sheet, SETS_RW - 28, boxH)
    box:SetPoint("TOPLEFT", 14, -48)
    sheet.box = box
    local s = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    s:SetPoint("TOPLEFT", 8, -8); s:SetSize(SETS_RW - 28 - 16 - GUTTER, boxH - 16)
    local e = CreateFrame("EditBox", nil, s)
    e:SetWidth(SETS_RW - 28 - 16 - GUTTER - 6); e:SetHeight(boxH - 16); e:SetMultiLine(true); e:SetAutoFocus(false)
    e:SetFontObject(ChatFontNormal); e:SetMaxLetters(300020)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    s:SetScrollChild(e)
    R.Theme:Scroll(s, 14)
    sheet.text = e
    local bottom = -(SETS_BOTTOM + TOP) + 14 + 25
    sheet.cancel = button(sheet, "Cancel", SETS_RW - 14 - 100, bottom, 100, function() UI:CloseSetSheet() end)
    sheet.confirm = button(sheet, "Add", SETS_RW - 14 - 100 - GAP - 110, bottom, 110, function() UI:ConfirmSetSheet() end)
    R.Theme:Primary(sheet.confirm)
end

function UI:OpenSets()
    if self.library then self.library:Hide() end
    if self.settings then self.settings:Hide() end
    if not self.sets then
        local f = frame(self.main, SETS_W, SETS_H, "window", "ResonanceForeverSets")
        R.Theme:Header(f, HEADER)
        self.sets = f
        f:SetPoint("CENTER")
        f:SetFrameLevel(self.main:GetFrameLevel() + 30)
        f:EnableMouse(true)
        local heading = dialogHeading(f, "Sound sets", "")
        closeButton(heading, function() f:Hide() end)
        self.setsPage, self.keptPage = 1, 1
        self:BuildSetsMine(f)
        self:BuildSetsKept(f)
        self:BuildSetsList(f)
        self.setStatus = text(f, "", LEFT, -(SETS_H - 30) + 7, SETS_W - 20 - LEFT, "GameFontHighlightSmall")
        singleLine(self.setStatus)
        f:SetScript("OnHide", function()
            if UI.menu then UI.menu:Hide() end
            if UI.setSheet and UI.setSheet:IsShown() then UI.setSheet:Hide(); UI.setListCard:Show() end
            UI.setsSelected = nil
            UI:UpdateModal()
        end)
    end
    self.setsSelected, self.setsLastRow = nil, nil
    showSet(R:CurrentSet())
    self.sets:Show()
    setsSay("")
    self:RefreshSets()
    self:UpdateModal()
end

---------------------------------------------------------------------------
-- Refresh: every part reads again
---------------------------------------------------------------------------
function UI:RefreshSets()
    if not self.sets then return end
    local current = R:CurrentSet()
    -- This character
    local p = R.Profile
    self.setWho:SetText(classColored(R:CharacterLabel(R.CharacterKey or ""), p.class) .. "   |cff9e9e9e" .. UI.ClassName(p.class) .. "|r")
    self.setPicker:SetText(current or "")
    local badge = UI.SharedBadge()
    self.setBadge:SetText(badge or "")
    self.setBadge:SetShown(badge ~= nil)
    self.makeOwn:SetShown(badge ~= nil)
    self.sharedPicker:SetText(R.DB.shared or "")
    -- The list
    local names = R:SetNames()
    if self.setsSelected and not R.DB.sets[self.setsSelected] then self.setsSelected = nil end
    local pages = math.max(1, math.ceil(#names / SET_ROWS))
    self.setsPage = math.max(1, math.min(pages, self.setsPage or 1))
    local paged = pages > 1
    self.setsPrev:SetShown(paged); self.setsNext:SetShown(paged); self.setsPageText:SetShown(paged)
    if paged then
        self.setsPageText:SetText(self.setsPage .. "/" .. pages)
        self.setsPrev:SetEnabled(self.setsPage > 1)
        self.setsNext:SetEnabled(self.setsPage < pages)
    end
    local first = (self.setsPage - 1) * SET_ROWS
    for i, row in ipairs(self.setRows) do
        local name = names[first + i]
        row.name = name
        row:SetShown(name ~= nil)
        if name then
            local set = R.DB.sets[name]
            local here = name == current
            local selected = self.setsSelected == name
            local count = #set.cards
            row.icon:SetTexture(set.cards[1] and set.cards[1].icon or 134400)
            row.title:SetText(name .. (here and "   |cffffd100In use here|r" or ""))
            row.detail:SetText(UI.UsedBy(name) .. "  ·  " .. count .. (count == 1 and " action" or " actions"))
            row.bg:SetShown(selected)
            if row.accent then row.accent:SetShown(selected) end
            R.Theme:Select(row, selected)
            -- its actions, right to left
            local has = UI.SetActionsFor(name)
            local x = SETS_RW - 24 - 8
            for j = #SET_ACTIONS, 1, -1 do
                local a = SET_ACTIONS[j]
                local b = row.actions[a.key]
                local show = selected and has[a.key] == true
                b:SetShown(show)
                if show then
                    x = x - a.w
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", x, -10.5)
                    x = x - 6
                end
            end
            local width = (selected and x or (SETS_RW - 24 - 8)) - 48
            row.title:SetWidth(width)
            row.detail:SetWidth(width)
        end
    end
    -- Safety copies
    local kept = R.DB.kept
    local keptPages = math.max(1, math.ceil(#kept / KEPT_ROWS))
    self.keptPage = math.max(1, math.min(keptPages, self.keptPage or 1))
    local keptPaged = keptPages > 1
    self.keptPrev:SetShown(keptPaged); self.keptNext:SetShown(keptPaged); self.keptPageText:SetShown(keptPaged)
    if keptPaged then
        self.keptPageText:SetText(self.keptPage .. "/" .. keptPages)
        self.keptPrev:SetEnabled(self.keptPage > 1)
        self.keptNext:SetEnabled(self.keptPage < keptPages)
    end
    self.keptEmpty:SetShown(#kept == 0)
    local firstKept = (self.keptPage - 1) * KEPT_ROWS
    for i, row in ipairs(self.keptRows) do
        local index = firstKept + i
        local e = kept[index]
        row.index = e and index or nil
        row:SetShown(e ~= nil)
        if e then
            row.fullName = e.name
            row.name:SetText(e.name)
            row.detail:SetText((KEPT_WHY[e.why] or e.why or "") .. "  ·  " .. ago(e.at))
        end
    end
end

-- Settings dialog: the toggle key, the minimap icon and party sounds.
local SETTINGS_W, SETTINGS_H = 420, 290
function UI:OpenSettings()
    if self.library then self.library:Hide() end
    if self.sets then self.sets:Hide() end
    if not self.settings then
        local f = frame(self.main, SETTINGS_W, SETTINGS_H, "window", "ResonanceForeverSettings")
        R.Theme:Header(f, HEADER)
        self.settings = f
        f:SetPoint("CENTER")
        f:SetFrameLevel(self.main:GetFrameLevel() + 30)
        f:EnableMouse(true)
        local heading = dialogHeading(f, "Settings", "")
        closeButton(heading, function() f:Hide() end)
        local controlX, controlW = 200, SETTINGS_W - 20 - 200
        text(f, "Open Resonance", LEFT, TOP - 6, controlX - LEFT - GAP)
        self.keycap = R:Keycap(button(f, "", controlX, TOP, controlW))
        text(f, "Minimap icon", LEFT, TOP - 39, controlX - LEFT - GAP)
        self.minimapToggle = button(f, "", controlX, TOP - 33, controlW, function()
            R:SetMinimapShown(not R:MinimapShown())
        end)
        self.minimapRefresh = function()
            if UI.minimapToggle then UI.minimapToggle:SetText(R:MinimapShown() and "On" or "Off") end
        end
        R:OnMinimapChanged(self.minimapRefresh)
        if R.DB.party then
            text(f, "Hear my party", LEFT, TOP - 72, controlX - LEFT - GAP)
            self.partyHear = button(f, "", controlX, TOP - 66, controlW, function()
                R:SetPartyHear(not R.DB.party.hear); UI:RefreshParty()
            end)
            text(f, "Share my sounds", LEFT, TOP - 105, controlX - LEFT - GAP)
            self.partyShare = button(f, "", controlX, TOP - 99, controlW, function()
                R:SetPartyShare(not R.DB.party.share); UI:RefreshParty()
            end)
            text(f, "Party volume", LEFT, TOP - 138, controlX - LEFT - GAP)
            self.partyChannel = button(f, "", controlX, TOP - 132, controlW, function()
                local list, at = R.PartyChannels, 1
                for i, c in ipairs(list) do if c == R.DB.party.channel then at = i end end
                R:SetPartyChannel(list[at % #list + 1]); UI:RefreshParty()
            end)
        end
        f:SetScript("OnHide", function() UI:UpdateModal() end)
    end
    self.minimapToggle:SetText(R:MinimapShown() and "On" or "Off")
    self:RefreshParty()
    self.settings:Show()
    R:RefreshKeys()
    self:UpdateModal()
end

function UI:RefreshParty()
    local party = R.DB.party
    if not (party and self.partyHear) then return end
    self.partyHear:SetText(party.hear and "On" or "Off")
    self.partyShare:SetText(party.share and "On" or "Off")
    self.partyChannel:SetText(R.PartyChannelLabels[party.channel] or party.channel)
end

function R:ToggleUI()
    if not UI.main then UI:CreateMain() end
    if UI.main:IsShown() and UI.opened then UI.main:Hide(); return end
    UI.opened = true
    if not self.selected and #self.Profile.cards > 0 then
        self.selected, self.selectedRank = self.Profile.cards[1], nil
    end
    UI.main:Show()
    self:RefreshUI()
end
