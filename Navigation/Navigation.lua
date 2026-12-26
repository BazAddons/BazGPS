-- SPDX-License-Identifier: MIT
local addon = BazGPS:GetModule("GPS")
local function ValidNumber(n) return addon:ReadableNumber(n) ~= nil end

function addon:WaypointStore()
    local sets = self:GetSetting("waypointSets")
    if not sets then sets = {}; self:SetSetting("waypointSets", sets) end
    local key = (GetRealmName() or "") .. ":" .. (UnitName("player") or "")
    if not sets[key] then sets[key] = { points = {}, nextID = 1 } end
    return sets[key]
end

function addon:CurrentPosition()
    local map = C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    if pos then
        local x, y = pos:GetXY()
        if ValidNumber(x) and ValidNumber(y) then return map, x, y end
    end
end

local function SetNativeQuest(id)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID
        and (C_SuperTrack.GetSuperTrackedQuestID() or 0) ~= id then
        C_SuperTrack.SetSuperTrackedQuestID(id)
    end
end

-- A destination you choose while dead replaces the corpse guidance.
local function ChoseWhileDead()
    if BazGPS.OverrideCorpse then BazGPS:OverrideCorpse(true) end
end

function addon:ActivateWaypoint(point)
    ChoseWhileDead()
    self:WaypointStore().active = point.id
    self.questID, self.questTarget, self.questExplicit = nil, nil, nil
    self.navigationMuted, self.previewing = false, false
    SetNativeQuest(0)
    self:RefreshNavigation()
end

