-- Real standalone compass with mocked client data; no game input is sent.
local module = BazGPS:GetModule('GPS')
local function near(a, b) assert(math.abs(a - b) < .00001, tostring(a)..' ~= '..tostring(b)) end
local function Setting(key)
    for _, entry in ipairs(BazGPS.settingsSpec.entries) do if entry.key == key then return entry end end
    error(key)
end
local cx, cy, clock = 300, 400, 0
GetCursorPosition = function() return cx, cy end
GetTime = function() return clock end
GameTooltip = { lines = {},
    IsOwned = function(self, owner) return self.owner == owner end,
    SetOwner = function(self, owner) self.owner = owner end,
    SetText = function(self, text) self.lines = {text} end,
    AddLine = function(self, text) table.insert(self.lines, text) end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false; self.owner = nil end }
UIParent:SetSize(1200, 800); UIParent:SetScale(.8)
Setting('compass').set(nil, true)
Setting('compassScale').set(nil, 1.5)
Setting('compassLocked').set(nil, false)
local frame = BazGPS.compassFrame
frame:SetPoint('CENTER', UIParent, 'CENTER', 80, 50)
frame.scripts.OnDragStart(frame); frame.scripts.OnDragStop(frame)
local _, beforeY = frame:GetCenter()
Setting('compassCentered').set(nil, true)
local x, y = frame:GetCenter()
near(x * 1.5, 600); near(y, beforeY)
assert(BazGPSDB.compassPosition.x == 0 and frame.point[3] == 'TOP')
UIParent:SetWidth(1600)
x = frame:GetCenter(); near(x * 1.5, 800)
frame.scripts.OnDragStart(frame)
assert(frame.verticalDrag and not frame.moving)
cx, cy = 900, 440
BazGPS:UpdateCompass(0)
x, y = frame:GetCenter()
near(x * 1.5, 800); near(y * 1.5, beforeY * 1.5 + 50)
frame.scripts.OnDragStop(frame)
local savedY = BazGPSDB.compassPosition.y
Setting('compassScale').set(nil, .75)
x, y = frame:GetCenter()
near(x * .75, 800); near(y * .75, 800 + savedY)
Setting('compassWidth').set(nil, 600)
Setting('compassThickness').set(nil, 4)
assert(frame.rule.height == 4 and frame.center.width == 4)
for _, tick in ipairs(frame.ticks) do assert(tick.width == 4) end
frame.scripts.OnDragStart(frame); cy = cy - 20
Setting('compassLocked').set(nil, true)
assert(not frame.dragging and not frame.mouse)
near(BazGPSDB.compassPosition.y, savedY - 25)
Setting('compassCentered').set(nil, false)
Setting('compassLocked').set(nil, false)
frame.scripts.OnDragStart(frame); assert(frame.moving and not frame.verticalDrag)
frame.scripts.OnDragStop(frame)
Setting('compassCentered').set(nil, true)
Setting('compass').set(nil, false); Setting('compass').set(nil, true)
assert(frame.point[4] == 0 and frame.point[3] == 'TOP')
Setting('compassLocked').set(nil, true)

-- Each display selects its own fields from the same route target.
module.displayTarget = {title='Walk to South Gate Outpost', distance=2496, angle=0, route=true,
    routeStep='Step 2/3', routeETA='~9m 04s', routeTitle='Stormpike\'s Delivery'}
