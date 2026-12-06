-- Real BazGPS map implementation; simulated native MapCanvas and client data.
local M = BazGPS.WorldMap
local function near(a,b) assert(math.abs(a-b)<.00001, tostring(a)..' ~= '..tostring(b)) end
assert(M.tiles[0] and M.tiles[1]) -- each client loaded its real, private tile index
assert(M.reveal[clientVersion == '1.60.1' and 2153 or 2])
for _, pieces in pairs(M.reveal) do
    for key, files in pairs(pieces) do
        local w,h,x,y=key:match('^(%d+):(%d+):(%-?%d+):(%-?%d+)$')
        assert(w and h and x and y)
        local count=0; for id in files:gmatch('%d+') do assert(tonumber(id)>=0); count=count+1 end
        assert(count==math.ceil(tonumber(w)/256)*math.ceil(tonumber(h)/256), key)
    end
end
local nativeTiles = M.tiles
M.tiles = {[0]={},[1]={}}
for key=0,4095 do M.tiles[0][key]=100000+key; M.tiles[1][key]=200000+key end
Enum = {UIMapType={World=1,Continent=2,Zone=3,Dungeon=4}}
local locations = {
    [1429]={mapType=3,instance=0,north=2000,west=2000,dn=-3333.333333,dw=-5000},
    -- Outdoor map extents from Forever's UiMapAssignment (origins are synthetic).
    [2652]={mapType=3,instance=1,north=2000,west=2000,dn=-1366.6660,dw=-2050}, -- Shen'dralas
    [1432]={mapType=3,instance=0,north=2000,west=2000,dn=-1839.5830,dw=-2758.3331}, -- Loch Modan
    [1426]={mapType=3,instance=0,north=2000,west=2000,dn=-3283.3333,dw=-4925}, -- Dun Morogh
    [1415]={mapType=2,instance=0,north=17066.66667,west=17066.66667,dn=-34133.33334,dw=-34133.33334},
    [1414]={mapType=2,instance=1,north=17066.66667,west=17066.66667,dn=-34133.33334,dw=-34133.33334},
    [947]={mapType=1}, [99]={mapType=4},
    [88]={mapType=3,instance=99,north=1,west=1,dn=-1,dw=-1},
}
C_Map.GetMapInfo=function(id) local info=locations[id]; if info then info.mapID=id end; return info end
C_Map.GetMapArtLayers=function() return {{layerWidth=1000,layerHeight=666.666666,tileWidth=256,tileHeight=256}} end
C_Map.GetMapChildrenInfo=function(id) if id==947 then return {{mapID=1415},{mapID=1414}} end return {} end
C_Map.GetMapRectOnMap=function(id) if id==1415 then return .55,.95,.1,.9 else return .05,.45,.1,.9 end end
C_Map.GetWorldPosFromMapPos=function(id,point)
    local info=locations[id]
    if not info or not info.instance then return end
    local u,v=point:GetXY()
    return info.instance,CreateVector2D(info.north+v*info.dn,info.west+u*info.dw)
end
local cursorX,cursorY,combat,openmap=400,400,false,false
local Frame = getmetatable(CreateFrame()).__index
function Frame:SetFrameLevel(value)
    assert(not combat, 'frame levels must wait for combat to end')
    self.frameLevel = value
