-- Exercise the real minimap renderer with native-shaped frames and route geometry.
local routes,gps=BazGPS.Routes,BazGPS:GetModule('GPS')
local M,engine=routes.MinimapOverlay,routes.engine
local Frame=getmetatable(CreateFrame()).__index
local combat,px,py,radius,rotation,facing,shape=false,.5,.5,100,'0',0,'ROUND'
local zone,zoom,outdoor,indoor,inside=1,0,'0','0',false
InCombatLockdown=function() return combat end
function Frame:SetFrameLevel(n) assert(not combat); self.level=n end
function Frame:GetFrameLevel() return self.level or 1 end
function Frame:SetVertexColor(...) self.color={...} end
function Frame:CreateLine(_,layer)
    assert(not combat,'no graphics allocation in combat')
    local line=self:CreateTexture(); line.layer=layer
    function line:SetStartPoint(...) self.start={...} end
    function line:SetEndPoint(...) self.finish={...} end
    function line:SetThickness(n) self.thickness=n end
    return line
end
Minimap=CreateFrame('Frame',nil,UIParent); Minimap:SetSize(200,200)
function Minimap:GetZoom() return zoom end
function Minimap:SetZoom() error('do not change the user minimap to probe its radius') end
function Minimap:IsVisible() return self:IsShown() and UIParent:IsShown() end
C_Minimap={GetViewRadius=function() return radius end}
GetCVar=function(key)
    if key=='rotateMinimap' then return rotation end
    if key=='minimapZoom' then return outdoor end
    if key=='minimapInsideZoom' then return indoor end
end
GetPlayerFacing=function() return facing end
GetMinimapShape=function() return shape end
IsIndoors=function() return inside end
C_Map.GetBestMapForUnit=function() return zone end
C_Map.GetPlayerMapPosition=function() if px then return CreateVector2D(px,py) end end
C_Map.GetWorldPosFromMapPos=function(id,pos) return id,pos end
C_Map.GetMapPosFromWorldPos=function(continent,pos,id) if continent==id then return id,pos end end
engine.Navigation.YardsPerUnit=function() return 1000,1000 end
local expands=0
engine.RoadNet.Expand=function(_,path) expands=expands+1; return path end
local function P(x,y,map) return {mapID=map or 1,x=x,y=y} end
local function Plan(steps)
    routes.plan={cost=120,steps=steps}
    routes.point={map=1,x=.58,y=.5,title='Nearby destination'}
    routes.model={index=1,total=#steps,step=steps[1],remaining=120}
    routes.reason=nil; return routes.plan
end
local function Walk(points) return {method='walk',path=points,seconds=120} end
local function Near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' ~= '..tostring(b)) end
local function Bounds()
    local quarters=engine.MapRoute.MINIMAP_SHAPES[shape]
    for i=1,M.used do for _,p in ipairs({M.lines[i][1].start,M.lines[i][1].finish}) do
        local x,y=p[3],p[4]
        assert(engine.MapRoute.InsideShape(x,y,95.001,quarters),'no lines outside the minimap mask')
        assert(x*x+y*y>=63.999,'player arrow stays clear')
    end end
end
local plan=Plan({Walk({P(.4,.5),P(.58,.5)})})
BazGPSDB.routesEnabled=true
assert(BazGPSDB.routesMinimap==true and M.events,'minimap trail defaults on')
combat=true; M:Tick(.1); assert(not M.frame)
combat=false; M:Tick(.1)
assert(M.frame:IsShown() and M.used==1 and M.badgesUsed>0)
local line=M.lines[1][2]
Near(line.start[3],8); Near(line.finish[3],80); Near(line.finish[4],0)
Near(line.thickness,7)
assert(line.texture:find('LineTrail',1,true) and not M.frame.mouse)
assert(line.color[4]==1, "active walking trail should be opaque")
assert(plan.steps[1].path[2].x==.58,'cache conversion cannot mutate the route')
local originalPieces,originalExpands=M.pieces,expands
local uv=line.uv[1]; M:Tick(.1)
assert(M.pieces==originalPieces and expands==originalExpands and line.uv[1]~=uv)
radius=200; M:Tick(.1); Near(line.finish[3],40)
rotation='1'; facing=math.pi/2; M:Tick(.1)
Near(line.finish[3],0); Near(line.finish[4],-40)
rotation='0'; radius=100
py=.53; M:Tick(.1); Bounds()
Near(line.start[4],8); Near(line.finish[4],30)
assert(M.used==2 and M.pieces==originalPieces)
py=.5
px=.54; M:Tick(.1); Near(line.finish[3],40); Near(line.start[3],8)
px=.5; M:Tick(.1); Bounds()
Near(line.start[3],8); Near(line.finish[3],40)
assert(M.lines[2][2].start[3]>8,'walking progress cannot jump backward')
-- Completed sections never obscure the native player arrow, including long chords.
plan=Plan({Walk({P(.2,.5),P(.8,.5)}),{method='taxi',path={P(.8,.5),P(.9,.7)},seconds=45}})
routes.model.index=2; M:Tick(.1); Bounds()
assert(M.used==2 and M.lines[1][2].color[4]==.22)
-- Round, square and mixed masks, for every segment including diagonal corners.
for _,mapShape in ipairs({'ROUND','SQUARE','CORNER-TOPLEFT','SIDE-RIGHT','TRICORNER-BOTTOMRIGHT'}) do
    shape=mapShape
    Plan({{method='taxi',path={P(.1,.1),P(.9,.9),P(.9,.1),P(.1,.9)},seconds=20}})
    M:Tick(.1); assert(M.used>0); Bounds()
    assert(line.texture:find("LineTrail",1,true) and line.color[4]==1)
    Near(line.thickness,7); Near(line.color[2],routes.MapOverlay.look.flight.color[2])
