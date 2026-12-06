-- Style D, Clean Forever: registered, every role paints, slices pinned to
-- edges, restored under another style.
-- Run from client root: lua5.1 Interface/AddOns/Resonance/tests/CleanSkin.lua
local root = "Interface/AddOns/Resonance/"
local checks = 0
local function check(ok, message)
    checks = checks + 1
    if not ok then error(message, 2) end
end

-- Mock widgets -------------------------------------------------------------
local Widget = {}
Widget.__index = Widget
local all = {}
local function new(kind, parent, template)
    local w = setmetatable({ kind = kind, parent = parent, template = template, scripts = {}, shown = true,
        alpha = 1, enabled = true, points = {}, width = 0, height = 0 }, Widget)
    all[#all + 1] = w
    return w
end
function Widget:IsObjectType(kind) return self.kind == kind end
function Widget:GetParent() return self.parent end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:GetScript(name) return self.scripts[name] end
function Widget:HookScript(name, fn)
    local previous = self.scripts[name]
    self.scripts[name] = function(...)
        if previous then previous(...) end
        fn(...)
    end
end
function Widget:Fire(name, ...) if self.scripts[name] then self.scripts[name](self, ...) end end
function Widget:SetSize(w, h)
    self.sized = true
    self.width, self.height = w, h
    self:Fire("OnSizeChanged", w, h)
end
function Widget:SetWidth(w) self.sized = true; self.width = w; self:Fire("OnSizeChanged") end
function Widget:SetHeight(h) self.sized = true; self.height = h; self:Fire("OnSizeChanged") end
function Widget:GetSize() return self.width, self.height end
function Widget:GetWidth() return self.width end
function Widget:GetHeight() return self.height end
function Widget:ClearAllPoints() self.points = {} end
function Widget:SetPoint(point, relative, relativePoint, x, y)
    if type(relative) ~= "table" then -- SetPoint(point, x, y)
        relative, relativePoint, x, y = self.parent, point, relative, relativePoint
    end
    self.points[#self.points + 1] = { point = point, relative = relative, relativePoint = relativePoint or point,
        x = x or 0, y = y or 0 }
end
function Widget:SetAllPoints() self.points = { "all" } end
function Widget:Show() if not self.shown then self.shown = true; self:Fire("OnShow") end end
function Widget:Hide() if self.shown then self.shown = false; self:Fire("OnHide") end end
function Widget:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Widget:IsShown() return self.shown end
function Widget:SetAlpha(alpha) self.alpha = alpha end
function Widget:GetAlpha() return self.alpha end
function Widget:SetTexture(file) self.file = file end
function Widget:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function Widget:SetVertexColor(r, g, b, a) self.tint = { r, g, b, a or 1 } end
function Widget:SetEnabled(enabled)
    local was = self.enabled
    self.enabled = enabled and true or false
    if was ~= self.enabled then self:Fire(self.enabled and "OnEnable" or "OnDisable") end
end
function Widget:Enable() self:SetEnabled(true) end
function Widget:Disable() self:SetEnabled(false) end
function Widget:IsEnabled() return self.enabled end
function Widget:CreateTexture(_, layer, _, sub)
    local t = new("Texture", self)
    t.layer, t.sub = layer or "ARTWORK", sub or 0
    return t
end
function Widget:CreateFontString() return new("FontString", self) end
function Widget:GetFrameLevel() return self.level or 1 end
function Widget:SetFrameLevel(level) self.level = level end
function Widget:SetNormalFontObject(font) self.normalFont = font end
function Widget:SetHighlightFontObject(font) self.highlightFont = font end
function Widget:SetDisabledFontObject(font) self.disabledFont = font end
function Widget:GetNormalFontObject() return self.normalFont end
function Widget:GetHighlightFontObject() return self.highlightFont end
function Widget:GetDisabledFontObject() return self.disabledFont end
function Widget:GetHighlightTexture() return self.highlightTexture end
function Widget:GetNormalTexture() return self.normalTexture end
function Widget:GetPushedTexture() return self.pushedTexture end
function Widget:GetDisabledTexture() return self.disabledTexture end
for _, name in ipairs({ "SetBackdrop", "SetTexCoord", "SetHorizTile", "SetVertTile", "SetRotation", "SetAtlas",
    "EnableMouse", "RegisterCallback", "SetVisibleExtentPercentage", "SetPanExtentPercentage",
    "SetScrollPercentage", "SetDesaturated" }) do
    Widget[name] = function() end
end
function Widget:GetVerticalScrollRange() return 0 end
function Widget:GetVerticalScroll() return 0 end

local function ButtonTemplate(b)
    for _, key in ipairs({ "Left", "Middle", "Right" }) do b[key] = b:CreateTexture(nil, "BACKGROUND") end
    b.normalTexture = b:CreateTexture(nil, "ARTWORK")
    b.pushedTexture = b:CreateTexture(nil, "ARTWORK")
    b.disabledTexture = b:CreateTexture(nil, "ARTWORK")
    b.highlightTexture = b:CreateTexture(nil, "HIGHLIGHT")
    b.normalFont, b.highlightFont, b.disabledFont = "GameFontNormal", "GameFontHighlight", "GameFontDisable"
end
CreateFrame = function(kind, _, parent, template)
    local f = new(kind, parent, template)
    if template == "UIPanelButtonTemplate" then ButtonTemplate(f) end
    if template == "InputBoxTemplate" then
        for _, key in ipairs({ "Left", "Middle", "Right" }) do f[key] = f:CreateTexture(nil, "BACKGROUND") end
    end
    if template == "UIPanelScrollFrameTemplate" then
        f.ScrollBar = new("Slider", f)
    end
    return f
end
hooksecurefunc = function(t, name, hook)
    local original = t[name]
    t[name] = function(...)
        local a, b, c = original(...)
        hook(...)
        return a, b, c
    end
end
local fonts = {}
CreateFont = function(name)
    local font = { name = name }
    function font:CopyFontObject(base) self.base = base end
    function font:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
    fonts[name] = font
    return font
end
GameFontNormal = {}

local R = {}
for _, file in ipairs({ "CleanSkin", "Theme" }) do
    assert(loadfile(root .. file .. ".lua"))("Resonance", R)
end
local T, Clean = R.Theme, R.CleanSkin

-- Registered and offered by the style picker ---------------------------------
local listed
for _, skin in ipairs(T.Skins) do if skin.id == "D" then listed = skin.label end end
check(listed == "D · Clean Forever" and T:Label("D") == listed, "style D is in the picker list")
check(T:Use("D") == "D" and T.skin == "D", "style D applies")
check(select(1, T:Color("muted")) > 0.7 and select(1, T:Color("cardTitle")) == 1, "D palette: warm muted, cream title")
local toc = assert(io.open(root .. "Resonance.toc")):read("*a")
check(toc:find("CleanSkin.lua%s+Theme.lua"), "TOC loads CleanSkin.lua right before Theme.lua")

-- Every art file exists, with the size the slicer assumes.
local function pngSize(path)
    local file = io.open(path, "rb")
    if not file then return end
    local head = file:read(24)
    file:close()
    local function int(at)
        local a, b, c, d = head:byte(at, at + 3)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end
    return int(17), int(21)
end
for name, spec in pairs(Clean.ART) do
    local w, h = pngSize(root .. "Assets/Clean/" .. name .. ".png")
    check(w == spec.size and h == spec.size, "Assets/Clean/" .. name .. ".png is " .. spec.size .. "px")
end
local generator = assert(io.open(root .. "tools/clean_art.py")):read("*a")
for name, spec in pairs(Clean.ART) do
    if spec.margin then
        check(generator:find('"' .. name .. '": %(' .. spec.size .. ", " .. spec.margin .. ", " .. (spec.outset or 0) .. "%)"),
            name .. " margin matches tools/clean_art.py")
    end
end

-- Every role paints ------------------------------------------------------------
local function cleanPieces(owner)
    local list = {}
    for _, w in ipairs(all) do
        if w.kind == "Texture" and w.parent == owner and type(w.file) == "string" and w.file:find("Assets\\Clean\\", 1, true) then
            list[#list + 1] = w
        end
    end
    return list
end
local function visible(owner, art)
    local n = 0
    for _, t in ipairs(cleanPieces(owner)) do
        -- Resting art only: the HIGHLIGHT layer shows just under the mouse.
        if t.shown and t.layer ~= "HIGHLIGHT" and (not art or t.file:find(art .. ".png", 1, true)) then n = n + 1 end
    end
    return n
end
local function frame(kind, w, h, template, parent)
    local f = CreateFrame(kind, nil, parent or UIParentMock, template)
    f:SetSize(w, h)
    return f
end
UIParentMock = new("Frame")

local surfaces = {}
for _, kind in ipairs({ "window", "menu", "inset", "row" }) do
    local f = frame("Frame", kind == "window" and 1040 or 240, kind == "window" and 708 or 120)
    T:Surface(f, kind)
    surfaces[kind] = f
    check(visible(f) > 0, kind .. " paints")
end
check(visible(surfaces.window, "shadow") == 9 and visible(surfaces.menu, "shadow") == 9, "windows and menus cast a shadow")
check(visible(surfaces.window, "rim8") == 8, "window rim is hollow (8 pieces)")
T:Header(surfaces.window, 76)
T:Line(surfaces.window, 28, -500, 800)
T:Divider(surfaces.window, 279, -90, 562)
local extras = {}
for _, t in ipairs(Clean.extras) do extras[#extras + 1] = t end
check(#extras == 7, "header, line and divider draw flat strokes")

local card = frame("Frame", 688, 170); T:ChallengeCard(card)
check(visible(card, "panel") == 9 and visible(card, "rim6") == 8, "moment card: panel and rim")
local section = frame("Button", 240, 28); T:Section(section)
check(visible(section, "tab") == 9, "section heading band")

local row = frame("Button", 240, 46)
row.highlightTexture = row:CreateTexture(nil, "HIGHLIGHT")
row.bg = row:CreateTexture(nil, "BACKGROUND")
T:Action(row)
check(row.highlightTexture.alpha == 0 and row.bg.alpha == 0, "action row hides other styles' fills")
check(visible(row, "button") > 0 and visible(row, "tab_selected") == 0, "action row at rest")
local hoverRim = 0
for _, t in ipairs(cleanPieces(row)) do
    if t.layer == "HIGHLIGHT" and t.shown and t.file:find("rim5.png", 1, true) then hoverRim = hoverRim + 1 end
end
check(hoverRim == 8, "hover rim lives in the HIGHLIGHT layer (no OnEnter needed)")
T:Select(row, true)
check(visible(row, "tab_selected") == 9 and visible(row, "glow") == 8, "selected row: bronze, gold rim, glow")
T:Select(row, false)
check(visible(row, "tab_selected") == 0 and visible(row, "glow") == 0, "deselected row")

local button = frame("Button", 120, 25, "UIPanelButtonTemplate")
T:Button(button)
check(not button.Left.shown and not button.Middle.shown and not button.Right.shown, "button caps hidden")
check(button.normalTexture.alpha == 0 and button.highlightTexture.alpha == 0, "button state art faded")
check(visible(button, "button") == 9, "button plate")
check(button.normalFont == fonts.ResonanceCleantext and button.disabledFont == fonts.ResonanceCleanfaint,
    "warm button ink")
button:Fire("OnMouseDown")
check(visible(button, "button_down") == 9, "pressed plate")
button:Fire("OnMouseUp")
check(visible(button, "button_down") == 0 and visible(button, "button") == 9, "released")
button:SetScript("OnMouseUp", function() end) -- UI.lua sets scripts after styling
button:Fire("OnMouseDown"); button:Fire("OnMouseUp")
check(visible(button, "button_down") == 0, "our hooks survive a later SetScript")
button:Disable()
local disabledTint
for _, t in ipairs(cleanPieces(button)) do
    if t.shown and t.file:find("button.png", 1, true) and t.layer == "BACKGROUND" then disabledTint = t.tint end
end
check(disabledTint and disabledTint[1] < 0.3, "disabled plate dims")
for _, t in ipairs(cleanPieces(button)) do
    check(not (t.shown and t.layer == "HIGHLIGHT"), "no hover art on a disabled button")
end
button:Enable()

local primary = frame("Button", 100, 25, "UIPanelButtonTemplate")
T:Button(primary); T:Primary(primary)
check(visible(primary, "tab_selected") == 9, "primary: bronze tab art")
for _, t in ipairs(cleanPieces(primary)) do
    check(not t.file:find("button_gold", 1, true), "primary never uses a gold fill")
end
check(primary.normalFont == fonts.ResonanceCleangold, "primary: gold ink")

local menuRow = frame("Button", 223, 25, "UIPanelButtonTemplate")
T:Button(menuRow); T:Select(menuRow, true)
check(visible(menuRow, "glow") == 8 and menuRow.normalFont == fonts.ResonanceCleangoldInk, "current menu entry")

local parent = frame("Frame", 400, 76)
local close = T:CloseButton(parent)
check(close.template == nil, "close is our own button: no native glyph to leave behind")
local cross, hoverCross, plate = 0, 0, 0
for _, t in ipairs(all) do
    if t.parent == close and t.file and t.file:find("close.png", 1, true) and t.shown then
        if t.layer == "HIGHLIGHT" then hoverCross = hoverCross + 1 else cross = cross + 1 end
    end
end
for _, t in ipairs(cleanPieces(close)) do
    if t.shown and t.file:find("button.png", 1, true) then
        check(t.layer == "HIGHLIGHT", "close plate only under the mouse")
        plate = plate + 1
    end
end
check(cross == 1 and hoverCross == 1 and plate > 0, "close: one cross, a gold one and a plate on hover")

local field = frame("EditBox", 243, 25, "InputBoxTemplate")
T:Edit(field)
check(not field.Left.shown and visible(field, "edit") == 9, "edit box")
field:SetScript("OnEditFocusLost", function() end) -- as UI.lua does for delays
field:Fire("OnEditFocusGained")
check(visible(field, "glow") == 8, "focused edit glows")
field:Fire("OnEditFocusLost")
check(visible(field, "glow") == 0, "focus lost clears the glow despite a later SetScript")

local scroll = CreateFrame("ScrollFrame", nil, surfaces.window, "UIPanelScrollFrameTemplate")
scroll:SetSize(240, 400)
T:Scroll(scroll, 48)
check(scroll.MinimalBar and scroll.ScrollBar.alpha == 0, "D uses the minimal scroll bar")

-- Slices: two anchors on the frame's edges, never sized; they tile the box ----
-- An anchor's position from the frame's top-left, y down.
local function resolve(owner, anchor)
    local w, h = owner:GetSize()
    local p = anchor.relativePoint
    local x = p:find("LEFT") and 0 or p:find("RIGHT") and w or w / 2
    local y = p:find("TOP") and 0 or p:find("BOTTOM") and h or h / 2
    return x + anchor.x, y - anchor.y
end
local owners = { surfaces.window, surfaces.menu, surfaces.inset, surfaces.row, card, section, row, button,
    primary, close, field }
local pieces = 0
for _, owner in ipairs(owners) do
    for _, t in ipairs(cleanPieces(owner)) do
      if not t.file:find("close.png", 1, true) then -- the cross is one centred glyph, not a slice
        pieces = pieces + 1
        check(not t.sized, "slice is never sized")
        check(#t.points == 2 and t.points[1].point == "TOPLEFT" and t.points[2].point == "BOTTOMRIGHT",
            "slice has exactly two anchors")
        for _, a in ipairs(t.points) do
            check(a.relative == owner, "slice anchored to its own frame")
            check(a.relativePoint:find("TOP") or a.relativePoint:find("BOTTOM"), "slice anchor on a horizontal edge")
            check(a.relativePoint:find("LEFT") or a.relativePoint:find("RIGHT"), "slice anchor on a vertical edge")
        end
      end
    end
end
check(pieces > 150, "anchors checked on " .. pieces .. " pieces")
-- The nine fill pieces of the window cover its inner box exactly, no gaps.
local area, xs, ys = 0, {}, {}
for _, t in ipairs(cleanPieces(surfaces.window)) do
    if t.file:find("window.png", 1, true) then
        local x1, y1 = resolve(surfaces.window, t.points[1])
        local x2, y2 = resolve(surfaces.window, t.points[2])
        check(x2 > x1 and y2 > y1, "slice has a positive size")
        area = area + (x2 - x1) * (y2 - y1)
        xs[x1], xs[x2], ys[y1], ys[y2] = true, true, true, true
    end
end
check(area == (1040 - 24) * (708 - 28), "window slices tile the inner box (16,16,8,12) exactly")
check(xs[16] and xs[1032] and ys[16] and ys[696], "window box sits inside the native border's inner edges")
-- Resizing moves no anchor offsets (edges carry the pieces).
local before = cleanPieces(card)[1].points[2].x
card:SetSize(500, 300)
check(cleanPieces(card)[1].points[2].x == before, "resize keeps edge offsets")

-- Restore under another style ------------------------------------------------------------
T:Use("A")
check(T.skin == "A", "back to A")
for _, owner in ipairs(owners) do
    for _, t in ipairs(cleanPieces(owner)) do check(not t.shown, "clean art hidden after leaving D") end
end
for _, t in ipairs(extras) do check(not t.shown, "header strokes hidden after leaving D") end
check(button.Left.shown and button.Middle.shown and button.Right.shown, "button caps back")
check(button.normalTexture.alpha == 1 and button.highlightTexture.alpha == 1, "button state art back")
check(button.normalFont == "GameFontNormal" and button.highlightFont == "GameFontHighlight"
    and button.disabledFont == "GameFontDisable", "button fonts back")
check(row.highlightTexture.alpha == 1 and row.bg.alpha == 1, "action row fills back")
check(field.Left.shown, "edit caps back")
check(next(Clean.objects) == nil and #Clean.extras == 0, "old D frames are let go")
-- Late events on old frames change nothing.
button:Fire("OnMouseDown"); button:SetSize(130, 25); field:Fire("OnEditFocusGained")
check(visible(button) == 0 and visible(field) == 0, "old frames stay restored")
-- Building under A draws no clean art.
local plain = frame("Button", 100, 25, "UIPanelButtonTemplate")
T:Button(plain)
local w = frame("Frame", 600, 400); T:Surface(w, "window")
check(#cleanPieces(plain) == 0 and #cleanPieces(w) == 0, "style A draws no clean art")
T:Select(plain, true); T:Primary(plain)
check(#cleanPieces(plain) == 0, "Select and Primary are no-ops outside D")
-- And D again works after a round trip.
T:Use("D")
local again = frame("Button", 100, 25, "UIPanelButtonTemplate")
T:Button(again)
check(visible(again, "button") == 9, "D paints again after a round trip")

print("PASS: " .. checks .. " Clean Forever checks")