end
function Frame:GetFrameLevel() return self.frameLevel or 1 end
GetCursorPosition=function() return cursorX,cursorY end
InCombatLockdown=function() return combat end
C_AddOns={IsAddOnLoaded=function(name) return name=='OpenMap' and openmap end}
MAP_CANVAS_MOUSE_WHEEL_ZOOM_BEHAVIOR_NONE=3
MAP_CANVAS_MOUSE_WHEEL_ZOOM_BEHAVIOR_FULL=2
local map=CreateFrame('Frame',nil,UIParent)
local sc=CreateFrame('Frame',nil,map)
WorldMapFrame=map; map.ScrollContainer=sc
sc:SetSize(800,533.333333); sc.Child=CreateFrame('Frame',nil,sc)
sc.Child:SetSize(1000,666.666666)
sc.mouseWheelZoomMode=2
function sc:GetLeft() return 0 end
function sc:GetTop() return 533.333333 end
function sc:GetMap() return map end
function sc:GetCanvasScale() return self.currentScale or self.baseScale end
function sc:GetCurrentLayerIndex()
    -- Match Blizzard's dependency: querying the layer iterates zoomLevels.
    self.layerQueries = (self.layerQueries or 0) + 1
    local bestIndex = 1
    for i, level in ipairs(self.zoomLevels) do
        if (self:GetCanvasScale() or 1) >= level.scale then bestIndex = i end
    end
    return self.zoomLevels[bestIndex].layerIndex
end
function sc:GetCurrentScrollX() return self.currentScrollX or .5 end
function sc:GetCurrentScrollY() return self.currentScrollY or .5 end
function sc:SetMouseWheelZoomMode(mode) assert(not combat); self.mouseWheelZoomMode=mode end
function sc:CreateZoomLevels()
    assert(not combat)
    -- A layout notification can reenter BazGPS before this function has
    -- assigned its new table (the first-open stack reported in game).
    if self.reenterLayout then
        self.zoomLevels, self.baseScale = nil, nil
        self.scripts.OnSizeChanged(self)
        map.scripts.OnShow(map)
        assert(not M.exploration or not M.exploration:IsShown())
    end
    self.baseScale=math.min(self:GetWidth()/1000,self:GetHeight()/666.666666)
    self.zoomLevels={{scale=self.baseScale,layerIndex=1},{scale=self.baseScale*2,layerIndex=1}}
end
function sc:ResetZoom()
    assert(not combat)
    local scale = self.zoomLevels[1].scale -- Blizzard requires initialized levels.
    self.resets=(self.resets or 0)+1
    self.currentScale,self.currentScrollX,self.currentScrollY=scale,.5,.5
end
function sc:CalculateScrollExtents()
    local x=math.min(.5,self:GetWidth()/2/self:GetCanvasScale()/1000)
    local y=math.min(.5,self:GetHeight()/2/self:GetCanvasScale()/666.666666)
    self.scrollXExtentsMin,self.scrollXExtentsMax=x,1-x
    self.scrollYExtentsMin,self.scrollYExtentsMax=y,1-y
end
function sc:SetNormalizedHorizontalScroll(x) assert(not combat); self.actualX=x end
function sc:SetNormalizedVerticalScroll(y) assert(not combat); self.actualY=y end
function sc:MarkAreaTriggersDirty() end
function sc:MarkViewRectDirty() end
function map:GetMapID() return self.id end
function map:OnMapChanged() end
function map:OnCanvasScaleChanged() self.scaleNotices=(self.scaleNotices or 0)+1 end
function map:OnCanvasPanChanged() self.panNotices=(self.panNotices or 0)+1 end
local levels={values={PIN_FRAME_LEVEL_MAP_EXPLORATION=2001,PIN_FRAME_LEVEL_ACTIVE_QUEST=2002}}
function levels:Insert(key, target)
    assert(not self.values[key])
    -- Native definitions above the default level move when a layer is inserted.
    for name, value in pairs(self.values) do
        if value >= target then self.values[name] = value + 1 end
    end
    self.values[key] = target
    return true
end
function levels:InsertFrameLevelAbove(key,relative,range)
    assert(relative=='PIN_FRAME_LEVEL_MAP_EXPLORATION' and range==1)
    return self:Insert(key, self.values[relative] + 1)
end
function levels:InsertFrameLevelBelow(key,relative,range)
    assert(relative=='PIN_FRAME_LEVEL_MAP_EXPLORATION' and range==1)
    return self:Insert(key, self.values[relative])
