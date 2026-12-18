-- BazGPS integration tests: real engine, mocked client observations, no gameplay actions.
local routes = assert(BazGPS.Routes)
local engine, gps = routes.engine, BazGPS:GetModule("GPS")
local now, spells, items = 100, {}, {}
local mapID, x, y = 1453, .65, .68
local taxi, cooldown = false, false
function GetTime() return now end
function UnitClass() return "Druid", "DRUID" end
function UnitRace() return "Human", "Human", 1 end
function UnitLevel() return 30 end
function UnitFactionGroup() return "Alliance" end
function UnitIsGhost() return false end
function UnitOnTaxi() return taxi end
function IsPlayerSpell(id) return spells[id] or false end
function GetItemCount(id) return items[id] or 0 end
function GetBindLocation() return "Goldshire" end
function GetMoney() return 100000 end
function GetPlayerFacing() return 0 end
C_Spell = {
    GetSpellInfo = function(id) return { name = "Spell " .. id } end,
    GetSpellCooldown = function() return { startTime = cooldown and 90 or 0, duration = cooldown and 600 or 0 } end,
}
C_QuestLog.IsQuestFlaggedCompleted = function() return false end
C_Map.GetMapInfo = function(id) return { mapID=id, name="Map "..id, parentMapID=0 } end
C_Map.GetAreaInfo = function(id) if id == 87 then return "Goldshire" end end
C_Map.GetBestMapForUnit = function() return mapID end
C_Map.GetPlayerMapPosition = function() return CreateVector2D(x, y) end
C_Map.GetMapInfoAtPosition = nil
C_Map.GetWorldPosFromMapPos = function(id, pos)
    local px, py = pos:GetXY(); return id, CreateVector2D(-py*1700, -px*2500)
end
C_Map.GetMapPosFromWorldPos = function(id, pos, target)
    if id ~= target then return nil end
    local py, px = pos:GetXY(); return target, CreateVector2D(-px/2500, -py/1700)
end
engine.Geometry, engine.GeometryMeta, engine.GeometryPacked = nil, nil, nil
engine.TravelGraph.DistanceProvider = function(a, b)
    if a.mapID ~= b.mapID then return 3000 end
    return math.sqrt(((a.x-b.x)*2500)^2 + ((a.y-b.y)*1700)^2)
end
local function Finish()
    for i = 1, 150 do
        routes:Update()
        if not routes.worker then break end
    end
    assert(not routes.worker, "planner terminates")
    assert(not routes.lastError, routes.lastError)
    gps:RefreshNavigation()
end
local function HasMethod(plan, method)
    for _, step in ipairs(plan.steps) do if step.method == method then return true end end
    return false
end
BazGPSDB.routesEnabled = true
spells[18960] = true
local point = gps:AddWaypoint(1450, .45, .47, "Moonglade target")
local worker = routes.worker
for i = 1, 50 do gps:RefreshNavigation() end
assert(routes.worker == worker, "arrow refreshes do not rebuild route")
Finish()
assert(routes.plan and HasMethod(routes.plan, "teleport"), "learned usable teleport is selected")
assert(gps:GetActiveWaypoint() == point and point.map == 1450, "intermediate directions preserve final pin")
assert(gps.displayTarget.route and gps.displayTarget.routeTitle == point.title, "arrow receives route instruction")
assert(routes:Description():find("Moonglade target", 1, true), "itinerary retains destination")
BazGPS:ShowRoute()
assert(routes.window:IsShown() and routes.window.text:GetText():find("Moonglade target",1,true))

-- Drive the slash handler with the real Moonglade step. The ability lives
-- under UIParent, so alpha or visibility on the arrow alone cannot disable it.
do
    local f, plan = gps.frame, routes.plan
    local button = f.ability
    local function Active()
        assert(f:IsShown() and f:GetAlpha() == 1 and f.clearButton:IsShown())
        assert(button:IsShown() and button:GetAttribute("spell") == 18960 and button:GetAttribute("type") == "spell")
        assert(not f.arrow:IsShown() and gps:GetActiveWaypoint() == point, "spell and arrow overlap or lost pin")
    end
    local function Hidden()
        assert(f:GetAlpha() == 0 and not f.clearButton:IsShown() and not f:IsMouseEnabled())
        assert(not button:IsShown(), "hidden arrow left a live spell " .. tostring(button:GetAttribute("spell")))
        if not InCombatLockdown() then
            assert(not button:GetAttribute("type") and not button:GetAttribute("spell"), "stale action")
        end
        assert(routes.plan == plan and gps:GetActiveWaypoint() == point, "visibility changed the route")
    end
    gps:UpdateArrow(.06)
    Active()
    SlashCmdList.BAZGPS("arrow")
    Hidden()
    for i = 1, 5 do gps:UpdateArrow(.06); Hidden() end
    SlashCmdList.BAZGPS("arrow")
    Active()

    -- Run the registered combat handler before ordinary events. The stub
    -- permits only the secure snippet to change a locked button.
    local locked, secure = false, false
    local original = InCombatLockdown
    function InCombatLockdown() return locked end
    for _, name in ipairs({ "SetAttribute", "Show", "Hide", "SetPoint", "ClearAllPoints", "SetSize", "EnableMouse" }) do
        local method = button[name]
        button[name] = function(self, ...)
            assert(not locked or secure, "insecure " .. name .. " in combat")
            return method(self, ...)
        end
    end
    assert(button.template:find("SecureHandlerStateTemplate", 1, true))
    local combat, idle = button.stateDrivers.combat:match("^%[combat%]%s*(%w+);%s*(%w+)$")
    local driver = assert(loadstring("return function(self, newstate) " .. button:GetAttribute("_onstate-combat") .. " end"))()
    local function Combat(on)
        locked, secure = on, true
        driver(button, on and combat or idle)
        secure = false
        assert(not button:IsShown(), "an old action was exposed before reconciliation")
        local event = on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED"
        for _, widget in ipairs({ f, button }) do
            if widget.events[event] then widget.scripts.OnEvent(widget, event) end
        end
        if on then assert(f.arrow:IsShown() and not button:IsShown(), "no arrow fallback in combat") end
    end
    Combat(true)
    SlashCmdList.BAZGPS("arrow")
    gps:UpdateArrow(.06)
    Hidden()
    Combat(false)
    Hidden()
    Combat(true)
    SlashCmdList.BAZGPS("arrow")
    gps:UpdateArrow(.06)
    assert(f:GetAlpha() == 1 and not button:IsShown())
    SlashCmdList.BAZGPS("arrow")
    SlashCmdList.BAZGPS("arrow")
    Combat(false)
    Active()
    Combat(true)
    SlashCmdList.BAZGPS("clear")
    Combat(false)
    assert(not button:IsShown() and not button:GetAttribute("type") and not gps:GetActiveWaypoint(), "clear resurrected a spell")
    InCombatLockdown = original
    gps:ActivateWaypoint(point)
    Finish()
    Active()
    SlashCmdList.BAZGPS("preview")
    assert(not button:IsShown() and f.arrow:IsShown(), "preview retained the teleport")
    SlashCmdList.BAZGPS("preview")
    Finish()
    Active()
