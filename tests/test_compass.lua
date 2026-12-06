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
east.scripts.OnEnter(east)
Update()
local function PreviewText()
    local lines = {}
    for _,row in ipairs(BazGPS.compassPreview.rows) do
        if row:IsShown() then lines[#lines+1]=row.name:GetText(); lines[#lines+1]=row.detail:GetText() end
    end
    return table.concat(lines,'\n')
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
assert(frame.marker.icon.texture == [[Interface\Minimap\POIIcons]])
near(frame.marker.icon.uv[1], .56640625); near(frame.marker.icon.uv[4], .03515625)
frame.marker.scripts.OnEnter(frame.marker)
BazGPS:UpdateCompassPreview(.3)
assert(BazGPS.compassPreview.rows[1].name:GetText() == 'Corpse' and frame.title:GetText():find('100 yd',1,true))
corpseMap = 947; Update() -- parent-map projection after release into another zone
assert(frame.marker.kind == 'corpse')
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
