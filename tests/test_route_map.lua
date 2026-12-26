-- Exercise the actual overlay and vendored route geometry against native-shaped UI primitives.
local routes, gps = BazGPS.Routes, BazGPS:GetModule('GPS')
local M, engine = routes.MapOverlay, routes.engine
-- Both overlays and BazMap project the same expanded, directed flight path.
do
    local sw = {id="TAXI_2", x=.71,y=.73,mapID=1453}
    local hill = {id="TAXI_4", x=.56,y=.52,mapID=1436}
    local unknown = {id="TAXI_99999", x=.1,y=.2,mapID=1436}
    local step = {method="taxi", path={sw,hill,sw,unknown}}
    local line = engine.MapRoute:DrawnPath(step)
    assert(line == engine.MapRoute:DrawnPath(step) and step.flightSamples == 2)
    assert(#step.path == 4 and line[1]==sw and line[#line-1]==sw and line[#line]==unknown)
    local turn = line[2].world
    assert(turn.continent==0 and turn.x==-8854 and turn.y==497, "Stormwind outbound turn")
    local at = #routes.flightTrails["TAXI_2>TAXI_4"]/2 - .5
    assert(line[at]==hill and line[at+1].world.x==routes.flightTrails["TAXI_4>TAXI_2"][4])
    local pieces = engine.MapRoute:Pieces({steps={step}},0,function(p)
        if p.world then return p.world.x,p.world.y end
        return p.x,p.y
    end)
    assert(#pieces==1 and #pieces[1].points==#line and pieces[1].style=="flight")
end
local Frame = getmetatable(CreateFrame()).__index
local D = routes.Directions
C_Texture = C_Texture or {GetAtlasInfo=function() return {} end}
local combat, scale, cx, cy, playerX, playerY = false, .8, .5, .5, .2, .3
InCombatLockdown = function() return combat end
GameTooltip={SetOwner=function(self,owner) self.owner=owner end,IsOwned=function(self,owner) return self.owner==owner end,
    SetText=function(self,text) self.text=text end,
    AddLine=function() end,Show=function(self) self.shown=true end,Hide=function(self) self.shown=false end}
function Frame:SetFrameLevel(n) assert(not combat); self.frameLevel=n end
function Frame:GetFrameLevel() return self.frameLevel or 1 end
function Frame:SetVertexColor(...) self.color={...} end
function Frame:SetColorTexture(...) self.color={...} end
function Frame:SetMouseMotionEnabled(value) self.mouseMotion=value end
function Frame:SetMouseClickEnabled(value) self.mouseClicks=value end
function Frame:CreateLine(_,layer)
    assert(not combat, 'no allocation during combat')
    local line=self:CreateTexture(); line.layer=layer
    function line:SetStartPoint(...) self.start={...} end
    function line:SetEndPoint(...) self.finish={...} end
    function line:SetThickness(n) self.thickness=n end
    return line
end
local script=Frame.SetScript
function Frame:SetScript(key,fn)
    script(self,key,fn)
    if key=='OnEnter' or key=='OnLeave' then self.mouseMotion=true; self.mouseClicks=true end
end
local map=CreateFrame('Frame',nil,UIParent)
map.BorderFrame=CreateFrame('Frame',nil,map)
local sc=CreateFrame('Frame',nil,map)
map.ScrollContainer=sc; sc.Child=CreateFrame('Frame',nil,sc)
sc:SetSize(800,533.333333); sc.Child:SetSize(1000,666.666666)
function sc:GetCanvasScale() return scale end
function sc:GetCurrentScrollX() return cx end
function sc:GetCurrentScrollY() return cy end
map.id=1
function map:GetMapID() return self.id end
function map:OnMapChanged() end
function map:GetGlobalAlpha() return .9 end
local levels={values={PIN_FRAME_LEVEL_MAP_EXPLORATION=2001,PIN_FRAME_LEVEL_ACTIVE_QUEST=2002},ranges={}}
function levels:InsertFrameLevelAbove(key,relative,range)
    assert(not self.values[key] and not combat)
    local target=self.values[relative]+(self.ranges[relative] or 1)
    for name,n in pairs(self.values) do if n>=target then self.values[name]=n+range end end
    self.values[key],self.ranges[key]=target,range
    return true
end
function levels:GetValidFrameLevel(key,index) return assert(self.values[key])+(index or 1)-1 end
function map:GetPinFrameLevelsManager() return levels end
local quest=CreateFrame('Frame',nil,sc.Child)
function quest:ApplyFrameLevel() self:SetFrameLevel(levels:GetValidFrameLevel('PIN_FRAME_LEVEL_ACTIVE_QUEST')) end
function map:ExecuteOnAllPins(fn) fn(quest) end
WorldMapFrame=map
local projections, expands=0,0
C_Map.GetMapInfo=function(id) return {name='Map '..id,mapType=id==100 and 1 or 3} end
C_Map.GetWorldPosFromMapPos=function(id,pos) return id==2 and 1 or 0,pos end
C_Map.GetMapPosFromWorldPos=function(continent,pos,id)
    projections=projections+1
    if id==999 then return 123,pos end -- an API result for a different map is unusable
    if id==100 then local x,y=pos:GetXY(); return id,CreateVector2D(x*.4+continent*.5,y*.8+.1) end
    if (id==1 and continent==0) or (id==2 and continent==1) then return id,pos end
end
C_Map.GetBestMapForUnit=function() return 1 end
C_Map.GetPlayerMapPosition=function() return CreateVector2D(playerX,playerY) end
engine.Navigation.YardsPerUnit=function() return 1000,1000 end
engine.RoadNet.Expand=function(_,path) expands=expands+1; return path end
local function P(x,y,id) return {mapID=id or 1,x=x,y=y} end
local plan={cost=600,steps={
    {method='walk',text='Walk to the flight master',seconds=90,path={P(.10,.30),P(.25,.30),P(.25,.6),P(.60,.60)}},
    {method='taxi',text='Fly to the harbor',seconds=120,path={P(.60,.60),P(.80,.25)}},
    {method='ship',text='Board the boat to Kalimdor',seconds=180,path={P(.80,.25),P(.30,.40,2)}},
    {method='portal',text='Use the portal to Elwynn Forest',seconds=20,path={P(.30,.40,2),P(.90,.80)}},
    {method='walk',text='Walk to the destination',seconds=80,path={P(.90,.80),P(.85,.85)}},
}}
routes.point={map=1,x=.85,y=.85,title='Lakeshire'}
routes.plan=plan
routes.model={index=1,total=5,step=plan.steps[1],remaining=600}
BazGPSDB.routesEnabled=true
assert(BazGPSDB.routesMap and BazGPSDB.routesMapAnimate and M.events)
assert(M.events.events.ADDON_LOADED, 'wait for the native map to load')
combat=true; M:Tick(.05); assert(not M.frame, 'late creation waits out combat')
combat=false; M:Tick(.05)
assert(not M.events.events.ADDON_LOADED, 'the overlay only attaches once')
assert(M.frame:IsShown() and D.frame:IsShown() and M.frame.alpha==.9)
assert(M.usedLines>0 and M.usedBadges>0 and #M.pieces==3, 'walking and flights, but no cross-continent chord or portal line')
assert(D.title:GetText()=='Lakeshire' and D.summary:GetText()=='~10m 00s')
assert(M.top:GetFrameLevel()<quest:GetFrameLevel(), 'route markers stay below interactive quest pins')
for i=1,M.usedBadges do assert(M.badges[i].mouseMotion and not M.badges[i].mouseClicks) end
local originalPieces=M.pieces
local lineCount,badgeCount,expanded=#M.lines,#M.badges,expands
local before=M.marching[1][1].uv[1]
M:Tick(.1)
assert(M.marching[1][1].uv[1]~=before, 'current leg animates toward the next stop')
assert(expands==expanded and M.pieces==originalPieces, 'animation does not rerun road planning or projection')
local faded=false
for i=1,M.usedLines do if M.lines[i][2].color[4]==.22 then faded=true end end
assert(faded, 'walking already behind the player is faded')

-- Freeze the actual drawing commands for a standalone visual QA render.
RouteOverlayPreview={lines={},markers={},title=D.title.text,detail=D.rows[1].text.text,eta=D.summary.text}
for i=1,M.usedLines do for _,line in ipairs(M.lines[i]) do
    table.insert(RouteOverlayPreview.lines,{texture=line.texture,start=line.start,finish=line.finish,uv=line.uv,color=line.color,thickness=line.thickness})
end end
for i=1,M.usedBadges do local b=M.badges[i]
    table.insert(RouteOverlayPreview.markers,{x=b.marker.x,y=b.marker.y,size=b.width,texture=b.fill.texture,color=b.fill.color,alpha=b.alpha})
end

local fogFrame=CreateFrame('Frame',nil,sc.Child)
-- Terrain created after routes shifts their reserved levels; a normal tick repairs them.
levels:InsertFrameLevelAbove('PIN_FRAME_LEVEL_BAZGPS_TERRAIN','PIN_FRAME_LEVEL_MAP_EXPLORATION',1)
M:Tick(.05)
assert(M.frame:GetFrameLevel()>levels:GetValidFrameLevel('PIN_FRAME_LEVEL_BAZGPS_TERRAIN'))
local function Near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' ~= '..tostring(b)) end
-- BazMap pans the road under a stationary viewport. The active line must
-- still start at the player's screen position, including before the first dot.
do
    local points=M.pieces[1].points
    local v={l=0,r=1,t=0,b=1,w=2000,h=1500,scale=1}
    for _,p in ipairs(points) do p.x,p.y=p.x-.05,p.y-.1 end
    M.walked={}
    M:Render(v,1,.08,.33)
    local join=M.lines[1][2]
    Near(join.start[3],60); Near(join.start[4],-345)
    Near(join.finish[3],100); Near(join.finish[4],-300)
    M:Render(v,1,.20,.33)
    Near(join.start[3],300); Near(join.start[4],-345)
    Near(join.finish[3],300); Near(join.finish[4],-300)
    M:Render(v,1,.20,.40)
    assert(join.color[4]==.22, 'no long chord to stale progress')
    for _,p in ipairs(points) do p.x,p.y=p.x+.05,p.y+.1 end
    M.walked={}
end
scale=2; M:Tick(.05)
Near(M.lines[1][2].thickness*scale,10)
assert(M.lines[1][2].texture:find("LineTrail",1,true))
local view=M:View()
for i=1,M.usedLines do
    for _,p in ipairs({M.lines[i][2].start,M.lines[i][2].finish}) do
        assert(p[3]>=view.l*view.w-.001 and p[3]<=view.r*view.w+.001)
        assert(-p[4]>=view.t*view.h-.001 and -p[4]<=view.b*view.h+.001)
    end
end
local lo,hi=M.Clip(-1,.5,2,.5,{l=0,r=1,t=0,b=1}); Near(lo,1/3); Near(hi,2/3)
assert(M.Clip(-1,-1,-.5,-.5,{l=0,r=1,t=0,b=1})==nil)
assert(M:Project(P(.3,.4),999)==nil, 'wrong projected map IDs do not create connections')
assert(M:Project(P(0/0,.4),1)==nil, 'invalid positions are rejected')
assert(M:Project({world={continent=0,x=.3,y=.4}},1)==.3, 'road world coordinates are supported')
scale=.8; cx=.5; cy=.5
routes.model={index=2,total=5,step=plan.steps[2],remaining=400}; M:Tick(.05)
local function CheckTrail(style)
    local line=M.marching[2][1]
    assert(line.texture:find("LineTrail",1,true) and line.color[4]==1)
    for i=1,3 do Near(line.color[i],M.look[style].color[i]) end
end
CheckTrail("flight")
local badge=M.badges[1]; badge.scripts.OnEnter()
playerX=playerX+.001; M:Tick(.05)
assert(M.hovered==badge and GameTooltip.shown, 'movement preserves a stationary hover tooltip')
assert(M.hovered==badge); map:Hide(); assert(not M.frame:IsShown() and not D.frame:IsShown() and not M.hovered)
map:Show()
assert(D.frame:IsShown() and D.toggle:IsShown(), 'opening the map immediately restores Directions')
M:Tick(.05); assert(M.frame:IsShown())
local settings={}; for _,e in ipairs(BazGPS.settingsSpec.entries) do settings[e.key]=e end
settings.routesMapAnimate.set(nil,false); M:Tick(.05)
assert(#M.marching==0 and routes.plan==plan, 'reduced motion is visual only')
local phase=M.phase; M:Tick(.3); assert(M.phase==phase)
settings.routesMap.set(nil,false); assert(not M.frame:IsShown())
M:Tick(.05); assert(not D.frame:IsShown() and routes.plan==plan)
settings.routesMap.set(nil,true); M:Tick(.05); assert(M.frame:IsShown())
map.id=2; map:OnMapChanged(); assert(not M.frame:IsShown())
M:Tick(.05)
assert(M.mapID==2 and M.usedLines==0 and M.usedBadges>0, 'other continent shows local transport/portal stops')
map.id=100; map:OnMapChanged(); M:Tick(.05)
assert(M.usedLines>3, 'world map projects both continents and their boat connection')
settings.routesMapAnimate.set(nil,true)
routes.model.index=3; routes.model.step=plan.steps[3]; M:Tick(.05)
CheckTrail("boat")
routes.model.index=2; routes.model.step=plan.steps[2]
map.id=1; map:OnMapChanged(); M:Tick(.05)
for i=1,30 do M:Tick(.05) end
assert(#M.lines<20 and #M.badges<15, 'reopening and changing maps reuse bounded pools')
combat=true; scale=1.5; M:Tick(.05); combat=false; M:Tick(.05)
routes.model={finished=true}; M:Tick(.05)
assert(D.summary.text=='Arrived' and not M.beacon:IsShown())
-- A long route gets a bounded pool and reserves its budget for the current leg.
local many={}
for i=1,1400 do many[i]=P(i%2==0 and .1 or .9,.2+i*.0001) end
routes.plan={steps={{method='walk',path=many,seconds=2000},plan.steps[2]}}
routes.model={index=2,total=2,step=plan.steps[2],remaining=120}
BazGPSDB.routesMapAnimate=true; scale=.8; M:Tick(.05)
assert(M.usedLines==1200 and #M.lines==1200, 'long routes are capped')
CheckTrail("flight") -- the current leg keeps priority over completed trails
routes:Stop(); assert(not M.frame:IsShown() and not D.frame:IsShown(), 'clearing navigation immediately clears the overlay')
routes.point={map=1,x=.4,y=.5,title='New destination'}; routes.reason='Planning route...'
M:Tick(.05); assert(not M.frame:IsShown() and D.frame:IsShown(), 'planning never displays stale route geometry')
routes:Fail('No route'); assert(not M.frame:IsShown())
routes.point=nil; M:Tick(.05); assert(not D.frame:IsShown())

-- Directions follow real plan state, without changing native canvas geometry.
assert(not D.frame:IsShown() and not D.toggle:IsShown())
local canvasW,canvasH=sc.Child:GetWidth(),sc.Child:GetHeight()
routes.point={map=1,x=.85,y=.85,title='Lakeshire'}; routes.plan=plan; routes.reason=nil
routes.model={index=1,total=5,step=plan.steps[1],remaining=600}
M:Tick(.05)
assert(D.frame:IsShown() and D.toggle:IsShown() and #D.rows>=5)
assert(D.rows[1].bg:IsShown() and not D.rows[2].bg:IsShown())
assert(D.rows[2].time:GetText()==engine.Journey:FormatTime(120))
assert(D.scroll:GetVerticalScrollRange()>0, 'long itinerary scrolls within its panel')
assert(D.bar:IsShown() and D.bar.template=='MinimalScrollBar', 'Directions uses the native window scrollbar')
local range=D.scroll:GetVerticalScrollRange()
D.bar:SetScrollPercentage(1); Near(D.scroll:GetVerticalScroll(),range)
D.bar:SetScrollPercentage(0); Near(D.scroll:GetVerticalScroll(),0)
D.bar:ScrollStepInDirection(1); Near(D.scroll:GetVerticalScroll(),math.min(48,range))
D.bar:ScrollStepInDirection(-1); Near(D.scroll:GetVerticalScroll(),0)
D.scroll.scripts.OnMouseWheel(D.scroll,-1)
local offset=D.scroll:GetVerticalScroll()
Near(offset,math.min(48,range))
routes.model.remaining=599; M:Tick(.05)
assert(D.scroll:GetVerticalScroll()==offset, 'ETA refresh does not steal manual scroll position')
routes.model.index=4; routes.model.step=plan.steps[4]; M:Tick(.05)
assert(D.rows[4].bg:IsShown() and D.rows[1].alpha<1 and D.scroll:GetVerticalScroll()>offset)
assert(D.status:GetText()=='4 / 5')
local function clickTab() D.toggle.mouseUp(D.toggle, "LeftButton", true) end
local function advance(dt) D.clip:GetScript("OnUpdate")(D.clip, dt) end
D.close:Click()
advance(.11)
local halfway=D.frame.point[4]
assert(halfway<0 and halfway>-D.width and D.frame:IsShown(), "drawer slides as the tab moves with it")
assert(D.toggle.point[2]==D.frame)
clickTab(); advance(.05)
assert(D.frame.point[4]>halfway, "another click reverses an in-flight slide")
clickTab(); advance(.23)
assert(not D.frame:IsShown() and D.toggle:IsShown() and BazGPSDB.routesDirections==false)
assert(D.frame.point[4]+D.width<=0 and not D.clip:GetScript("OnUpdate"))
local foldedTabX = D.frame.point[4] + D.width + D.toggle.point[4]
assert(foldedTabX >= -3 and foldedTabX <= 0, "folded tab stays at the map edge with its icon visible")
assert(routes.plan==plan and routes.model.index==4)
clickTab(); advance(.23); assert(D.frame:IsShown() and BazGPSDB.routesDirections and D.frame.point[4]==0)
sc:SetWidth(500); M:Tick(.05); assert(D.frame:IsShown())
sc:SetWidth(270); M:Tick(.05); assert(not D.frame:IsShown() and D.toggle:IsShown())
clickTab(); assert(routes.window:IsShown(), 'small maps can still open the itinerary'); routes.window:Hide()
sc:SetWidth(800); M:Tick(.05); assert(D.frame:IsShown())
sc:SetHeight(300); M:Tick(.05); assert(not D.frame:IsShown())
sc:SetHeight(533.333333); M:Tick(.05); assert(D.frame:IsShown())
local rowHeight=D.rows[1]:GetHeight()
sc:SetHeight(1000); M:Tick(.05)
assert(D.height>800 and D.height<=1000-48-44 and not D.bar:IsShown(), "five steps use the tall map and fit without scrolling")
assert(D.rows[1]:GetHeight()==rowHeight and D.scroll:GetHeight()>D.content:GetHeight(),
    "spare map height goes below the steps")
assert(D.frame.template=="ButtonFrameTemplate" and D.frame.noPortrait and D.toggle.template=="LargeSideTabButtonTemplate")
assert(D.rows[1].number.justifyH=="CENTER" and D.rows[1].number.justifyV=="MIDDLE" and D.rows[1].number.point[2]==D.rows[1].circle)
sc:SetHeight(533.333333); M:Tick(.05)
assert(sc.Child:GetWidth()==canvasW and sc.Child:GetHeight()==canvasH)
function map:SetMapID(id) self.id=id; self:OnMapChanged() end
D.rows[3]:Click(); assert(map.id==2 and routes.plan==plan and routes.model.index==4)
M:Tick(.05); assert(D.frame:IsShown())
combat=true; D.rows[4]:Click(); assert(map.id==2); combat=false
local frameCount=#SettingsTestFrames
for i=1,30 do M:Tick(.05) end
assert(#SettingsTestFrames==frameCount, 'itinerary refresh reuses frames')
routes.plan=nil; routes.model=nil; routes.reason='Planning route...'; M:Tick(.05)
assert(D.empty:IsShown() and not D.rows[1]:IsShown())
routes.reason='Direct guidance: no travel route available'; M:Tick(.05)
assert(D.empty:GetText()==routes.reason, 'fallback reason updates without a new plan')
assert(D.summary:GetText()=='Direct')
routes.plan=plan; routes.model={replan=true}; M:Tick(.05)
assert(not D.rows[1]:IsShown(), 'replanning hides a stale itinerary')
routes.plan=plan; routes.model={finished=true}; M:Tick(.05)
assert(D.summary:GetText()=='Arrived' and not D.rows[5].bg:IsShown())
assert(D.progress:GetWidth()==D.track:GetWidth())
routes.plan={cost=129,steps={plan.steps[1]}}
routes.model={index=1,total=1,step=plan.steps[1],remaining=129}
M:Tick(.05)
assert(D.height<300 and not D.bar:IsShown(), 'one-step routes fit their contents without empty space or scrollbar')
assert(D.scroll:GetHeight()==D.content:GetHeight() and D.scroll:GetVerticalScroll()==0)
assert(D.recalculate.template=='UIPanelButtonTemplate' and D.stop.template=='UIPanelButtonTemplate', 'actions use the native button skin')
assert(D.clip.parent==map.BorderFrame, 'the drawer belongs to the map chrome')
for _, expanded in ipairs({true,false}) do
    D:SetExpanded(expanded)
    for opening=1,6 do
        map:Hide(); assert(not D.frame:IsShown() and not D.toggle:IsShown())
        assert(not M.events:IsShown(), 'the world map stops polling while closed')
        scale=nil
        map:Show()
        assert(M.events:IsShown(), 'opening the map resumes overlay updates')
        map:OnMapChanged()
        M:Tick(.05)
        assert(D.clip:IsShown() and D.toggle:IsShown() and D.frame:IsShown()==expanded,
            'Directions survives map reset before the trail canvas is ready on opening '..opening)
        assert(not M.frame:IsShown() and not D.clip:GetScript('OnUpdate'))
        scale=.8; M:Tick(.05)
        assert(M.frame:IsShown() and D.frame:IsShown()==expanded and BazGPSDB.routesDirections==expanded)
    end
end
clickTab(); advance(.23); D.stop:Click()
assert(not routes.point and not D.frame:IsShown() and not D.toggle:IsShown())
map:Hide(); map:Show(); assert(not D.toggle:IsShown(), 'reopening without a destination keeps Directions hidden')