function addon:AddWaypoint(map, x, y, title, activate, icon)
    if not (tonumber(map) and C_Map.GetMapInfo(map) and ValidNumber(x) and ValidNumber(y)
        and x >= 0 and x <= 1 and y >= 0 and y <= 1) then
        self:Print("A waypoint needs a valid map and coordinates between 0 and 100.")
        return
    end
    local store = self:WaypointStore()
    local id = store.nextID
    store.nextID = id + 1
    local point = { id = id, map = map, x = x, y = y, title = title and title ~= "" and title or "Waypoint", icon = icon }
    store.points[#store.points + 1] = point
    if activate ~= false then
        self:ActivateWaypoint(point)
    else
        self:RefreshNavigation()
    end
    return point
end

function addon:GetActiveWaypoint()
    local store = self:WaypointStore()
    if not store.active then return end
    for _, p in ipairs(store.points) do if p.id == store.active then return p end end
end

function addon:RemoveWaypoint(point)
    local store = self:WaypointStore()
    for i = #store.points, 1, -1 do
        if store.points[i] == point then table.remove(store.points, i) end
    end
    if point and store.active == point.id then store.active = nil end
    self:RefreshNavigation()
end

function addon:ClearNavigation(remove)
    local point = self:GetActiveWaypoint()
    self:WaypointStore().active = nil
    if remove and point then self:RemoveWaypoint(point) end
    self.questID, self.questTarget, self.previewing = nil, nil, false
    self.questExplicit = nil
    self.navigationMuted = true
    ChoseWhileDead()
    SetNativeQuest(0)
    self:RefreshNavigation()
end

-- Blizzard world coordinates use north and west, in yards on one instance.
function addon.WorldCoordinates(map, x, y)
    if not map or not C_Map or not C_Map.GetWorldPosFromMapPos then return end
    local ok, instance, point = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not ok or not ValidNumber(instance) or (issecretvalue and issecretvalue(point)) or not point then return end
    local read, north, west = pcall(point.GetXY, point)
    if read and ValidNumber(north) and ValidNumber(west) then return instance, north, west end
end

function addon:PlayerWorldPosition()
    return self.WorldCoordinates(self:CurrentPosition())
end

function addon:VectorFromPosition(point, instance, north, west)
    if not instance then return end
    local destInstance, destNorth, destWest = self.WorldCoordinates(point.map, point.x, point.y)
    if destInstance ~= instance then return end
    local dx, dy = destNorth - north, destWest - west
    return math.atan2(dy, dx), math.sqrt(dx * dx + dy * dy)
end

function addon:VectorToPoint(point)
    return self:VectorFromPosition(point, self:PlayerWorldPosition())
end

function addon:SelectClosest()
    local closest, distance
    local points = self:WaypointStore().points
    if #points > 0 then
        local instance, north, west = self:PlayerWorldPosition()
        for _, point in ipairs(points) do
            local _, d = self:VectorFromPosition(point, instance, north, west)
            if d and (not distance or d < distance) then closest, distance = point, d end
        end
    end
    if not closest then self:Print("No saved waypoint is reachable on this continent."); return end
    self:ActivateWaypoint(closest)
end

function addon:SaveCurrentPosition(title)
    local map, x, y = self:CurrentPosition()
    if not map then self:Print("Your map position is not available here."); return end
    return self:AddWaypoint(map, x, y, title and title ~= "" and title or "Wayback")
end

function addon:ResolveQuestWaypoint(questID)
    if not questID or questID == 0 then return end
    if C_QuestLog.GetNextWaypoint then
        local m, x, y = C_QuestLog.GetNextWaypoint(questID)
        if m and x and y and m > 0 then return m, x, y end
    end
    local map = GetQuestUiMapID and GetQuestUiMapID(questID)
    if map and map > 0 and C_QuestLog.GetQuestsOnMap then
        for _, info in ipairs(C_QuestLog.GetQuestsOnMap(map) or {}) do
            if info.questID == questID and info.x and info.y then return map, info.x, info.y end
        end
    end
end

function addon:TrackQuest(questID, explicit)
    self.questID = questID and questID > 0 and questID or nil
    self.questExplicit = self.questID and explicit ~= false or nil
    if explicit ~= false then ChoseWhileDead() end
    self.questTarget = nil
    self:WaypointStore().active = nil
    self.navigationMuted, self.previewing = false, false
    if explicit ~= false then SetNativeQuest(self.questID or 0) end
    self:UpdateQuestTarget()
    self:RefreshNavigation()
end

function addon:FollowSuperTrackedQuest(questID)
    questID = questID and questID > 0 and questID or nil
    -- SUPER_TRACKING_CHANGED also fires for non-quest targets and for our own writes.
    if questID == self.questID then
        if questID and self.questTarget and not self.questTarget.map then
            self:UpdateQuestTarget()
            self:RefreshNavigation()
        end
        return
    end
    local replacing = self.questExplicit or self:WaypointStore().active or self.navigationMuted
    self:TrackQuest(questID, not not replacing)
end

-- The zone a quest belongs to, when the game gives no spot for it (kill
-- or gather quests often have none): the quest's map, or else the zone
-- heading it sits under in the quest log.
function addon:QuestZone(questID)
    local map = GetQuestUiMapID and GetQuestUiMapID(questID)
    local info = map and map > 0 and C_Map.GetMapInfo(map)
    if info and info.name and info.name ~= "" then return info.name, map end
    local index = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID)
    if not (index and C_QuestLog.GetInfo) then return end
    for i = index, 1, -1 do
        local entry = C_QuestLog.GetInfo(i)
        if entry and entry.isHeader then return entry.title end
    end
end

-- Auto-tracking can precede both the quest POI and the next waypoint.
-- Retry on the existing arrow update loop, without changing native tracking.
local retryDelays = { .25, .5, 1, 2, 4, 8 }
function addon:UpdateQuestTarget()
    if not self.questID then return end
    local map, x, y = self:ResolveQuestWaypoint(self.questID)
    local zone, zoneMap = self:QuestZone(self.questID)
    local old = self.questTarget
    local target = { map = map, x = x, y = y, zone = zone, zoneMap = zoneMap,
        title = C_QuestLog.GetTitleForQuestID(self.questID) or "Quest" }
    if not map then
        target.attempt = old and old.attempt or 1
        local delay = retryDelays[target.attempt]
        if delay then target.retryAt = old and old.retryAt or GetTime() + delay end
    end
    self.questTarget = target