end

-- Personal cooldowns and travel preferences feed real graph construction.
cooldown = true
routes:Request(point); Finish()
assert(not routes.plan or not HasMethod(routes.plan, "teleport"), "cooldown excludes spell")
cooldown = false
BazGPSDB.routesSpells = false
routes:Request(point); Finish()
assert(not routes.plan or not HasMethod(routes.plan, "teleport"), "spell toggle excludes spell")
BazGPSDB.routesSpells = true
local ctx = engine:GetPlayerContext()
ctx.flightUsable = function() return true end
for _, pref in ipairs({ "routesFlights", "routesTransport", "routesPortals", "routesHearth", "routesSpells" }) do BazGPSDB[pref] = false end
local graph = engine.TravelGraph:Build(ctx)
assert(#graph.anywhere == 0, "disabled instant travel removed")
for _, list in pairs(graph.adjacency) do
    for _, edge in ipairs(list) do
        assert(edge.method ~= "taxi" and edge.method ~= "ship" and edge.method ~= "zeppelin" and edge.method ~= "tram" and edge.method ~= "portal")
    end
end
for _, pref in ipairs({ "routesFlights", "routesTransport", "routesPortals", "routesHearth", "routesSpells" }) do BazGPSDB[pref] = true end

-- A changed destination cancels an unfinished search, even during road expansion.
routes:Request(point)
routes:Update()
local replacement = gps:AddWaypoint(1429, .42, .65, "Goldshire test")
Finish()
assert(routes.point.title == "Goldshire test" and routes.entry.name == "Goldshire test", "latest destination wins")
assert(gps:GetActiveWaypoint() == replacement)
routes:Invalidate(); now = now + 3; routes:Update(); Finish()
assert(routes.plan and routes.plan.cost > 0, "explicit reroute succeeds")

-- Settings UI uses the shared renderer and search creates a real saved destination.
SettingsTestInstallAPI()
BazGPS:OpenOptionsPanel("BazGPS-Routes")
local panel = BazGPS:GetSettingsCanvas("BazGPS")
assert(panel.activeKey == "BazGPS-Routes")
local found = routes:FindPlaces("Goldshire")
assert(next(found), "named place search has results")
local picked = next(found)
routes:TrackPlace(picked)
assert(gps:GetActiveWaypoint().map == engine.World:GetNode(picked).mapID)
BazGPSDB.routesEnabled = false; gps:RefreshNavigation()
assert(not routes.key and not routes.worker and not gps.displayTarget.route, "off restores direct guidance")
BazGPSDB.routesEnabled = true
gps:RefreshNavigation(); gps.frame.clearButton:Click('RightButton')
assert(not routes.key and not engine.Navigation:IsActive(), "clear cancels route")

-- Unsupported maps fall back without recurring errors or a per-frame search loop.
local bad = gps:AddWaypoint(999999, .2, .2, "Unknown map")
Finish()
assert(not routes.plan and routes.reason:find("unavailable",1,true))
local failedAt = routes.lastPlanAt
for i = 1, 20 do gps:RefreshNavigation(); routes:Update() end
assert(routes.lastPlanAt == failedAt, "unsupported location retries are throttled")
gps:ClearNavigation()

-- Learning is scoped to the character and owned saved variables.
MapzerothRebuildDB = { sentinel = true }
mapID, x, y = 1429, .43, .65
routes.events.scripts.OnEvent(nil, "HEARTHSTONE_BOUND")
local bind = engine:GetBind()
assert(bind and bind.mapID == 1429 and bind.x == .43)
assert(MapzerothRebuildDB.sentinel and MapzerothRebuildDB.hearthstones == nil)
assert(BazGPSDB.routeData.hearthstones[engine:CharacterKey()])

-- No capability check calls gameplay APIs. These are forbidden by the fixture.
function TakeTaxiNode() error("must not choose a flight") end
function CastSpellByName() error("must not cast") end
function UseItemByName() error("must not use an item") end
routes:Request(point); Finish()
