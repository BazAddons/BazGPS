local addon = BazGPS:GetModule('GPS')
local function Set(key, value)
    for _, entry in ipairs(BazGPS.settingsSpec.entries) do if entry.key==key then entry.set(nil,value); return end end
    error(key)
end
local tick=0
GetTime=function() return tick end
GetPlayerFacing=function() return 0 end
UnitFactionGroup=function() return 'Alliance' end
Enum={UIMapType={Zone=3,Continent=2},FlightPathFaction={Horde=1,Alliance=2,Neutral=3}}
C_Map.GetBestMapForUnit=function() return 37 end
C_Map.GetPlayerMapPosition=function() return CreateVector2D(.5,.5) end
C_Map.GetMapInfo=function(id) return {name='Map '..id,mapType=id==947 and 2 or 3,parentMapID=id==37 and 947 or 0} end
C_Map.GetWorldPosFromMapPos=function(map,p)
    local x,y=p:GetXY()
    return map==99 and 1 or 0,CreateVector2D(-8700+(x-.5)*1000,800+(y-.5)*1000)
end
C_Texture={GetAtlasInfo=function() return {width=24,height=24} end}
local Frame=getmetatable(CreateFrame()).__index
function Frame:SetAtlas(name) self.atlas=name end
local flightNodes={
    {nodeID=1,name='Alliance flight',faction=2,position=CreateVector2D(.6,.5),atlasName='Taxi_Alliance'},
    {nodeID=2,name='Horde flight',faction=1,position=CreateVector2D(.6,.5),atlasName='Taxi_Horde'},
    {nodeID=3,name='Neutral flight',faction=3,position=CreateVector2D(.5,.9),atlasName='Taxi_Neutral',isUndiscovered=true},
    {nodeID=4,name='Bad coordinates',faction=2,position=CreateVector2D(0/0,.5)},
}
C_TaxiMap={GetTaxiNodesForMap=function() return flightNodes end}
C_EncounterJournal={GetDungeonEntrancesForMap=function() return {
    {areaPoiID=5,name='Native dungeon',position=CreateVector2D(.5,.7),atlasName='Dungeon'},
} end}
C_AreaPoiInfo={GetAreaPOIForMap=function() return {6,7} end,GetAreaPOIInfo=function(_,id)
    if id==6 then return {name='Auction house',position=CreateVector2D(.7,.5),atlasName='poi-auctionhouse'} end
    return {name='Unrelated event',position=CreateVector2D(.7,.5),atlasName='VignetteEvent'}
end}
C_GossipInfo={GetPoiForUiMapID=function() return 42 end,GetPoiInfo=function() return {
    name='Bank',position=CreateVector2D(.52,.55),textureIndex=9,
} end}
C_Minimap={GetPOITextureCoords=function() return .1,.2,.3,.4 end}
GameTooltip={lines={},IsOwned=function(self,o) return self.owner==o end,
    SetOwner=function(self,o) self.owner=o end,SetText=function(self,t) self.lines={t} end,
    AddLine=function(self,t) self.lines[#self.lines+1]=t end,Show=function(self) self.shown=true end,
    Hide=function(self) self.shown=false; self.owner=nil end}
Set('compass',true); Set('compassShowQuests',false)
local target=addon:AddWaypoint(37,.5,.3,'Keep my arrow target')
Set('compassFlights',true)
local function Update(dirty)
    tick=tick+.3
    if dirty then BazGPS.compassPlaceEvents.scripts.OnEvent(nil,dirty) end
    BazGPS:UpdateCompass(.3)
end
Update('TAXI_NODE_STATUS_CHANGED')
assert(#BazGPS.compassPlacePoints==2 and #BazGPS.compassPlaceVisible==2) -- faction and duplicates
assert(addon:GetActiveWaypoint()==target and addon.questID==nil)
local frame=BazGPS.compassFrame
assert(frame.questMarkers[1]:IsShown()) -- place filters independent of quest toggle
local flight
for _,item in ipairs(frame.questMarkers) do if item.target and item.target.title=='Alliance flight' then flight=item end end
assert(flight)
assert(flight.icon.atlas=='Taxi_Alliance' and flight.kind=='flight')
flight.scripts.OnEnter(flight)
Update()
assert(BazGPS.compassPreview.lines[1]=='Alliance flight'
    and BazGPS.compassPreview.lines[2]:find('Flight master',1,true))
local frameCount=#SettingsTestFrames
for i=1,5 do Update() end
assert(#SettingsTestFrames==frameCount)
Set('compassPlaceRange',100); Update()
assert(#BazGPS.compassPlaceVisible==1)
Set('compassPlaceRange',500); Set('compassDungeons',true)
Update('ZONE_CHANGED')
local native,forever
for _,point in ipairs(BazGPS.compassPlacePoints) do
    if point.title=='Native dungeon' then native=point end
    if point.title=='Stormwind Stockade' then forever=point end
end
assert(native and native.atlas=='Dungeon')
assert((forever~=nil)==(clientVersion=='1.60.1'))
Set('compassServices',true); Update('DYNAMIC_GOSSIP_POI_UPDATED')
Set('compassService_auction',true)
local saved=addon:WaypointStore().services
assert(#saved==1 and saved[1].title=='Bank' and saved[1].map==37)
local bank,auction
for _,point in ipairs(BazGPS.compassPlaceVisible) do
    if point.title=='Bank' then bank=point end
    if point.title=='Auction house' then auction=point end
    assert(point.title~='Unrelated event' and point.title~='Horde flight')
end
assert(bank and auction and bank.textureIndex==9)
local marker=BazGPS:CreateCompassMarker(frame)
BazGPS:UpdateCompassMarker(marker,bank,0)
-- A guard's direction does not say which service it is: it keeps the game's icon.
assert(marker.icon.texture==[[Interface\Minimap\POIIcons]] and marker.icon.uv[1]==.1)
-- A known service wears BazGPS's own drawing over the game's small POI art.
BazGPS:UpdateCompassMarker(marker,auction,0)
assert(marker.icon.texture==[[Interface\AddOns\BazGPS\Modules\GPS\Assets\Tracking\Auctioneer]] and marker.icon.uv[1]==0)
C_GossipInfo=nil; Update('ZONE_CHANGED')
local retained=false
for _,point in ipairs(BazGPS.compassPlaceVisible) do if point.title=='Bank' then retained=true end end
assert(retained and #saved==1) -- directions persist after guard flag disappears
saved[2]={id=43,map=99,x=.5,y=.5,title='Other continent'}
Update('ZONE_CHANGED'); for _,point in ipairs(BazGPS.compassPlaceVisible) do assert(point.title~='Other continent') end
Set('compassFlights',false); Set('compassDungeons',false); Set('compassServices',false)
Set('compassService_auction',false)
for _,item in ipairs(frame.questMarkers) do assert(not item:IsShown()) end
assert(addon:GetActiveWaypoint()==target)
-- Bounded nearest-place selection with dense map data and unavailable APIs.
flightNodes={}
for i=1,100 do flightNodes[i]={nodeID=i,name='Flight '..i,faction=2,position=CreateVector2D(.5+i/1000,.5)} end
Set('compassFlights',true); Update('TAXI_NODE_STATUS_CHANGED')
assert(#BazGPS.compassPlaceVisible==64 and BazGPS.compassPlaceVisible[64].distance<65)
local clustered=false
for _,item in ipairs(frame.questMarkers) do
    if item:IsShown() and item.tooltipTargets and #item.tooltipTargets==64 then clustered=true end
end
assert(clustered)
C_TaxiMap.GetTaxiNodesForMap=function() error('restricted') end
Update('TAXI_NODE_STATUS_CHANGED'); assert(#BazGPS.compassPlaceVisible==0)
assert(addon:GetActiveWaypoint()==target)
-- Graveyards appear only while you are dead.
C_TaxiMap.GetTaxiNodesForMap=function() return {} end
C_DeathInfo={GetGraveyardsForMap=function() return {
    {graveyardID=9,name='Goldshire graveyard',position=CreateVector2D(.55,.5),textureIndex=4},
} end}
local dead=false
UnitIsDeadOrGhost=function() return dead end
local function Find(kind) for _,p in ipairs(BazGPS.compassPlaceVisible) do if p.placeKind==kind then return p end end end
Update('ZONE_CHANGED'); assert(not Find('graveyard'))
dead=true; Update('PLAYER_DEAD')
local grave=assert(Find('graveyard')); assert(grave.title=='Goldshire graveyard')
dead=false; Update('PLAYER_ALIVE'); assert(not Find('graveyard'))
-- Party members show at any range, in class color, with the leader crowned.
IsInGroup=function() return true end; IsInRaid=function() return false end
UnitExists=function(u) return u=='party1' or u=='party2' end
UnitIsUnit=function() return false end
UnitIsConnected=function() return true end
UnitName=function(u) return u=='party1' and 'Anna' or 'Bob' end
UnitClass=function(u) return 'Class', u=='party1' and 'MAGE' or 'WARRIOR' end
UnitIsGroupLeader=function(u) return u=='party1' end
UnitIsVisible=function(u) return u=='party1' end
RAID_CLASS_COLORS={MAGE={r=.2,g=.8,b=1},WARRIOR={r=.8,g=.6,b=.4}}
C_Map.GetPlayerMapPosition=function(_,u)
    if u=='party1' then return CreateVector2D(.9,.5) elseif u=='party2' then return CreateVector2D(.5,.6) end
    return CreateVector2D(.5,.5)
end
Set('compassPlaceRange',100)
Update('GROUP_ROSTER_UPDATE')
local anna,bob
for _,p in ipairs(BazGPS.compassPlaceVisible) do if p.title=='Anna' then anna=p elseif p.title=='Bob' then bob=p end end
assert(anna and bob and anna.leader and not bob.leader and anna.distance>100) -- beyond the range, still shown
-- Their face in a ring of their class color when the game can draw it,
-- their class icon when they're too far away; the leader is crowned.
assert(anna.unit=='party1' and anna.visible and not bob.visible)
assert(anna.partyClass=='MAGE' and bob.partyClass=='WARRIOR') -- their class, for the ring's color
local portraitOf
SetPortraitTexture=function(texture,unit) texture.texture='portrait:'..unit; portraitOf=unit end
BazGPS:UpdateCompassMarker(marker,anna,0)
assert(portraitOf=='party1' and marker.portrait.texture=='portrait:party1' and marker.portrait:IsShown())
-- Gray, tinted their class color (Anna is a mage).
assert(marker.portrait.desaturated and marker.portrait.color[1]==.2 and marker.portrait.color[3]==1)
assert(marker.ring.texture==[[Interface\Minimap\MiniMap-TrackingBorder]] and marker.ring:IsShown() and marker.ringBg:IsShown() and not marker.icon:IsShown() and marker.badge:IsShown())
BazGPS:UpdateCompassMarker(marker,bob,0)
assert(marker.classIcon:IsShown() and not marker.portrait:IsShown() and marker.classIcon.uv[1]==0 and marker.classIcon.uv[2]==.25 and not marker.badge:IsShown())
assert(marker.portrait.masked and not marker.classIcon.masked)
assert(marker.classIcon.desaturated and marker.classIcon.color[1]==.8 and marker.classIcon.color[2]==.6) -- Bob, a warrior
-- Another kind of place in the same marker: no ring left behind.
BazGPS:UpdateCompassMarker(marker,{placeKind='mailbox',title='Mailbox',map=1,x=.5,y=.5},0)
assert(not marker.portrait:IsShown() and not marker.ring:IsShown() and marker.icon:IsShown())
-- The hover holds while they walk, and says who they are.
UnitLevel=function() return 42 end
UnitHealth=function() return 300 end; UnitHealthMax=function() return 400 end
BazGPS:UpdateCompassMarker(marker,anna,0)
BazGPS:BeginCompassPreview(marker)
for _=1,4 do
    anna.x, anna.distance = anna.x-.001, (anna.distance or 120)-3
    BazGPS:UpdateCompassPreview(.1)
end
local tip=assert(BazGPS.compassPreview and BazGPS.compassPreview:IsShown() and BazGPS.compassPreview.lines)
local text=table.concat(tip,'\n')
assert(tip[1]=='Anna' and text:find('Level 42 Class',1,true) and text:find('Health 75%',1,true) and text:find('Group leader',1,true), text)
BazGPS:HideCompassPreview()
Set('compassParty',false); Update('GROUP_ROSTER_UPDATE')
for _,p in ipairs(BazGPS.compassPlaceVisible) do assert(p.placeKind~='party') end
