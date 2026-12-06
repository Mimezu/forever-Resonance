local _, R = ...
R.jobs, R.groups, R.activeCasts, R.seenSuccess = {}, {}, {}, {}
local audioTimer, audioDeadline, ticking
local GROUP_LIFE = 120       -- s a played group is kept (and stopped when it ends)
-- Played groups in the order they expire: every group lives GROUP_LIFE, so the
-- oldest is always first. Stopped groups leave R.groups and are skipped here.
local expiry, first, last = {}, 1, 0
local function Oldest(groups)
    while first <= last do
        local group = expiry[first]
        if groups[group] then return group end
        expiry[first] = nil
        first = first + 1
    end
    first, last = 1, 0
end

-- One wakeup at the next actual deadline; no idle or per-frame scheduler.
function R:ScheduleAudio()
    if ticking then return end
    local deadline
    for _, job in ipairs(self.jobs) do
        if not deadline or job.at < deadline then deadline = job.at end
    end
    local oldest = Oldest(self.groups)
    if oldest and (not deadline or oldest.expires < deadline) then deadline = oldest.expires end
    for _, time in pairs(self.seenSuccess) do
        if not deadline or time + 60 < deadline then deadline = time + 60 end
    end
    if audioTimer and deadline == audioDeadline then return end
    if audioTimer then audioTimer:Cancel(); audioTimer = nil end
    audioDeadline = deadline
    if deadline and C_Timer then
        audioTimer = C_Timer.NewTimer(math.max(0, deadline - GetTime()), function()
            audioTimer, audioDeadline = nil, nil
            self:Tick()
        end)
    end
end

function R:StopGroup(group)
    if not group then return end
    group.cancelled = true
    for _, handle in ipairs(group.handles) do self.Call(StopSound, handle) end
    group.handles = {}
    self.groups[group] = nil
    for index = #self.jobs, 1, -1 do
        if self.jobs[index].group == group then table.remove(self.jobs, index) end
    end
    group.pending = 0
    self:ScheduleAudio()
end

-- Every group at once: one wakeup check at the end, not one per group.
function R:StopAll()
    local was = ticking
    ticking = true
    self.jobs = {}
    for group in pairs(self.groups) do self:StopGroup(group) end
    ticking = was
    self.activeCasts = {}
    self.seenSuccess = {}
    expiry, first, last = {}, 1, 0
    -- (party members' cast and channel sounds were in R.groups: stopped above)
    if self.Party then self.Party.active = {} end
    self:StopPreview()
    self:ScheduleAudio()
end

-- channel: a party member's sounds play on the party's own sound channel.
function R:PlayLayers(layers, channel)
    local group = { handles = {}, pending = 0, expires = GetTime() + GROUP_LIFE }
    if not layers or #layers == 0 then self:ScheduleAudio(); return group end
    self.groups[group] = true
    for _, layer in ipairs(layers) do
        if layer.sound and layer.enabled ~= false then
            local delay = math.max(0, math.min(30000, tonumber(layer.delay) or 0)) / 1000
            if delay == 0 then
                local _, handle = self:PlayKey(layer.sound, channel)
                if handle then group.handles[#group.handles + 1] = handle end
            else
                self.jobs[#self.jobs + 1] = { at = GetTime() + delay, sound = layer.sound, group = group, channel = channel }
                group.pending = group.pending + 1
            end
        end
    end
    if #group.handles == 0 and group.pending == 0 then
        self.groups[group] = nil
    else
        last = last + 1
        expiry[last] = group
    end
    self:ScheduleAudio()
    return group
end

function R:Tick()
    ticking = true
    local now = GetTime()
    for index = #self.jobs, 1, -1 do
        local job = self.jobs[index]
        if job.group.cancelled or now >= job.at then
            if not job.group.cancelled then
                local _, handle = self:PlayKey(job.sound, job.channel)
                if handle then table.insert(job.group.handles, handle) end
            end
            job.group.pending = job.group.pending - 1
            table.remove(self.jobs, index)
        end
    end
    local oldest = Oldest(self.groups)
    while oldest and now >= oldest.expires do
        self:StopGroup(oldest)
        oldest = Oldest(self.groups)
    end
    for guid, time in pairs(self.seenSuccess) do
        if now >= time + 60 then self.seenSuccess[guid] = nil end
    end
    ticking = false
    self:ScheduleAudio()
end

function R:StopCast(moment, guid, spellID)
    local active = self.activeCasts[moment]
    if active and (not guid or not active.guid or guid == active.guid) and active.spellID == spellID then
        self:StopGroup(active.group)
        self.activeCasts[moment] = nil
    end
end

function R:OnSpellEvent(event, unit, guid, spellID)
    if not self.Safe(unit) or not self.Safe(guid) or not self.Safe(spellID)
        or unit ~= "player" or type(spellID) ~= "number" or not self.Profile then return end
    if event == "UNIT_SPELLCAST_STOP" then
        self:StopCast("casting", guid, spellID)
        return
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        self:StopCast("channel", guid, spellID)
        return
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED"
        or event == "UNIT_SPELLCAST_FAILED_QUIET" then
        self:StopCast("casting", guid, spellID)
        self:StopCast("channel", guid, spellID)
        return
    end
    if not self.Profile.enabled then return end
    local card = self:FindCard(spellID)
    -- (another character's section: not this character's sounds)
    if not card or not card.enabled or (self.CardHere and not self:CardHere(card)) then return end
    local moment
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if guid and self.seenSuccess[guid] then return end
        if guid then self.seenSuccess[guid] = GetTime() end
        moment = "cast"
    elseif event == "UNIT_SPELLCAST_START" then moment = "casting"
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then moment = "channel"
    else return end
    if moment ~= "cast" then
        if card.mode == "auto" then
            local previous = card.ranks[spellID].mode
            card.ranks[spellID].mode = moment
            if previous ~= moment and self.RefreshUI then self:RefreshUI() end
        end
        if self:GetMode(card, spellID) ~= moment then return end
        local active = self.activeCasts[moment]
        if active then self:StopGroup(active.group) end
    end
    local config = self:GetConfig(card, spellID)
    local group = self:PlayLayers(config[moment])
    if moment ~= "cast" then
        self.activeCasts[moment] = { guid = guid, spellID = spellID, group = group }
    end
end
