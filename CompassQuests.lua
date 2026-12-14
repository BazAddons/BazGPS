-- SPDX-License-Identifier: GPL-2.0-or-later
local host = BazGPS
local addon = host:GetModule("GPS")
local PI = math.pi

-- The game won't let addons change how a button passes clicks on while
-- you're in combat, and compass markers are made whenever a new quest
-- point appears, combat or not. A new button already keeps its clicks,
-- so in combat the setting simply waits until combat ends.
local waitingMarkers = {}
local combatWatch = CreateFrame("Frame")
host.compassCombatWatch = combatWatch
combatWatch:SetScript("OnEvent", function(self)
    for marker in pairs(waitingMarkers) do marker:SetPropagateMouseClicks(false) end
    wipe(waitingMarkers)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
end)

local function KeepClicks(marker)
    if InCombatLockdown() then
        waitingMarkers[marker] = true
        combatWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        marker:SetPropagateMouseClicks(false)
    end
end

function host:EnableCompassTooltip(marker)
    local function HideTooltip(self)
        host:HideCompassPreview(self)
    end
    marker:SetScript("OnEnter", function(self) host:BeginCompassPreview(self) end)
    marker:SetScript("OnLeave", HideTooltip)
    marker:SetScript("OnHide", function(self)
        HideTooltip(self)
        if self.dragged and host.compassFrame then host.compassFrame:StopDragging() end
    end)
    marker:RegisterForClicks("LeftButtonUp")
    marker:RegisterForDrag("LeftButton")
    marker:SetScript("OnMouseDown", function(self) self.dragged = nil; host:HideCompassPreview() end)
    marker:SetScript("OnClick", function(self)
        if not self.dragged then host:ClickCompassMarker(self) end
    end)
    marker:SetScript("OnDragStart", function(self)
        local frame = host.compassFrame
        if frame and addon:GetSetting("compassLocked") ~= true then
            host:HideCompassPreview()
            self.dragged = true
            frame:GetScript("OnDragStart")(frame)
        end
    end)
    marker:SetScript("OnDragStop", function() if host.compassFrame then host.compassFrame:StopDragging() end end)
    -- Only the icon hit boxes consume clicks; the locked heading line stays
    -- click-through. Set these after scripts, which can enable mouse input.
    marker:EnableMouse(true)
    marker:EnableMouseMotion(true)
    KeepClicks(marker)
end

local function AssignTooltip(marker, targets)
    marker.tooltipTargets = targets
    local count = #targets
    if count > 1 and not marker.count then
        marker.count = host.Skin.Theme.FontString(marker, "OVERLAY", "GameFontHighlightSmall")
        marker.count:SetPoint("BOTTOMRIGHT", 3, -3)
        host:StyleNavigationText(marker.count)
    end
    if marker.count and marker.targetCount ~= count then
        marker.count:SetText(count > 1 and tostring(count) or "")
    end
    marker.targetCount = count
end

local function MatchesQuestFilter(id, filter)
    if filter == "all" then return true end
    if not C_QuestLog then return false end
    local query = C_QuestLog.IsComplete
    if filter == "watched" then query = C_QuestLog.GetQuestWatchType or C_QuestLog.IsQuestWatched end
    if not query then return false end
    local ok, value = pcall(query, id)
    if not ok or (issecretvalue and issecretvalue(value)) then return false end
    -- QuestWatchType.Automatic is zero and still represents a watched quest.
    return value == true or (filter == "watched" and type(value) == "number")
end

function host:RefreshCompassQuests()
    local points, seen = {}, {}
    local filter = addon:GetSetting("compassQuestFilter")
    local ok, ids = pcall(addon.GetCompassQuestIDs)
    for _, id in ipairs(ok and ids or {}) do
        id = addon:ReadableNumber(id)
        if id and not seen[id] and MatchesQuestFilter(id, filter) then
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

local function LeftToRight(a, b)
    if a.compassX ~= b.compassX then return a.compassX < b.compassX end
    return tostring(a.questID or a.placeID) < tostring(b.questID or b.placeID)
end

-- Which icon a stack of overlapping markers shows. Lower comes first.
-- Without a fixed order the stack showed whichever was a fraction of a
-- pixel further left, and two places at the same spot traded places as
-- you moved, flickering between their icons.
local PRECEDENCE = {
    corpse = 0.4, graveyard = 0.5, quest = 1, party = 1.5, dungeon = 2, flight = 3,
    class = 4, profession = 5, trainer = 6,
    inn = 7, bank = 8, auction = 9, mailbox = 10,
    repair = 11, stable = 12, reagent = 13, vendor = 14, battlemaster = 15,
    service = 16,
}
local function Rank(point)
    if point.questID then return PRECEDENCE.quest end
    return PRECEDENCE[point.placeKind] or 50