end
function levels:GetValidFrameLevel(key) return assert(self.values[key]) end
function map:GetPinFrameLevelsManager() return levels end
local nativeExploration, nativeQuest = CreateFrame('Frame',nil,sc.Child), CreateFrame('Frame',nil,sc.Child)
function nativeExploration:ApplyFrameLevel() self:SetFrameLevel(levels:GetValidFrameLevel('PIN_FRAME_LEVEL_MAP_EXPLORATION')) end
function nativeQuest:ApplyFrameLevel() self:SetFrameLevel(levels:GetValidFrameLevel('PIN_FRAME_LEVEL_ACTIVE_QUEST')) end
function map:ExecuteOnAllPins(callback)
    callback(nativeExploration); callback(nativeQuest)
end
local function refreshNativePins() map:ExecuteOnAllPins(function(pin) pin:ApplyFrameLevel() end) end
refreshNativePins()
map.id=1429
local nativeWheel=0
sc:SetScript('OnMouseWheel',function() nativeWheel=nativeWheel+1 end)
local startupReveal = M.reveal
M.reveal = {[77]={['16:16:8:16']='101'}}
C_Map.GetMapArtID = function() return 77 end
C_MapExplorationInfo = {GetExploredMapTextures=function() return {} end}
BazGPSDB.removeFogOfWar = true
M:Attach(); assert(not M.active and not M.terrain)
local toggle
for _,entry in ipairs(BazGPS.settingsSpec.entries) do if entry.key=='terrainMap' then toggle=entry end end
assert(toggle.get()==true)
-- Login: WorldMapFrame exists before its first CreateZoomLevels/ResetZoom.
-- Unrelated ADDON_LOADED events must leave that uninitialized map alone.
for i=1,5 do M.events.scripts.OnEvent(nil,'ADDON_LOADED','OtherAddon') end
assert(sc.zoomLevels==nil and sc.baseScale==nil and sc.resets==nil)
openmap=true; BazGPSDB.terrainMap=true
for i=1,5 do M.events.scripts.OnEvent(nil,'ADDON_LOADED','OpenMap') end
assert(not M.active and sc.zoomLevels==nil and sc.resets==nil and sc.mouseWheelZoomMode==2)
openmap=false; BazGPSDB.terrainMap=false
-- A saved enabled toggle must wait too; never save a nil native snapshot.
toggle.set(nil,true)
assert(not M.active and M.levels==nil and sc.zoomLevels==nil and sc.mouseWheelZoomMode==2)
sc.zoomLevels={}; M:Configure()
assert(not M.active and #sc.zoomLevels==0 and sc.resets==nil)
assert(sc.layerQueries == nil, 'never query the native layer before zoom initialization')
sc.zoomLevels=nil
toggle.set(nil,false); assert(sc.resets==nil)
-- Fog removal also works with terrain disabled. First-show and nested size
-- callbacks wait, then the existing CreateZoomLevels hook retries the reveal.
map:Hide(); map:Show()
assert(sc.layerQueries == nil and not M.exploration)
sc.reenterLayout = true
sc:CreateZoomLevels(); sc:ResetZoom()
assert(not M.active and M.exploration:IsShown())
local startupPoolSize = #M.explorationTextures
sc:CreateZoomLevels()
assert(M.exploration:IsShown() and #M.explorationTextures == startupPoolSize)
toggle.set(nil,true)
sc:CreateZoomLevels()
assert(M.active and M.exploration:IsShown(), 'both map features recover after nested layout initialization')
assert(nativeQuest:GetFrameLevel()==levels:GetValidFrameLevel('PIN_FRAME_LEVEL_ACTIVE_QUEST'), 'new artwork immediately reapplies native pin levels')
refreshNativePins()
assert(M.exploration:GetFrameLevel() < nativeExploration:GetFrameLevel(), 'reveal stays below native exploration')
assert(nativeExploration:GetFrameLevel() < M.terrain:GetFrameLevel(), 'terrain covers explored parchment')
assert(M.terrain:GetFrameLevel() < nativeQuest:GetFrameLevel(), 'inserting artwork preserves visible quest pins')
sc.reenterLayout = false
BazGPSDB.removeFogOfWar = false; M:RefreshExploration()
M.reveal = startupReveal
toggle.set(nil,true)
sc:CreateZoomLevels(); sc:ResetZoom()
assert(M.active and M.nativeLevels and #M.nativeLevels==2)
toggle.set(nil,false)
assert(not M.active and #sc.zoomLevels==2 and sc.mouseWheelZoomMode==2)
local resetCount=sc.resets
for i=1,5 do M.events.scripts.OnEvent(nil,'ADDON_LOADED','OtherAddon') end
assert(sc.resets==resetCount) -- repeated restoration is a no-op
toggle.set(nil,true)
assert(M.active and M.geometry.mapID==1429 and sc.mouseWheelZoomMode==3 and #sc.zoomLevels>10)
local region=M.geometry.regions[1]
local north,west=M.ToWorld(region,.2,.7)
local u,v=M.FromWorld(region,north,west)
near(u,.2); near(v,.7)
-- Keep the point under a cursor away from the viewport center stationary.
M:SetView(M.minimum*2,.5,.5)
cursorX,cursorY=500,300
local dx,dy=M:CursorOffset()
local old=sc:GetCanvasScale()
local anchorX=.5+dx/(M.geometry.width*old)
local anchorY=.5+dy/(M.geometry.height*old)
sc.scripts.OnMouseWheel(sc,3); assert(nativeWheel==1 and M.anim)
for i=1,50 do
    M:Update(.016)
    local scale=sc:GetCanvasScale()
    near(sc:GetCurrentScrollX()+dx/(M.geometry.width*scale),anchorX)
    near(sc:GetCurrentScrollY()+dy/(M.geometry.height*scale),anchorY)
end
assert(not M.anim and sc:GetCanvasScale()>old and map.scaleNotices>0)
assert(M.visibleTiles>0 and M.visibleTiles<=128)
local tile, key
for k,t in pairs(M.tileTextures) do tile,key=t,k; break end
assert(tile.alpha>0 and tile.alpha<=1)
assert(tile.uv[1]>=0 and tile.uv[2]<=1 and tile.uv[3]>=0 and tile.uv[4]<=1)
local count=#M.texturePool
for i=1,20 do M:Update(.016) end
assert(#M.texturePool==count and M.tileTextures[key]==tile) -- reuse stable tiles
-- A later artwork registration (including enabling fog reveal after terrain)
-- moves native levels. Panning/reacquiring native pins must not cover terrain.
levels:InsertFrameLevelBelow('TEST_LATE_ARTWORK','PIN_FRAME_LEVEL_MAP_EXPLORATION',1)
refreshNativePins()
M:Update(.2)
assert(nativeExploration:GetFrameLevel() < M.terrain:GetFrameLevel(), 'late artwork must not leave parchment above terrain')
assert(M.terrain:GetFrameLevel() < nativeQuest:GetFrameLevel())
assert(#M.texturePool==count and M.tileTextures[key]==tile, 'reordering must preserve terrain tiles and their fade')
-- Missing files keep the painted map underneath instead of a green placeholder.
function tile:IsObjectLoaded() return false end
M:Update(.016); assert(tile.alpha==0)
function tile:IsObjectLoaded() return true end
M:Update(.016); assert(tile.alpha>0 and tile.alpha<1)
sc.scripts.OnMouseWheel(sc,-2); assert(M.anim)
sc.scripts.OnMouseDown(sc,'LeftButton'); assert(not M.anim)
-- Existing clicks/waypoint coordinates stay on the native canvas.
local waypoint=BazGPS:AddWaypoint(1429,.6,.4,'Map test')
assert(waypoint and waypoint.x==.6 and waypoint.y==.4)
-- Deferred toggle in combat must not write scale/scroll/modes.
combat=true; toggle.set(nil,false)
assert(M.pending and M.active and sc.mouseWheelZoomMode==3)
M:Update(.1)
combat=false; M.events.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
assert(not M.active and sc.mouseWheelZoomMode==2 and #sc.zoomLevels==2 and not M.terrain:IsShown())
near(sc:GetCanvasScale(),sc.baseScale)
assert(BazGPS:GetActiveWaypoint()==waypoint)
-- A fitted zone always opens on parchment, even if a terrain tile would
-- already be several hundred pixels wide. Zooming back out restores the overview.
toggle.set(nil,true)
for _,width in ipairs({800,1508}) do
    sc:SetSize(width,width*2/3)
    for _,id in ipairs({2652,1432,1426}) do
        map.id=id; sc:CreateZoomLevels(); sc:ResetZoom(); map:OnMapChanged()
        M:Update(.2)
        assert(M.active and M.visibleTiles==0 and not M.terrain:IsShown(), 'parchment at minimum zoom: '..id)
        M:SetView(M.minimum*1.25,.5,.5); M:Update(.2)
        if width==1508 and id==2652 then
            local _,t=next(M.tileTextures)
            assert(t and t.alpha>0 and t.alpha<.5, 'first wheel step eases into terrain on a small zone')
        end
        M:SetView(M.minimum*6,.5,.5); M:Update(.2)
        local _,t=next(M.tileTextures)
        assert(t and t.alpha==1, 'fully opaque close-up terrain: '..id)
        sc.scripts.OnMouseWheel(sc,-12)
        for i=1,60 do M:Update(.016) end
        near(sc:GetCanvasScale(),M.minimum)
        assert(M.visibleTiles==0 and not M.terrain:IsShown(), 'zooming out clears old terrain: '..id)
    end
end
sc:SetSize(800,533.333333)
-- Unsupported/underground maps retain normal art and wheel behavior.
toggle.set(nil,true)
map.id=99; sc:CreateZoomLevels(); sc:ResetZoom(); map:OnMapChanged()
assert(not M.active and sc.mouseWheelZoomMode==2)
map.id=88; sc:CreateZoomLevels(); map:OnMapChanged(); assert(not M.active)
map.id=1429; sc:CreateZoomLevels(); sc:ResetZoom(); map:OnMapChanged(); assert(M.active)
combat=true; map.id=99; map:OnMapChanged()
assert(not M.active and M.pending and not M.terrain:IsShown())
combat=false; sc:CreateZoomLevels(); sc:ResetZoom(); M.events.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
assert(not M.active and sc.mouseWheelZoomMode==2)
map.id=1429; sc:CreateZoomLevels(); sc:ResetZoom(); map:OnMapChanged(); assert(M.active)
map:Hide(); assert(not M.terrain:IsShown())
map:Show(); M:Update(.2); assert(M.active)
-- Two continents project into the normal world-map artwork independently.
map.id=947; sc:CreateZoomLevels(); sc:ResetZoom(); map:OnMapChanged()
assert(M.active and #M.geometry.regions==2)
for _,r in ipairs(M.geometry.regions) do
    local n,w=M.ToWorld(r,(r.l+r.r)/2,.5)
    local x,y=M.FromWorld(r,n,w); near(x,(r.l+r.r)/2); near(y,.5)
end
M:SetView(M.maximum,.75,.5); M:Update(.2); assert(M.visibleTiles>0)
local prior=M.maximum
sc:SetSize(600,400); sc:CreateZoomLevels(); sc.scripts.OnSizeChanged(sc)
assert(M.maximum<prior and not M.anim)
-- No OpenMap bridge or globals are installed. A second map owner is rejected.
toggle.set(nil,false); openmap=true; toggle.set(nil,true)
assert(toggle.get()==false and not M.active)
openmap=false; toggle.set(nil,true); assert(M.active)
-- Restricted/invalid map positions fall back, without secret arithmetic.
C_Map.GetWorldPosFromMapPos=function() return 0,CreateVector2D(0/0,100) end
map.id=1429; sc:CreateZoomLevels(); map:OnMapChanged(); assert(not M.active)
M.tiles=nativeTiles

-- Reveal uses separate pooled art, independent of terrain and native explored
-- overlays. Four files include a narrow last column and short last row.
local nativeReveal=M.reveal
M.reveal={[77]={['300:260:8:16']='101,102,103,104',['16:16:400:0']='105'}}
local art,layer=77,1
local explored={{textureWidth=16,textureHeight=16,offsetX=400,offsetY=0}}
C_Map.GetMapArtID=function() return art end
C_Map.GetMapArtLayers=function() return {{layerWidth=1000,layerHeight=666.666666,tileWidth=256,tileHeight=256}} end
C_MapExplorationInfo={GetExploredMapTextures=function() return explored end}
function sc:GetCurrentLayerIndex() return layer end
local masks={}
function map:AddMaskableTexture(texture) masks[texture]=true end
local fog
for _,entry in ipairs(BazGPS.settingsSpec.entries) do if entry.key=='removeFogOfWar' then fog=entry end end
toggle.set(nil,false); fog.set(nil,true)
assert(not M.active and M.exploration:IsShown() and #M.explorationTextures==4)
local t1,t2,t3,t4=unpack(M.explorationTextures)
assert(t1.texture==101 and t2.texture==102 and t3.texture==103 and t4.texture==104)
near(t2:GetWidth(),44); near(t2.uv[2],44/64)
near(t3:GetHeight(),4); near(t3.uv[4],4/16)
assert(t4.point[4]==264 and t4.point[5]==-272 and masks[t4])
assert(#explored==1) -- never mutate Blizzard's returned explored set
local poolSize=#M.explorationTextures
M:RefreshExploration(); assert(#M.explorationTextures==poolSize)
-- Layout changes can alter a plain child frame's level without changing the
-- map/art cache stamp. Repair the order without rebuilding the texture pool.
M.exploration:SetFrameLevel(nativeQuest:GetFrameLevel()+10)
M:RefreshExploration()
assert(M.exploration:GetFrameLevel() < nativeExploration:GetFrameLevel())
assert(#M.explorationTextures==poolSize and M.explorationTextures[1]==t1)
M.exploration:SetFrameLevel(nativeQuest:GetFrameLevel()+10)
M:Update(.1)
assert(M.exploration:GetFrameLevel() < nativeExploration:GetFrameLevel(), 'fog-only mode also follows frame levels')
function t1:IsObjectLoaded() return false end
M:RefreshExploration(true); assert(t1.alpha==0 and M.explorationWaiting)
function t1:IsObjectLoaded() return true end
M:Update(.1); assert(t1.alpha==1 and not M.explorationWaiting)
explored[#explored+1]={textureWidth=300,textureHeight=260,offsetX=8,offsetY=16}
M.events.scripts.OnEvent(nil,'MAP_EXPLORATION_UPDATED')
assert(not M.exploration:IsShown() and not t1:IsShown())
explored={}; M.events.scripts.OnEvent(nil,'MAP_EXPLORATION_UPDATED')
assert(M.exploration:IsShown() and #M.explorationTextures==5)
layer=2; map:OnCanvasScaleChanged(); assert(not M.exploration:IsShown())
layer=1; map:OnCanvasScaleChanged(); assert(M.exploration:IsShown())
art=999; map:OnMapChanged(); assert(not M.exploration:IsShown())
art=77; map:OnMapChanged(); assert(M.exploration:IsShown())
map:Hide(); assert(not M.exploration:IsShown())
map:Show(); assert(M.exploration:IsShown())
fog.set(nil,false); assert(not M.exploration:IsShown() and #explored==0)
combat=true; fog.set(nil,true); assert(M.pending and not M.exploration:IsShown())
combat=false; M.events.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED'); assert(M.exploration:IsShown())
combat=true; map.id=99; map:OnMapChanged(); assert(not M.exploration:IsShown())
combat=false; M.events.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED'); assert(M.exploration:IsShown())
openmap=true; M:Configure(); assert(not M.exploration:IsShown())
openmap=false; fog.set(nil,false); M.reveal=nativeReveal
