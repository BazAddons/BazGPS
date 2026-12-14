-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local host = BazGPS
local addon = host:GetModule("GPS")
local dungeons = private.CompassDungeons or {}
private.CompassDungeons = nil
local serviceTypes = private.CompassServiceTypes
local labels = { flight = "Flight master", dungeon = "Dungeon entrance", service = "Guard directions", waypoint = "Saved waypoint",
    graveyard = "Graveyard", party = "Party member", raid = "Raid member" }
for kind, info in pairs(serviceTypes) do labels[kind] = info.label end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end
local function Text(value)
    if not (issecretvalue and issecretvalue(value)) and type(value) == "string" then return value end
end
local function XY(position)
    if not position or (issecretvalue and issecretvalue(position)) then return end
    local ok, x, y = pcall(position.GetXY, position)
    if ok then return addon:ReadableNumber(x), addon:ReadableNumber(y) end
end
local World = addon.WorldCoordinates
local function Dead()
    local dead = SafeCall(UnitIsDeadOrGhost, "player")
    return dead == true
end
local function PlayerMaps()
    local maps, seen = {}, {}
    local map = addon:ReadableNumber(SafeCall(C_Map.GetBestMapForUnit, "player"))
    while map and map > 0 and not seen[map] and #maps < 8 do
        seen[map] = true
        maps[#maps + 1] = map
        local info = SafeCall(C_Map.GetMapInfo, map)
        if not info or (Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Continent) then break end
        map = addon:ReadableNumber(info.parentMapID)
    end
    return maps
end

function host:RefreshCompassPlaces()
    local points, seen, nativeDungeons, nativeServices = {}, {}, {}, {}
    local flights, entrances = addon:GetSetting("compassFlights"), addon:GetSetting("compassDungeons")
    local guards, pins = addon:GetSetting("compassServices"), addon:GetSetting("compassSavedPins")
    local graveyards = addon:GetSetting("compassGraveyards") and Dead()
    local enabled = {}
    for kind, info in pairs(serviceTypes) do
        if addon:GetSetting(info.key) then enabled[kind] = true end
    end
    if not (flights or entrances or guards or pins or graveyards or next(enabled)) then
        self.compassPlacePoints, self.compassPlaceVisible, self.compassPlaceDirty = points, points, nil
        return
    end
    local maps = PlayerMaps()
    local function Add(map, info, kind, id, fromDirectory)
        if type(info) ~= "table" then return end
        local x, y = XY(info.position)
        local title = Text(info.name)
        if not x or not y or x < 0 or x > 1 or y < 0 or y > 1 or not title then return end
        local instance, north, west = World(map, x, y)
        if not instance then return end
        if fromDirectory then
            for _, poi in ipairs(nativeServices[kind] or {}) do
                if poi.instance == instance and (kind == "mailbox" or poi.title == title)
                    and (poi.north - north)^2 + (poi.west - west)^2 < 20^2 then
                    if info.classToken then poi.classToken = info.classToken end
                    if info.professionToken then poi.professionToken = info.professionToken end
                    return
                end
            end
        end
        local key = kind .. ":" .. tostring(id or (map .. ":" .. title))
        if seen[key] then return end
        seen[key] = true
        local point = { placeID = key, placeKind = kind, category = labels[kind], title = title, map = map, x = x, y = y,
            selected = false, instance = instance, north = north, west = west, classToken = Text(info.classToken),
            professionToken = Text(info.professionToken),
            atlas = Text(info.atlasName), textureIndex = addon:ReadableNumber(info.textureIndex), note = Text(info.note) }
        points[#points + 1] = point
        if kind == "dungeon" then nativeDungeons[#nativeDungeons + 1] = point end
        return point
    end
    local unlearnedOnly = addon:GetSetting("compassFlightFilter") == "unlearned"
    local faction = SafeCall(UnitFactionGroup, "player")
    local factions = Enum and Enum.FlightPathFaction or {}
    local saved = (guards or pins) and addon:WaypointStore()
    if guards and type(saved.services) ~= "table" then saved.services = {} end
    local guardSeen = {}
    for _, map in ipairs(maps) do
        if flights and C_TaxiMap then
            for _, info in ipairs(SafeCall(C_TaxiMap.GetTaxiNodesForMap, map) or {}) do
                local side = addon:ReadableNumber(info.faction)
                local allowed = not side or not ((factions.Horde and side == factions.Horde and faction ~= "Horde")
                    or (factions.Alliance and side == factions.Alliance and faction ~= "Alliance"))
                if allowed then
                    local id = addon:ReadableNumber(info.nodeID)
                    local undiscovered = info.isUndiscovered
                    if issecretvalue and issecretvalue(undiscovered) then undiscovered = nil end
                    if undiscovered == nil and host.Routes and id then
                        local learned = host.Routes.engine.FlightKnowledge:IsFound("TAXI_" .. id)
                        if learned ~= nil then undiscovered = not learned end
                    end
                    if not unlearnedOnly or undiscovered == true then
                        local point = Add(map, info, "flight", id)
                        if point and undiscovered then point.note = "Not learned" end
                    end
                end
            end
        end
        if entrances and C_EncounterJournal then
            for _, info in ipairs(SafeCall(C_EncounterJournal.GetDungeonEntrancesForMap, map) or {}) do
                Add(map, info, "dungeon", addon:ReadableNumber(info.areaPoiID))
            end
        end
        if next(enabled) and C_AreaPoiInfo then
            for _, id in ipairs(SafeCall(C_AreaPoiInfo.GetAreaPOIForMap, map) or {}) do
                id = addon:ReadableNumber(id)
                local info = id and SafeCall(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
                local atlas = info and Text(info.atlasName)
                local kind = atlas and self:CompassServiceKind(atlas)
                if enabled[kind] then
                    local point = Add(map, info, kind, "poi:" .. id)
                    if point then
                        if kind == "profession" then point.trainerDescription = Text(info.description) end
                        if kind == "class" and not point.classToken then
                            point.classToken = self:CompassTrainerClass(point.title, atlas)
                                or (Text(info.description) and self:CompassTrainerClass(info.description, atlas))
                        end
                        nativeServices[kind] = nativeServices[kind] or {}
                        table.insert(nativeServices[kind], point)
                    end
                end
            end
        end
        if graveyards and C_DeathInfo then
            for _, info in ipairs(SafeCall(C_DeathInfo.GetGraveyardsForMap, map) or {}) do
                if type(info) == "table" then
                    local id = addon:ReadableNumber(info.graveyardID) or addon:ReadableNumber(info.areaPoiID)
                    Add(map, { name = Text(info.name) or "Graveyard", position = info.position,
                        textureIndex = info.textureIndex }, "graveyard", id)
                end
            end
        end
        if guards then
            -- Guard directions use the exact native position and POI icon.
            -- Remember them per character; never open gossip or choose options.
            local id = C_GossipInfo and addon:ReadableNumber(SafeCall(C_GossipInfo.GetPoiForUiMapID, map))
            local info = id and SafeCall(C_GossipInfo.GetPoiInfo, map, id)
            if info and not guardSeen[id] then
                local point = Add(map, info, "service", "guard:" .. id)
                if point then
                    guardSeen[id] = true
                    local x, y = XY(info.position)
                    local found
                    for _, entry in ipairs(saved.services) do if entry.id == id then found = entry; break end end
                    if not found then
                        if #saved.services >= 200 then table.remove(saved.services, 1) end
                        found = {}; saved.services[#saved.services + 1] = found
                    end
                    found.id, found.map, found.x, found.y, found.title = id, map, x, y, point.title
                    found.textureIndex = point.textureIndex
                end
            end
        end
    end
    if next(enabled) then self:CollectCompassServices(maps, enabled, faction, Add) end
    if pins then
        for _, entry in ipairs(saved.points) do
            if entry.id ~= saved.active and addon:ReadableNumber(entry.map)
                and addon:ReadableNumber(entry.x) and addon:ReadableNumber(entry.y) then
                local point = Add(entry.map, { name = entry.title, position = CreateVector2D(entry.x, entry.y) }, "waypoint", entry.id)
                if point then point.savedID, point.pinIcon = entry.id, entry.icon end
            end
        end
    end
    if guards then
        for _, entry in ipairs(saved.services) do
            local map, x, y = addon:ReadableNumber(entry.map), addon:ReadableNumber(entry.x), addon:ReadableNumber(entry.y)
            if map and x and y then
                Add(map, { name = Text(entry.title), position = CreateVector2D(x, y), textureIndex = entry.textureIndex },
                    "service", "guard:" .. tostring(entry.id))
            end
        end
    end
    if entrances then
        -- Forever has entrances not supplied by the Encounter Journal API.
        for index, entry in ipairs(dungeons) do
            local instance, north, west = entry[1], entry[2], entry[3]
            if entry.map then instance, north, west = World(entry.map, north, west) end
            if instance then
                local duplicate = false
                for _, point in ipairs(nativeDungeons) do
                    if point.instance == instance and (point.north - north)^2 + (point.west - west)^2 < 100^2 then duplicate = true; break end
                end
                if not duplicate then
                    local names, raid = {}, false
                    for _, wing in ipairs(entry[4]) do names[#names + 1] = wing[2]; raid = raid or wing[3] end
                    points[#points + 1] = { placeID = "entrance:" .. index, placeKind = "dungeon", category = "Dungeon entrance",
                        map = entry.map, x = entry.map and entry[2], y = entry.map and entry[3],
                        title = table.concat(names, " / "), selected = false, instance = instance, north = north, west = west,
                        atlas = raid and "Raid" or "Dungeon" }
                end
            end
        end
    end
    self.compassPlacePoints = self:FilterCompassTrainers(points,
        enabled.class and addon:GetSetting("compassMyClassOnly"), enabled.profession and addon:GetSetting("compassMyProfessionsOnly"))
    self.compassPlaceDirty = nil
    self.compassPlaceVectors = .2
end

-- Your group, located afresh on every compass update since they move.
-- The game only answers for the map you are on, and not in instances.
local partyPoints = {}
local function GroupUnits()
    local units = {}
    if SafeCall(IsInRaid) then
        for i = 1, 40 do units[#units + 1] = "raid" .. i end
    elseif SafeCall(IsInGroup) then
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    return units
end
function host:CollectCompassParty()
    for i = #partyPoints, 1, -1 do partyPoints[i] = nil end
    if not addon:GetSetting("compassParty") or not C_Map.GetPlayerMapPosition then return partyPoints end
    local units = GroupUnits()
    if #units == 0 then return partyPoints end
    local map = addon:ReadableNumber(SafeCall(C_Map.GetBestMapForUnit, "player"))
    if not map then return partyPoints end
    local raid = units[1] == "raid1"
    for _, unit in ipairs(units) do
        if SafeCall(UnitExists, unit) and not SafeCall(UnitIsUnit, unit, "player") and SafeCall(UnitIsConnected, unit) ~= false then
            local x, y = XY(SafeCall(C_Map.GetPlayerMapPosition, map, unit))
            local name = Text(SafeCall(UnitName, unit))
            if x and y and name and (x ~= 0 or y ~= 0) then
                local instance, north, west = World(map, x, y)
                if instance then
                    -- UnitClass's class is its second answer, which SafeCall
                    -- (one answer) would drop.
                    local ok, _, class = pcall(UnitClass, unit)
                    if not ok then class = nil end
                    partyPoints[#partyPoints + 1] = { placeID = "party:" .. name, placeKind = "party",
                        category = raid and labels.raid or labels.party, title = name, map = map, x = x, y = y,
                        selected = false, instance = instance, north = north, west = west,
                        partyClass = Text(class), leader = SafeCall(UnitIsGroupLeader, unit) == true,
                        unit = unit, visible = SafeCall(UnitIsVisible, unit) == true }
                end
            end
        end
    end
    return partyPoints
end

function host:GetCompassPlaces(elapsed)
    self.compassPlaceScan = (self.compassPlaceScan or 2) + elapsed
    if self.compassPlaceDirty or self.compassPlaceScan >= 2 then
        self.compassPlaceScan = 0
        self:RefreshCompassPlaces()
    end
    local grouped = addon:GetSetting("compassParty") and (SafeCall(IsInGroup) or SafeCall(IsInRaid))
    if #self.compassPlacePoints == 0 and not grouped then
        self.compassPlaceVisible = self.compassPlacePoints
        return self.compassPlaceVisible
    end
    self.compassPlaceVectors = (self.compassPlaceVectors or .2) + elapsed
    if self.compassPlaceVectors >= .2 then
        self.compassPlaceVectors = 0
        local visible = {}
        local located, instance, north, west = pcall(addon.PlayerWorldPosition, addon)
        local range = self:GetCompassRange()
        local function Locate(point, anyRange)
            point.bearing, point.distance = nil, nil
            if located and instance and point.instance == instance then
                local dn, dw = point.north - north, point.west - west
                local distance = math.sqrt(dn * dn + dw * dw)
                if anyRange or distance <= range then
                    point.bearing, point.distance = math.atan2(dw, dn), distance
                    visible[#visible + 1] = point
                end
            end
        end
        for _, point in ipairs(self.compassPlacePoints or {}) do Locate(point) end
        -- Your group shows at any distance the game will locate them.
        if grouped then
            for _, point in ipairs(self:CollectCompassParty()) do Locate(point, true) end
        end
        table.sort(visible, function(a, b) if a.distance == b.distance then return a.placeID < b.placeID end; return a.distance < b.distance end)
        while #visible > 64 do table.remove(visible) end
        self.compassPlaceVisible = visible
    end
    return self.compassPlaceVisible or {}
end

function host:InitializeCompassPlaces()
    local events = CreateFrame("Frame")
    self.compassPlaceEvents = events
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
        "AREA_POIS_UPDATED", "TAXI_NODE_STATUS_CHANGED", "TAXIMAP_OPENED", "DYNAMIC_GOSSIP_POI_UPDATED", "SKILL_LINES_CHANGED",
        "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "GROUP_ROSTER_UPDATE" }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event)
        self.compassPlaceDirty = true
        if event == "DYNAMIC_GOSSIP_POI_UPDATED" and addon:GetSetting("compassServices") then self:RefreshCompassPlaces() end
    end)
    self.compassPlaceDirty = true
end
