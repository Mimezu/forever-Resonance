-- Mocked frame integration: catches construction, callbacks and pooled-row regressions.
local root, R, frames = "Interface/AddOns/Resonance/", {}, {}
local Methods = {}
local function make(kind, parent)
    local f = setmetatable({ kind = kind, parent = parent, scripts = {}, shown = true, value = "", points = {} }, { __index = Methods })
    frames[#frames + 1] = f
    return f
end
function Methods:SetScript(name, fn) self.scripts[name] = fn end
function Methods:GetScript(name) return self.scripts[name] end
function Methods:HookScript(name, fn)
    local previous = self.scripts[name]
    self.scripts[name] = function(...)
        if previous then previous(...) end
        fn(...)
    end
end
function Methods:GetFontString()
    self.fontString = self.fontString or make("FontString", self)
    return self.fontString
end
function Methods:SetSize(w, h) self.width, self.height = w, h end
function Methods:SetWidth(w) self.width = w end
function Methods:SetHeight(h) self.height = h end
function Methods:GetWidth() return self.width or 100 end
function Methods:GetHeight() return self.height or 25 end
function Methods:SetPoint(...) self.points = { ... } end
function Methods:GetPoint() return unpack(self.points) end
function Methods:SetText(value)
    self.value = value or ""
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
end
function Methods:GetText() return self.value end
function Methods:SetEnabled(enabled) self.enabled = enabled end
function Methods:Show() self.shown = true end
function Methods:Hide()
    local was = self.shown; self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Methods:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function Methods:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Methods:CreateFontString() return make("FontString", self) end
function Methods:CreateTexture() return make("Texture", self) end
function Methods:GetHighlightTexture() return self.highlight end
function Methods:SetHighlightTexture() self.highlight = self:CreateTexture() end
function Methods:SetFrameLevel(level) self.level = level end
function Methods:GetFrameLevel() return self.level or 1 end
function Methods:SetScrollChild(child) self.child = child end
function Methods:GetVerticalScroll() return self.offset or 0 end
function Methods:SetVerticalScroll(offset) self.offset = offset end
function Methods:GetVerticalScrollRange() return math.max(0, (self.child and self.child:GetHeight() or 0) - self:GetHeight()) end
for _, method in ipairs({ "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetJustifyH", "SetAllPoints",
    "SetColorTexture", "SetVertexColor", "SetAutoFocus", "SetMaxLetters", "SetTexture", "SetNumeric", "ClearFocus",
    "SetFocus", "HighlightText", "SetFrameStrata", "EnableMouse", "EnableMouseWheel", "SetClampedToScreen", "ClearAllPoints",
    "SetMovable", "SetScale", "RegisterForDrag", "StartMoving", "StopMovingOrSizing", "SetMultiLine", "SetFontObject",
    "RegisterEvent", "RegisterUnitEvent", "UnregisterEvent", "SetTextColor", "SetHorizTile", "SetAtlas",
    "SetWordWrap", "SetMaxLines", "SetSpacing", "EnableKeyboard",
    "SetDesaturated", "SetRotation", "SetTexCoord", "SetVertTile", "SetVertexColor", "SetJustifyV" }) do
    Methods[method] = function() end
end
function Methods:SetPropagateKeyboardInput(value) self.propagate = value end
function Methods:EnableKeyboard(enabled) self.keyboard = enabled end
function Methods:RegisterForClicks(...) self.clicks = { ... } end
function Methods:SetChecked(checked) self.checked = checked and true or false end
function Methods:GetChecked() return self.checked end
function Methods:SetAlpha(alpha) self.alpha = alpha end
function Methods:GetParent() return self.parent end
function Methods:IsEnabled() return self.enabled ~= false end
function Methods:GetSize() return self:GetWidth(), self:GetHeight() end
function Methods:GetAlpha() return self.alpha or 1 end
function Methods:IsObjectType(kind) return self.kind == kind or (kind == "Button" and self.kind == "CheckButton") end
-- MinimalScrollBar (styles B and C).
function Methods:RegisterCallback(event, fn, owner) self.callbacks = self.callbacks or {}; self.callbacks[event] = fn end
function Methods:SetVisibleExtentPercentage(value) self.extent = value end
function Methods:SetPanExtentPercentage(value) self.pan = value end
function Methods:SetScrollPercentage(value) self.percentage = value end
CreateFrame = function(kind, _, parent, template)
    local f = make(kind, parent)
    f.template = template
    if template == "UIPanelScrollFrameTemplate" then
        f.ScrollBar = make("Slider", f)
        f.ScrollBar.ScrollUpButton = make("Button", f.ScrollBar)
        f.ScrollBar.ScrollDownButton = make("Button", f.ScrollBar)
    end
    return f
end
UIParent = make("Frame"); UIParent:SetSize(1920, 1080)
BackdropTemplateMixin = {}
ChatFontNormal = {}
SlashCmdList = {}
-- Timers never fire on their own; the test runs After callbacks when it wants to.
local pendingTimers = {}
C_Timer = {
    After = function(_, fn) pendingTimers[#pendingTimers + 1] = fn end,
    NewTimer = function(_, fn)
        local timer = { fn = fn }
        function timer:Cancel() self.cancelled = true end
        return timer
    end,
}
GetTime = function() return 0 end
InCombatLockdown = function() return false end
UnitFullName = function() return "UITester", "Realm" end
GetRealmName = function() return "Realm" end
UnitClass = function() return "Mage", "MAGE" end
GetBuildInfo = function() return "1.60.1", "69913" end
GetCursorInfo = function() end
PlaySoundFile = function() return true, 1 end
PlaySound = PlaySoundFile
StopSound = function() end
-- Key bindings, minimap and the game's Settings.
local bindings, savedBindings, registeredCategory = {}, 0, nil
GetBindingKey = function(action)
    local keys = {}
    for key, bound in pairs(bindings) do if bound == action then keys[#keys + 1] = key end end
    table.sort(keys)
    return unpack(keys)
end
GetBindingAction = function(key) return bindings[key] or "" end
GetBindingText = function(key) return key end
SetBinding = function(key, action) bindings[key] = action; return true end
SaveBindings = function() savedBindings = savedBindings + 1 end
GetCurrentBindingSet = function() return 1 end
IsAltKeyDown = function() return false end
IsShiftKeyDown = function() return false end
local ctrlDown = false
IsControlKeyDown = function() return ctrlDown end
GameTooltip = make("GameTooltip")
function GameTooltip:SetOwner() end
GetCursorPosition = function() return 0, 100 end
Minimap = make("Frame"); Minimap:SetSize(140, 140)
function Minimap:GetCenter() return 0, 0 end
function Minimap:GetEffectiveScale() return 1 end
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) return { panel = panel, name = name } end,
    RegisterAddOnCategory = function(category) registeredCategory = category end,
}
-- MimezuPad stand-in: records what each window attaches with (Pad.lua's wiring).
function Methods:Click(...) if self.scripts.OnClick then self.scripts.OnClick(self, ...) end end
function Methods:IsVisible() return self:IsShown() end
local pads = {}
MimezuPad = {
    Within = function(f, root) while f do if f == root then return true end; f = f.parent end; return false end,
    Attach = function(window, opts)
        local pad = { window = window, opts = opts, refreshed = 0, awake = true }
        function pad:Rescope(control) self.rescoped = control or true; self.focus = control end
        function pad:Refresh() self.refreshed = self.refreshed + 1 end
        function pad:HasPad() return not InCombatLockdown() end
        pads[#pads + 1] = pad
        return pad
    end,
}
local function padOf(window) for _, p in ipairs(pads) do if p.window == window then return p end end end
for _, file in ipairs({ "Model", "API", "BossVoices", "Catalog", "Library", "Audio", "Sharing", "CleanSkin", "Theme", "UI", "Options", "Pad", "Party", "Core" }) do
    assert(loadfile(root .. file .. ".lua"))("Resonance", R)
end
R.EventFrame.scripts.OnEvent(nil, "ADDON_LOADED", "Resonance")
assert(#R.Profile.cards == 0)
SlashCmdList.RESONANCEFOREVER("")
assert(R.UI.main:IsShown() and R.UI.empty:IsShown())
for _, name in ipairs(UISpecialFrames or {}) do
    assert(name ~= "ResonanceForeverEditor", "panel changes must not close the editor")
end
R.UI.main.scripts.OnKeyDown(R.UI.main, "P")
assert(R.UI.main:IsShown(), "spellbook key must leave editor open")
R.UI.main.scripts.OnKeyDown(R.UI.main, "ESCAPE")
assert(not R.UI.main:IsShown(), "local Escape closes editor")
assert(R.UI.main.propagate == false, "the closing Escape itself is consumed")
for _, fn in ipairs(pendingTimers) do fn() end
pendingTimers = {}
assert(R.UI.main.propagate == true, "propagation is restored right after closing, so a reopen in combat cannot swallow keys")
R:ToggleUI()
local card = R:AddAction({ kind = "spell", spellID = 100, name = "Fireball", ranked = true, rank = "Rank 1", mode = "casting", icon = 134400 })
R:AddAction({ kind = "spell", spellID = 101, name = "Fireball", ranked = true, rank = "Rank 2", mode = "casting", icon = 134400 })
R.selected = card; R:RefreshUI()
assert(R.UI.title:GetText() == "Fireball" and R.UI.momentHeaders.casting:IsShown())
local function click(target)
    assert(target and target.scripts.OnClick, "missing clickable control")
    target.scripts.OnClick(target)
end
local function findButton(label, parent)
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.value == label and (not parent or f.parent == parent) then return f end
    end
end
click(findButton("+ Sound", R.UI.momentHeaders.casting))
assert(R.UI.library:IsShown())
click(R.UI.soundRows[1].choose)
assert(#card.config.casting == 1 and not R.UI.library:IsShown())
local original = card.config.casting[1].sound
click(R.UI.perRank)
R.selectedRank = 101; R:RefreshUI()
local row = R.UI.layerRows[1]
row.delay.value = "350"
row.delay.scripts.OnTextChanged(row.delay, true)
assert(card.overrides[101].casting[1].delay == 350 and card.config.casting[1].delay == 0)
click(R.UI.resetRank)
assert(not card.overrides[101] and R:GetConfig(card, 101).casting[1].sound == original)
click(R.UI.layerRows[1].remove)
assert(#card.overrides[101].casting == 0 and #card.config.casting == 1)
R.UI:OpenLibrary()
assert(R.UI.soundRows[1].choose.enabled == false)
assert(not R.UI.soundRows[1].choose:IsShown(), "browse mode hides assignment controls")
assert(R.UI.modalShield:IsShown(), "modal blocks editing behind the picker")
assert(R.UI.libraryHeading:GetFrameLevel() > R.UI.library:GetFrameLevel() + 1, "dialog title above native border")
assert(not R.UI.previousPage.enabled, "first page cannot page backwards")
R.UI.librarySearch:SetText("no-such-sound-test-string")
assert(not R.UI.soundRows[1]:IsShown())
assert(R.UI.libraryEmpty:IsShown() and not R.UI.nextPage.enabled, "empty results explain filters and disable paging")
R.UI.librarySearch:SetText("")
local own = R:AddCustomSound("file", 777001, "Own test")
R.UI.librarySearch:SetText("777001")
assert(R.UI.soundRows[1].edit:IsShown(), "own sounds show Edit")
R.UI:EditCustomSound(own.key)
assert(R.UI.renameSound:IsShown() and not R.UI.addSound:IsShown(), "edit form swaps buttons")
R.UI.customName:SetText("Own renamed")
R.UI.renameSound:GetScript("OnClick")()
assert(R.SoundByKey[own.key].label == "Own renamed" and R.UI.addSound:IsShown(), "rename from the form")
R.UI:EditCustomSound(own.key)
R.UI.removeSound:GetScript("OnClick")()
assert(not R.SoundByKey[own.key] and not R.UI.editingKey, "remove from the form")
R.UI.librarySearch:SetText("")
click(findButton("Play", R.UI.soundRows[1]))
assert(R.UI.soundRows[1].state:GetText() == "Played")
R.UI:OpenSets()
assert(not R.UI.library:IsShown() and R.UI.sets:IsShown())
local function setRow(name)
    for _, row in ipairs(R.UI.setRows) do if row:IsShown() and row.name == name then return row end end
end
-- One set to start: this character on it, nothing shared, no Make my own, no sentences
assert(R.UI.setPicker:GetText() == "Shared" and R.UI.sharedPicker:GetText() == "Shared", "this character's set, and new characters'")
assert(not R.UI.setBadge:IsShown() and not R.UI.makeOwn:IsShown(), "its own: no badge, no Make my own")
assert(R.UI.setStatus:GetText() == "", "no explaining sentences")
assert(setRow("Shared").title:GetText():find("In use here", 1, true) and setRow("Shared").detail:GetText():find("Used by UITester", 1, true))
-- A row selected: its actions; in use here: no Use here, no Delete
click(setRow("Shared"))
local sharedRow = setRow("Shared")
assert(sharedRow.actions.duplicate:IsShown() and sharedRow.actions.share:IsShown(), "actions in the row")
assert(not sharedRow.actions.use:IsShown() and not sharedRow.actions.delete:IsShown(), "in use: Delete hidden")
click(sharedRow.actions.duplicate)
assert(R.DB.sets["Shared copy"] and R.UI.setsSelected == "Shared copy", "Duplicate: a copy, selected")
local copyRow = setRow("Shared copy")
assert(copyRow.actions.use:IsShown() and copyRow.actions.delete:IsShown() and copyRow.detail:GetText():find("Unused", 1, true), "unused: Use here and Delete")
-- Rename, Share, Import: the sheet over the list
click(copyRow.actions.rename)
assert(R.UI.setSheet:IsShown() and not R.UI.setListCard:IsShown() and R.UI.setSheet.nameField:GetText() == "Shared copy", "Rename sheet")
R.UI.setSheet.nameField:SetText("Spare")
click(R.UI.setSheet.confirm)
assert(R.DB.sets.Spare and not R.DB.sets["Shared copy"] and not R.UI.setSheet:IsShown() and R.UI.setsSelected == "Spare", "renamed")
click(setRow("Spare").actions.share)
local shareText = R.UI.setSheet.text:GetText()
assert(shareText:find("RESONANCE-FOREVER-1:", 1, true) == 1 and not R.UI.setSheet.confirm:IsShown(), "Share: text to copy")
click(R.UI.setSheet.cancel)
click(R.UI.importSet)
R.UI.setSheet.text:SetText(shareText)
click(R.UI.setSheet.confirm)
assert(R.DB.sets.Imported and R.UI.setsSelected == "Imported" and not R.UI.setSheet:IsShown(), "Import: a new set")
-- Delete (asked first): a safety copy; Restore as copy makes a new set
local originalMenu = R.UI.Menu
R.UI.Menu = function(self, anchor, entries, selected) selected(entries[1].value) end
click(setRow("Imported").actions.delete)
R.UI.Menu = originalMenu
assert(not R.DB.sets.Imported and R.DB.kept[1].name == "Imported" and R.DB.kept[1].why == "deleted", "deleted, safety copy kept")
assert(R.UI.keptRows[1]:IsShown() and R.UI.keptRows[1].detail:GetText():find("deleted", 1, true) and not R.UI.keptEmpty:IsShown())
click(R.UI.keptRows[1].restore)
assert(R.DB.sets.Imported and #R.DB.sets.Imported.cards == #R.Profile.cards and R.DB.kept[1], "restore as copy: a new set, the copy kept")
click(R.UI.keptRows[1].restore)
assert(R.DB.sets["Imported 2"], "restoring again never replaces")
-- Shared with another character: the badge, Make my own
R.DB.characters["Friend-Realm"] = { class = "WARRIOR", enabled = true, set = "Shared" }
R.UI:RefreshSets()
assert(R.UI.setBadge:IsShown() and R.UI.setBadge:GetText() == "Shared with Friend" and R.UI.makeOwn:IsShown(), "shared badge")
assert(setRow("Shared").detail:GetText():find("Friend", 1, true), "Used by names the friend")
assert(R:FooterLine():find("Shared with Friend", 1, true), "the footer says so too")
local cardsBefore = #R.Profile.cards
click(R.UI.makeOwn)
assert(R:CurrentSet() == "UITester" and #R.Profile.cards == cardsBefore and R.Profile.cards ~= R.DB.sets.Shared.cards, "Make my own: a copy in use here")
assert(not R.UI.makeOwn:IsShown() and R.DB.characters["Friend-Realm"].set == "Shared", "the friend keeps the shared set")
R.DB.characters["Friend-Realm"] = nil
R.UI:RefreshSets()
click(setRow("Shared"))
assert(not setRow("Shared").actions.delete:IsShown(), "the new characters' set is never deleted")
-- Use here through the picker; B closes the actions
R.UI.Menu = function(self, anchor, entries, selected) selected("Shared") end
click(R.UI.setPicker)
R.UI.Menu = originalMenu
assert(R:CurrentSet() == "Shared" and R.Profile.cards[1] == card, "back on the shared set")
R.UI.setsSelected = "Spare"; R.UI:RefreshSets()
assert(R.UI:SetsBack() and R.UI.setsSelected == nil and not R.UI:SetsBack(), "B closes the actions, then nothing")
R.UI.sets:Hide()
assert(not R.UI.modalShield:IsShown(), "closing dialog releases editor")
R.selected = R.Profile.cards[1]; R:RefreshUI()
click(R.UI.delete)
assert(#R.Profile.cards == 0 and R.UI.empty:IsShown())
click(R.UI.undo)
assert(#R.Profile.cards == 1 and R.selected.name == "Fireball")
R:AddSection("Combat")
R.selected.section = "Combat"; R:RefreshUI()
R.UI.search:SetText("no-match")
assert(not R.UI.actionRows[1]:IsShown())
R.UI.search:SetText("")
assert(R.UI.actionRows[1]:IsShown())
SlashCmdList.RESONANCEFOREVER("off")
assert(not R.Profile.enabled)
SlashCmdList.RESONANCEFOREVER("on")
assert(R.Profile.enabled)
local count = #frames
for _ = 1, 50 do R:RefreshUI(); R.UI:RefreshLibrary() end
assert(#frames == count, "refresh must reuse frames")
SlashCmdList.RESONANCEFOREVER("")
assert(not R.UI.main:IsShown())
SlashCmdList.RESONANCEFOREVER("")
assert(R.UI.main:IsShown())
R.selected = nil
R:ToggleUI(); R:ToggleUI()
assert(R.selected == R.Profile.cards[1], "reopening with saved actions selects the first action")

-- Undo: into a section that is gone, the first one; not over a clash; not after a set load
local undoCard = R.Profile.cards[1]
local keepSection = undoCard.section
R:AddSection("Gone soon")
undoCard.section = "Gone soon"; R.selected = undoCard; R:RefreshUI()
click(R.UI.delete)
table.remove(R.Profile.sections)
click(R.UI.undo)
assert(R.Profile.cards[1] == undoCard and undoCard.section == R.Profile.sections[1], "undo into a removed section: the first section")
undoCard.section = keepSection
R.selected = undoCard; R:RefreshUI()
click(R.UI.delete)
local rank2 = R:AddAction({ kind = "spell", spellID = 101, name = "Fireball", ranked = true, rank = "Rank 2", mode = "casting", icon = 134400 })
click(R.UI.undo)
assert(#R.Profile.cards == 1 and R.Profile.cards[1] == rank2 and R.UI.removed == undoCard, "undo over the same spell family: refused")
R:RemoveCard(rank2)
click(R.UI.undo)
assert(#R.Profile.cards == 1 and R.Profile.cards[1] == undoCard, "the clash gone: undo works")
local spare = R:DuplicateSet(R:CurrentSet())
R.selected = undoCard; R:RefreshUI()
click(R.UI.delete)
assert(R.UI.removed == undoCard)
assert(R:UseSet(spare))
R.selected = R.Profile.cards[1]; R:RefreshUI()
assert(R.UI.removed == nil and not R.UI.undo:IsShown() and #R.Profile.cards == 1, "a set switch drops the undo")
local function setError(t)
    local ok, err = pcall(R.ValidateSet, R, t)
    return not ok and (tostring(err):gsub("^.-:%d+: ", "")) or nil
end
local other = R:Snapshot(); other.class = "WARRIOR"
assert(setError(other) == nil, "another class's set is fine")
local bad = R:Snapshot(); bad.cards[1].config.cast[1] = 5
assert(setError(bad) == "Invalid layer", "a broken layer: " .. tostring(setError(bad)))
bad = R:Snapshot(); bad.cards[2] = "card"
assert(setError(bad) == "Invalid action", "a broken action: " .. tostring(setError(bad)))

-- The library list is filtered again only when the search, category or library change
local results, filtered = R.SoundResults, 0
R.SoundResults = function(...) filtered = filtered + 1; return results(...) end
R.UI:OpenLibrary()
R.UI.librarySearch:SetText("")
filtered = 0
for _ = 1, 3 do click(R.UI.nextPage) end
click(R.UI.previousPage)
assert(filtered == 0 and R.UI.libraryPage == 2, "paging reuses the list")
R.UI.librarySearch:SetText("fire")
assert(filtered == 1 and R.UI.libraryPage == 0, "a new search filters")
local fireCount = #R.UI:LibraryResults()
assert(fireCount == #results(R, "fire", "all"), "same results")
R.UI.favoritesOnly = true; R.UI:RefreshLibrary(); R.UI:RefreshLibrary()
assert(filtered == 3, "the Favorites filter filters every time")
R.UI.favoritesOnly = false; R.UI.librarySearch:SetText("")
R:AddCustomSound("file", 777002, "Cache check")
R.UI.librarySearch:SetText("777002")
assert(R.UI.soundRows[1]:IsShown() and R.UI.soundRows[1].sound.label == "Cache check", "a new own sound shows")
R:RemoveCustomSound("file:777002")
R.UI:RefreshLibrary()
assert(not R.UI.soundRows[1]:IsShown(), "a removed own sound goes")
R.UI.librarySearch:SetText("")
R.SoundResults = results
R.UI.library:Hide()

-- Layout: the left column shares one edge; InputBoxTemplate draws 5px left of its frame.
local UIref = R.UI
local searchX = select(2, UIref.search:GetPoint())
assert(searchX - 5 == 28 and searchX + UIref.search:GetWidth() == 276, "search box spans the left column")
assert(not UIref.sectionName, "no bottom section field: + Section is a list row")
assert(select(2, UIref.cardEnable:GetPoint()) + UIref.cardEnable:GetWidth() == 708, "title-row toggle ends on the editor edge")
assert(select(2, UIref.delete:GetPoint()) + UIref.delete:GetWidth() == 708, "row buttons end on the editor edge")
assert(UIref.editorScroll.fullWidth == 688, "cards use the same right edge")

-- Rows use the whole well until the list overflows, then make room for the bar.
R.selected = R.Profile.cards[1]; R:RefreshUI()
assert(UIref.actionRows[1].width == 240, "short list fills the well")
for id = 700, 715 do
    R:AddAction({ kind = "spell", spellID = id, name = "Filler " .. id, ranked = false, mode = "instant", icon = 134400 })
end
R:RefreshUI()
assert(UIref.actionRows[1].width == 218 and UIref.actionScroll.width == 218, "long list reserves the scroll bar lane")
for _ = 700, 715 do R:RemoveCard(R.Profile.cards[#R.Profile.cards]) end
R.selected = R.Profile.cards[1]; R:RefreshUI()
assert(UIref.actionRows[1].width == 240)
assert(UIref.momentHeaders.casting.width == 688, "moment card spans the editor when it fits")
assert(UIref.actionScroll.scrollBarHideable and not UIref.actionScroll.ScrollBar.shown, "A hides an idle scroll bar")

-- Status messages survive refreshes; the profile line returns afterwards.
R:Status("Test message")
R:RefreshUI()
assert(UIref.status:GetText() == "Test message", "refresh keeps the current message")
R:Status(nil)
assert(UIref.status:GetText():find("Sound set: ", 1, true), "the set line returns")
assert(not UIref.undo:IsShown(), "undo appears only after a removal")

-- Menus mark the current value.
UIref:Menu(UIref.section, { { label = "My actions", value = "My actions" }, { label = "Combat", value = "Combat" } },
    function() end, "Combat")
assert(not UIref.menu.rows[1].check.shown and UIref.menu.rows[2].check.shown, "current menu choice is marked")
UIref.menu:Hide()

-- Styles rebuild the windows and keep working.
assert(R.Theme.skin == "A" and UIref.style:GetText() == "Style: A · Classic")
for _, id in ipairs({ "B", "C", "D", "A" }) do
    R.UI:SetSkin(id)
    assert(R.DB.skin == id and R.Theme.skin == id and R.UI.main:IsShown(), "style " .. id .. " applies")
    assert(R.UI.style:GetText():find(id .. " ·", 1, true), "style button names " .. id)
    assert(R.UI.title:GetText() == R.selected.name, "editor refreshed in " .. id)
    if id ~= "A" then
        assert(R.UI.actionScroll.MinimalBar and R.UI.actionScroll.ScrollBar.alpha == 0, "minimal bar in " .. id)
    end
    R.UI:OpenLibrary()
    assert(R.UI.library:IsShown() and R.UI.soundRows[1]:IsShown(), "library in " .. id)
    R.UI:OpenSets()
    assert(R.UI.sets:IsShown() and not R.UI.library:IsShown(), "sets in " .. id)
    R.UI.sets:Hide()
    local built = #frames
    for _ = 1, 10 do R:RefreshUI(); R.UI:RefreshLibrary() end
    assert(#frames == built, "style " .. id .. " refresh reuses frames")
end
-- A style change lets the old Settings keycap and minimap toggle go
R.UI:OpenSettings()
local oldKeycap = R.UI.keycap
R.UI.settings:Hide()
R.UI:SetSkin("B")
R.UI:OpenSettings()
oldKeycap.value = "old"
R:RefreshKeys()
assert(oldKeycap:GetText() == "old" and R.UI.keycap ~= oldKeycap, "the old keycap is no longer refreshed")
R.UI.settings:Hide()
R.UI:SetSkin("A")
SlashCmdList.RESONANCEFOREVER("style c")
assert(R.DB.skin == "C" and R.UI.main:IsShown())
SlashCmdList.RESONANCEFOREVER("style z")
assert(R.DB.skin == "C", "unknown style is ignored")
SlashCmdList.RESONANCEFOREVER("style a")
assert(R.DB.skin == "A")
SlashCmdList.RESONANCEFOREVER("style d")
assert(R.DB.skin == "D" and R.UI.style:GetText() == "Style: D · Clean Forever", "/res style d")
SlashCmdList.RESONANCEFOREVER("style a")
assert(R.DB.skin == "A")
-- Toggle key, minimap button and Settings page.
bindings["CTRL-R"] = "REPLY"
_G.BINDING_NAME_REPLY = "Reply"
R.UI:OpenSettings()
assert(R.UI.settings:IsShown() and R.UI.modalShield:IsShown(), "settings dialog is modal")
assert(R.UI.keycap:GetText() == "Not set")
click(R.UI.keycap)
assert(R.UI.keycap:GetText() == "Press a key…", "keycap listens")
R.UI.keycap.scripts.OnKeyDown(R.UI.keycap, "LCTRL")
assert(R.UI.keycap:GetText() == "Press a key…", "a modifier alone keeps listening")
ctrlDown = true
R.UI.keycap.scripts.OnKeyDown(R.UI.keycap, "R")
ctrlDown = false
assert(bindings["CTRL-R"] == R.TOGGLE_BINDING and savedBindings == 1, "key bound and saved")
assert(R.UI.keycap:GetText() == "CTRL-R" and not R.UI.keycap.scripts.OnKeyDown, "listening ends")
click(R.UI.keycap)
R.UI.keycap.scripts.OnKeyDown(R.UI.keycap, "ESCAPE")
assert(bindings["CTRL-R"] == R.TOGGLE_BINDING and R.UI.keycap:GetText() == "CTRL-R", "Escape cancels")
click(R.UI.keycap)
R.UI.keycap.scripts.OnKeyDown(R.UI.keycap, "F7")
assert(bindings.F7 == R.TOGGLE_BINDING and bindings["CTRL-R"] == nil, "new key replaces the old one")
R.UI.keycap.scripts.OnClick(R.UI.keycap, "RightButton")
assert(GetBindingKey(R.TOGGLE_BINDING) == nil and R.UI.keycap:GetText() == "Not set", "right-click clears")
InCombatLockdown = function() return true end
assert(not R:BindToggleKey("F8") and bindings.F8 == nil, "no key changes in combat")
InCombatLockdown = function() return false end
assert(R.minimapButton and R.minimapButton:IsShown() and R:MinimapShown(), "minimap icon shown by default")
assert(R.UI.minimapToggle:GetText() == "On")
click(R.UI.minimapToggle)
assert(R.DB.minimap.hide and not R.minimapButton.shown and R.UI.minimapToggle:GetText() == "Off", "minimap icon hides and saves")
assert(registeredCategory and registeredCategory.name == "Resonance", "Settings page registered")
local panelCheck
for _, f in ipairs(frames) do if f.kind == "CheckButton" then panelCheck = f end end
assert(panelCheck.checked == false, "Settings checkbox follows the setting")
panelCheck.checked = true; panelCheck.scripts.OnClick(panelCheck)
assert(not R.DB.minimap.hide and R.minimapButton.shown and R.UI.minimapToggle:GetText() == "On", "Settings checkbox shows the icon")
R.minimapButton.scripts.OnDragStart(R.minimapButton)
R.minimapButton.scripts.OnUpdate(R.minimapButton)
assert(math.abs(R.DB.minimap.angle - 90) < 0.001, "dragging saves the angle")
R.minimapButton.scripts.OnDragStop(R.minimapButton)
R.UI.main:Hide()
R.minimapButton.scripts.OnClick(R.minimapButton)
assert(R.UI.main:IsShown(), "minimap icon opens the window")
R.UI.main:Hide()
local openButton
for _, f in ipairs(frames) do if f.kind == "Button" and f.value == "Open" and f.parent == registeredCategory.panel then openButton = f end end
click(openButton)
for _, fn in ipairs(pendingTimers) do fn() end
pendingTimers = {}
assert(R.UI.main:IsShown(), "Settings Open opens the window")
SlashCmdList.RESONANCEFOREVER("settings")
assert(R.UI.main:IsShown() and R.UI.settings:IsShown(), "/res settings")
R.UI:OpenSets()
assert(not R.UI.settings:IsShown(), "one dialog at a time")
R.UI.sets:Hide()
-- The pad: every window attached, rows marked, L2 / R2 and the menu
R:OpenUI()
local mainPad = padOf(R.UI.main)
assert(mainPad and mainPad.opts.footer[1] == R.UI.main, "the editor has the pad, its legend in the footer")
assert(mainPad.opts.words().PAD3 == "Play" and mainPad.opts.words().PADTRIGGERS == "Actions", "Play and Actions")
local fire = R.Profile.cards[1]
R:AddAction({ kind = "spell", spellID = 200, name = "Blink", ranked = false, mode = "instant", icon = 1 })
R.selected = fire; R:RefreshUI()
local cardsShown = R.Pad.VisibleCards(R.Profile, "")
assert(#cardsShown >= 2 and mainPad.opts.hasGroups(nil), "two actions: L2 / R2 step them")
local before = R.selected
mainPad.opts.groups(1, nil)
assert(R.selected == (R.Pad.StepCard(cardsShown, before, 1) or before), "R2: the next action")
assert(mainPad.opts.first() and mainPad.opts.first().card == R.selected, "the focus starts on the selected action")
while mainPad.opts.groups(1, nil) do end
assert(R.selected == cardsShown[#cardsShown], "R2 stops on the last action")
for _, heading in ipairs(R.UI.sectionRows) do assert(heading.padSkip, "section headings are out of the ring") end
local actionRow = R.UI.actionRows[1]
local wasOn = actionRow.card.enabled
actionRow.padSwitch()
assert(actionRow.card.enabled ~= wasOn, "R3: the action on / off"); actionRow.padSwitch()
R.selected = fire; R:RefreshUI()
local layer = R.UI.layerRows[1]
assert(layer and layer:IsShown(), "a layer row to check")
do
    assert(layer.preview.padSkip and layer.toggle.padSkip and layer.delayPad.padEngage, "layer row: Play, On out of the ring; Delay engaged")
    local cfg = R:GetConfig(layer.card, layer.rank)[layer.moment][layer.layerIndex]
    local d = cfg.delay
    layer.delayPad.padNudge(1)
    assert(cfg.delay == math.min(30000, d + 10) and layer.delay:GetText() == tostring(cfg.delay), "Delay +10 ms")
    layer.delayPad.padNudge(-1)
    assert(cfg.delay == d, "Delay -10 ms")
    local on = cfg.enabled ~= false
    layer.padSwitch()
    assert((R:GetConfig(layer.card, layer.rank)[layer.moment][layer.layerIndex].enabled ~= false) ~= on, "R3: the layer on / off")
    layer.padSwitch()
end
-- The menu: opens on the current choice, L2 / R2 page it, closed: back to its opener
mainPad.focus = R.UI.mode
R.UI.mode:Click()
assert(R.UI.menu:IsShown() and mainPad.opts.popup() == R.UI.menu, "the menu is the popup")
assert(mainPad.rescoped and mainPad.focus and mainPad.focus.parent == R.UI.menu, "the menu takes the focus, on its current choice")
assert(mainPad.opts.words().PADTRIGGERS == "Pages", "Pages in a menu")
assert(mainPad.opts.hasGroups(R.UI.menu) == false, "a short menu has no pages")
R.UI.menu:Hide()
assert(mainPad.focus == R.UI.mode, "closed: the focus back on Mode")
-- In a fight the wrappers do only the UI's own work
InCombatLockdown = function() return true end
mainPad.rescoped, mainPad.refreshed = nil, 0
R.UI.mode:Click(); R:RefreshUI()
assert(R.UI.menu:IsShown() and not mainPad.rescoped and mainPad.refreshed == 0, "in combat: no pad calls")
R.UI.menu:Hide()
InCombatLockdown = function() return false end
-- Tooltips: the focused control's own, or its row's
local tipped
GameTooltip.Show = function() tipped = true end
R.UI.main.padTip(R.UI.enable, true)
assert(tipped, "padTip shows the control's tooltip"); tipped = nil
R.UI.main.padTip(layer.delayPad, true)
assert(tipped, "Delay shows the edit box's tooltip"); tipped = nil
R.UI:OpenLibrary()
local libPad = padOf(R.UI.library)
R.UI.library.padTip(R.UI.soundRows[1].preview, true)
assert(tipped, "a sound row's Play shows the row's tooltip"); tipped = nil
-- The library is the editor's child: its menu belongs to the library
libPad.focus = R.UI.categoryButton
R.UI.categoryButton:Click()
assert(libPad.focus and libPad.focus.parent == R.UI.menu and mainPad.focus == R.UI.mode, "the innermost window takes the menu")
R.UI.menu:Hide()
assert(libPad.focus == R.UI.categoryButton, "closed: back on the category button")
assert(libPad and libPad.opts.words().PADTRIGGERS == "Pages", "the library has the pad")
assert(R.UI.soundRows[1].padX and R.UI.soundRows[1].padSwitch, "sound rows: Play, Favorite")
local key = R.UI.soundRows[1].sound.key
local fav = R.DB.favorites[key]
R.UI.soundRows[1].padSwitch()
assert(R.DB.favorites[key] ~= fav, "R3: favorite"); R.UI.soundRows[1].padSwitch()
R.UI.libraryPage = 0; R.UI:RefreshLibrary()
assert(libPad.opts.hasGroups(nil), "many sounds: pages")
libPad.opts.groups(1, nil)
assert(R.UI.libraryPage == 1, "R2: the next page")
libPad.opts.groups(-1, nil)
assert(R.UI.libraryPage == 0, "L2: back")
assert(libPad.opts.groups(-1, nil) == false and R.UI.libraryPage == 0, "the first page: nothing stepped (the focus stays)")
R.UI.library:Hide()
R.UI:OpenSets()
local setsPad = padOf(R.UI.sets)
assert(setsPad, "Sound sets has the pad")
assert(setsPad.opts.first() and setsPad.opts.first().name == R:CurrentSet(), "the ring starts on this character's set")
setsPad.opts.first():Click()
assert(setsPad.focus and setsPad.focus.parent and setsPad.focus.parent.name == R:CurrentSet(), "A on a row: the ring on its first action")
assert(setsPad.opts.back() == true and R.UI.setsSelected == nil, "B closes the actions")
assert(setsPad.opts.back() == false, "then B closes the window")
R.UI.sets:Hide()
R.UI:OpenSettings()
local setPad = padOf(R.UI.settings)
assert(setPad and setPad.opts.busy() == false, "Settings has the pad")
click(R.UI.keycap)
assert(setPad.opts.busy() == true, "a capturing keycap passes every press on")
R.UI.keycap.scripts.OnKeyDown(R.UI.keycap, "ESCAPE")
R.UI.keycap.padY()
assert(GetBindingKey(R.TOGGLE_BINDING) == nil, "Y clears the key")
-- Party sounds: hear (opt-in), share, and the volume slider they follow
assert(R.UI.partyHear:GetText() == "Off" and R.UI.partyShare:GetText() == "On" and R.UI.partyChannel:GetText() == "Effects", "party rows show the defaults")
click(R.UI.partyHear)
assert(R.DB.party.hear == true and R.UI.partyHear:GetText() == "On", "Hear my party turns on")
click(R.UI.partyShare)
assert(R.DB.party.share == false and R.UI.partyShare:GetText() == "Off", "Share my sounds turns off")
click(R.UI.partyChannel)
assert(R.DB.party.channel == "Ambience" and R.UI.partyChannel:GetText() == "Ambience", "Party volume steps to Ambience")
for _ = 1, 4 do click(R.UI.partyChannel) end
assert(R.DB.party.channel == "SFX", "and wraps around")
R.UI.settings:Hide()
-- Other classes' actions: dimmed, in a fold per class at the bottom (folded by default)
R:AddAction({ kind = "spell", spellID = 777, name = "Charge", ranked = false, mode = "instant", icon = 1 })
local charge = R.BySpell[777]
assert(charge.class == "MAGE", "a new action remembers its class")
charge.class = "WARRIOR"
local knownCalls = 0
IsPlayerSpell = function(id) knownCalls = knownCalls + 1; return id ~= 777 end
R:ForgetUsable(); R:RefreshUI()
local fold = R.UI.foldRows[1]
local function rowOf(card)
    for _, row in ipairs(R.UI.actionRows) do if row:IsShown() and row.card == card then return row end end
end
assert(fold and fold:IsShown() and fold.label:GetText() == "Warrior · 1", "the fold names its class and count")
assert(not fold.padSkip and not R.UI.FoldOpen("class:WARRIOR"), "the fold is in the ring, folded by default")
assert(not rowOf(charge), "a folded action has no row")
assert(rowOf(R.Profile.cards[1]) and rowOf(R.Profile.cards[1]):GetAlpha() == 1, "usable actions stay bright on top")
for _, card in ipairs(R.Pad.VisibleCards(R.Profile, "", function(c) return R:CardUsable(c) end, false)) do
    assert(card ~= charge, "folded: L2 / R2 skip it")
end
while mainPad.opts.groups(1, nil) do end
assert(R.selected ~= charge, "R2 never lands on a folded action")
local calls = knownCalls
R:RefreshUI()
assert(knownCalls == calls, "usable is cached between refreshes")
fold:Click()
assert(R.DB.folds["class:WARRIOR"] == true, "the fold state is account-wide, per fold")
local chargeRow = rowOf(charge)
assert(chargeRow and chargeRow:GetAlpha() < 1, "open: the action shows, dimmed")
local _, _, foldY = fold:GetPoint()
local _, _, rowY = chargeRow:GetPoint()
assert(rowY < foldY, "under the fold")
local _, _, addY = R.UI.addSection:GetPoint()
assert(addY > foldY, "+ Section ends this character's sections, above the folds")
click(chargeRow)
assert(R.selected == charge and R.UI.title:GetText() == "Charge", "a dimmed action still opens")
while mainPad.opts.groups(1, nil) do end
assert(R.selected == charge, "open: R2 reaches it")
IsPlayerSpell = function() return true end
R.EventFrame.scripts.OnEvent(nil, "SPELLS_CHANGED")
for _, fn in ipairs(pendingTimers) do fn() end
pendingTimers = {}
assert(not fold:IsShown() and rowOf(charge):GetAlpha() == 1, "learned: back on top")
IsPlayerSpell = function() error("no spellbook") end
R:ForgetUsable(); R:RefreshUI()
assert(not fold:IsShown(), "an erroring API counts as usable")
IsPlayerSpell = nil
fold:Click()
R.selected = nil
R:RemoveCard(charge)

-- Sections: + Section asks for a name inline; a heading takes dropped actions;
-- its "..." renames, moves, makes it one character's, deletes (actions kept)
local function headingOf(section)
    for _, h in ipairs(R.UI.sectionRows) do if h:IsShown() and h.section == section then return h end end
end
local sectionCount = #R.Profile.sections
click(R.UI.addSection)
assert(R.UI.sectionField:IsShown() and R.UI.sectionEditing.kind == "add", "+ Section: a name field in the list")
R.UI.sectionField:SetText("Paladin")
R.UI.sectionField.scripts.OnEnterPressed(R.UI.sectionField)
assert(#R.Profile.sections == sectionCount + 1 and R.Profile.sections[#R.Profile.sections] == "Paladin" and not R.UI.sectionField:IsShown(), "added")
local paladin = headingOf("Paladin")
assert(paladin and paladin.more:IsShown(), "its heading, with ...")
local moving = R.Profile.cards[1]
local homeSection = moving.section
R.UI.dragging = moving
paladin.scripts.OnMouseUp(paladin)
assert(moving.section == "Paladin" and R.UI.dragging == nil, "an action dropped on the heading moves there")
local menuEntries, menuPick
R.UI.Menu = function(self, anchor, entries, selected) menuEntries = entries; menuPick = selected end
local function pick(value) R.UI:SectionMenu(paladin.more, "Paladin"); menuPick(value) end
R.UI:SectionMenu(paladin.more, "Paladin")
local labels = {}
for _, e in ipairs(menuEntries) do labels[#labels + 1] = e.label end
local joined = table.concat(labels, "|")
assert(joined:find("Rename", 1, true) and joined:find("Move up", 1, true) and joined:find("Only UITester", 1, true) and joined:find("Delete", 1, true), "the menu: " .. joined)
assert(not joined:find("Move down", 1, true), "the last: no Move down")
R.UI:SectionMenu(headingOf(R.Profile.sections[1]).more, R.Profile.sections[1])
assert(#menuEntries == 1 and menuEntries[1].value == "rename", "the first section: Rename only")
pick("up")
assert(R.Profile.sections[#R.Profile.sections - 1] == "Paladin", "Move up")
pick("down")
assert(R.Profile.sections[#R.Profile.sections] == "Paladin", "Move down")
pick("rename")
assert(R.UI.sectionField:IsShown() and R.UI.sectionField:GetText() == "Paladin", "Rename: the name field over the heading")
R.UI.sectionField:SetText("Holy")
R.UI.sectionField.scripts.OnEnterPressed(R.UI.sectionField)
assert(moving.section == "Holy" and headingOf("Holy"), "renamed: its actions follow")
paladin = headingOf("Holy")
local function pickHoly(value) R.UI:SectionMenu(paladin.more, "Holy"); menuPick(value) end
pickHoly("only")
assert(R:SectionOnly("Holy") == "UITester-Realm" and headingOf("Holy").label:GetText():find("Only UITester", 1, true), "Only this character")
-- Another character on the same set: the section folds away under UITester and stays silent
local plays = 0
local realPlay = PlaySoundFile
PlaySoundFile = function(...) plays = plays + 1; return realPlay(...) end
local solo = R:AddAction({ kind = "spell", spellID = 901, name = "Holy Light", ranked = false, mode = "instant", icon = 1 })
solo.config.cast[1] = { sound = "file:5", delay = 0, enabled = true }
solo.section = "Holy"
R.Profile.enabled = true
R:OnSpellEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "here-1", 901)
assert(plays > 0, "it plays for its character")
local me = R.CharacterKey
R.DB.characters["Friend-Realm"] = { class = "WARRIOR", enabled = true, set = R:CurrentSet() }
R:Initialize(R.DB, "Friend-Realm", "WARRIOR"); R:RefreshUI()
assert(not headingOf("Holy"), "the other character has no such heading")
local friendFold
for _, f in ipairs(R.UI.foldRows) do if f:IsShown() and f.key == "char:" .. me then friendFold = f end end
assert(friendFold and friendFold.label:GetText() == "UITester · 2", "it folds under its character")
plays = 0
R:OnSpellEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "there-1", 901)
assert(plays == 0, "silent for the others")
assert(not (R:PartySetupText() or ""):find("901", 1, true), "and not shared with the party")
R:Initialize(R.DB, me, "MAGE"); R:RefreshUI()
R.DB.characters["Friend-Realm"] = nil
PlaySoundFile = realPlay
pickHoly("everyone")
assert(R:SectionOnly("Holy") == nil, "Everyone")
pickHoly("delete")
assert(not headingOf("Holy") and moving.section == R.Profile.sections[1] and #R.Profile.sections == sectionCount, "Delete: actions back in the first section, none lost")
R.UI.Menu = originalMenu
moving.section = homeSection
R.selected = nil
R:RemoveCard(solo)
-- The pad: headings stay out of the ring (their ... is in it); + Section is in it
assert(R.UI.sectionRows[1].padSkip and not R.UI.sectionRows[1].more.padSkip and not R.UI.addSection.padSkip, "pad: ... and + Section in the ring")
print("PASS: editor construction, rank edits, library, sets, removal/undo, filters, lifecycle, pooled refresh, layout, styles, toggle key, minimap, Settings page, party rows, folds by class and character, sections")
print("Library entries: " .. #R.Library)
