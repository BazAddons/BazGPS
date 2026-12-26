-- SPDX-License-Identifier: MIT
local host = BazGPS
local addon = host:GetModule("GPS")

local function Dead()
    if not UnitIsDeadOrGhost then return false end
    local ok, value = pcall(UnitIsDeadOrGhost, "player")
    return ok and not (issecretvalue and issecretvalue(value)) and value == true
end

local function LocateCorpse()
    if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition) then return end
    local maps, seen = {}, {}
    local function AddMap(id)
        id = addon:ReadableNumber(id)
        if id and id > 0 and not seen[id] then seen[id] = true; maps[#maps + 1] = id end
    end
    AddMap(C_Map.GetBestMapForUnit("player"))
    AddMap(host.corpseDeathMap)
    -- A ghost may release into a different zone. Ask parent maps as well;
    -- Blizzard projects the corpse onto maps that contain its location.
    local index = 1
    while maps[index] and index <= 12 do
        local map = maps[index]
        local position = C_DeathInfo.GetCorpseMapPosition(map)
        if position then
            local x, y = position:GetXY()
            x, y = addon:ReadableNumber(x), addon:ReadableNumber(y)
            if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                return { map = map, x = x, y = y }
            end
        end
        local info = C_Map.GetMapInfo(map)
        if info then AddMap(info.parentMapID) end
        index = index + 1
    end
end

-- While you are dead the arrow and compass point at your corpse. Choosing
-- something else yourself - a waypoint, a quest, a compass marker - takes
-- over until you are alive again; clicking the gravestone goes back to it.
function host:GuidingToCorpse()
    return Dead() and not self.corpseOverride
end

function host:OverrideCorpse(on)
    if on and not Dead() then return end
    self.corpseOverride = on or nil
end

function host:GetCompassCorpse(elapsed)
    if not Dead() then self.compassCorpse = nil; return end
    self.corpseElapsed = (self.corpseElapsed or .2) + elapsed
    if self.corpseElapsed >= .2 then
        self.corpseElapsed = 0
        self.compassCorpse = nil
        local ok, point = pcall(LocateCorpse)
        if ok and point then
            local located, bearing, distance = pcall(addon.VectorToPoint, addon, point)
            bearing, distance = addon:ReadableNumber(bearing), addon:ReadableNumber(distance)
            if located and bearing and distance then
                self.compassCorpse = { title = CORPSE or "Corpse", corpse = true,
                    map = point.map, x = point.x, y = point.y,
                    bearing = bearing, distance = distance }
            end
        end
    end
    return self.compassCorpse
end

function host:InitializeCompassCorpse()
    local events = CreateFrame("Frame")
    self.corpseEvents = events
    for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_DEAD" then
            host.corpseDeathMap = addon:ReadableNumber(C_Map.GetBestMapForUnit("player"))
            host.corpseOverride = nil -- every death starts by pointing at the body
        elseif not Dead() then host.corpseDeathMap, host.corpseOverride = nil, nil end
        host.corpseElapsed = .2
        -- The arrow switches to or from the body at once.
        if addon.RefreshNavigation then addon:RefreshNavigation() end
        host:UpdateCompass(0)
    end)
end
