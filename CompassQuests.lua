-- SPDX-License-Identifier: GPL-2.0-or-later
local host = BazGPS
local addon = host:GetModule("GPS")
local PI = math.pi

local function Complete(questID)
    if not (questID and C_QuestLog and C_QuestLog.IsComplete) then return false end
    local ok, value = pcall(C_QuestLog.IsComplete, questID)
    return ok and not (issecretvalue and issecretvalue(value)) and value == true
end

function host:ShowCompassTooltip(marker)
    local targets = marker.tooltipTargets or (marker.target and { marker.target }) or {}
    if not GameTooltip or #targets == 0 then return end
    marker.tooltipUpdated = GetTime()
    if not GameTooltip:IsOwned(marker) then GameTooltip:SetOwner(marker, "ANCHOR_TOP") end
    if #targets > 1 then GameTooltip:SetText("Destinations in this direction") end
    for index, target in ipairs(targets) do
        local title = target.title or "Quest"
        if #targets == 1 then GameTooltip:SetText(title)
        else GameTooltip:AddLine(title, 1, .82, 0) end
        local parts = {}
        if target.category then parts[#parts + 1] = target.category end
        if target.distance then parts[#parts + 1] = string.format("%d yd", math.floor(target.distance + .5)) end
        if target.note then parts[#parts + 1] = target.note end
        if target.questID and Complete(target.questID) then parts[#parts + 1] = "Ready for turn-in" end
        if target.selected ~= false then parts[#parts + 1] = "Tracked destination" end
        if target.behind then parts[#parts + 1] = "Behind you" end
        if #parts > 0 then GameTooltip:AddLine(table.concat(parts, "  ·  "), .85, .85, .85) end
    end
    local hint = #targets > 1 and "Click to choose a destination" or "Click to route here"
    if #targets == 1 and targets[1].corpse then hint = "Guiding to your corpse" end
    GameTooltip:AddLine(hint, .35, .95, .83)
    GameTooltip:Show()
end

function host:EnableCompassTooltip(marker)
    local function HideTooltip(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    marker:SetScript("OnEnter", function(self) host:ShowCompassTooltip(self) end)
    marker:SetScript("OnLeave", HideTooltip)
    marker:SetScript("OnHide", function(self)
        HideTooltip(self)
        if self.dragged and host.compassFrame then host.compassFrame:StopDragging() end
    end)
    marker:RegisterForClicks("LeftButtonUp")
    marker:RegisterForDrag("LeftButton")
    marker:SetScript("OnMouseDown", function(self) self.dragged = nil end)
    marker:SetScript("OnClick", function(self)
        if not self.dragged then host:ClickCompassMarker(self) end
    end)
    marker:SetScript("OnDragStart", function(self)
        local frame = host.compassFrame
        if frame and addon:GetSetting("compassLocked") ~= true then
            self.dragged = true
            frame:GetScript("OnDragStart")(frame)
        end
    end)
    marker:SetScript("OnDragStop", function() if host.compassFrame then host.compassFrame:StopDragging() end end)
    -- Only the icon hit boxes consume clicks; the locked heading line stays
    -- click-through. Set these after scripts, which can enable mouse input.
    marker:EnableMouse(true)
    marker:EnableMouseMotion(true)
    marker:SetPropagateMouseClicks(false)
end

local function AssignTooltip(marker, targets)
    marker.tooltipTargets = targets
    local count = #targets
    if count > 1 and not marker.count then
        marker.count = host.Skin.Theme.FontString(marker, "OVERLAY", "GameFontHighlightSmall")
        marker.count:SetPoint("BOTTOMRIGHT", 3, -3)
        host:StyleNavigationText(marker.count)
    end
    if marker.count then marker.count:SetText(count > 1 and tostring(count) or "") end
    if GameTooltip and GameTooltip:IsOwned(marker) and GetTime() - (marker.tooltipUpdated or 0) >= .2 then
        host:ShowCompassTooltip(marker)
    end
end

function host:RefreshCompassQuests()
    local points, seen = {}, {}
    local ok, ids = pcall(addon.GetCompassQuestIDs)
    for _, id in ipairs(ok and ids or {}) do
        id = addon:ReadableNumber(id)
        if id and not seen[id] then
            seen[id] = true
            local located, map, x, y = pcall(addon.ResolveQuestWaypoint, addon, id)
            map, x, y = addon:ReadableNumber(map), addon:ReadableNumber(x), addon:ReadableNumber(y)
            if located and map and map > 0 and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                local named, title = pcall(function() return C_QuestLog.GetTitleForQuestID(id) end)
                if not named or (issecretvalue and issecretvalue(title)) or type(title) ~= "string" then title = "Quest " .. id end
                points[#points + 1] = { questID = id, map = map, x = x, y = y, title = title, selected = false }
            end
        end
    end
    self.compassQuestPoints, self.compassQuestDirty = points, nil
    self.compassQuestVectors = .2
end

function host:LayoutCompassQuests(frame, facing, elapsed, active, activeDelta)
    local primary = {}
    if active then
        primary[1] = { title = active.routeTitle or active.title, questID = active.questID, corpse = active.corpse,
            point = not active.corpse and (addon:GetActiveWaypoint() or addon.questTarget) or nil,
            distance = addon:ReadableNumber(active.distance), selected = true,
            behind = activeDelta and math.abs(activeDelta) > PI / 2 }
    end
    frame.questMarkers = frame.questMarkers or {}
    local showQuests = addon:GetSetting("compassShowQuests") ~= false
    self.compassQuestScan = (self.compassQuestScan or 1) + elapsed
    if showQuests and (self.compassQuestDirty or self.compassQuestScan >= 1) then
        self.compassQuestScan = 0
        self:RefreshCompassQuests()
    end
    self.compassQuestVectors = (self.compassQuestVectors or .2) + elapsed
    if showQuests and self.compassQuestVectors >= .2 then
        self.compassQuestVectors = 0
        for _, point in ipairs(self.compassQuestPoints or {}) do
            local ok, bearing, distance = pcall(addon.VectorToPoint, addon, point)
            point.bearing = ok and addon:ReadableNumber(bearing) or nil
            point.distance = ok and addon:ReadableNumber(distance) or nil
        end
    end
    local width = frame:GetWidth()
    local function X(delta) return math.max(-width / 2, math.min(width / 2, delta * width / PI)) end
    local primaryX = activeDelta and X(activeDelta)
    local entries = {}
    local targets = {}
    if showQuests then for _, point in ipairs(self.compassQuestPoints or {}) do targets[#targets + 1] = point end end
    for _, point in ipairs(self:GetCompassPlaces(elapsed)) do targets[#targets + 1] = point end
    for _, point in ipairs(targets) do
        if point.bearing and (not point.questID or not active or point.questID ~= active.questID) then
            local delta = self:CompassOffset(point.bearing, facing)
            local x = X(delta)
            point.behind = math.abs(delta) > PI / 2
            if primaryX and math.abs(x - primaryX) < 26 then
                primary[#primary + 1] = point
            else entries[#entries + 1] = { x = x, target = point } end
        end
    end
    AssignTooltip(frame.marker, primary)
    table.sort(entries, function(a, b)
        if a.x == b.x then return tostring(a.target.questID or a.target.placeID) < tostring(b.target.questID or b.target.placeID) end
        return a.x < b.x
    end)
    -- Cluster overlapping bearings. The badge and tooltip expose every
    -- quest in that direction instead of hiding icons beneath one another.
    local groups = {}
    for _, entry in ipairs(entries) do
        local group = groups[#groups]
        if not group or entry.x - group.x >= 26 then
            group = { x = entry.x, target = entry.target, targets = {} }
            groups[#groups + 1] = group
        end
        group.targets[#group.targets + 1] = entry.target
    end
    for index, group in ipairs(groups) do
        local marker = frame.questMarkers[index]
        if not marker then marker = self:CreateCompassMarker(frame); frame.questMarkers[index] = marker end
        self:UpdateCompassMarker(marker, group.target, elapsed)
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", frame, "CENTER", group.x, 0)
        marker:SetAlpha(group.target.behind and .55 or .9)
        marker:Show()
        AssignTooltip(marker, group.targets)
    end
    for index = #groups + 1, #frame.questMarkers do frame.questMarkers[index]:Hide() end
end

function host:InitializeCompassQuests()
    local events = CreateFrame("Frame")
    self.compassQuestEvents = events
    for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function() host.compassQuestDirty = true end)
    self.compassQuestDirty = true
end

addon.config.defaults.compassShowQuests = true
table.insert(host.settingsSpec.entries, { key = "compassShowQuests", label = "Show other quests", section = "compass", order = 7,
    type = "toggle", desc = "Show located quests from your whole quest log. Click a marker to route there; numbered groups open a destination picker.",
    get = function() return addon:GetSetting("compassShowQuests") end,
    set = function(_, value)
        addon:SetSetting("compassShowQuests", value)
        host.compassQuestDirty = true
        host:UpdateCompass(0)
    end })
