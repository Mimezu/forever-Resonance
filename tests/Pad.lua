-- Run from client root: lua5.1 Interface/AddOns/Resonance/tests/Pad.lua
-- The pad's pure steps (Pad.lua): delay, the action list's order, menu pages.
local root = "Interface/AddOns/Resonance/"
local R = { UI = {} }
assert(loadfile(root .. "Model.lua"))("Resonance", R)
assert(loadfile(root .. "Pad.lua"))("Resonance", R)
local P = R.Pad
local checked = 0
local function check(value, message) checked = checked + 1; assert(value, message) end

-- Delay: 10 ms a press, within 0..30000
check(P.StepDelay(0, 1) == 10 and P.StepDelay(350, -1) == 340, "delay steps 10 ms")
check(P.StepDelay(0, -1) == 0 and P.StepDelay(5, -1) == 0, "delay stops at 0")
check(P.StepDelay(30000, 1) == 30000 and P.StepDelay(29995, 1) == 30000, "delay stops at 30000")
check(P.StepDelay(nil, 1) == 10, "an empty delay counts as 0")

-- The list's order: sections in order, then cards; the search applied
local a = { name = "Fireball", section = "Fire" }
local b = { name = "Blink", section = "Arcane" }
local c = { name = "Flamestrike", section = "Fire" }
local profile = { sections = { "Arcane", "Fire" }, cards = { a, b, c } }
local cards = P.VisibleCards(profile, "")
check(#cards == 3 and cards[1] == b and cards[2] == a and cards[3] == c, "sections first, then card order")
cards = P.VisibleCards(profile, "FIRE")
check(#cards == 2 and cards[1] == a and cards[2] == c, "search matches the section, any case")
cards = P.VisibleCards(profile, "blink")
check(#cards == 1 and cards[1] == b, "search matches the name")
local all = P.VisibleCards(profile, "")
check(P.StepCard(all, a, 1) == c and P.StepCard(all, a, -1) == b, "next / previous action")
check(P.StepCard(all, c, 1) == nil and P.StepCard(all, b, -1) == nil, "the ends stop")
check(P.StepCard(all, nil, 1) == b and P.StepCard(all, nil, -1) == c, "none selected: first / last")
check(P.StepCard(P.VisibleCards(profile, "fire"), b, 1) == a, "a hidden selection starts at the first shown")
check(P.StepCard({}, nil, 1) == nil, "an empty list has none")
-- Several cards (L2 / R2 step): the same answer as counting the list
for _, query in ipairs({ "", "fire", "FIRE", "blink", "nothing", "ar" }) do
    check(P.SeveralCards(profile, query) == (#P.VisibleCards(profile, query) > 1), "several cards: " .. query)
end
check(P.SeveralCards({ sections = { "S" }, cards = {} }, "") == false, "no cards: not several")

-- Other characters' actions: after this character's, only while their fold is open
local mine = function(card) return card ~= a end
local own, others = R.SplitCards(profile, "", mine)
check(#own == 2 and own[1] == b and own[2] == c and #others == 1 and others[1] == a, "split: usable on top, the rest apart")
own, others = R.SplitCards(profile, "blink", mine)
check(#own == 1 and #others == 0, "split: the search applies to both")
cards = P.VisibleCards(profile, "", mine, false)
check(#cards == 2 and cards[1] == b and cards[2] == c, "a folded action is skipped")
cards = P.VisibleCards(profile, "", mine, true)
check(#cards == 3 and cards[3] == a, "an open fold's actions come last")
check(P.StepCard(P.VisibleCards(profile, "", mine, false), c, 1) == nil, "R2 stops before the fold")
check(P.SeveralCards(profile, "fire", mine, false) == false and P.SeveralCards(profile, "fire", mine, true) == true, "several cards counts the fold only when open")

-- Folds: one per class or character, in rank then label order; each opens alone
local w1 = { name = "Charge", section = "Fire", class = "WARRIOR" }
local d1 = { name = "Wrath", section = "Arcane", class = "DRUID" }
local w2 = { name = "Rend", section = "Arcane", class = "WARRIOR" }
local folded = { sections = { "Arcane", "Fire" }, cards = { a, w1, d1, w2 } }
local isMine = function(card) return card == a end
local foldOf = function(card) return "class:" .. card.class, card.class == "DRUID" and "Druid" or "Warrior", 0 end
local folds = R.Folds({ w2, d1, w1 }, foldOf)
check(#folds == 2 and folds[1].label == "Druid" and folds[2].label == "Warrior" and #folds[2].cards == 2, "folds by class, A to Z")
check(R.Folds({ w1 }, function() return "char:x", "Alberich", 1 end)[1].rank == 1, "a character's fold")
check(#R.Folds({ w1, d1 }, nil) == 1 and R.Folds({ w1 }, nil)[1].label == "Other characters", "no grouping: one fold")
cards = P.VisibleCards(folded, "", isMine, function(key) return key == "class:WARRIOR" end, foldOf)
check(#cards == 3 and cards[1] == a and cards[2] == w2 and cards[3] == w1, "only the open fold's actions, in section order")
cards = P.VisibleCards(folded, "", isMine, function() return false end, foldOf)
check(#cards == 1, "all folded: only this character's")

-- Menu pages of 9 rows
check(P.MenuOffset(0, 1, 20) == 9 and P.MenuOffset(9, 1, 20) == 11, "page down, the last page full")
check(P.MenuOffset(11, 1, 20) == nil, "the last page stays")
check(P.MenuOffset(11, -1, 20) == 2 and P.MenuOffset(2, -1, 20) == 0, "page up to the top")
check(P.MenuOffset(0, -1, 20) == nil and P.MenuOffset(0, 1, 5) == nil, "the top, a short list: no move")

-- Without MimezuPad the file stops after the pure part
check(R.UI.Menu == nil, "no library: no wrappers")
print("Pad tests passed: " .. checked)
