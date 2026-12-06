local _, R = ...
_G.ResonanceForever = R
R.VERSION = "2.7.0-forever.22"
R.Moments = { "cast", "casting", "channel" }
R.MomentLabels = { cast = "Cast", casting = "Casting", channel = "Channeling" }

function R.Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = R.Copy(v) end
    return copy
end

-- The action list's search: name or section (query already lower case)
function R.CardMatches(card, query)
    return query == "" or (card.name .. " " .. card.section):lower():find(query, 1, true) ~= nil
end

-- The action list in two parts, each in section order with the search applied:
-- the actions this character can use, and the rest (other characters' actions).
-- usable(card) nil: every card is this character's.
function R.SplitCards(profile, query, usable)
    query = (query or ""):lower()
    local mine, others = {}, {}
    for _, section in ipairs(profile.sections) do
        for _, card in ipairs(profile.cards) do
            if card.section == section and R.CardMatches(card, query) then
                local list = (not usable or usable(card)) and mine or others
                list[#list + 1] = card
            end
        end
    end
    return mine, others
end

-- Which cards this character can use is read again on the next look
function R:ForgetUsable()
    self.UsableCache = {}
end

function R.EmptyConfig()
    return { cast = {}, casting = {}, channel = {} }
end

-- Sound sets are account-wide (DB.sets, by name). A character uses one: its
-- choice is kept by GUID (DB.setByGUID) and on the character (characters[key].set,
-- the fallback). New characters start on DB.shared, so one set can serve every
-- character; actions a character can't use fold away in its editor. The set's
-- tables are the editor's working tables: edits save as you go, for everyone
-- on it. R.Profile is a view of the character: .cards / .sections read the
-- set, everything else the character's own table.
R.KEPT_MAX = 8
R.DEFAULT_SECTION = "My actions"

local function trim(text) return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function now() return type(time) == "function" and time() or (os and os.time and os.time()) or 0 end

-- "Alberich" from "Alberich-Noir" (character names have no dash)
function R.CharacterName(key)
    return tostring(key):match("^([^%-]+)") or tostring(key)
end

-- A character's name in the window: the first name, with the last one when
-- another character of the account has the same first name ("Mime Fernwhisper")
function R:CharacterLabel(key)
    local first = self.CharacterName(key)
    local last = tostring(key):match("^[^%-]+%-(.+)$")
    if not last or first:find(" ", 1, true) then return first end
    for other in pairs(self.DB.characters) do
        if other ~= key and self.CharacterName(other) == first then return first .. " " .. last end
    end
    return first
end

local function newSet(class, cards, sections)
    return { version = 1, class = class, cards = cards or {}, sections = sections or { R.DEFAULT_SECTION } }
end

-- A set's tables, made whole (a hand-edited or old file can't break the editor)
local function mend(set)
    if type(set.cards) ~= "table" then set.cards = {} end
    if type(set.sections) ~= "table" then set.sections = {} end
    -- (a card always has a section)
    if #set.sections == 0 then set.sections[1] = R.DEFAULT_SECTION end
    set.version = 1
end

-- 1–48 characters, trimmed; nil when it can't be a name
function R.SetNameOf(text)
    local name = trim(text)
    if name == "" or #name > 48 then return nil end
    return name
end

-- A free name: base, else "base 2", "base 3", …
function R:FreeSetName(base)
    base = self.SetNameOf(base) or "Set"
    local sets = self.DB.sets
    if not sets[base] then return base end
    for i = 2, 9999 do
        local suffix = " " .. i
        local name = base:sub(1, 48 - #suffix) .. suffix
        if not sets[name] then return name end
    end
end

-- Once (DB.setsMigrated): the per-character setups become account sets.
-- A character with actions gets a set of its own, named after it, holding a
-- copy of them; a character with none points to the set of the character with
-- the most actions (this client's characters first: a beta-era key has a space
-- in its name part), shared. The old per-character data stays as it was (a
-- backup until a later version); nothing reads it after this.
function R:MigrateSets(class)
    local d = self.DB
    if d.setsMigrated then return end
    local keys = {}
    for key, c in pairs(d.characters) do
        if type(key) == "string" and type(c) == "table" then keys[#keys + 1] = key end
    end
    -- (this client's characters first: they get the plain names)
    local function beta(key) return R.CharacterName(key):find(" ", 1, true) ~= nil end
    table.sort(keys, function(a, b)
        if beta(a) ~= beta(b) then return not beta(a) end
        return a < b
    end)
    local best, bestCount, bestLive
    for _, key in ipairs(keys) do
        local c = d.characters[key]
        local cards, sections = rawget(c, "cards"), rawget(c, "sections")
        if rawget(c, "set") == nil and type(cards) == "table" and #cards > 0 then
            if type(sections) ~= "table" or #sections == 0 then sections = { R.DEFAULT_SECTION } end
            local name = self:FreeSetName(self:CharacterLabel(key))
            d.sets[name] = newSet(c.class, self.Copy(cards), self.Copy(sections))
            mend(d.sets[name])
            c.set = name
            local live = not beta(key)
            if not best or (live and not bestLive) or (live == bestLive and #cards > bestCount) then
                best, bestCount, bestLive = name, #cards, live
            end
        end
    end
    if best and not (type(d.shared) == "string" and d.sets[d.shared]) then d.shared = best end
    local shared = self:SharedSet(class)
    for _, key in ipairs(keys) do
        local c = d.characters[key]
        if rawget(c, "set") == nil then c.set = shared end
    end
    d.setsMigrated = 1
end

-- The set new characters start on: the one chosen, else the biggest, else a new empty "Shared"
function R:SharedSet(class)
    local d = self.DB
    if type(d.shared) == "string" and d.sets[d.shared] then return d.shared end
    local best, size
    for name, s in pairs(d.sets) do
        local n = #s.cards
        if not best or n > size or (n == size and name < best) then best, size = name, n end
    end
    if not best then
        best = "Shared"
        d.sets[best] = newSet(class)
    end
    d.shared = best
    return best
end

-- R.Profile: the character, its .cards / .sections from its set
function R:ProfileView(c)
    local sets = self.DB.sets
    return setmetatable({}, {
        __index = function(_, k)
            if k == "cards" or k == "sections" then
                local s = sets[rawget(c, "set")]
                return s and s[k]
            end
            return c[k]
        end,
        __newindex = function(_, k, v)
            assert(k ~= "cards" and k ~= "sections", "a set's tables change in place")
            c[k] = v
        end,
    })
end

function R:Initialize(db, characterKey, class, guid)
    self.DB = type(db) == "table" and db or {}
    local d = self.DB
    d.version = 1
    d.characters = d.characters or {}
    d.favorites = d.favorites or {}
    d.customSounds = d.customSounds or {}
    d.soundChecks = d.soundChecks or {}
    d.channel = d.channel or "SFX"
    if type(d.sets) ~= "table" then d.sets = {} end
    if type(d.kept) ~= "table" then d.kept = {} end
    if type(d.setByGUID) ~= "table" then d.setByGUID = {} end
    for name, s in pairs(d.sets) do
        if type(name) ~= "string" or type(s) ~= "table" then d.sets[name] = nil else mend(s) end
    end
    self:MigrateSets(class)
    local c = d.characters[characterKey]
    if type(c) ~= "table" then
        c = { class = class, enabled = true }
        d.characters[characterKey] = c
    end
    c.class = class
    if c.enabled == nil then c.enabled = true end
    guid = type(guid) == "string" and guid ~= "" and guid or nil
    local chosen = guid and d.setByGUID[guid]
    if type(chosen) == "string" and d.sets[chosen] then c.set = chosen end
    if not (type(c.set) == "string" and d.sets[c.set]) then c.set = self:SharedSet(class) end
    if guid then d.setByGUID[guid] = c.set end
    self.CharacterKey, self.GUID, self.Character = characterKey, guid, c
    self.Profile = self:ProfileView(c)
    self:Reindex()
end

---------------------------------------------------------------------------
-- Sets: who uses which, and what can be done to them
---------------------------------------------------------------------------
function R:CurrentSet() return self.Character and self.Character.set end

-- Every set name, A to Z
function R:SetNames()
    local names = {}
    for name in pairs(self.DB.sets) do names[#names + 1] = name end
    table.sort(names, function(a, b)
        local la, lb = a:lower(), b:lower()
        if la ~= lb then return la < lb end
        return a < b
    end)
    return names
end

-- The characters on a set: { key, name, class, here }, this one first, then A to Z
function R:SetUsers(name)
    local users = {}
    for key, c in pairs(self.DB.characters) do
        if type(c) == "table" and rawget(c, "set") == name then
            users[#users + 1] = { key = key, name = self:CharacterLabel(key), class = c.class, here = key == self.CharacterKey }
        end
    end
    table.sort(users, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return users
end

-- A set some character uses, or the one new characters start on: never deleted
function R:SetInUse(name)
    return self.DB.shared == name or #self:SetUsers(name) > 0
end

-- The other characters on this character's set (names); empty: its own
function R:SharedWith()
    local others = {}
    for _, u in ipairs(self:SetUsers(self:CurrentSet())) do
        if not u.here then others[#others + 1] = u.name end
    end
    return others
end

-- This character switches to a set (the editor shows its actions)
function R:UseSet(name)
    if not self.DB.sets[name] then return nil, "Set not found" end
    if name == self:CurrentSet() then return true end
    if self.StopAll then self:StopAll() end
    self.Character.set = name
    if self.GUID then self.DB.setByGUID[self.GUID] = name end
    self.selected, self.selectedRank = nil, nil
    -- (a removed action of the old set cannot come back into this one)
    if self.UI then self.UI.removed = nil end
    self:Reindex()
    if self.DiscoverRanks then self:DiscoverRanks() end
    self:Changed()
    return true
end

-- A new set: a copy of source's actions under a free name made from base
function R:AddSet(base, source)
    local name = self:FreeSetName(base)
    source = type(source) == "table" and source or {}
    local set = newSet(source.class or (self.Profile and self.Profile.class), self.Copy(source.cards), self.Copy(source.sections))
    mend(set)
    self.DB.sets[name] = set
    return name
end

function R:DuplicateSet(name)
    local source = self.DB.sets[name]
    if not source then return nil, "Set not found" end
    return self:AddSet(name .. " copy", source)
end

-- This character's own copy of the set it shares, in use at once
function R:MakeOwnSet()
    local current = self:CurrentSet()
    local source = current and self.DB.sets[current]
    if not source then return nil, "Set not found" end
    local made = self:AddSet(self:CharacterLabel(self.CharacterKey), source)
    self:UseSet(made)
    return made
end

function R:RenameSet(old, new)
    local d = self.DB
    if not d.sets[old] then return nil, "Set not found" end
    new = self.SetNameOf(new)
    if not new then return nil, "1–48 characters" end
    if new == old then return true end
    if d.sets[new] then return nil, "Name taken" end
    d.sets[new], d.sets[old] = d.sets[old], nil
    for _, c in pairs(d.characters) do
        if type(c) == "table" and rawget(c, "set") == old then c.set = new end
    end
    for guid, name in pairs(d.setByGUID) do if name == old then d.setByGUID[guid] = new end end
    if d.shared == old then d.shared = new end
    return true
end

-- Only a set nobody uses; a safety copy is kept
function R:DeleteSet(name)
    local set = self.DB.sets[name]
    if not set then return nil, "Set not found" end
    if self:SetInUse(name) then return nil, "In use" end
    self:KeepSet(name, set, "deleted")
    self.DB.sets[name] = nil
    return true
end

-- Safety copies: the last R.KEPT_MAX sets removed or overwritten, newest first
function R:KeepSet(name, set, why)
    local kept = self.DB.kept
    table.insert(kept, 1, { name = name, why = why, at = now(),
        set = newSet(set.class, self.Copy(set.cards), self.Copy(set.sections)) })
    while #kept > self.KEPT_MAX do table.remove(kept) end
end

-- A safety copy back as a new set (none replaced; the copy stays kept)
function R:RestoreKept(index)
    local e = self.DB.kept[index]
    if type(e) ~= "table" or type(e.set) ~= "table" then return nil, "Gone" end
    return self:AddSet(e.name, e.set)
end

-- The set new characters start on
function R:SetShared(name)
    if not self.DB.sets[name] then return nil, "Set not found" end
    self.DB.shared = name
    return true
end

function R:Reindex()
    self.BySpell, self.ByItem, self.RankedNames = {}, {}, {}
    -- Spells already checked and found to belong to no card; valid until the cards change.
    self.NoCard = {}
    self.UsableCache = {}
    for _, card in ipairs(self.Profile.cards) do
        if card.kind == "item" then
            self.ByItem[card.itemID] = card
        elseif card.ranked then
            self.RankedNames[card.name] = card
        end
        for spellID in pairs(card.ranks) do
            -- A spell card is authoritative when an item shares its activation spell.
            local old = self.BySpell[spellID]
            if not old or card.kind == "spell" then self.BySpell[spellID] = card end
        end
    end
end

function R:Changed()
    self:Reindex()
    if self.RefreshUI then self:RefreshUI() end
end

function R:AddAction(action)
    local existing = action.kind == "item" and self.ByItem[action.itemID]
        or (action.kind == "spell" and self.BySpell[action.spellID])
    if existing and existing.kind ~= action.kind then existing = nil end
    if not existing and action.kind == "spell" and action.ranked then
        existing = self.RankedNames[action.name]
    end
    if not existing and self.BySpell[action.spellID] then
        return nil, false, "This uses the same activation spell as ‘" .. self.BySpell[action.spellID].name
            .. "’. Edit that action; the client cannot distinguish these activations."
    end
    if existing then
        local known = existing.ranks[action.spellID]
        existing.ranks[action.spellID] = { label = action.rank or "", mode = known and known.mode or action.mode }
        self:Changed()
        return existing, false
    end
    if #self.Profile.cards >= 200 then return nil, false, "This setup supports up to 200 actions." end
    local card = {
        key = action.kind .. ":" .. tostring(action.itemID or action.spellID),
        kind = action.kind, itemID = action.itemID, spellID = action.spellID,
        name = action.name, icon = action.icon, ranked = action.ranked == true,
        section = self.Profile.sections[1], enabled = true, mode = "auto",
        ranks = { [action.spellID] = { label = action.rank or "", mode = action.mode } },
        config = self.EmptyConfig(), overrides = {}, perRank = false,
    }
    table.insert(self.Profile.cards, card)
    self:Changed()
    return card, true
end

function R:GetConfig(card, rankID, edit)
    if card.perRank and rankID then
        if edit and not card.overrides[rankID] then
            card.overrides[rankID] = self.Copy(card.config)
        end
        return card.overrides[rankID] or card.config
    end
    return card.config
end

function R:GetMode(card, spellID)
    if card.mode ~= "auto" then return card.mode end
    local rank = card.ranks[spellID or card.spellID]
    return rank and rank.mode or "instant"
end

function R:FindCard(spellID)
    local card = self.BySpell[spellID]
    if card then return card end
    -- Casts of unconfigured spells arrive constantly. Remember misses, and read
    -- tooltip data only for a new rank of a configured spell family.
    local noCard = self.NoCard
    if noCard and noCard[spellID] then return end
    local name, _, ranked = self:SpellIdentity(spellID)
    if not name then return end -- data not loaded yet: do not remember a miss
    card = ranked and self.RankedNames[name]
    if not card then
        if noCard then noCard[spellID] = true end
        return
    end
    local info = self:SpellInfo(spellID)
    if not info then return end
    card.ranks[spellID] = { label = info.rank, mode = info.mode }
    self.BySpell[spellID] = card
    -- (the new rank joins the setup the party hears)
    if self.PartyDirty then self:PartyDirty() end
    return card
end

function R:RemoveCard(card)
    if self.StopAll then self:StopAll() end
    for i, candidate in ipairs(self.Profile.cards) do
        if candidate == card then table.remove(self.Profile.cards, i); break end
    end
    self:Changed()
end

function R:MoveCard(card, target)
    if card == target then return end
    local cards = self.Profile.cards
    for i, c in ipairs(cards) do if c == card then table.remove(cards, i); break end end
    for i, c in ipairs(cards) do
        if c == target then card.section = target.section; table.insert(cards, i, card); self:Changed(); return end
    end
    cards[#cards + 1] = card
    self:Changed()
end

function R:AddSection(name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" or #name > 48 then return nil, "Use a section name of 1–48 characters." end
    for _, existing in ipairs(self.Profile.sections) do
        if existing == name then return nil, "That section already exists." end
    end
    if #self.Profile.sections >= 40 then return nil, "This setup supports up to 40 sections." end
    table.insert(self.Profile.sections, name)
    self:Changed()
    return true
end
