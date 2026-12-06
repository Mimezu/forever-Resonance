local _, R = ...
local Clean = { objects = setmetatable({}, { __mode = "k" }), extras = {} }
R.CleanSkin = Clean

-- Style D, Clean Forever: smooth warm chrome from Assets\Clean
-- (tools\clean_art.py; same art as BindCards' Clean Forever). Theme.lua calls
-- in here only while R.Theme.skin == "D". Decorations only: no changes to
-- geometry, strata, scripts or click targets; every piece is a texture of the
-- surface itself. Hover uses the button's HIGHLIGHT layer, so it needs no
-- OnEnter/OnLeave (UI.lua sets those for tooltips).
local DIR = "Interface\\AddOns\\Resonance\\Assets\\Clean\\"
-- size / margin / outset in texels: must match SPEC in tools\clean_art.py.
local ART = {
    window = { size = 64, margin = 12 }, panel = { size = 64, margin = 8 },
    well = { size = 64, margin = 8 }, edit = { size = 64, margin = 8 },
    tile = { size = 64, margin = 6 }, button = { size = 64, margin = 6 },
    button_down = { size = 64, margin = 6 },
    tab = { size = 64, margin = 6 }, tab_selected = { size = 64, margin = 10 },
    rim8 = { size = 64, margin = 12 }, rim6 = { size = 64, margin = 8 },
    rim5 = { size = 64, margin = 6 }, rim3 = { size = 64, margin = 6 },
    glow = { size = 64, margin = 22, outset = 14 },
    shadow = { size = 128, margin = 48, outset = 24 },
    close = { size = 32 },
}
Clean.ART, Clean.DIR = ART, DIR

local function hex(value, alpha)
    return { tonumber(value:sub(1, 2), 16) / 255, tonumber(value:sub(3, 4), 16) / 255,
        tonumber(value:sub(5, 6), 16) / 255, alpha or 1 }
end
-- Tokens: docs\CLEAN-SKIN.md.
local C = {
    gold = hex("F2CC6B"), goldInk = hex("FFE7A6"), strong = hex("7A5C2E"), border = hex("5A4326"),
    line = hex("4A3620"), wellRim = hex("3A2A18"), hoverRim = hex("C79E4D"), cross = hex("D9C7A3"),
    panel = hex("1C130C"), raised = hex("2A1D11"), band = hex("150E09"), title = hex("FFF3D6"), text = hex("F0E2C4"),
    muted = hex("B8A584"), faint = hex("8F7D60"), light = hex("FFE1A0"),
}
Clean.C = C
-- The native window border's inner rectangle (Theme.lua): every style paints there.
local WINDOW = { 16, 16, 8, 12 }
-- InputBoxTemplate's box: 5px left of the frame, 20px tall.
local EDIT = { -5, 2, 0, 3 }
local NONE = { 0, 0, 0, 0 }

local function Enabled() return not Clean.suspended and R.Theme and R.Theme.skin == "D" end
Clean.Enabled = Enabled

-- Nine-slice ----------------------------------------------------------------
-- Fixed corners, stretched edges and centre, cut with SetTexCoord. "hollow"
-- pieces (rims, glows) have no centre. Glow and shadow reach past the box.
-- inset = { left, top, right, bottom } moves the box inside the frame.
local function Slice(frame, name, layer, sub, hollow, inset)
    local art = { pieces = {}, name = name, inset = inset or NONE }
    function art:Update()
        local w, h = frame:GetSize()
        if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return end
        if self.w == w and self.h == h and self.drawn == self.name then return end
        local spec = ART[self.name]
        local o = spec.outset or 0
        local l, t, r, b = self.inset[1], self.inset[2], self.inset[3], self.inset[4]
        local W, H = w - l - r + 2 * o, h - t - b + 2 * o
        if W <= 0 or H <= 0 then return end
        self.w, self.h, self.drawn = w, h, self.name
        local m = math.min(spec.margin, W / 2, H / 2)
        local u = spec.margin / spec.size
        local file = DIR .. self.name .. ".png"
        -- Each piece is pinned to the frame's edges by two anchors, never sized:
        -- neighbours share one anchor and round to the same physical pixel, so
        -- no seam opens between them at odd UI scales (BindCards 0.6.3).
        local e = m - o
        local xs = { { "LEFT", l - o, "LEFT", l + e, 0, u }, { "LEFT", l + e, "RIGHT", -r - e, u, 1 - u },
            { "RIGHT", -r - e, "RIGHT", -r + o, 1 - u, 1 } }
        local ys = { { "TOP", -t + o, "TOP", -t - e, 0, u }, { "TOP", -t - e, "BOTTOM", b + e, u, 1 - u },
            { "BOTTOM", b + e, "BOTTOM", b - o, 1 - u, 1 } }
        local index = 0
        for row = 1, 3 do
            for col = 1, 3 do
                if not (hollow and row == 2 and col == 2) then
                    index = index + 1
                    local piece = self.pieces[index]
                    if not piece then
                        piece = frame:CreateTexture(nil, layer, nil, sub)
                        self.pieces[index] = piece
                        if self.tint then piece:SetVertexColor(unpack(self.tint)) end
                    end
                    local x, y = xs[col], ys[row]
                    piece:SetTexture(file)
                    piece:SetTexCoord(x[5], x[6], y[5], y[6])
                    piece:ClearAllPoints()
                    piece:SetPoint("TOPLEFT", frame, y[1] .. x[1], x[2], y[2])
                    piece:SetPoint("BOTTOMRIGHT", frame, y[3] .. x[3], x[4], y[4])
                    piece:SetShown(self.visible == true)
                end
            end
        end
    end
    function art:SetShown(show)
        self.visible = show and true or false
        if show then self:Update() end
        for _, piece in ipairs(self.pieces) do piece:SetShown(self.visible) end
    end
    function art:Tint(r, g, b, a)
        a = a or 1
        local tint = self.tint
        if tint and tint[1] == r and tint[2] == g and tint[3] == b and tint[4] == a then return end
        self.tint = { r, g, b, a }
        for _, piece in ipairs(self.pieces) do piece:SetVertexColor(r, g, b, a) end
    end
    return art
end
Clean.Slice = Slice

-- Neutral ramps are darker than white: lift the tint so the middle of the
-- piece shows the token colour, without clipping bright ones.
local function Lift(color, k, shade)
    local top = math.max(color[1], color[2], color[3], 0.001)
    k = math.min(k, 1 / top) * (shade or 1)
    return color[1] * k, color[2] * k, color[3] * k, color[4] or 1
end

-- Button ink. UIPanelButtonTemplate swaps font objects per state, which resets
-- a plain SetTextColor; warm copies of GameFontNormal survive the swaps.
local inks = {}
local function Ink(key, color)
    if inks[key] ~= nil then return inks[key] or nil end
    inks[key] = false
    if not (CreateFont and GameFontNormal) then return nil end
    local font = CreateFont("ResonanceClean" .. key)
    font:CopyFontObject(GameFontNormal)
    font:SetTextColor(color[1], color[2], color[3], 1)
    inks[key] = font
    return font
end

-- Surfaces --------------------------------------------------------------------
local function Part(item, frame, key, name, layer, sub, hollow, inset)
    local part = item.visuals[key]
    if not part then
        part = Slice(frame, name, layer, sub, hollow, inset)
        item.visuals[key] = part
    end
    part.name = name
    return part
end

local function Fade(item, texture)
    if not texture or not texture.SetAlpha then return end
    if item.alpha[texture] == nil then item.alpha[texture] = texture:GetAlpha() or 1 end
    texture:SetAlpha(0)
end

local function Conceal(item, region)
    if not region or not region.Hide then return end
    item.hidden[region] = true
    region:Hide()
end

local function SetInk(frame, item, normal, highlight, disabled)
    if not frame.SetNormalFontObject then return end
    local key = normal .. highlight .. disabled
    if item.ink == key then return end
    if not item.fonts and frame.GetNormalFontObject then
        item.fonts = { frame:GetNormalFontObject(), frame:GetHighlightFontObject(), frame:GetDisabledFontObject() }
    end
    local n, h, d = Ink(normal, C[normal]), Ink(highlight, C[highlight]), Ink(disabled, C[disabled])
    if not (n and h and d) then return end
    item.ink = key
    frame:SetNormalFontObject(n)
    frame:SetHighlightFontObject(h)
    frame:SetDisabledFontObject(d)
end

local function Restore(frame, item)
    for _, part in pairs(item.visuals) do part:SetShown(false) end
    for _, texture in pairs(item.textures) do texture:Hide() end
    for texture, alpha in pairs(item.alpha) do texture:SetAlpha(alpha) end
    item.alpha = {}
    for region in pairs(item.hidden) do region:Show() end
    item.hidden = {}
    if item.ink and item.fonts then
        local fonts = item.fonts
        if fonts[1] then frame:SetNormalFontObject(fonts[1]) end
        if fonts[2] then frame:SetHighlightFontObject(fonts[2]) end
        if fonts[3] then frame:SetDisabledFontObject(fonts[3]) end
    end
    item.ink = nil
end

-- Keeps our hooks when UI.lua later sets the same script with SetScript.
local function Hook(frame, item, name, fn)
    item.hooks[name] = fn
    frame:HookScript(name, fn)
end

-- role: window, menu, inset, row, card, section, action, button, close, edit.
-- natives: { fade = { textures }, hide = { regions } } belonging to other styles.
function Clean:Surface(frame, role, natives)
    if not frame or not frame.CreateTexture then return end
    local item = self.objects[frame]
    if not item then
        item = { role = role, visuals = {}, textures = {}, alpha = {}, hidden = {}, hooks = {}, natives = natives or {} }
        self.objects[frame] = item
        local paint = function() self:Paint(frame) end
        if hooksecurefunc and frame.SetScript then
            hooksecurefunc(frame, "SetScript", function(widget, name)
                local fn = item.hooks[name]
                if fn then widget:HookScript(name, fn) end
            end)
        end
        Hook(frame, item, "OnSizeChanged", paint)
        local button = frame.IsObjectType and frame:IsObjectType("Button")
        item.button = button
        if button then
            Hook(frame, item, "OnMouseDown", function() item.pressed = true; paint() end)
            Hook(frame, item, "OnMouseUp", function() item.pressed = false; paint() end)
            Hook(frame, item, "OnHide", function() item.pressed = false end)
            Hook(frame, item, "OnEnable", paint)
            Hook(frame, item, "OnDisable", paint)
        elseif frame.IsObjectType and frame:IsObjectType("EditBox") then
            Hook(frame, item, "OnEditFocusGained", function() item.focused = true; paint() end)
            Hook(frame, item, "OnEditFocusLost", function() item.focused = false; paint() end)
        end
    end
    item.role = role or item.role
    self:Paint(frame)
    return item
end

-- Primary: bronze with a gold rim and gold ink, like a picked tab. Never a
-- bright gold fill (it read as a mobile game: BindCards 0.6.2).
function Clean:SetKind(frame, kind)
    local item = self.objects[frame]
    if item then item.kind = kind; self:Paint(frame) end
end

function Clean:SetSelected(frame, selected)
    local item = self.objects[frame]
    selected = selected and true or false
    if item and item.selected ~= selected then item.selected = selected; self:Paint(frame) end
end

function Clean:Paint(frame)
    local item = self.objects[frame]
    if not item or item.painting then return end
    if not Enabled() then Restore(frame, item); return end
    item.painting = true
    for _, texture in ipairs(item.natives.fade or {}) do Fade(item, texture) end
    for _, region in ipairs(item.natives.hide or {}) do Conceal(item, region) end
    local role, v = item.role, item.visuals
    local disabled = item.button and frame.IsEnabled and not frame:IsEnabled() or false
    local pressed = item.pressed and not disabled or false
    local selected = item.selected or item.focused or false
    local primary = role == "button" and item.kind == "primary"
    local shown = {}
    local function use(key, name, layer, sub, hollow, inset)
        local part = Part(item, frame, key, name, layer, sub, hollow, inset)
        shown[key] = true
        return part
    end
    local glow, hover

    if role == "window" or role == "menu" then
        local inset = role == "window" and WINDOW or NONE
        use("fill", "window", "BACKGROUND", -3, false, inset):Tint(1, 1, 1, 1)
        use("rim", "rim8", "BORDER", -8, true, inset):Tint(unpack(C.strong))
        use("shadow", "shadow", "BACKGROUND", -8, false, inset):Tint(1, 1, 1, 1)
    elseif role == "inset" then
        use("fill", "well", "BACKGROUND", -3):Tint(1, 1, 1, 1)
        use("rim", "rim5", "BORDER", -8, true):Tint(unpack(C.wellRim))
    elseif role == "row" then
        use("fill", "tile", "BACKGROUND", -3):Tint(1, 1, 1, 1)
        use("rim", "rim3", "BORDER", -8, true):Tint(unpack(C.line))
    elseif role == "card" then
        use("fill", "panel", "BACKGROUND", -3):Tint(Lift(C.panel, 1 / 0.84))
        use("rim", "rim6", "BORDER", -8, true):Tint(unpack(C.line))
    elseif role == "section" then
        -- A label band, darker than the action rows under it.
        use("fill", "tab", "BACKGROUND", -3):Tint(Lift(C.band, 1 / 0.86))
        use("rim", "rim5", "BORDER", -8, true):Tint(unpack(C.line))
    elseif role == "action" then
        if selected then
            use("fill", "tab_selected", "BACKGROUND", -3):Tint(1, 1, 1, 1)
            use("rim", "rim5", "BORDER", -8, true):Tint(unpack(C.gold))
            glow = 0.55
        else
            use("fill", "button", "BACKGROUND", -3):Tint(Lift(C.panel, 1 / 0.70))
            use("rim", "rim5", "BORDER", -8, true):Tint(unpack(C.line))
        end
        hover = selected and C.goldInk or C.hoverRim
    elseif role == "button" then
        if primary then
            local shade = disabled and 0.55 or pressed and 0.80 or 1
            use("fill", "tab_selected", "BACKGROUND", -3):Tint(shade, shade, shade, 1)
            use("rim", "rim5", "BORDER", -8, true):Tint(C.gold[1], C.gold[2], C.gold[3], disabled and 0.5 or 1)
            hover = C.goldInk
            SetInk(frame, item, "gold", "goldInk", "faint")
        else
            use("fill", pressed and "button_down" or "button", "BACKGROUND", -3)
                :Tint(Lift(C.raised, 1 / 0.70, disabled and 0.6 or 1))
            local rim = (pressed or selected) and C.gold or C.strong
            use("rim", "rim5", "BORDER", -8, true):Tint(rim[1], rim[2], rim[3], disabled and 0.5 or 1)
            if selected then glow = 0.5 end
            hover = selected and C.goldInk or C.hoverRim
            SetInk(frame, item, selected and "goldInk" or "text", "title", "faint")
        end
    elseif role == "close" then
        -- Only the cross until the mouse is over it; then a plate and a gold cross.
        -- Our own button: there is no native close glyph to leave behind.
        use("plate", "button", "HIGHLIGHT", 0):Tint(Lift(C.raised, 1 / 0.70))
        use("plateRim", "rim5", "HIGHLIGHT", 1, true):Tint(unpack(C.strong))
        for key, layer in pairs({ cross = "OVERLAY", hoverCross = "HIGHLIGHT" }) do
            local cross = item.textures[key]
            if not cross then
                cross = frame:CreateTexture(nil, layer, nil, 7)
                cross:SetTexture(DIR .. "close.png")
                cross:SetPoint("CENTER")
                item.textures[key] = cross
            end
            local w, h = frame:GetSize()
            local size = math.max(10, math.min(14, math.min(w or 20, h or 20) - 8))
            cross:SetSize(size, size)
            local c = key == "cross" and C.cross or C.gold
            local shade = pressed and 0.8 or 1
            cross:SetVertexColor(c[1] * shade, c[2] * shade, c[3] * shade, 1)
            cross:Show()
        end
    elseif role == "edit" then
        use("fill", "edit", "BACKGROUND", -3, false, EDIT):Tint(1, 1, 1, 1)
        use("rim", "rim5", "BORDER", -8, true, EDIT):Tint(unpack(selected and C.gold or C.strong))
        if selected then glow = 0.5 end
    end

    if glow and not disabled then
        local inset = role == "edit" and EDIT or NONE
        use("glow", "glow", "BACKGROUND", -7, true, inset):Tint(C.gold[1], C.gold[2], C.gold[3], glow)
    end
    if hover and not disabled then
        -- The engine shows a Button's HIGHLIGHT layer only under the mouse.
        use("hover", "rim5", "HIGHLIGHT", 1, true):Tint(unpack(hover))
        use("sheen", "button", "HIGHLIGHT", 0):Tint(1, 0.9, 0.7, 0.07)
    end
    for key, part in pairs(v) do part:SetShown(shown[key] == true) end
    item.painting = nil
end

-- Flat strokes (lines, title bar) that belong to a window built in style D.
function Clean:Texture(owner, layer, sub)
    local texture = owner:CreateTexture(nil, layer, nil, sub)
    self.extras[#self.extras + 1] = texture
    return texture
end

local function Strip(owner, sub, color, alpha, top, height)
    local texture = Clean:Texture(owner, "BORDER", sub)
    texture:SetPoint("TOPLEFT", WINDOW[1], -top)
    texture:SetPoint("TOPRIGHT", -WINDOW[3], -top)
    texture:SetHeight(height)
    texture:SetColorTexture(color[1], color[2], color[3], alpha)
    return texture
end

-- Title bar (inner top .. titleBar) and the band below it, down to height:
-- a faint warm light over the title, then a groove: dark line, warm catch-light.
function Clean:Header(owner, titleBar, height)
    Strip(owner, -6, C.light, 0.035, WINDOW[2], titleBar - WINDOW[2])
    Strip(owner, -5, C.line, 1, titleBar, 1)
    Strip(owner, -5, C.light, 0.05, titleBar + 1, 1)
    Strip(owner, -5, C.line, 1, height, 1)
    Strip(owner, -5, C.light, 0.05, height + 1, 1)
end

function Clean:Refresh()
    for frame in pairs(self.objects) do self:Paint(frame) end
end

-- Leaving style D: give every surface back its other-style art (the windows
-- are rebuilt next, so the old ones are then let go).
function Clean:Restore()
    self.suspended = true
    for frame, item in pairs(self.objects) do Restore(frame, item) end
    for _, texture in ipairs(self.extras) do texture:Hide() end
    self.suspended = nil
    self.objects = setmetatable({}, { __mode = "k" })
    self.extras = {}
end
