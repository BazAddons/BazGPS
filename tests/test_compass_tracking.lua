local host, gps = BazGPS, BazGPS:GetModule("GPS")
local settings = {}
for _, e in ipairs(host.settingsSpec.entries) do settings[e.key] = e end
local function Set(key, value) settings[key].set(nil, value) end
local map, faction, px, py = 1432, "Alliance", .339, .509
C_Map.GetBestMapForUnit = function() return map end
C_Map.GetPlayerMapPosition = function() return CreateVector2D(px, py) end
C_Map.GetMapInfo = function(id) return { name = "Zone", mapType = 3, parentMapID = 0 } end
C_Map.GetWorldPosFromMapPos = function(_, pos)
    local x, y = pos:GetXY()
    return 0, CreateVector2D((1-y)*3000, (1-x)*4000)
end
C_Spell = { GetSpellInfo = function(spell)
    return { name = ({ [2575] = "Mining", [2366] = "Herbalism" })[spell] or "Profession" }
end }
UnitFactionGroup = function() return faction end
UnitClass = function() return "Mage", "MAGE" end
Enum = { UIMapType = {Continent = 2}, FlightPathFaction = { Neutral = 0, Horde = 1, Alliance = 2 } }
GetPlayerFacing = function() return 0 end
C_TaxiMap = { GetTaxiNodesForMap = function()
    return {
        { nodeID=8, name="Thelsamar", faction=2, isUndiscovered=false, position=CreateVector2D(.3394,.5079) },
        { nodeID=500, name="Unlearned", faction=2, isUndiscovered=true, position=CreateVector2D(.35,.51) },
        { nodeID=501, name="Unknown", faction=2, position=CreateVector2D(.35,.51) },
        { nodeID=502, name="Horde", faction=1, isUndiscovered=true, position=CreateVector2D(.35,.51) },
    }
end }
local function Find(kind, title)
    for _, point in ipairs(host:GetCompassPlaces(.25)) do
        if point.placeKind == kind and (not title or point.title == title) then return point end
    end
end
Set("compass", true)
local dest = gps:AddWaypoint(map, .9, .9, "Keep guiding")
local frame = host.compassFrame
LOCALIZED_CLASS_NAMES_MALE = {MAGE="Mage", HUNTER="Hunter", DEMONHUNTER="Demon Hunter"}
assert(host:CompassTrainerClass("Demon Hunter Trainer", "poi-classtrainer") == "DEMONHUNTER")
assert(host:CompassTrainerClass("Trainer", "poi-classtrainer-mage") == "MAGE")
assert(not host:CompassTrainerClass("Unknown trainer", "poi-classtrainer"))
local function Menu()
    local function Node()
        local n = {}
        function n:CreateButton(label) self[label] = Node(); return self[label] end
        function n:CreateRadio(label, checked, click) self[label] = { checked = checked, click = click } end
        n.CreateCheckbox = n.CreateRadio
        function n:CreateTitle() end
        function n:CreateDivider() end
        return n
    end
    local root = Node()
    MenuUtil = { CreateContextMenu = function(owner, build)
        assert(owner == frame.trackingButton); build(owner, root)
    end }
    GameTooltip = { Hide = function() end }
    frame.trackingButton:Click()
    return root
