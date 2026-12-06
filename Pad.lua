local _, R = ...
-- The pad in Resonance's windows (docs/PAD.md): MimezuPad does the ring, the
-- legend and the presses; this file only marks rows and gives each window its
-- L2 / R2, words and footer. Nothing here changes what the mouse does.
local Pad = {}
R.Pad = Pad
local UI = R.UI

---------------------------------------------------------------------------
-- Pure steps (tests/Pad.lua)
---------------------------------------------------------------------------
Pad.DELAY_STEP, Pad.DELAY_MAX, Pad.MENU_ROWS = 10, 30000, 9

function Pad.StepDelay(value, dir)
    return math.max(0, math.min(Pad.DELAY_MAX, (tonumber(value) or 0) + dir * Pad.DELAY_STEP))
end

-- The action list's order on screen: sections in order, the search applied,
-- then the folds' actions, those open (as R:RefreshUI lists them).
-- usable(card) nil: every card is this character's. open: true (all), a
-- function(foldKey), or nil (none). foldOf(card): R.Folds' grouping.
function Pad.VisibleCards(profile, query, usable, open, foldOf)
    local mine, others = R.SplitCards(profile, query, usable)
    if open then
        for _, fold in ipairs(R.Folds(others, foldOf)) do
            if open == true or (type(open) == "function" and open(fold.key)) then
                for _, card in ipairs(fold.cards) do mine[#mine + 1] = card end
            end
        end
    end
    return mine
end

-- Whether more than one card is listed
function Pad.SeveralCards(profile, query, usable, open, foldOf)
    return #Pad.VisibleCards(profile, query, usable, open, foldOf) > 1
end

-- The next card that way, or nil at the ends (none selected: the first / last)
function Pad.StepCard(cards, current, dir)
    if #cards == 0 then return nil end
    for i, card in ipairs(cards) do
        if card == current then return cards[i + dir] end
    end
    return dir > 0 and cards[1] or cards[#cards]
end

-- The menu's first row one page that way; nil when it can't move
function Pad.MenuOffset(offset, dir, count, rows)
    rows = rows or Pad.MENU_ROWS
    local last = math.max(0, count - rows)
    local to = math.max(0, math.min(last, offset + dir * rows))
    if to == offset then return nil end
    return to
end

local lib = _G.MimezuPad
if not (type(lib) == "table" and type(lib.Attach) == "function") then return end

---------------------------------------------------------------------------
-- The menu (UI:Menu): a popup on whichever window opened it
---------------------------------------------------------------------------
local function OpenMenu()
    local m = UI.menu
    return m and m:IsShown() and m or nil
end
-- dir nil: whether it has more than one page
local function MenuRows(dir, popup)
    local m = popup == UI.menu and popup or nil
    if not m then return false end
    if dir == nil then return #m.entries > Pad.MENU_ROWS end
    local to = Pad.MenuOffset(m.offset, dir, #m.entries)
    if not to then return false end
    m.offset = to; m:Refresh()
    return true
end
-- The d-pad past its top / bottom row scrolls it a row, as the wheel does
local function MenuEdge(dir)
    local m = OpenMenu()
    if not m or (dir ~= "up" and dir ~= "down") then return false end
    local to = math.max(0, math.min(math.max(0, #m.entries - Pad.MENU_ROWS), m.offset + (dir == "down" and 1 or -1)))
    if to ~= m.offset then m.offset = to; m:Refresh() end
    return true
end
-- (it opens on the current choice)
local function MenuCurrent()
    local m = OpenMenu()
    if not (m and m.current ~= nil) then return nil end
    for _, row in ipairs(m.rows) do
        local entry = m.entries[m.offset + row.index]
        if entry and entry.value == m.current then return row end
    end
end

local pads = {}
local function Fighting() return InCombatLockdown and InCombatLockdown() end

-- The tooltip the mouse would show: the focused control's own OnEnter, or the
-- nearest frame above it that has one (a sound row's), or its padTipFrame (Delay)
local function TipFrame(control, window)
    local f = rawget(control, "padTipFrame") or control
    while f do
        if f:GetScript("OnEnter") then return f end
        if f == window then return nil end
        f = f:GetParent()
    end
end
local function Tip(window)
    return function(control, shown)
        local f = control and TipFrame(control, window)
        local script = f and f:GetScript(shown and "OnEnter" or "OnLeave")
        if script then script(f) end
    end
end
-- (the legend's top left, level with a status line anchored on the window)
local function Footer(line, dy)
    local _, _, _, x, y = line:GetPoint()
    return { line:GetParent(), "TOPLEFT", x or 0, (y or 0) + dy }
end
-- The legend takes a status line's place while the pad is in use
local function Hides(line) return function(on) line:SetAlpha(on and 0 or 1) end end

-- Every window: the menu is its popup, L2 / R2 page it ("Pages"), it opens
-- on the current choice. groups(dir, popup) / hasGroups(popup): the window's own.
local function Attach(window, opts)
    local groups, hasGroups, first, words = opts.groups, opts.hasGroups, opts.first, opts.words or {}
    opts.popup, opts.edge = OpenMenu, MenuEdge
    opts.groups = function(dir, popup)
        if popup then return MenuRows(dir, popup) end
        if groups then return groups(dir) end
        return false
    end
    opts.hasGroups = function(popup)
        if popup then return MenuRows(nil, popup) and true or false end
        return hasGroups and hasGroups() and true or false
    end
    opts.first = function() return MenuCurrent() or (first and first()) end
    opts.words = function()
        local out = { PAD3 = "Play" }
        for k, v in pairs(words) do out[k] = v end
        if OpenMenu() then out.PADTRIGGERS = "Pages" end
        return out
    end
    window.padTip = Tip(window)
    local pad = lib.Attach(window, opts)
    pads[window] = pad
    return pad
end

-- The pad of the innermost window a control sits in (the dialogs are the
-- editor's children)
local function Depth(f)
    local n = 0
    while f do n = n + 1; f = f:GetParent() end
    return n
end
local function PadOf(control)
    local top = lib.Top and lib.Top()
    for window, pad in pairs(pads) do
        if pad == top and lib.Within(control, window) then return pad end
    end
    local best, depth
    for window, pad in pairs(pads) do
        if window:IsShown() and lib.Within(control, window) and (not depth or Depth(window) > depth) then
            best, depth = pad, Depth(window)
        end
    end
    return best
end

-- The menu takes the focus on its current choice; closed, the focus goes back
-- to the control that opened it
local menuPad, menuOpener
local wrapMenu = UI.Menu
function UI:Menu(anchor, ...)
    if Fighting() then return wrapMenu(self, anchor, ...) end
    local pad = PadOf(anchor)
    local opener = pad and pad.focus
    wrapMenu(self, anchor, ...)
    if not (pad and pad.awake and pad:HasPad()) then menuPad = nil; return end
    menuPad, menuOpener = pad, opener
    if not self.menu.padHooked then
        self.menu.padHooked = true
        self.menu:HookScript("OnHide", function()
            local p, o = menuPad, menuOpener
            menuPad, menuOpener = nil, nil
            if p and p.awake and p:HasPad() and p.window:IsVisible() then p:Rescope(o) end
        end)
    end
    pad:Rescope(MenuCurrent())
end

---------------------------------------------------------------------------
-- The editor
---------------------------------------------------------------------------
local function SelectedRow()
    for _, row in ipairs(UI.actionRows or {}) do
        if row:IsShown() and row.card == R.selected then return row end
    end
end

-- (folded rows are skipped: they're hidden)
local function Usable(card) return R:CardHere(card) and R:CardUsable(card) end
local function FoldOf(card) return R:FoldOf(card) end
local function StepAction(dir)
    if dir == nil then return Pad.SeveralCards(R.Profile, UI.search:GetText(), Usable, UI.FoldOpen, FoldOf) end
    local cards = Pad.VisibleCards(R.Profile, UI.search:GetText(), Usable, UI.FoldOpen, FoldOf)
    local card = Pad.StepCard(cards, R.selected, dir)
    if not card then return false end
    R.selected, R.selectedRank = card, nil
    UI.editorScroll:SetVerticalScroll(0)
    R:RefreshUI()
    return true
end

-- A style change rebuilds the windows: the old ones leave the list
local wrapSkin = UI.SetSkin
function UI:SetSkin(...)
    for _, key in ipairs({ "main", "library", "sets", "settings" }) do
        if self[key] then pads[self[key]] = nil end
    end
    return wrapSkin(self, ...)
end

local wrapMain = UI.CreateMain
function UI:CreateMain()
    wrapMain(self)
    Attach(self.main, {
        groups = StepAction,
        hasGroups = function() return StepAction(nil) end,
        first = SelectedRow,
        words = { PADTRIGGERS = "Actions" },
        footer = Footer(self.status, 9),
        onActive = Hides(self.status),
    })
end

local wrapActionRow = UI.ActionRow
function UI:ActionRow(index)
    local fresh = not (self.actionRows and self.actionRows[index])
    local row = wrapActionRow(self, index)
    if fresh then
        row.padX = function() UI:PlayMoment(row.card, nil, "cast") end
        row.padSwitch = function() UI:ToggleCard(row.card) end
    end
    return row
end

local wrapLayerRow = UI.LayerRow
function UI:LayerRow(index)
    local fresh = not (self.layerRows and self.layerRows[index])
    local row = wrapLayerRow(self, index)
    if fresh then
        -- (X and R3 do Play and On from anywhere on the row)
        row.preview.padSkip, row.toggle.padSkip = true, true
        row.padX = function() row.preview:Click() end
        row.padSwitch = function() row.toggle:Click() end
        -- (Delay: edit boxes are never in the ring, so a plain frame over it,
        -- not mouse-enabled, is the value stop)
        local stop = CreateFrame("Frame", nil, row)
        stop:SetAllPoints(row.delay)
        row.delayPad = stop
        stop.padTipFrame = row.delay
        stop.padEngage = true
        stop.padNudge = function(dir)
            local layer = R:GetConfig(row.card, row.rank, true)[row.moment][row.layerIndex]
            if not layer then return end
            layer.delay = Pad.StepDelay(layer.delay, dir)
            row.delay:SetText(tostring(layer.delay))
            if R.PartyDirty then R:PartyDirty() end
        end
    end
    return row
end

local wrapMomentCard = UI.MomentCard
function UI:MomentCard(moment)
    local fresh = not self.momentHeaders[moment]
    local header = wrapMomentCard(self, moment)
    if fresh then header.padX = function() if header.play:IsEnabled() then header.play:Click() end end end
    return header
end

-- (section headings have no click)
local wrapRefresh = R.RefreshUI
function R:RefreshUI(...)
    wrapRefresh(self, ...)
    if Fighting() then return end
    for _, heading in ipairs(UI.sectionRows or {}) do heading.padSkip = true end
    local pad = UI.main and pads[UI.main]
    if pad and pad:HasPad() then pad:Refresh() end
end

---------------------------------------------------------------------------
-- The sound library: L2 / R2 page it, X plays, R3 favorites
---------------------------------------------------------------------------
local function StepPage(dir)
    if dir == nil then return UI.previousPage:IsEnabled() or UI.nextPage:IsEnabled() end
    local b = dir < 0 and UI.previousPage or UI.nextPage
    if not b:IsEnabled() then return false end
    b:Click()
    return true
end

local wrapLibrary = UI.CreateLibrary
function UI:CreateLibrary()
    wrapLibrary(self)
    for _, row in ipairs(self.soundRows) do
        row.padX = function() row.preview:Click() end
        row.padSwitch = function() row.star:Click() end
    end
    Attach(self.library, {
        groups = StepPage,
        hasGroups = function() return StepPage(nil) end,
        words = { PADTRIGGERS = "Pages" },
        footer = Footer(self.libraryStatus, 3),
        onActive = Hides(self.libraryStatus),
    })
end

-- When the library is open, a refresh may show or hide rows: the legend again
local wrapRefreshLibrary = UI.RefreshLibrary
function UI:RefreshLibrary(...)
    wrapRefreshLibrary(self, ...)
    if Fighting() then return end
    local pad = self.library and pads[self.library]
    if pad and pad:HasPad() then pad:Refresh() end
end

---------------------------------------------------------------------------
-- Sound sets and Settings: made on first open
---------------------------------------------------------------------------
-- Sound sets: A on a row opens its actions (the ring on the first), B closes
-- them, or the sheet over the list; the ring starts on this character's set
local function SetsRow(name)
    for _, row in ipairs(UI.setRows or {}) do
        if row:IsShown() and row.name == name then return row end
    end
end
local wrapSets = UI.OpenSets
function UI:OpenSets()
    wrapSets(self)
    if not pads[self.sets] then
        local window = self.sets
        Attach(window, {
            back = function() return UI:SetsBack() end,
            first = function() return SetsRow(UI.setsSelected) or SetsRow(UI.setsLastRow) or SetsRow(R:CurrentSet()) end,
            footer = Footer(self.setStatus, 3),
            onActive = Hides(self.setStatus),
        })
        UI.setsPadFocus = function(control)
            local pad = pads[window]
            if Fighting() or not (pad and pad.awake and pad:HasPad()) then return end
            pad:Rescope(control)
        end
    end
end

local wrapSettings = UI.OpenSettings
function UI:OpenSettings()
    wrapSettings(self)
    if not pads[self.settings] then
        local keycap = self.keycap
        -- Y: the keycap's right-click (clear the key)
        keycap.padY = function() keycap:GetScript("OnClick")(keycap, "RightButton") end
        Attach(self.settings, {
            busy = function() return R:CapturingKey() end,
            footer = { self.settings, "BOTTOMLEFT", 28, 14 },
        })
    end
end