BazGPS:UpdateCompass(0)
assert(frame.title:GetText()=='Walk to South Gate Outpost  ·  2496 yd')
module:RefreshArrowText()
local arrow = module.frame
assert(arrow.title:GetText()=='Walk to South Gate Outpost' and arrow.detail:GetText()=='2496 yd')
assert(not arrow.source:IsShown())
Setting('arrowTextStep').set(nil,true); Setting('arrowTextETA').set(nil,true)
assert(arrow.detail:GetText()=='2496 yd  ·  Step 2/3  ·  ~9m 04s')
assert(frame.title:GetText()=='Walk to South Gate Outpost  ·  2496 yd')
Setting('arrowTextDestination').set(nil,true); assert(arrow.source:GetText()=="Stormpike's Delivery")
module.displayTarget.routeTitle='South Gate Outpost'
module:RefreshArrowText(); assert(not arrow.source:IsShown())
Setting('arrowTextTitle').set(nil,false)
assert(arrow.source:GetText()=='South Gate Outpost' and arrow.detail.point[2]==arrow.textAnchor)
Setting('arrowTextDistance').set(nil,false); Setting('arrowTextStep').set(nil,false); Setting('arrowTextETA').set(nil,false)
assert(arrow.source.point[2]==arrow.textAnchor and not arrow.detail:IsShown())
Setting('arrowTextDestination').set(nil,false)
assert(not arrow.title:IsShown() and not arrow.detail:IsShown() and not arrow.source:IsShown())
module.previewing=true; module:RefreshArrowText()
assert(not arrow.title:IsShown() and not arrow.detail:IsShown())
Setting('arrowTextTitle').set(nil,true); Setting('arrowTextDistance').set(nil,true)
assert(arrow.title:GetText()=='Walk to the Deeprun Tram' and arrow.detail:GetText()=='140 yd')
module.previewing=false
Setting('compassTextStep').set(nil,true); Setting('compassTextETA').set(nil,true)
assert(frame.title:GetText()=='Walk to South Gate Outpost  ·  2496 yd  ·  Step 2/3  ·  ~9m 04s')
Setting('compassTextDistance').set(nil,false); Setting('compassTextTitle').set(nil,false)
assert(frame.title:GetText()=='Step 2/3  ·  ~9m 04s')
Setting('compassTextStep').set(nil,false); Setting('compassTextETA').set(nil,false)
assert(frame.title:GetText()=='')
module.displayTarget = {title='Tram',angle=math.pi,status='Arrived'}
module.displayTarget.source='zygor'
Setting('arrowTextGuide').set(nil,true); assert(arrow.source:GetText():find('Zygor') and arrow.detail:GetText()=='Arrived')
Setting('arrowTextGuide').set(nil,false); Setting('arrowTextStatus').set(nil,false)
assert(not arrow.detail:IsShown() and not arrow.source:IsShown())
Setting('arrowTextStatus').set(nil,true)
Setting('compassTextBehind').set(nil,false)
assert(frame.title:GetText()=='Arrived')
Setting('compassTextStatus').set(nil,false); assert(frame.title:GetText()=='')
for _,key in ipairs({'compassTextTitle','compassTextDistance','compassTextBehind','compassTextStatus'}) do
    Setting(key).set(nil,true)
end
module.displayTarget=nil

-- The full quest log includes unwatched quests, not only the selected one.
local log = { {isHeader=true}, {questID=7}, {questID=8}, {questID=9},
    {questID=10, isHidden=true}, {questID=11}, {questID=12}, {questID=7} }
C_QuestLog.GetNumQuestLogEntries = function() return #log end
C_QuestLog.GetInfo = function(index) return log[index] end
C_QuestLog.IsQuestWatched = function(id) return id == 7 end
C_QuestLog.GetNextWaypoint = function(id)
    if id == 7 then return 37, .5, .4
    elseif id == 8 then return 37, .6, .5
    elseif id == 9 then return 37, .7, .5
    elseif id == 12 then return 99, .5, .4 end
end
local complete = false
C_QuestLog.IsComplete = function(id) return id == 9 and complete end
C_Texture = {GetAtlasInfo=function() return {width=24,height=24} end}
local Frame = getmetatable(CreateFrame()).__index
function Frame:SetAtlas(name) self.atlas = name end
local destination = module:AddWaypoint(37, .5, .4, 'Keep my destination')
local function Update(event)
    clock = clock + .3
    if event then BazGPS.compassQuestEvents.scripts.OnEvent(nil, event) end
    BazGPS:UpdateCompass(.3)
