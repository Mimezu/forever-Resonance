local _, R = ...
-- Party sounds. Resonance users in a party swap their sound setups out of
-- combat. The game hides other players' casts from addons, so a sharer's
-- client names each of its own casts that has sounds, in a short message,
-- while someone in the party hears; theirs plays the layers from the setup.
--
-- Messages (prefix ResonanceF, tab separated, party / raid / instance chat):
--   H 1 <hash|-> <ask 0|1> <hear 0|1>   hello: my setup's hash ("-": not
--                            sharing); ask 1: answer with your hello
--   Q <name> <hash>          asks <name> for that setup
--   D <hash> <i> <n> <text>  setup text, part i of n
--   C <c|g|n> <spellID> <cast>  I cast: c lands, g cast bar, n channel;
--                            <cast>: the end of the cast's GUID
--   X <g|n|*>                my cast bar / channel / either ended
-- Setup text: entries "ids/cast/casting/channel" joined by ";", ids joined
-- by ".", layers "f<FileDataID>@<ms>" or "k<SoundKitID>@<ms>" joined by ",".
local PREFIX = "ResonanceF"
local GROUP_CHATS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local CHUNK = 220            -- setup text per message (a message holds 255)
local MAX_CHUNKS = 40
local SEND_EVERY = 0.25      -- s between two messages
local CHANGE_WAIT = 5        -- s after an edit before peers hear of it
local ASK_AGAIN = 30         -- s before the same setup is asked for again
local SEND_AGAIN = 10        -- s: several asks for one setup, one send
local P = {
    setups = {},             -- short name -> { hash, spells = { [spellID] = { cast, casting, channel } } }
    parts = {},              -- short name -> setup being received
    asked = {},              -- short name -> { hash, at }
    hashes = {},             -- short name -> last hash heard
    hearers = {},            -- short name -> true: hears the party
    mineActive = {},         -- casting / channel -> true: named to the party
    outbox = {},
    active = {},             -- unit -> { casting = { spellID, group }, channel = ... }
    seen = {}, seenOld = {}, seenCount = 0,
    stats = { casts = 0, hidden = 0, heard = 0, far = 0, played = 0, sent = 0, blocked = 0 },
}
R.Party = P
R.PartyChannels = { "SFX", "Ambience", "Dialog", "Music", "Master" }
R.PartyChannelLabels = { SFX = "Effects", Ambience = "Ambience", Dialog = "Dialog", Music = "Music", Master = "Master" }
local UNITS = { "party1", "party2", "party3", "party4" }
local MOMENTS = { UNIT_SPELLCAST_SUCCEEDED = "cast", UNIT_SPELLCAST_START = "casting", UNIT_SPELLCAST_CHANNEL_START = "channel" }
local LETTER = { cast = "c", casting = "g", channel = "n" }
local MOMENT = { c = "cast", g = "casting", n = "channel" }
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET" }

local function Now() return GetTime() end
local function After(delay, fn) if C_Timer and C_Timer.After then C_Timer.After(delay, fn) end end
local function Opts() return R.DB.party end
local function Hearing() return R.DB and R.DB.party and R.DB.party.hear and true or false end
local function Sharing() return R.DB and R.DB.party and R.DB.party.share and true or false end

-- First name only: a Forever character has a first and a last name, and the
-- game does not always give both (UnitName: the first; a message's sender:
-- maybe both, and the realm). Compared by the first name, they meet.
local function Short(name)
    if type(name) ~= "string" or not R.Safe(name) then return nil end
    if Ambiguate then name = Ambiguate(name, "short") or name end
    return name:match("^[^%s%-]+")
end
local function UnitKey(unit)
    if not (UnitExists and R.Call(UnitExists, unit)) then return nil end
    return Short((R.Call(UnitName, unit)))
end

local function Chat()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end

-- Party members by first name (your raid subgroup in a raid)
local function Members()
    local out = {}
    for _, unit in ipairs(UNITS) do
        local key = UnitKey(unit)
        if key then out[key] = unit end
    end
    return out
end

