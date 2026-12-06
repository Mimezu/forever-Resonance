-- Run from client root: lua5.1 Interface/AddOns/Resonance/tests/Sets.lua
-- Account sound sets: the move from per-character setups, who uses which,
-- shared, Make my own, Delete only when unused, safety copies.
local root = "Interface/AddOns/Resonance/"
local R = {}
local checked = 0
local function check(value, message)
    checked = checked + 1
    assert(value, message)
end
for _, file in ipairs({ "Model", "Sharing" }) do
    assert(loadfile(root .. file .. ".lua"))("Resonance", R)
end
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local function card(id, name, sound)
    return { key = "spell:" .. id, kind = "spell", spellID = id, name = name, icon = 1, ranked = false, section = "My actions",
        enabled = true, mode = "auto", perRank = false, overrides = {},
        ranks = { [id] = { label = "", mode = "instant" } },
        config = { cast = { { sound = sound, delay = 0, enabled = true } }, casting = {}, channel = {} } }
end

-- The move: each character with actions gets its own set, a copy of them
local paladin = { card(1, "Seal", "file:1"), card(2, "Judgement", "file:2"), card(3, "Consecration", "file:3") }
local druid = { card(10, "Wrath", "file:10"), card(11, "Moonfire", "file:11") }
local betaDruid = { card(20, "Rejuvenation", "file:20") }
local db = { characters = {
    ["Alberich-Noir"] = { class = "PALADIN", enabled = true, cards = paladin, sections = { "My actions" }, sets = {} },
    ["Mime-Fernwhisper"] = { class = "DRUID", enabled = true, cards = druid, sections = { "My actions", "Heals" },
        activeSetName = "Mime", sets = { Mime = { version = 1, class = "DRUID", cards = druid, sections = { "My actions" } } } },
    ["Mime-Silverstring"] = { class = "WARRIOR", enabled = false, cards = {}, sections = { "My actions" }, sets = {} },
    ["Mime Fernwhisper-ClassicBetaPvE"] = { class = "DRUID", enabled = true, cards = { card(20, "Rejuvenation", "file:20"),
        card(21, "Regrowth", "file:21"), card(22, "Tranquility", "file:22"), card(23, "Hurricane", "file:23") }, sections = { "My actions" } },
    ["Neige-Blanche"] = { class = "PALADIN", enabled = true, sections = { "My actions" } },
} }
local before = R.Copy(db.characters)
R:Initialize(db, "Mime-Silverstring", "WARRIOR", "Player-1-0001")
local sets = db.sets
check(sets.Alberich and same(sets.Alberich.cards, paladin) and sets.Alberich.cards ~= paladin, "Alberich's actions, copied exactly")
check(sets["Mime Fernwhisper"] and same(sets["Mime Fernwhisper"].cards, druid), "same first names: the last name joins (Mime Fernwhisper)")
check(same(sets["Mime Fernwhisper"].sections, { "My actions", "Heals" }), "its sections too")
check(sets["Mime Fernwhisper 2"] and #sets["Mime Fernwhisper 2"].cards == 4, "a beta key of the same name: its own set")
check(db.characters["Alberich-Noir"].set == "Alberich" and db.characters["Mime-Fernwhisper"].set == "Mime Fernwhisper", "each points to its own")
check(db.shared == "Alberich", "shared: the live character with the most actions (beta keys count only when no live one has any)")
check(db.characters["Mime-Silverstring"].set == "Alberich" and db.characters["Neige-Blanche"].set == "Alberich", "empty characters get the shared set")
check(R:CurrentSet() == "Alberich" and R.Profile.cards == sets.Alberich.cards, "this character edits the shared set itself")
check(R.Profile.enabled == false and R.Profile.class == "WARRIOR", "its own on / off and class stay its own")
for key, old in pairs(before) do
    local c = db.characters[key]
    check(same(rawget(c, "cards"), old.cards) and same(rawget(c, "sections"), old.sections) and same(rawget(c, "sets"), old.sets)
        and rawget(c, "activeSetName") == old.activeSetName, "old data untouched (backup): " .. key)
end
check(db.setByGUID["Player-1-0001"] == "Alberich", "the choice is kept by GUID")
check(#db.kept == 0 and db.setsMigrated == 1, "nothing removed, once")
local count = 0
for _ in pairs(sets) do count = count + 1 end
R:Initialize(db, "Alberich-Noir", "PALADIN")
local again = 0
for _ in pairs(sets) do again = again + 1 end
check(again == count and R:CurrentSet() == "Alberich", "a second login moves nothing again")

-- Which set a character uses; shared
check(same(R:SharedWith(), { "Mime Silverstring", "Neige" }), "Alberich shares with Mime Silverstring and Neige")
local users = R:SetUsers("Alberich")
check(users[1].here and users[1].name == "Alberich" and #users == 3, "Used by: this character first")
check(#R:SetUsers("Mime Fernwhisper 2") == 1 and #R:SetUsers("Nobody") == 0, "users per set")

-- Make my own: a copy, in use here; the others stay on the shared set
local made = R:MakeOwnSet()
check(made == "Alberich 2" and R:CurrentSet() == made and same(sets[made].cards, sets.Alberich.cards), "Make my own: a copy in use")
check(sets[made].cards ~= sets.Alberich.cards and #R:SharedWith() == 0, "its own tables, shared with no one")
check(db.characters["Mime-Silverstring"].set == "Alberich", "the others keep the shared set")

-- A GUID's choice wins over the key (a renamed character keeps its set)
R:Initialize(db, "Mime-Silverstring", "WARRIOR", "Player-1-0001")
check(R:UseSet("Mime Fernwhisper 2") and db.setByGUID["Player-1-0001"] == "Mime Fernwhisper 2", "Use here: kept by GUID")
R:Initialize(db, "Renamed-Silverstring", "WARRIOR", "Player-1-0001")
check(R:CurrentSet() == "Mime Fernwhisper 2", "a new key with the same GUID: the same set")
R:Initialize(db, "Brandnew-One", "MAGE", "Player-1-0002")
check(R:CurrentSet() == "Alberich", "a new character uses the new-characters set")
check(R:SetShared("Mime Fernwhisper") and R:SharedSet() == "Mime Fernwhisper", "New characters use: chosen")
R:Initialize(db, "Another-One", "ROGUE")
check(R:CurrentSet() == "Mime Fernwhisper", "and the next new character starts there")

-- Rename follows every pointer
check(R:RenameSet("Mime Fernwhisper", "Druids") and db.shared == "Druids" and R:CurrentSet() == "Druids"
    and db.characters["Mime-Fernwhisper"].set == "Druids", "rename: characters and new characters follow")
check(select(2, R:RenameSet("Druids", "Alberich")) == "Name taken" and select(2, R:RenameSet("Druids", "  ")) == "1–48 characters", "rename refusals")
check(R:RenameSet("Mime Fernwhisper 2", "Beta druid") and db.setByGUID["Player-1-0001"] == "Beta druid", "rename: GUID choices follow")

-- Delete only when unused; a safety copy; Restore as copy
check(select(2, R:DeleteSet("Alberich")) == "In use", "in use: never deleted")
check(select(2, R:DeleteSet("Druids")) == "In use", "the new-characters set: never deleted")
local spare = R:DuplicateSet("Alberich")
check(spare == "Alberich copy" and #R:SetUsers(spare) == 0 and not R:SetInUse(spare), "a duplicate is unused")
local keptCards = R.Copy(sets[spare].cards)
check(R:DeleteSet(spare) and not sets[spare], "unused: deleted")
check(db.kept[1].name == spare and db.kept[1].why == "deleted" and type(db.kept[1].at) == "number"
    and same(db.kept[1].set.cards, keptCards), "a safety copy with its time")
local back = R:RestoreKept(1)
check(back == spare and same(sets[back].cards, keptCards) and db.kept[1], "Restore as copy: a new set, the copy kept")
check(R:RestoreKept(1) == spare .. " 2", "restoring again never replaces")
check(R:RestoreKept(99) == nil, "no such copy")
for i = 1, R.KEPT_MAX + 3 do
    local name = R:DuplicateSet("Alberich")
    R:DeleteSet(name)
end
check(#db.kept == R.KEPT_MAX, "only the last " .. R.KEPT_MAX .. " are kept")

-- Import: always a new set
local text = R:ExportSet("Alberich")
local imported = R:ImportSet(text)
check(imported == "Imported" and same(sets.Imported.cards, sets.Alberich.cards), "import: a new set, never over one")
check(R:ImportSet("nonsense") == nil, "bad text: nothing added")

-- Sections: rename, move, one character's only, delete (actions kept), mend
R.CardUsable = function(self) return self.Profile.class ~= "WARRIOR" end
R.Changed = function(self) self:Reindex() end
R:Initialize(db, "Alberich-Noir", "PALADIN")
check(R:UseSet("Alberich") and R:AddSection("Holy") and R:AddSection("Retri"), "two sections")
local seal = R.Profile.cards[1]
seal.section = "Holy"
check(R:SetSectionOnly("Holy", true) and R:SectionOnly("Holy") == "Alberich-Noir", "Holy: only Alberich")
check(not R:SetSectionOnly("My actions", true), "the first section is everyone's")
check(R:CardHere(seal), "Alberich hears it")
check(R:RenameSection("Holy", "Light") and seal.section == "Light" and R:SectionOnly("Light") == "Alberich-Noir" and R:SectionOnly("Holy") == nil, "rename: actions and Only follow")
check(R:MoveSection("Retri", -1) and R.Profile.sections[2] == "Retri" and not R:MoveSection("Retri", -1), "move up, never above the first")
local exportedOnly = R:ReadImport(R:ExportSet("Alberich"))
check(exportedOnly and exportedOnly.sectionOnly and exportedOnly.sectionOnly.Light == "Alberich-Noir", "Only travels in a shared set")
R:Initialize(db, "Mime-Silverstring", "WARRIOR")
check(R:UseSet("Alberich") and not R:CardHere(seal) and not R:SectionHere("Light"), "Mime: not hers")
local mineCards, foldList = R:ListCards("")
local inMine = false
for _, c in ipairs(mineCards) do if c == seal then inMine = true end end
check(not inMine and foldList[#foldList].key == "char:Alberich-Noir" and foldList[#foldList].label == "Alberich", "it folds under Alberich")
check(foldList[1].key == "class:PALADIN" and foldList[1].label == "Paladin", "the set's other cards fold by their class (the set's when unknown)")
check(not R:MoveSection("Retri", 1), "Mime can't move past a section she doesn't see")
R:Initialize(db, "Alberich-Noir", "PALADIN")
local before = #R.Profile.cards
check(R:DeleteSection("Light") and seal.section == "My actions" and #R.Profile.cards == before and R:SectionOnly("Light") == nil, "delete: actions back in My actions, none lost")
check(not R:DeleteSection("My actions"), "the first section stays")
sets.Alberich.cards[2].section = "Gone"
sets.Alberich.sectionOnly = { Gone = "x", ["My actions"] = "y" }
R:Initialize(db, "Alberich-Noir", "PALADIN")
check(sets.Alberich.cards[2].section == "My actions" and sets.Alberich.sectionOnly == nil, "load mends lost sections: no action lost")

-- A brand-new account: one empty shared set
R:Initialize({}, "First-One", "MAGE")
check(R:CurrentSet() == "Shared" and #R.Profile.cards == 0 and R.Profile.sections[1] == "My actions", "a new account: one empty shared set")

-- The real account (read only, a copy): what the move makes of it. A file
-- already moved is skipped; another file: its path as the first argument.
local real = arg and arg[1] or "WTF/Account/118944884#1/SavedVariables/Resonance.lua"
local loader = loadfile(real)
if loader then
    local env = {}
    setfenv(loader, env)
    loader()
    local data = R.Copy(env.ResonanceForeverDB)
    if type(data) == "table" and not data.setsMigrated then
        local original = R.Copy(data.characters)
        R:Initialize(data, "Mime-Silverstring", "WARRIOR")
        print("Real account, after the move:")
        for _, name in ipairs(R:SetNames()) do
            local names = {}
            for _, u in ipairs(R:SetUsers(name)) do names[#names + 1] = u.key end
            print(string.format("  %-22s %2d actions  used by %s", name, #data.sets[name].cards, table.concat(names, ", ")))
        end
        print("  new characters: " .. tostring(data.shared))
        for key, c in pairs(data.characters) do
            local old = original[key]
            if old then
                check(same(rawget(c, "cards"), old.cards) and same(rawget(c, "sets"), old.sets), "real data untouched: " .. key)
                if type(old.cards) == "table" and #old.cards > 0 then
                    check(same(data.sets[c.set].cards, old.cards), "real cards preserved exactly: " .. key)
                end
            end
        end
    end
end
print("PASS: " .. checked .. " sound set checks")