end

-- What to say when there's no direction to point: where it is, as near
-- as we know.
function addon:WhereText(point)
    local zone = point.zone
    if not zone and point.map then
        local info = C_Map.GetMapInfo(point.map)
        zone = info and info.name
    end
    if not zone or zone == "" then return "No location given" end
    local here = C_Map.GetBestMapForUnit("player")
    local hereInfo = here and C_Map.GetMapInfo(here)
    local inZone = here and (here == point.zoneMap or here == point.map or (hereInfo and hereInfo.name == zone))
    if inZone and not point.x then return "Somewhere in " .. zone .. ", no exact spot" end
    return "In " .. zone
end

function addon:RefreshNavigation()
    local f = self.frame
    if not f then return end
    if self.previewing then
        if BazGPS.Routes then BazGPS.Routes:Stop() end
        self:RefreshArrowText()
        f:Show()
        return
    end
    local host = BazGPS
    local corpse = host.GuidingToCorpse and host:GuidingToCorpse() and host:GetCompassCorpse(.05)
    if corpse then
        -- Release moves the player to the graveyard. Route from there using
        -- the planner's ghost rules, without replacing the saved destination.
        local target = { title = corpse.title, bearing = corpse.bearing, distance = corpse.distance }
        if host.Routes then
            local ghost = UnitIsGhost and UnitIsGhost("player")
            if not (issecretvalue and issecretvalue(ghost)) and ghost then
                target = host.Routes:Target(corpse, target)
            elseif host.Routes.key then
                host.Routes:Stop()
            end
        end
        target.corpse = true
        self.displayTarget = target
        f:Show()
        self:RefreshArrowText()
        return
    end
    local quest = self.questTarget
    if quest and quest.retryAt and GetTime() >= quest.retryAt then
        quest.attempt, quest.retryAt = quest.attempt + 1, nil
        self:UpdateQuestTarget()
    end
    local point = self:GetActiveWaypoint() or (self.questExplicit and self.questTarget)
    local target
    if not self.navigationMuted then
        if not point then
            target = self:GetProviderTarget()
            if not target then point = self.questTarget end
        end
        if point then
            local bearing, distance
            if point.map then bearing, distance = self:VectorToPoint(point) end
            target = { title = point.title, bearing = bearing, distance = distance, pinIcon = point.icon,
                questID = point == self.questTarget and self.questID or nil,
                status = not bearing and self:WhereText(point) or nil }
            if BazGPS.Routes then target = BazGPS.Routes:Target(point, target) end
        end
    end
    if BazGPS.Routes and (not point or self.navigationMuted) then BazGPS.Routes:Stop() end
    self.displayTarget = target
    if not target then f:Hide(); return end
    f:Show()
    self:RefreshArrowText()
end

function addon:InitializeNavigation()
    self.navigationReady = true
    self:CreateNavigationFrame()
    self:RegisterWaypointCommands()
    local events = CreateFrame("Frame")
    self.navigationEvents = events
    for _, event in ipairs({ "SUPER_TRACKING_CHANGED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED",
        "QUEST_POI_UPDATE", "QUEST_ACCEPTED", "QUEST_DATA_LOAD_RESULT" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, id)
        if event == "SUPER_TRACKING_CHANGED" then
            if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
                self:FollowSuperTrackedQuest(C_SuperTrack.GetSuperTrackedQuestID())
            end
        elseif (event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED") and id == self.questID then
            self:TrackQuest(nil)
        elseif event == "QUEST_LOG_UPDATE" or (self.questID and (event == "QUEST_POI_UPDATE" or id == self.questID)) then
            self:UpdateQuestTarget()
        end
    end)
    if self:GetActiveWaypoint() then
        SetNativeQuest(0)
    elseif C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        self:FollowSuperTrackedQuest(C_SuperTrack.GetSuperTrackedQuestID())
    end
    self:RefreshNavigation()
end