end
local function Precedence(a, b)
    local ra, rb = Rank(a), Rank(b)
    if ra ~= rb then return ra < rb end
    if a.distance and b.distance and a.distance ~= b.distance then return a.distance < b.distance end
    return tostring(a.questID or a.placeID) < tostring(b.questID or b.placeID)
end

local function MarkerX(delta, width, showOffscreen)
    if not delta or (not showOffscreen and math.abs(delta) > PI / 2) then return end
    return math.max(-width / 2, math.min(width / 2, delta * width / PI))
end

function host:LayoutCompassQuests(frame, facing, elapsed, active, activeDelta, activePoint)
    local primary = {}
    local width = frame:GetWidth()
    local showOffscreen = addon:GetSetting("compassOffscreenMarkers")
    local primaryX = MarkerX(activeDelta, width, showOffscreen)
    frame.marker:SetShown(primaryX ~= nil)
    if primaryX then
        frame.marker:ClearAllPoints()
        frame.marker:SetPoint("CENTER", frame, "CENTER", primaryX, 0)
        frame.marker:SetAlpha(math.abs(activeDelta) > PI / 2 and .55 or 1)
        primary[1] = { title = active.routeTitle or active.title, questID = active.questID, corpse = active.corpse,
            point = activePoint,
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
    if showQuests and self.compassQuestVectors >= .2 and self.compassQuestPoints and #self.compassQuestPoints > 0 then
        self.compassQuestVectors = 0
        local located, instance, north, west = pcall(addon.PlayerWorldPosition, addon)
        for _, point in ipairs(self.compassQuestPoints) do
            point.bearing, point.distance = addon:VectorFromPosition(point, located and instance, north, west)
        end
    end
    local entries = {}
    -- Scans replace point tables and clustering recycles buttons. Keep motion
    -- with the destination across both, and drop it when it leaves the line.
    local previousMotions = frame.targetMotions or {}
    local motions = {}
    frame.targetMotions = motions
    local function Place(point)
        if point.bearing and (not point.questID or not active or point.questID ~= active.questID) then
            local id = point.questID or point.placeID
            local motion = previousMotions[id] or {}
            motions[id] = motion
            local bearing = self:CompassBearing(motion, point.bearing, elapsed, .2)
            local delta = self:CompassOffset(bearing, facing)
            local x = MarkerX(delta, width, showOffscreen)
            if not x then return end
            point.behind = math.abs(delta) > PI / 2
            if primaryX and math.abs(x - primaryX) < 26 then
                primary[#primary + 1] = point
            else
                point.compassX = x
                entries[#entries + 1] = point
            end
        end
    end
    if showQuests then
        local range = self:GetCompassRange()
        for _, point in ipairs(self.compassQuestPoints or {}) do
            if point.distance and point.distance <= range then Place(point) end
        end
    end
    for _, point in ipairs(self:GetCompassPlaces(elapsed)) do Place(point) end
    -- Pointed somewhere else while dead: the gravestone stays on the line,
    -- and clicking it points back at the body.
    local corpse = self.compassCorpse
    if corpse and not self:GuidingToCorpse() and not (active and active.corpse) then
        corpse.placeID, corpse.placeKind = "corpse", "corpse"
        Place(corpse)
    end
    AssignTooltip(frame.marker, primary)
    table.sort(entries, LeftToRight)
    -- Cluster overlapping bearings. The badge and tooltip expose every
    -- quest in that direction instead of hiding icons beneath one another.
    local used, i = 0, 1
    while i <= #entries do
        local first = entries[i]
        local targets = {}
        repeat
            targets[#targets + 1] = entries[i]
            i = i + 1
        until not entries[i] or entries[i].compassX - first.compassX >= 26
        used = used + 1
        local marker = frame.questMarkers[used]
        if not marker then marker = self:CreateCompassMarker(frame); frame.questMarkers[used] = marker end
        -- The stack sits where its leftmost marker is, but shows the icon
        -- that comes first in PRECEDENCE, and lists the rest in that order.
        table.sort(targets, Precedence)
        self:UpdateCompassMarker(marker, targets[1], elapsed)
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", frame, "CENTER", first.compassX, 0)
        marker:SetAlpha(targets[1].behind and .55 or .9)
        marker:Show()
        AssignTooltip(marker, targets)
    end
    for index = used + 1, #frame.questMarkers do frame.questMarkers[index]:Hide() end
end

function host:InitializeCompassQuests()
    local events = CreateFrame("Frame")
    self.compassQuestEvents = events
    for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function() host.compassQuestDirty = true end)
    self.compassQuestDirty = true
end
