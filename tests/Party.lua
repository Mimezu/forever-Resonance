-- Run from the client root with Lua 5.1: two Resonance clients in one party.
local root = "Interface/AddOns/Resonance/"
local checked = 0
local function check(value, message) checked = checked + 1; assert(value, message) end
local now, timers, current = 0, {}, nil
local clients, sent = {}, {}
local combat, lockdown, grouped = false, false, true

GetTime = function() return now end
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn, client = current } end }
C_Timer.NewTimer = function(delay, fn)
    local t = { at = now + delay, fn = fn, client = current }
    function t:Cancel() self.cancelled = true end
    timers[#timers + 1] = t
    return t
end
local function run(to)
    for _ = 1, 10000 do
        local pick
        for _, t in ipairs(timers) do
            if not t.cancelled and t.at <= to and (not pick or t.at < pick.at) then pick = t end
        end
        if not pick then now = to; return end
        pick.cancelled, now = true, math.max(now, pick.at)
        local was = current; current = pick.client; pick.fn(); current = was
    end
    error("timers never settle")
end
InCombatLockdown = function() return combat end
IsInGroup = function(category) return grouped and category ~= LE_PARTY_CATEGORY_INSTANCE end
IsInRaid = function() return false end
LE_PARTY_CATEGORY_INSTANCE = 2
-- Forever names: "First Last"; a message's sender carries the realm
UnitName = function(unit)
    if unit == "player" then return current.name end
    local other = current.party[unit]
    return other and other.name
end
UnitExists = function(unit) return unit == "player" or current.party[unit] ~= nil end
local ranges = {}
UnitInRange = function(unit) local r = ranges[unit]; if r == nil then return true, true end; return r, true end
local plays = {}
PlaySoundFile = function(id, channel) plays[#plays + 1] = { client = current.name, id = id, channel = channel }; return true, #plays end
PlaySound = PlaySoundFile
StopSound = function(handle) plays[handle].stopped = true end
issecretvalue = function(v) return type(v) == "table" and v.secret == true end
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() return true end,
    InChatMessagingLockdown = function() return lockdown end,
    SendAddonMessage = function(prefix, text, chat)
        check(#text <= 255, "a message fits in 255 bytes")
        sent[#sent + 1] = { from = current.name, text = text, chat = chat }
        local from = current
        for _, c in ipairs(clients) do
            if c ~= from then
                local was = current; current = c
                c.R.Party.frame.scripts.OnEvent(nil, "CHAT_MSG_ADDON", prefix, text, chat, from.name .. " Smith-Some Realm")
                current = was
            end
        end
        return 0
    end,
}
CreateFrame = function()
    local f = { scripts = {}, events = {} }
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:RegisterUnitEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    return f
end
C_Spell = { GetSpellInfo = function(id) return { name = "Spell" .. id, iconID = 1, castTime = 0 } end,
    GetSpellSubtext = function() return "" end }

local function client(name)
    local c = { name = name, party = {}, R = {} }
    current = c
    for _, file in ipairs({ "Model", "API", "Library", "Audio", "Sharing", "Party" }) do
        assert(loadfile(root .. file .. ".lua"))("Resonance", c.R)
    end
    c.R.RefreshUI = function() end
    c.R.Status = function() end
    c.R:Initialize({}, name .. "-Realm", "MAGE")
    c.R.build = "test"
    c.R:BuildLibrary()
    c.R:InitParty()
    clients[#clients + 1] = c
    return c
end
local function as(c, fn) local was = current; current = c; local a, b = fn(c.R); current = was; return a, b end
local function cast(c, event, unit, guid, spellID)
    as(c, function(R) R:PartyCast(event, unit, guid, spellID) end)
end

local A, B = client("Ann"), client("Bob")
A.party.party1, B.party.party1 = B, A
check(A.R.DB.party.share == true and A.R.DB.party.hear == false and A.R.DB.party.channel == "SFX", "defaults: share on, hear off, Effects")

-- Ann's setup: Fireball (cast time) with a casting and a cast layer, Blink with a delayed layer
as(A, function(R)
    local fire = R:AddAction({ kind = "spell", spellID = 100, name = "Fireball", mode = "casting", icon = 1, rank = "" })
    fire.config.casting[1] = { sound = "file:5001", delay = 0, enabled = true }
    fire.config.cast[1] = { sound = "kit:42", delay = 250, enabled = true }
    fire.config.cast[2] = { sound = "file:7777", delay = 0, enabled = false }
    local blink = R:AddAction({ kind = "spell", spellID = 200, name = "Blink", mode = "instant", icon = 1, rank = "" })
    blink.config.cast[1] = { sound = "file:9000", delay = 0, enabled = true }
    blink.config.casting[1] = { sound = "file:9001", delay = 0, enabled = true } -- instant: never heard, never sent
    R:Changed()
end)
local text = as(A, function(R) return R:PartySetupText() end)
check(text == "100/k42@250/f5001@0/;200/f9000@0//", "setup text: what you hear, off layers left out: " .. tostring(text))
local parsed = B.R.ParsePartySetup(text)
check(parsed[100].casting[1].sound == "file:5001" and parsed[100].cast[1].delay == 250 and #parsed[200].casting == 0, "setup text reads back")
for _, bad in ipairs({ "100/x5@0//", "100/f5@40000//", "abc/f1@0//", "100/f1@0/", ("1/f1@0//;"):rep(401) }) do
    check(B.R.ParsePartySetup(bad) == nil, "refused: " .. bad:sub(1, 20))
end

-- Both join: hellos; Bob doesn't hear yet, so nothing is asked
as(A, function(R) R:PartyRoster() end)
as(B, function(R) R:PartyRoster() end)
run(now + 5)
check(next(B.R.Party.setups) == nil, "hearing off: no setup asked for")
local before = #sent
-- Bob opts in: his hello asks, Ann answers, Bob asks, Ann sends
as(B, function(R) R:SetPartyHear(true) end)
run(now + 10)
local setup = B.R.Party.setups.Ann
check(setup and setup.spells[100] and setup.spells[200], "Bob has Ann's setup")
check(A.R.Party.setups.Bob == nil, "Ann doesn't hear: she keeps nothing")
for i = before + 1, #sent do check(sent[i].chat == "PARTY", "party channel") end

-- Ann casts Fireball: Bob's client plays it from party1's cast events
plays = {}
cast(B, "UNIT_SPELLCAST_START", "party1", "g1", 100)
check(#plays == 1 and plays[1].id == 5001 and plays[1].client == "Bob" and plays[1].channel == "SFX", "casting layer plays at Bob's")
cast(B, "UNIT_SPELLCAST_STOP", "party1", "g1", 100)
check(plays[1].stopped, "cast bar stops: casting sound stops")
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", "g1", 100)
check(#plays == 1, "delayed cast layer waits")
run(now + 0.3)
check(#plays == 2 and plays[2].id == 42, "cast layer after 250 ms")
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", "g1", 100)
run(now + 0.3)
check(#plays == 2, "one cast, one sound")
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", "g2", 300)
check(#plays == 2, "spells without sounds stay quiet")
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", { secret = true }, { secret = true })
check(B.R.Party.stats.hidden == 1 and #plays == 2, "hidden casts are counted, not played")
ranges.party1 = false
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", "g3", 200)
check(#plays == 2 and B.R.Party.stats.far == 1, "out of range: silent")
ranges.party1 = nil
as(B, function(R) R:SetPartyChannel("Ambience") end)
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", "g4", 200)
check(#plays == 3 and plays[3].channel == "Ambience", "party volume follows the chosen channel")
as(B, function(R) R:SetPartyChannel("Nope") end)
check(B.R.DB.party.channel == "Ambience", "unknown channels are refused")
as(B, function(R) R.Profile.enabled = false end)
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", "g5", 200)
check(#plays == 3, "/res off silences the party too")
as(B, function(R) R.Profile.enabled = true end)

-- The game hides party casts: Ann's client names her own casts instead
local function own(event, guid, spellID)
    as(A, function(R) R:PartyOwnCast(event, "player", guid, spellID) end)
end
check(A.R.Party.hearers.Bob, "Ann knows Bob hears")
plays = {}
local sentBefore = #sent
own("UNIT_SPELLCAST_START", "Cast-3-1-0-100-000000AB01", 100)
check(#sent == sentBefore + 1 and sent[#sent].text == "C\tg\t100\t0-000000AB01", "a cast bar is named: " .. sent[#sent].text)
check(#plays == 1 and plays[1].id == 5001 and plays[1].client == "Bob" and plays[1].channel == "Ambience", "Bob hears the casting layer")
own("UNIT_SPELLCAST_STOP", "Cast-3-1-0-100-000000AB01", 100)
check(plays[1].stopped, "its end stops it")
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-100-000000AB01", 100)
run(now + 0.3)
check(#plays == 2 and plays[2].id == 42, "the cast layer follows, delayed")
cast(B, "UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3-1-0-100-000000AB01", 100)
run(now + 0.3)
check(#plays == 2, "the same cast seen by Bob's game too: once")
sentBefore = #sent
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-300-000000AB02", 300)
own("UNIT_SPELLCAST_FAILED", "Cast-3-1-0-300-000000AB02", 300)
own("UNIT_SPELLCAST_SUCCEEDED", { secret = true }, { secret = true })
check(#sent == sentBefore, "no sound, no cast bar, or hidden: nothing sent")
combat = true
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB03", 200)
check(#plays == 3 and plays[3].id == 9000, "in combat too")
combat = false
lockdown = true
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB04", 200)
check(#plays == 3 and A.R.Party.stats.blocked == 1, "chat lockdown: counted, dropped")
lockdown = false
ranges.party1 = false
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB05", 200)
check(#plays == 3, "out of range: silent")
ranges.party1 = nil
as(B, function(R)
    R:PartyMessage("ResonanceF", "C\tc\t200\tzz", "PARTY", "Eve-Realm")
    R:PartyMessage("ResonanceF", "C\tq\t200\tzz", "PARTY", "Ann-Realm")
    R:PartyMessage("ResonanceF", "C\tc\t200\t<script>", "PARTY", "Ann-Realm")
    R:PartyMessage("ResonanceF", "C\tc\t200\tzz", "WHISPER", "Ann-Realm")
end)
check(#plays == 3, "strangers, bad moments, bad casts and whispers: silent")
as(B, function(R) R:SetPartyHear(false) end)
run(now + 5)
check(not A.R.Party.hearers.Bob, "Bob stops hearing: Ann knows")
sentBefore = #sent
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB06", 200)
check(#sent == sentBefore, "no one hears: nothing sent")
as(B, function(R) R:SetPartyHear(true) end)
run(now + 10)
check(A.R.Party.hearers.Bob and B.R.Party.setups.Ann, "Bob hears again")

-- Ann edits in combat: nothing is sent until combat ends
combat = true
before = #sent
as(A, function(R)
    R.Profile.cards[2].config.cast[1].sound = "file:9100"
    R:Changed()
end)
run(now + 10)
check(#sent == before, "nothing is sent in combat")
combat = false
as(A, function() A.R.Party.frame.scripts.OnEvent(nil, "PLAYER_REGEN_ENABLED") end)
run(now + 10)
check(B.R.Party.setups.Ann.spells[200].cast[1].sound == "file:9100", "the edit reaches Bob after combat")

-- Chat lockdown holds messages and retries
lockdown = true
before = #sent
as(A, function(R) R.Profile.cards[2].config.cast[1].delay = 10; R:Changed() end)
run(now + 12)
check(#sent == before, "lockdown: held")
lockdown = false
run(now + 12)
check(B.R.Party.setups.Ann.spells[200].cast[1].delay == 10, "lockdown over: sent")

-- A big setup goes in parts and comes back whole
as(A, function(R)
    for i = 1, 150 do
        local card = R:AddAction({ kind = "spell", spellID = 1000 + i, name = "S" .. i, mode = "instant", icon = 1, rank = "" })
        for l = 1, 3 do card.config.cast[l] = { sound = "file:" .. (300000 + i * 10 + l), delay = l * 100, enabled = true } end
    end
    R:Changed()
end)
run(now + 30)
local big = B.R.Party.setups.Ann
check(big and big.spells[1150] and big.spells[1150].cast[3].sound == "file:301503", "a setup in many parts arrives whole")
check(big.hash == as(A, function() return A.R.Party.helloHash end), "Bob has Ann's latest")

-- Ann stops sharing: Bob forgets her
as(A, function(R) R:SetPartyShare(false) end)
run(now + 5)
check(B.R.Party.setups.Ann == nil, "sharing off: the party forgets your setup")
as(A, function(R) R:SetPartyShare(true) end)
run(now + 10)
check(B.R.Party.setups.Ann ~= nil, "sharing on again: back")

-- Bob reloads: his hello asks and gets Ann's setup again
local oldB = B
clients[2] = nil
B = client("Bob")
B.party.party1 = A
as(B, function(R) R.DB.party.hear = true; R:SetPartyHear(true) end)
as(B, function() B.R.Party.frame.scripts.OnEvent(nil, "PLAYER_ENTERING_WORLD", false, true) end)
run(now + 10)
check(B.R.Party.setups.Ann ~= nil, "after a reload the setup comes again")

-- Ann leaves: Bob forgets her
B.party.party1 = nil
as(B, function(R) R:PartyRoster() end)
check(B.R.Party.setups.Ann == nil, "a member who left is forgotten")
grouped = false
as(B, function(R) R:PartyRoster() end)
check(next(B.R.Party.hashes) == nil, "no group: nothing kept")

-- Forged and broken messages
as(B, function(R)
    grouped = true
    B.party.party1 = A
    R:PartyMessage("ResonanceF", "D\tdeadbeef\t1\t1\t100/f1@0//", "PARTY", "Ann-Realm")
    check(R.Party.setups.Ann == nil, "a setup whose hash doesn't match is dropped")
    R:PartyMessage("ResonanceF", "D\tx\t0\t99\tzz", "PARTY", "Ann-Realm")
    R:PartyMessage("Other", "H\t1\tabc\t1", "PARTY", "Ann-Realm")
    R:PartyMessage("ResonanceF", { secret = true }, "PARTY", "Ann-Realm")
    check(R.Party.setups.Ann == nil and next(R.Party.parts) == nil, "bad parts, other prefixes and secrets are ignored")
    -- a fractional chunk index used to leave a hole that table.concat errored on
    local ok = pcall(function()
        for _, i in ipairs({ "1", "2", "4", "3.5" }) do
            R:PartyMessage("ResonanceF", "D	abcd	" .. i .. "	4	zz", "PARTY", "Ann-Realm")
        end
    end)
    check(ok and R.Party.setups.Ann == nil, "a fractional chunk index is refused")
    R.Party.parts = {}
    local was = #sent
    R:PartyMessage("ResonanceF", "Q	Bob	x", "WHISPER", "Eve-Elsewhere")
    R:PartyMessage("ResonanceF", "D	abcd	1	2	zz", "WHISPER", "Ann-Elsewhere")
    check(#sent == was and next(R.Party.parts) == nil, "whispers are ignored")
    -- a hash must be 8 hex digits (a long one made the asking message too long)
    local hash = R.Party.hashes.Ann
    R:PartyMessage("ResonanceF", "H\t1\t" .. ("a"):rep(240) .. "\t0\t1", "PARTY", "Ann-Realm")
    R:PartyMessage("ResonanceF", "D\tnothex!!\t1\t2\tzz", "PARTY", "Ann-Realm")
    check(R.Party.hashes.Ann == hash and next(R.Party.parts) == nil, "bad hashes are ignored")
end)

-- Ann's setup is not read again when a refresh changed nothing
local parse, parses = A.R.ParsePartySetup, 0
A.R.ParsePartySetup = function(...) parses = parses + 1; return parse(...) end
as(A, function(R) R:PartyRoster() end)
as(B, function(R) R:PartyRoster() end)
run(now + 15)
check(A.R.Party.hearers.Bob and B.R.Party.setups.Ann, "back in the party")
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB10", 200)
parses = 0
as(A, function(R) R:RefreshUI() end)
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB11", 200)
check(parses == 0, "a refresh with no change: the setup is not read again")
as(A, function(R) R.Profile.cards[2].config.cast[1].delay = 20; R:Changed() end)
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB12", 200)
check(parses == 1, "an edit: read again")
run(now + 15)
check(B.R.Party.setups.Ann.spells[200].cast[1].delay == 20, "the edit reaches Bob")

-- A raid: Cat is in another subgroup. Everyone gets her messages; only your
-- subgroup counts. Ann and Bob still hear each other.
IsInRaid = function() return true end
local C = client("Cat")
as(C, function(R)
    local blink = R:AddAction({ kind = "spell", spellID = 500, name = "Frost Nova", mode = "instant", icon = 1, rank = "" })
    blink.config.cast[1] = { sound = "file:500", delay = 0, enabled = true }
    R:Changed()
    R:SetPartyHear(true)
    R:PartyRoster()
end)
as(A, function(R) R:PartyRoster() end)
as(B, function(R) R:PartyRoster() end)
before = #sent
run(now + 30)
check(not A.R.Party.hearers.Cat and A.R.Party.hashes.Cat == nil, "another subgroup's hearer: Ann names no casts for her")
check(B.R.Party.setups.Cat == nil and B.R.Party.hashes.Cat == nil and next(B.R.Party.parts) == nil, "another subgroup's setup is not kept")
check(C.R.Party.setups.Ann == nil, "nor taken from another subgroup")
local dFrom = {}
for i = before + 1, #sent do
    check(sent[i].chat == "RAID", "raid channel")
    if sent[i].text:sub(1, 1) == "D" then dFrom[sent[i].from] = true end
end
check(not dFrom.Ann, "Ann sends her setup to no one outside her subgroup")
local was = #sent
as(A, function(R) R:PartyMessage("ResonanceF", "Q\tAnn\t" .. R.Party.helloHash, "RAID", "Cat Smith-Some Realm") end)
run(now + 5)
check(#sent == was, "an ask from another subgroup: nothing sent")
plays = {}
as(B, function(R) R:PartyMessage("ResonanceF", "C\tc\t500\tzz", "RAID", "Cat Smith-Some Realm") end)
check(#plays == 0, "another subgroup's casts: silent")
own("UNIT_SPELLCAST_SUCCEEDED", "Cast-3-1-0-200-000000AB13", 200)
run(now + 0.1) -- (its layer waits 20 ms)
check(#plays == 1 and plays[1].client == "Bob", "Bob still hears Ann in the raid")
-- Cat joins Bob's subgroup (party2 of each): heard from then on
A.party.party2, B.party.party2, C.party.party1, C.party.party2 = C, C, A, B
for _, c in ipairs({ A, B, C }) do as(c, function(R) R:PartyRoster() end) end
run(now + 30)
check(B.R.Party.setups.Cat and A.R.Party.hearers.Cat and C.R.Party.setups.Ann, "a new subgroup member is heard")
-- and leaves it: forgotten, parts and asks too
A.party.party2, B.party.party2 = nil, nil
B.R.Party.parts.Cat = { hash = "00000000", n = 2, count = 1, text = {} }
as(B, function(R) R:PartyRoster() end)
check(B.R.Party.setups.Cat == nil and B.R.Party.parts.Cat == nil and B.R.Party.asked.Cat == nil, "a member who left the subgroup is forgotten")
print("PASS: " .. checked .. " party sound checks")