-- Members as of the last roster change (PartyRoster)
local known = {}
-- A member's unit: the roster's, checked; asked again when it is not there (a
-- message can arrive before the roster event). nil: not in your party / subgroup.
local function MemberUnit(name)
    local unit = known[name]
    if unit and UnitKey(unit) == name then return unit end
    return Members()[name]
end

-- A setup hash: 8 hex digits (Hash below)
local function IsHash(text) return #text == 8 and text:match("^[0-9a-f]+$") ~= nil end

---------------------------------------------------------------------------
-- Your setup as text
---------------------------------------------------------------------------
local function LayerText(layers)
    local out = {}
    for _, layer in ipairs(layers or {}) do
        local kind, id
        if type(layer.sound) == "string" then kind, id = layer.sound:match("^(%a)%a*:(%d+)$") end
        if layer.enabled ~= false and (kind == "f" or kind == "k") and #out < 16 then
            local delay = math.floor(math.max(0, math.min(30000, tonumber(layer.delay) or 0)))
            out[#out + 1] = kind .. id .. "@" .. delay
        end
    end
    return table.concat(out, ",")
end

-- What you hear yourself: Cast always, Casting / Channeling for the
-- spell's type. Ranks sharing their sounds travel as one entry.
function R:PartySetupText()
    if not (self.Profile and self.Profile.enabled) then return nil end
    local entries = {}
    for _, card in ipairs(self.Profile.cards) do
        if card.enabled and (not self.CardHere or self:CardHere(card)) then
            local byText = {}
            for id in pairs(card.ranks) do
                local config, mode = self:GetConfig(card, id), self:GetMode(card, id)
                local cast = LayerText(config.cast)
                local casting = mode == "casting" and LayerText(config.casting) or ""
                local channel = mode == "channel" and LayerText(config.channel) or ""
                if cast ~= "" or casting ~= "" or channel ~= "" then
                    local sounds = cast .. "/" .. casting .. "/" .. channel
                    local entry = byText[sounds]
                    if not entry then
                        entry = { ids = {}, sounds = sounds }
                        byText[sounds] = entry
                        entries[#entries + 1] = entry
                    end
                    entry.ids[#entry.ids + 1] = id
                end
            end
        end
    end
    for _, entry in ipairs(entries) do table.sort(entry.ids) end
    table.sort(entries, function(a, b) return a.ids[1] < b.ids[1] end)
    local out, size = {}, 0
    for _, entry in ipairs(entries) do
        local line = table.concat(entry.ids, ".", 1, math.min(#entry.ids, 100)) .. "/" .. entry.sounds
        if size + #line + 1 > CHUNK * MAX_CHUNKS then break end
        out[#out + 1] = line
        size = size + #line + 1
    end
    if #out == 0 then return nil end
    return table.concat(out, ";")
end

local function Hash(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
    return ("%08x"):format(h)
end

-- stale: something may have changed (any refresh); the text is made again, and
-- hashed and read back only when it differs.
local mine, stale
local function Mine()
    if not mine or stale then
        stale = nil
        local text = Sharing() and R:PartySetupText() or nil
        if not (mine and mine.text == text) then
            mine = { text = text, hash = text and Hash(text) or "-", spells = text and R.ParsePartySetup(text) or {} }
        end
    end
    return mine
end

---------------------------------------------------------------------------
-- A party member's setup, read without trusting it
---------------------------------------------------------------------------
local function ParseLayers(text)
    local layers = {}
    if text == "" then return layers end
    for item in (text .. ","):gmatch("([^,]*),") do
        local kind, id, delay = item:match("^([fk])(%d+)@(%d+)$")
        id, delay = tonumber(id), tonumber(delay)
        if not kind or #item > 20 or id < 1 or id > 2147483647 or delay > 30000 or #layers >= 16 then return nil end
        layers[#layers + 1] = { sound = (kind == "f" and "file:" or "kit:") .. id, delay = delay }
    end
    return layers
end

function R.ParsePartySetup(text)
    if type(text) ~= "string" or text == "" or #text > CHUNK * MAX_CHUNKS then return nil end
    local spells, entries = {}, 0
    for entry in (text .. ";"):gmatch("([^;]*);") do
        entries = entries + 1
        if entries > 400 then return nil end
        local ids, cast, casting, channel = entry:match("^([%d%.]+)/([^/]*)/([^/]*)/([^/]*)$")
        if not ids then return nil end
        local sounds = { cast = ParseLayers(cast), casting = ParseLayers(casting), channel = ParseLayers(channel) }
        if not (sounds.cast and sounds.casting and sounds.channel) then return nil end
        local count = 0
        for id in (ids .. "."):gmatch("([^%.]*)%.") do
            id, count = tonumber(id), count + 1
            if not id or id < 1 or id > 2147483647 or count > 100 then return nil end
            spells[id] = sounds
        end
    end
    return spells
end

---------------------------------------------------------------------------
-- Sending: paced, never in combat or a chat lockdown
---------------------------------------------------------------------------
local function Held()
    if InCombatLockdown and InCombatLockdown() then return "combat" end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if not ok or not R.Safe(locked) or locked then return "lockdown" end
    end
end

local pumping
local function Pump()
    if pumping then return end
    local held = Held()
    if held then
        -- Combat: PLAYER_REGEN_ENABLED pumps again
        if held == "lockdown" then pumping = true; After(5, function() pumping = nil; Pump() end) end
        return
    end
    local message = table.remove(P.outbox, 1)
    if not message then return end
    local chat = Chat()
    if not chat then P.outbox = {}; return end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, message, chat)
    if not ok or (type(result) == "number" and result ~= 0) then
        P.lastError = ok and ("result " .. tostring(result)) or tostring(result)
        -- Throttled: try again later
        if ok and (result == 3 or result == 8) then table.insert(P.outbox, 1, message) end
    end
    if #P.outbox > 0 then
        pumping = true
        After((ok and (result == 3 or result == 8)) and 2 or SEND_EVERY, function() pumping = nil; Pump() end)
    end
end

local function Send(...)
    local message = table.concat({ ... }, "\t")
    for _, queued in ipairs(P.outbox) do if queued == message then return end end
    if #P.outbox >= 120 then return end
    P.outbox[#P.outbox + 1] = message
    Pump()
end

-- One hello for several reasons close together; ask wins. Also sent when
-- both toggles are off but the party last heard a setup from you.
local helloDue, helloAsk
local function Worth() return Sharing() or Hearing() or (P.helloHash ~= nil and P.helloHash ~= "-") end
local function Hello(ask, wait)
    if not Worth() or not Chat() then return end
    helloAsk = helloAsk or (ask and Hearing())
    if helloDue then return end
    helloDue = true
    After(wait or 1, function()
        helloDue = nil
        local asking = helloAsk
        helloAsk = nil
        if not (Worth() and Chat()) then return end
        local hash = Mine().hash
        P.helloHash = hash
        Send("H", "1", hash, asking and "1" or "0", Hearing() and "1" or "0")
    end)
end

local sentAt = {}
local function SendSetup(hash)
    local m = Mine()
    if hash ~= m.hash or not m.text or Now() - (sentAt[hash] or -1e9) < SEND_AGAIN then return end
    sentAt[hash] = Now()
    local n = math.ceil(#m.text / CHUNK)
    for i = 1, n do
        Send("D", hash, tostring(i), tostring(n), m.text:sub((i - 1) * CHUNK + 1, i * CHUNK))
    end
end

---------------------------------------------------------------------------
-- Party members' sounds
---------------------------------------------------------------------------
local function StopMoment(active, m)
    if active[m] then R:StopGroup(active[m].group); active[m] = nil end
end
local function StopUnit(unit, moment)
    local active = P.active[unit]
    if not active then return end
    if moment then StopMoment(active, moment)
    else StopMoment(active, "casting"); StopMoment(active, "channel") end
end
local function StopEveryone()
    for unit in pairs(P.active) do StopUnit(unit) end
    P.active = {}
end

local function Forget(name)
    P.setups[name], P.parts[name], P.asked[name] = nil, nil, nil
end

-- The end of a cast's GUID: the same cast seen twice plays once
local function Tail(guid)
    if type(guid) ~= "string" or not R.Safe(guid) then return "" end
    return (guid:sub(-12):gsub("[^%w%-]", ""))
end

local function Play(unit, name, spellID, moment, cast)
    local setup = P.setups[name]
    local sounds = setup and setup.spells[spellID]
    if not sounds or #sounds[moment] == 0 then return end
    if cast ~= "" then
        local key = name .. moment .. cast
        if P.seen[key] or P.seenOld[key] then return end
        -- (two generations: a cast seen just before the swap is still known)
        if P.seenCount >= 200 then P.seenOld, P.seen, P.seenCount = P.seen, {}, 0 end
        P.seen[key], P.seenCount = true, P.seenCount + 1
    end
    -- Far away: silent. A range the game keeps hidden plays.
    local near, checked = R.Call(UnitInRange, unit)
    if checked and near == false then P.stats.far = P.stats.far + 1; return end
    if moment ~= "cast" then StopUnit(unit, moment) end
    local group = R:PlayLayers(sounds[moment], Opts().channel)
    P.stats.played = P.stats.played + 1
    if moment ~= "cast" then
        P.active[unit] = P.active[unit] or {}
        P.active[unit][moment] = { spellID = spellID, group = group }
    end
end

-- A party member's own cast events: the game mostly hides what they cast
function R:PartyCast(event, unit, guid, spellID)
    if not (Hearing() and self.Profile and self.Profile.enabled) or not self.Safe(unit) then return end
    if event == "UNIT_SPELLCAST_STOP" then StopUnit(unit, "casting"); return end
    if event == "UNIT_SPELLCAST_CHANNEL_STOP" then StopUnit(unit, "channel"); return end
    if event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED"
        or event == "UNIT_SPELLCAST_FAILED_QUIET" then StopUnit(unit); return end
    if not next(P.setups) then return end -- (no one's setup: skip the name lookup)
    local name = UnitKey(unit)
    if not (name and P.setups[name]) then return end
    local moment = MOMENTS[event]
    if not moment then return end
    -- Counted once a cast: when it lands, or when a channel starts
    local counted = moment ~= "casting"
    if counted then P.stats.casts = P.stats.casts + 1 end
    if not self.Safe(spellID) or not self.Safe(guid) then
        if counted then P.stats.hidden = P.stats.hidden + 1 end
        return
    end
    Play(unit, name, spellID, moment, Tail(guid))
end

-- Your own casts, named to the party at once (never queued: late is useless)
local function SendNow(...)
    local chat = Chat()
    if not chat then return end
    if Held() == "lockdown" then P.stats.blocked = P.stats.blocked + 1; return end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, table.concat({ ... }, "\t"), chat)
    if ok and (type(result) ~= "number" or result == 0) then
        P.stats.sent = P.stats.sent + 1
    else
        P.stats.blocked = P.stats.blocked + 1
        P.lastError = ok and ("result " .. tostring(result)) or tostring(result)
    end
end

function R:PartyOwnCast(event, unit, guid, spellID)
    if not (next(P.hearers) and Sharing() and self.Profile and self.Profile.enabled) then return end
    local stop = (event == "UNIT_SPELLCAST_STOP" and "casting") or (event == "UNIT_SPELLCAST_CHANNEL_STOP" and "channel")
        or ((event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED"
            or event == "UNIT_SPELLCAST_FAILED_QUIET") and "*")
    if stop then
        local active = P.mineActive
        if stop == "*" then
            if active.casting or active.channel then P.mineActive = {}; SendNow("X", "*") end
        elseif active[stop] then
            active[stop] = nil
            SendNow("X", LETTER[stop])
        end
        return
    end
    local moment = MOMENTS[event]
    if not moment or not (self.Safe(spellID) and type(spellID) == "number") then return end
    local sounds = Mine().spells[spellID]
    if not sounds or #sounds[moment] == 0 then return end
    if moment ~= "cast" then P.mineActive[moment] = true end
    SendNow("C", LETTER[moment], tostring(spellID), Tail(guid))
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function Ask(name, hash)
    local asked = P.asked[name]
    if asked and asked.hash == hash and Now() - asked.at < ASK_AGAIN then return end
    P.asked[name] = { hash = hash, at = Now() }
    Send("Q", name, hash)
end

function R:PartyMessage(prefix, text, chat, sender)
    if prefix ~= PREFIX or not (self.Safe(text) and self.Safe(chat) and self.Safe(sender)) then return end
    if type(text) ~= "string" or #text > 255 then return end
    -- Group chat only: a whisper from outside the group could ask for your setup or plant one
    -- under a member's first name.
    if not GROUP_CHATS[chat] then return end
    local name = Short(sender)
    if not name or name == P.me then return end
    local kind, a, b, c, d = text:match("^(%a)\t([^\t]*)\t?([^\t]*)\t?([^\t]*)\t?(.*)$")
    if kind == "C" or kind == "X" then
        if not (Hearing() and P.setups[name] and self.Profile and self.Profile.enabled) then return end
        local unit = MemberUnit(name)
        if not unit then return end
        if kind == "X" then
            if a == "*" then StopUnit(unit) elseif MOMENT[a] then StopUnit(unit, MOMENT[a]) end
            return
        end
        local moment, spellID = MOMENT[a], b:match("^%d+$") and tonumber(b)
        if not (moment and spellID and #b <= 10 and c:match("^[%w%-]*$") and #c <= 12) then return end
        P.stats.heard = P.stats.heard + 1
        Play(unit, name, spellID, moment, c)
    elseif kind == "H" and a == "1" then
        -- (in a raid everyone gets it: only your subgroup's count)
        if not ((b == "-" or IsHash(b)) and MemberUnit(name)) then return end
        P.hashes[name] = b
        P.hearers[name] = d == "1" or nil
        if c == "1" and Sharing() then Hello(false, 1 + math.random() * 2) end
        if b == "-" then
            Forget(name)
        elseif Hearing() and not (P.setups[name] and P.setups[name].hash == b) then
            Ask(name, b)
        end
    elseif kind == "Q" then
        if Short(a) ~= P.me or not Sharing() or not MemberUnit(name) then return end
        P.hearers[name] = true
        if b == Mine().hash then SendSetup(b) else Hello(false) end
    elseif kind == "D" and Hearing() then
        -- (whole numbers only: a chunk "2.5" would leave a hole that table.concat errors on)
        local i, n = b:match("^%d+$") and tonumber(b), c:match("^%d+$") and tonumber(c)
        if not (i and n and n >= 1 and n <= MAX_CHUNKS and i >= 1 and i <= n and #d <= CHUNK) then return end
        if not (IsHash(a) and MemberUnit(name)) then return end
        if P.setups[name] and P.setups[name].hash == a then return end
        local parts = P.parts[name]
        if not parts or parts.hash ~= a or parts.n ~= n then
            parts = { hash = a, n = n, count = 0, text = {} }
            P.parts[name] = parts
        end
        if parts.text[i] then return end
        parts.text[i], parts.count = d, parts.count + 1
        if parts.count < n then return end
        P.parts[name] = nil
        local whole = table.concat(parts.text)
        local spells = Hash(whole) == a and R.ParsePartySetup(whole)
        if spells then P.setups[name] = { hash = a, spells = spells } end
    end
end

---------------------------------------------------------------------------
-- The party changing, your setup changing, the toggles
---------------------------------------------------------------------------
function R:PartyRoster()
    if not Chat() then
        StopEveryone()
        P.setups, P.parts, P.asked, P.hashes, P.outbox, known = {}, {}, {}, {}, {}, {}
        P.hearers, P.mineActive, sentAt = {}, {}, {}
        return
    end
    local members, joined, moved = Members(), false, false
    for name in pairs(P.hashes) do
        if not members[name] then Forget(name); P.hashes[name] = nil end
    end
    for name in pairs(P.setups) do if not members[name] then Forget(name) end end
    for name in pairs(P.parts) do if not members[name] then P.parts[name] = nil end end
    for name in pairs(P.asked) do if not members[name] then P.asked[name] = nil end end
    for name in pairs(P.hearers) do if not members[name] then P.hearers[name] = nil end end
    for name, unit in pairs(members) do
        if not known[name] then joined = true end
        if known[name] ~= unit then moved = true end
    end
    for name in pairs(known) do if not members[name] then moved = true end end
    known = members
    -- A party slot now holds someone else: their sounds stop
    if moved then StopEveryone() end
    if joined then Hello(true) end
end

-- After an edit: peers hear of a new hash once the edits settle
local changeDue
function R:PartyDirty()
    stale = true
    if changeDue or not (Sharing() and Chat() and next(P.hashes)) then return end
    changeDue = true
    After(CHANGE_WAIT, function()
        changeDue = nil
        if Chat() and Mine().hash ~= P.helloHash then Hello(false, 0) end
    end)
end

local castFrames = {}
local function Listen(on)
    for i, frame in ipairs(castFrames) do
        for _, event in ipairs(CAST_EVENTS) do
            if on then frame:RegisterUnitEvent(event, UNITS[i * 2 - 1], UNITS[i * 2])
            else frame:UnregisterEvent(event) end
        end
    end
end

function R:SetPartyHear(on)
    Opts().hear = on and true or false
    Listen(Opts().hear)
    if Opts().hear then
        Hello(true)
    else
        StopEveryone()
        P.setups, P.parts, P.asked = {}, {}, {}
        Hello(false)
    end
end

function R:SetPartyShare(on)
    Opts().share = on and true or false
    mine = nil
    Hello(false)
end

function R:SetPartyChannel(channel)
    for _, c in ipairs(self.PartyChannels) do
        if c == channel then Opts().channel = channel end
    end
end

function R:PartyStatus()
    local s = Opts()
    local names = {}
    for name, setup in pairs(P.setups) do
        local n = 0
        for _ in pairs(setup.spells) do n = n + 1 end
        names[#names + 1] = name .. " " .. n
    end
    table.sort(names)
    local others = {}
    for name in pairs(P.hashes) do if not P.setups[name] then others[#others + 1] = name end end
    table.sort(others)
    print(("Resonance party: hear %s · share %s · volume %s"):format(s.hear and "on" or "off",
        s.share and "on" or "off", self.PartyChannelLabels[s.channel] or s.channel))
    print("Setups: " .. (#names > 0 and table.concat(names, ", ") or "none")
        .. (#others > 0 and (" · Resonance, no setup: " .. table.concat(others, ", ")) or ""))
    local st = P.stats
    print(("Casts %d · hidden %d · heard %d · far %d · played %d"):format(st.casts, st.hidden, st.heard, st.far, st.played))
    local hearers = {}
    for name in pairs(P.hearers) do hearers[#hearers + 1] = name end
    table.sort(hearers)
    print(("Sent %d · blocked %d · hearing: %s"):format(st.sent, st.blocked, #hearers > 0 and table.concat(hearers, ", ") or "none")
        .. (P.lastError and (" · error " .. P.lastError) or ""))
end

function R:InitParty()
    local s = type(self.DB.party) == "table" and self.DB.party or {}
    self.DB.party = s
    if s.share == nil then s.share = true end
    s.hear = s.hear == true
    if not self.PartyChannelLabels[s.channel] then s.channel = "SFX" end
    P.me = Short((R.Call(UnitName, "player")))
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and CreateFrame) then return end
    if C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    local frame = CreateFrame("Frame")
    P.frame = frame
    for _, event in ipairs({ "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
        frame:RegisterEvent(event)
    end
    frame:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_ADDON" then R:PartyMessage(...)
        elseif event == "PLAYER_REGEN_ENABLED" then Pump()
        else
            -- Login or reload: the party hears from you again
            if event == "PLAYER_ENTERING_WORLD" and (... or select(2, ...)) then known = {} end
            R:PartyRoster()
        end
    end)
    for i = 1, 2 do
        local f = CreateFrame("Frame")
        f:SetScript("OnEvent", function(_, ...) R:PartyCast(...) end)
        castFrames[i] = f
    end
    Listen(s.hear)
    -- Your own casts: named to the party while someone hears
    local own = CreateFrame("Frame")
    for _, event in ipairs(CAST_EVENTS) do own:RegisterUnitEvent(event, "player") end
    own:SetScript("OnEvent", function(_, ...) R:PartyOwnCast(...) end)
    P.ownFrame = own
    -- Your sounds changing reaches the party after the edits settle
    local changed, refresh = self.Changed, self.RefreshUI
    function R:Changed(...) changed(self, ...); self:PartyDirty() end
    if refresh then function R:RefreshUI(...) refresh(self, ...); self:PartyDirty() end end
end