end
shape='ROUND'
Plan({Walk({P(.5,.5),P(.58,.5)})}); M:Tick(.1)
local settings={}; for _,s in ipairs(BazGPS.settingsSpec.entries) do settings[s.key]=s end
local current=routes.plan
settings.routesMinimap.set(nil,false); assert(not M.frame:IsShown() and routes.plan==current)
M:Tick(.1); assert(not M.frame:IsShown())
settings.routesMinimap.set(nil,true); M:Tick(.1); assert(M.frame:IsShown())
settings.routesMap.set(nil,false); M:Tick(.1)
assert(M.frame:IsShown() and routes.plan==current,'minimap independent of world map setting')
settings.routesMapAnimate.set(nil,false); M:Tick(.1)
local phase=M.phase; uv=M.lines[1][2].uv[1]; M:Tick(.5)
assert(M.phase==phase and M.lines[1][2].uv[1]==uv,'animation toggle also reduces minimap motion')
Minimap:Hide(); assert(not M.frame:IsShown()); M:Tick(.1); assert(not M.frame:IsShown())
Minimap:Show(); M:Tick(.1); assert(M.frame:IsShown())
UIParent:Hide(); M:Tick(.1); assert(not M.frame:IsShown()); UIParent:Show()
px=nil; M:Tick(.1); assert(not M.frame:IsShown()); px=.5
zone=2; M:Tick(.1); assert(M.used==0,'unprojectable maps cannot produce false trails')
zone=1; M:Tick(.1)
rotation='1'; facing=0/0; M:Tick(.1); assert(not M.frame:IsShown())
rotation='0'; facing=0
-- Legacy radius uses read-only zoom/CVar state, then indoors when ambiguous.
C_Minimap=nil; zoom=0; outdoor='0'; indoor='0'; inside=false; Near(M:Radius(),(466+2/3)/2)
inside=true; Near(M:Radius(),150)
zoom=2; indoor='2'; outdoor='0'; inside=false; Near(M:Radius(),90)
zoom=0; Near(M:Radius(),(466+2/3)/2)
C_Minimap={GetViewRadius=function() return 87 end}; Near(M:Radius(),87)
C_Minimap.GetViewRadius=function() error('temporarily unavailable') end; Near(M:Radius(),(466+2/3)/2)
C_Minimap.GetViewRadius=function() return radius end
-- Pool reuse, bounded large routes, and deferred allocations in combat.
M:Tick(.1); local count=#M.lines
for i=1,20 do M:Tick(.1) end; assert(#M.lines==count)
local many={}; for i=1,700 do many[i]=P(i%2==0 and .4 or .6,.46+i*.00001) end
Plan({{method='taxi',path=many,seconds=120}})
combat=true; M:Tick(.1); assert(#M.lines==count)
combat=false; M:Tick(.1); assert(M.used==256 and #M.lines==256); Bounds()
Plan({Walk({P(.5,.5),P(.58,.5)})}); M:Tick(.1)
assert(M.used==1 and not M.lines[2][1]:IsShown(),'unused lines hidden after route shrinks')
Minimap:SetScale(2); M:Tick(.1); Near(M.lines[1][2].thickness*2,7); Minimap:SetScale(1)
routes.model.finished=true; M:Tick(.1); assert(not M.frame:IsShown())
routes.model.finished=nil; M:Tick(.1); assert(M.frame:IsShown())
routes:Stop(); assert(not M.frame:IsShown())
Plan({Walk({P(.5,.5),P(.58,.5)})}); M:Tick(.1); routes:Fail('Unavailable'); assert(not M.frame:IsShown())
Plan({Walk({P(.5,.5),P(.58,.5)})})
M.events.scripts.OnUpdate(nil,.2); assert(not M.error and M.frame:IsShown())