end
local menu = Menu()
assert(menu["Flight paths"].Off.checked())
menu["Flight paths"]["Unlearned only"].click()
assert(gps:GetSetting("compassFlights") and Find("flight","Unlearned"))
assert(not Find("flight","Unknown") and not Find("flight","Thelsamar") and not Find("flight","Horde"))
Set("compassFlightFilter", "all")
assert(menu["Flight paths"]["All flight masters"].checked() and Find("flight","Thelsamar"))
menu["Tracking range (2000 yd)"]["100 yd"].click()
assert(host:GetCompassRange() == 100)
local services = menu["Town services"]
services.Mailboxes.click(); services["Repair vendors"].click(); services["Profession trainers"].click()
assert(not Find("mailbox")) -- Thelsamar mailbox is just outside 100 yards.
Set("compassPlaceRange", 500)
if clientVersion == "1.60.1" then
    assert(Find("mailbox") and Find("repair","Morhan Coppertongue"))
    local mining
    for _, place in ipairs(host:GetCompassPlaces(.25)) do
        if place.placeKind == "profession" and place.title:find("Mining") then mining = place end
    end
    assert(mining and mining.distance < 500)
    local art = host:CreateCompassMarker(frame)
    local function CheckTrainer(token)
        UnitClass = function() return token, token end
        map, px, py = 1453, .5, .86
        Set("compassPlaceRange", 5000)
        Set("compassService_class", true)
        host.compassPlaceDirty = true
        local trainer = assert(Find("class"))
        assert(trainer.classToken == token)
        host:UpdateCompassMarker(art, trainer, 0)
        assert(art.icon.texture == "Interface\\Icons\\ClassIcon_"..token)
        return trainer
    end
    local mage = CheckTrainer("MAGE")
    C_AreaPoiInfo = { GetAreaPOIForMap = function() return { 321 } end,
        GetAreaPOIInfo = function() return { name=mage.title, atlasName="poi-classtrainer",
            position=CreateVector2D(mage.x,mage.y) } end }
    assert(CheckTrainer("MAGE").placeID == "class:poi:321")
    C_AreaPoiInfo = nil
    CheckTrainer("WARRIOR")
    host:UpdateCompassMarker(art, mining, 0)
    assert(art.icon.texture == "Interface\\Minimap\\Tracking\\Profession")
    UnitClass = function() return "Mage", "MAGE" end
    map, px, py = 1432, .339, .509
    Set("compassPlaceRange", 500)
    px = .8
    assert(not Find("mailbox") and not Find("repair"))
    px = .339
    assert(Find("mailbox"))
    C_AreaPoiInfo = { GetAreaPOIForMap = function() return { 20 } end,
        GetAreaPOIInfo = function() return { name="Mailbox", atlasName="poi-mailbox", position=CreateVector2D(.348,.477) } end }
    host.compassPlaceDirty = true
    local mailboxes = 0
    for _, place in ipairs(host:GetCompassPlaces(.25)) do
        if place.placeKind == "mailbox" then mailboxes = mailboxes + 1 end
    end
    assert(mailboxes == 1)
    C_AreaPoiInfo = nil
    faction = "Horde"; host.compassPlaceDirty = true
    assert(not Find("profession") and not Find("mailbox") and not Find("repair"))
    faction = "Alliance"
else
    assert(not Find("profession") and not Find("mailbox") and not Find("repair"))
end
local pinned = gps:AddWaypoint(map, .34, .51, "Meet here", false)
menu["Saved waypoints"].click()
local marker = assert(Find("waypoint","Meet here"))
assert(not Find("waypoint","Keep guiding") and gps:GetActiveWaypoint() == dest)
gps:RemoveWaypoint(pinned)
host:RouteToCompassTarget(marker)
assert(gps:GetActiveWaypoint() == dest and #gps:WaypointStore().points == 1)

gps.GetCompassQuestIDs = function() return {10,11,12} end
gps.ResolveQuestWaypoint = function(_, id) return map, id == 12 and .8 or .34, .51 end
C_QuestLog.GetQuestWatchType = function(id) if id == 10 then return 0 end end
C_QuestLog.IsComplete = function(id) return id == 11 end
menu.Quests["Watched quests"].click()
assert(#host.compassQuestPoints == 1 and host.compassQuestPoints[1].questID == 10)
menu.Quests["Ready for turn-in"].click()
assert(#host.compassQuestPoints == 1 and host.compassQuestPoints[1].questID == 11)
menu.Quests["All quests"].click()
local function VisibleQuest(id)
    local markers = { frame.marker, unpack(frame.questMarkers) }
    for _, item in ipairs(markers) do
        if item:IsShown() then
            for _, target in ipairs(item.tooltipTargets or {}) do if target.questID == id then return true end end
        end
    end
end
assert(VisibleQuest(10) and not VisibleQuest(12))
Set("compassPlaceRange", 2000); assert(VisibleQuest(12))
assert(gps:GetActiveWaypoint() == dest)
local old = { compassServices = true, compassService_mailbox = false }
host:UpgradeCompassTracking(old)
assert(old.compassService_bank and old.compassService_mailbox == false)

-- Walk without turning. Fresh scans and regrouping must not reset a bearing.
Set("compassShowQuests", false)
local bearing, id = 0, "a"
host.GetCompassPlaces = function()
    return {{placeID=id, placeKind="bank", title=id, selected=false, bearing=bearing}}
end
local function Position(elapsed, facing)
    host:LayoutCompassQuests(frame, facing or 0, elapsed)
    return frame.questMarkers[1].point[4]
end
assert(Position(.2) == 0)
bearing = -.4
local first, second = Position(.05), Position(.05)
local expected = .4 * frame:GetWidth() / math.pi
assert(first > 0 and second > first and second < expected)
Position(.05)
assert(math.abs(Position(.05) - expected) < .001)
assert(math.abs(Position(0, .1) - .5*frame:GetWidth()/math.pi) < .001)
id, bearing = "b", .4
assert(math.abs(Position(.01) + expected) < .001)
-- North wraps at 2*pi. Adjacent samples must stay close on screen.
id, bearing = "north", 2*math.pi - .05
Position(.01)
bearing = .05
assert(math.abs(Position(.1)) < .001)