end
Update('QUEST_LOG_UPDATE')
assert(#BazGPS.compassQuestPoints == 4) -- hidden/header/unlocated/duplicate excluded
assert(module:GetActiveWaypoint() == destination and module.questID == nil)
assert(frame.marker.count:GetText() == '2') -- selected pin + north quest
local east = assert(frame.questMarkers[1])
assert(#frame.questMarkers == 1 and east.count:GetText() == '2')
assert(east.icon.atlas == 'UI-QuestPoi-QuestNumber' and east.selected == false)
assert(east.mouse and east.mouseMotion and not east.propagateClicks and not frame.mouse)
-- In combat the game refuses the click setting, so it waits for combat
-- to end instead of being blocked.
local outOfCombat = InCombatLockdown
InCombatLockdown = function() return true end
local fresh = CreateFrame('Button')
BazGPS:EnableCompassTooltip(fresh)
assert(fresh.propagateClicks == nil and fresh.mouse)
InCombatLockdown = outOfCombat
BazGPS.compassCombatWatch.scripts.OnEvent(BazGPS.compassCombatWatch, 'PLAYER_REGEN_ENABLED')
assert(fresh.propagateClicks == false)
east.scripts.OnEnter(east)
Update()
local function PreviewText()
    return table.concat(BazGPS.compassPreview.lines,'\n')
end
local text = PreviewText()
assert(text:find('Quest 8',1,true) and text:find('Quest 9',1,true) and text:find('100 yd',1,true))
complete = true; Update()
assert(PreviewText():find('Ready for turn-in',1,true))
local frameCount = #SettingsTestFrames
for i=1,10 do Update() end
assert(#SettingsTestFrames == frameCount) -- pooled icons reused
module:TrackQuest(7, true); Update()
assert(frame.marker.count:GetText() == '' and #frame.marker.tooltipTargets == 1)
assert(module.displayTarget.questID == 7)
log = {{questID=7}}; Update('QUEST_REMOVED')
assert(not east:IsShown() and not BazGPS.compassPreview:IsShown())
Setting('compassShowQuests').set(nil, false)
assert(frame.marker:IsShown() and not east:IsShown() and module.questID == 7)

-- Corpse uses Blizzard's exact minimap gravestone cell, independently of
-- quest visibility. Resurrection restores navigation without editing it.
local dead, corpseMap = false, 37
UnitIsDeadOrGhost = function() return dead end
C_DeathInfo = {GetCorpseMapPosition=function(map)
    if map == corpseMap then return CreateVector2D(.4,.5) end
end}
dead = true
BazGPS.corpseEvents.scripts.OnEvent(nil, 'PLAYER_DEAD')
assert(frame.marker.kind == 'corpse' and module.questID == 7)
assert(frame.marker.icon.texture == [[Interface\AddOns\BazGPS\Modules\GPS\Assets\Tracking\Corpse]])
near(frame.marker.icon.uv[1], 0); near(frame.marker.icon.uv[4], 1)
frame.marker.scripts.OnEnter(frame.marker)
BazGPS:UpdateCompassPreview(.3)
assert(BazGPS.compassPreview.lines[1] == 'Corpse' and frame.title:GetText():find('100 yd',1,true))
corpseMap = 947; Update() -- parent-map projection after release into another zone
assert(frame.marker.kind == 'corpse')
-- The arrow points at the body too, until you choose somewhere else.
-- (In the game the arrow refreshes itself every 0.05s.)
local function Both() module:RefreshNavigation(); Update() end
Both(); assert(module.displayTarget.corpse == true)
module:TrackQuest(7, true); Both()
assert(frame.marker.kind == 'quest' and module.displayTarget.questID == 7)
local grave
for _, item in ipairs(frame.questMarkers) do if item:IsShown() and item.target and item.target.corpse then grave = item end end
assert(grave) -- the gravestone stays on the line
BazGPS:RouteToCompassTarget(grave.target); Both()
assert(frame.marker.kind == 'corpse' and module.displayTarget.corpse == true)
BazGPS:OverrideCorpse(true); BazGPS.corpseEvents.scripts.OnEvent(nil, 'PLAYER_DEAD'); Both()
assert(frame.marker.kind == 'corpse') -- a new death points at the body again
dead = false; BazGPS.corpseEvents.scripts.OnEvent(nil, 'PLAYER_UNGHOST')
assert(frame.marker.kind == 'quest' and module.questID == 7 and not BazGPS.compassCorpse)
near(frame.marker.icon.uv[1], 0); near(frame.marker.icon.uv[2], 1)
dead = true; corpseMap = 0; Update()
assert(frame.marker.kind == 'quest') -- absent location must not invent a direction
C_DeathInfo.GetCorpseMapPosition = function() return CreateVector2D(0/0, .5) end
Update(); assert(not BazGPS.compassCorpse)
C_DeathInfo = nil; Update(); assert(not BazGPS.compassCorpse)
dead = false
Setting('compassShowQuests').set(nil, true)
C_QuestLog.GetInfo = function() error('unavailable') end
Update('QUEST_LOG_UPDATE'); assert(#BazGPS.compassQuestPoints == 0)
