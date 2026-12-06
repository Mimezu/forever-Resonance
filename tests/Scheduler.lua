-- Run from the client root with Lua 5.1.
local R, now, timers, plays, combat, scans = {}, 0, {}, {}, false, 0
GetTime = function() return now end
InCombatLockdown = function() return combat end
StopSound = function() end
C_Timer = {}
function C_Timer.NewTimer(delay, callback)
    local timer = { at = now + delay, callback = callback }
    function timer:Cancel() self.cancelled = true end
    timers[#timers + 1] = timer
    return timer
end
C_Timer.After = C_Timer.NewTimer
local function active()
    local count, deadline = 0
    for _, timer in ipairs(timers) do
        if not timer.cancelled then count = count + 1; deadline = math.min(deadline or timer.at, timer.at) end
    end
    return count, deadline
end
local function advance(to)
    for _ = 1, 100 do
        local selected
        for _, timer in ipairs(timers) do
            if not timer.cancelled and timer.at <= to and (not selected or timer.at < selected.at) then selected = timer end
        end
        if not selected then now = to; return end
        now, selected.cancelled = selected.at, true
        selected.callback()
    end
    error('timer did not settle')
end
R.Call = function(fn, ...) return fn(...) end
R.StopPreview = function() end
R.PlayKey = function(_, key) plays[#plays + 1] = { key = key, at = now }; return true, #plays end
assert(loadfile('Interface/AddOns/Resonance/Audio.lua'))('Resonance', R)
assert(active() == 0, 'idle audio must have no timer')
local a = R:PlayLayers({ { sound = 'late', delay = 500 } })
assert(active() == 1 and select(2, active()) == .5)
local b = R:PlayLayers({ { sound = 'early', delay = 100 } })
assert(active() == 1 and select(2, active()) == .1, 'earlier deadline replaces wakeup')
advance(.09); assert(#plays == 0)
advance(.1); assert(#plays == 1 and plays[1].key == 'early' and plays[1].at == .1)
advance(.5); assert(#plays == 2 and plays[2].key == 'late' and plays[2].at == .5)
assert(active() == 1 and select(2, active()) == 120, 'cleanup waits for expiry without polling')
advance(120); assert(active() == 0 and next(R.groups) == nil, 'expiry returns to sleep')
local cancelled = R:PlayLayers({ { sound = 'cancelled', delay = 500 } })
R:StopGroup(cancelled)
assert(active() == 0 and #R.jobs == 0, 'interrupt immediately cancels sole wakeup')
advance(121); assert(#plays == 2)
R.seenSuccess.guid = now; R:ScheduleAudio()
assert(active() == 1 and select(2, active()) == 181)
advance(181); assert(active() == 0 and next(R.seenSuccess) == nil)
R:PlayLayers({ { sound = 'stop', delay = 500 } }); R:StopAll()
assert(active() == 0, 'stop cancels deadlines')
R:PlayLayers({ { sound = 'disabled', enabled = false } })
assert(active() == 0, 'silent layers do not create cleanup work')

-- Many played groups (a long fight): expiry in order, stopped ones skipped,
-- and Stop handles them all with one wakeup check
local stopped, made = {}, 0
StopSound = function(handle) stopped[handle] = (stopped[handle] or 0) + 1 end
local newTimer = C_Timer.NewTimer
C_Timer.NewTimer = function(...) made = made + 1; return newTimer(...) end
local start, many = now, {}
for i = 1, 300 do
    many[i] = R:PlayLayers({ { sound = 'hit' .. i, delay = 0 } })
    if i % 3 == 0 then advance(now + 0.1) end
end
assert(made == 1, 'instant sounds share one cleanup wakeup: ' .. made)
R:StopGroup(many[1]); R:StopGroup(many[150])
assert(select(2, active()) == start + 120, 'the next expiry is the oldest group still playing')
local h2, h7 = many[2].handles[1], many[7].handles[1]
advance(start + 120 + 0.15)
assert(stopped[h2] == 1 and stopped[h7] == nil and many[5].cancelled and not many[7].cancelled,
    'groups older than 120 s stop, in order; younger ones keep playing')
local live = 0
for _ in pairs(R.groups) do live = live + 1 end
assert(live == 300 - 6 - 1, 'only the expired and stopped groups left: ' .. live)
R.Party = { active = { party1 = { casting = {} } } }
made = 0
local late = R:PlayLayers({ { sound = 'late', delay = 400 } })
R:StopAll()
assert(next(R.groups) == nil and #R.jobs == 0 and late.cancelled and active() == 0, 'stop clears every group and job')
assert(made <= 1, 'stop all: no timer per group: ' .. made)
assert(next(R.Party.active) == nil, 'stop all forgets party members playing casts')
R.Party = nil
local again = R:PlayLayers({ { sound = 'after', delay = 0 } })
assert(select(2, active()) == now + 120, 'after a stop all, a new group expires on time')
R:StopAll(); C_Timer.NewTimer = newTimer; StopSound = function() end

function CreateFrame()
    return { scripts = {}, RegisterEvent = function() end, RegisterUnitEvent = function() end,
        UnregisterEvent = function() end, SetScript = function(self, key, fn) self.scripts[key] = fn end }
end
UnitFullName = function() return 'Test', 'Realm' end
UnitClass = function() return 'Mage', 'MAGE' end
GetBuildInfo = function() return 'test', 1 end
SlashCmdList = {}
local keys = {}
R.Initialize = function(self, db, key) keys[#keys + 1] = key; self.DB = {}; self.Profile = { enabled = true } end
R.BuildLibrary = function() error('the library is built on first use, not at login') end
R.DiscoverRanks = function() scans = scans + 1 end
R.RefreshUI = function() end
assert(loadfile('Interface/AddOns/Resonance/Options.lua'))('Resonance', R)
assert(loadfile('Interface/AddOns/Resonance/Core.lua'))('Resonance', R)
local event = R.EventFrame.scripts.OnEvent
event(nil, 'ADDON_LOADED', 'Resonance')
assert(not R.EventFrame.scripts.OnUpdate and active() == 0)
assert(keys[1] == 'Test-Realm' and scans == 0, 'login: no scan until PLAYER_ENTERING_WORLD')
event(nil, 'PLAYER_ENTERING_WORLD'); advance(now)
assert(scans == 1 and active() == 0, 'one spellbook scan at login')
event(nil, 'SPELLS_CHANGED'); event(nil, 'SPELLS_CHANGED')
assert(active() == 1, 'spell changes coalesce')
advance(now); assert(scans == 2 and active() == 0)
combat = true
event(nil, 'SPELLS_CHANGED'); advance(now + 30)
assert(scans == 2 and active() == 0, 'combat scan waits for event without polling')
combat = false; event(nil, 'PLAYER_REGEN_ENABLED'); advance(now)
assert(scans == 3 and active() == 0)
event(nil, 'SPELLS_CHANGED'); combat = true; advance(now)
assert(scans == 3 and active() == 0, 'combat beginning before callback defers scan')
combat = false; event(nil, 'PLAYER_REGEN_ENABLED'); advance(now)
assert(scans == 4 and active() == 0)
-- A reload in combat: ranks at once (the queued scan waits for the fight's end)
combat = true; event(nil, 'ADDON_LOADED', 'Resonance'); combat = false
assert(scans == 5, 'in combat the login scan runs at once')

-- The character key: an empty realm (UnitFullName gives "") no longer makes "Name-",
-- except for a profile already saved under it
GetRealmName = function() return 'Home' end
UnitFullName = function() return 'Solo', '' end
event(nil, 'ADDON_LOADED', 'Resonance')
assert(keys[#keys] == 'Solo-Home', 'empty realm: the realm name: ' .. keys[#keys])
ResonanceForeverDB = { characters = { ['Solo-'] = {} } }
event(nil, 'ADDON_LOADED', 'Resonance')
assert(keys[#keys] == 'Solo-', 'a profile saved as "Solo-" stays in use')
UnitFullName = function() return 'Solo', nil end
event(nil, 'ADDON_LOADED', 'Resonance')
assert(keys[#keys] == 'Solo-Home', 'no realm: the realm name')
print('PASS: no idle polling, exact audio deadlines, cancellation, expiry, coalesced scans and combat wakeup')
