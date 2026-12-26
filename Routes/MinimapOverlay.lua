-- SPDX-License-Identifier: MIT
-- Minimap projection follows Mapzeroth's MIT MinimapLines design (Copyright
-- 2026 tr0tsky); shared clipping and progress geometry lives in Vendor/MapRoute.
local addonName = ...
local host, routes = BazGPS, BazGPS.Routes
if not routes then return end
local gps, engine = host:GetModule("GPS"), routes.engine
local geometry = engine.MapRoute
local M = {lines={},badges={},phase=0}
routes.MinimapOverlay = M
gps.config.defaults.routesMinimap = true
local MEDIA = "Interface\\AddOns\\"..addonName.."\\Routes\\Media\\"
local MAX_LINES, MAX_BADGES = 256, 32
local SIZES = {
    outdoor={[0]=466+2/3,400,333+1/3,266+2/3,200,133+1/3},
    indoor={[0]=300,240,180,120,80,50},
}
local SHAPES = {step="Step",edge="Ring",stop="Ring",portIn="PortIn",portOut="PortOut",dest="Dest"}
local function Number(n) return gps:ReadableNumber(n) end

function M:Hide()
    if self.frame then self.frame:Hide() end
end
function M:Invalidate()
    self.plan,self.mapID=nil,nil; self:Hide()
end
function M:Radius()
    if C_Minimap and C_Minimap.GetViewRadius then
        local ok,r=pcall(C_Minimap.GetViewRadius)
        r=ok and Number(r)
        if r and r>0 then return r end
    end
    -- Older clients: use the native zoom tables without changing the user's
    -- zoom to probe its state. The live radius API takes precedence when present.
    local zoom=Minimap.GetZoom and Number(Minimap:GetZoom())
    if not zoom then return end
    local outdoor=GetCVar and tonumber(GetCVar("minimapZoom"))
    local indoor=GetCVar and tonumber(GetCVar("minimapInsideZoom"))
    local inside
    if indoor~=outdoor and zoom==indoor then inside=true
    elseif indoor~=outdoor and zoom==outdoor then inside=false
    else inside=IsIndoors and IsIndoors() end
    local size=SIZES[inside and "indoor" or "outdoor"][zoom]
    return size and size/2
end
function M:Ensure()
    if self.frame then return true end
    if not Minimap or InCombatLockdown() or not Minimap.CreateLine then return false end
    self.frame=CreateFrame("Frame",nil,Minimap)
    self.frame:SetAllPoints(Minimap); self.frame:EnableMouse(false)
    self.frame:SetFrameLevel(Minimap:GetFrameLevel()+1)
    Minimap:HookScript("OnHide",function() M:Hide() end)
    self.frame:Hide(); return true
end
function M:Cache(plan,mapID)
    local sx,sy=engine.Navigation.YardsPerUnit(mapID)
    if not Number(sx) or not Number(sy) or sx<=0 or sy<=0 then return false end
    local pieces,markers=geometry:Pieces(plan,mapID,function(p) return routes.MapOverlay:Project(p,mapID) end)
    for _,piece in ipairs(pieces) do
        local along=0
        for i,p in ipairs(piece.points) do
            p.x,p.y=p.x*sx,p.y*sy
            local prev=piece.points[i-1]
            if prev then along=along+math.sqrt((p.x-prev.x)^2+(p.y-prev.y)^2) end
            p.along=along
        end
    end
    for _,marker in ipairs(markers) do marker.x,marker.y=marker.x*sx,marker.y*sy end
    self.plan,self.mapID,self.sx,self.sy=plan,mapID,sx,sy
    self.pieces,self.markers,self.walked=pieces,markers,{}
    return true
end
function M:Line(look,ax,ay,bx,by,from,to,thickness,alpha,moving)
    if self.used>=MAX_LINES or (bx-ax)^2+(by-ay)^2<.01 then return end
    local index=self.used+1
    local pair=self.lines[index]
    if not pair then
        if InCombatLockdown() then return end
        pair={self.frame:CreateLine(nil,"ARTWORK"),self.frame:CreateLine(nil,"OVERLAY")}; self.lines[index]=pair
    end
    self.used=index
    local period=thickness*look.period/8
    local phase=moving and self.phase or 0
    for i,line in ipairs(pair) do
        line:SetTexture(MEDIA..look.tile..(i==1 and "Edge" or ""),"REPEAT","CLAMP","TRILINEAR")
        line:SetThickness(thickness)
        line:SetStartPoint("CENTER",self.frame,ax,ay); line:SetEndPoint("CENTER",self.frame,bx,by)
        line:SetTexCoord(from/period-phase,to/period-phase,0,1)
        if i==1 then line:SetVertexColor(.025,.035,.045,alpha)
        else line:SetVertexColor(look.color[1],look.color[2],look.color[3],alpha) end
        line:Show()
    end
end
function M:Marker(marker,x,y,current,unit)
    if self.badgesUsed>=MAX_BADGES then return end
    local index=self.badgesUsed+1; local pair=self.badges[index]
    if not pair then
        if InCombatLockdown() then return end
        pair={self.frame:CreateTexture(nil,"ARTWORK"),self.frame:CreateTexture(nil,"OVERLAY")}; self.badges[index]=pair
    end
    self.badgesUsed=index
    local stepIndex=marker.step or marker.index or #self.plan.steps
    local step=self.plan.steps[stepIndex]
    local style=marker.style or (step and geometry:StyleOf(step.method)) or "foot"
    local color=marker.kind=="dest" and {1,.86,.43} or (routes.MapOverlay.look[style] or routes.MapOverlay.look.foot).color
    local shape=SHAPES[marker.kind] or "Step"
    for i,t in ipairs(pair) do
        t:ClearAllPoints(); t:SetPoint("CENTER",self.frame,"CENTER",x,y); t:SetSize(12*unit,12*unit)
        t:SetTexture(MEDIA..shape..(i==1 and "Edge" or ""))
        local c=i==1 and {.025,.035,.045} or color
        t:SetVertexColor(c[1],c[2],c[3],stepIndex<current and .25 or 1); t:Show()
    end
end
function M:Tick(elapsed)
    local plan,model=routes.plan,routes.model
    if not Minimap or not routes.point or not plan or (model and (model.replan or model.finished))
        or not gps:GetSetting("routesEnabled") or gps:GetSetting("routesMinimap")==false
        or not (Minimap.IsVisible and Minimap:IsVisible() or not Minimap.IsVisible and Minimap:IsShown()) then self:Hide(); return end
    if not self:Ensure() then return end
    local mapID=Number(C_Map.GetBestMapForUnit("player"))
    local pos=mapID and C_Map.GetPlayerMapPosition(mapID,"player")
    if not pos then self:Hide(); return end
    local px,py=pos:GetXY(); px,py=Number(px),Number(py)
    local radius=self:Radius()
    if not px or not py or not radius or not Number(radius) or radius<=0 then self:Hide(); return end
    if self.plan~=plan or self.mapID~=mapID then if not self:Cache(plan,mapID) then self:Hide(); return end end
    local width,height=Number(Minimap:GetWidth()),Number(Minimap:GetHeight())
    if not width or not height or math.min(width,height)<=0 then self:Hide(); return end
    local half=math.min(width,height)/2
    local unit=UIParent:GetEffectiveScale()/self.frame:GetEffectiveScale()
    local rim=half-5*unit
    if rim<=0 then self:Hide(); return end
    local ypp=radius/half
    px,py=px*self.sx,py*self.sy
    local angle=0
    if GetCVar and GetCVar("rotateMinimap")=="1" then
        local facing=Number(GetPlayerFacing()); if not facing then self:Hide(); return end
        angle=-facing
    end
    local function Pixel(x,y)
        local east,north=x-px,py-y
        if angle~=0 then east,north=geometry.Rotate(east,north,angle) end
        return east/ypp,north/ypp
    end
    local shape=GetMinimapShape and GetMinimapShape() or "ROUND"
    local quarters=geometry.MINIMAP_SHAPES[shape] or geometry.MINIMAP_SHAPES.ROUND
    local current=model and model.index or 1
    local animate=gps:GetSetting("routesMapAnimate")~=false
    if animate then self.phase=(self.phase+elapsed*.38)%1 end
    self.used,self.badgesUsed=0,0
    -- Spend the bounded pool on the current leg before future/past connections.
    local order={}
    for i,p in ipairs(self.pieces) do if p.step==current then order[#order+1]=i end end
    for i,p in ipairs(self.pieces) do if p.step>current then order[#order+1]=i end end
    for i,p in ipairs(self.pieces) do if p.step<current then order[#order+1]=i end end
    for _,key in ipairs(order) do
        local piece=self.pieces[key]
        local look=routes.MapOverlay.look[piece.style] or routes.MapOverlay.look.foot
        local active,done=piece.step==current,piece.step<current
        local first,cut,player=1,nil,nil
        if active and piece.style=="foot" then
            local seg,t,_,_,gap=routes.WalkJoin(piece.points,px,py,self.walked[key])
            if seg then
                self.walked[key]={seg=seg,t=t}; first=seg
                local a,b=piece.points[seg],piece.points[seg+1]
                cut={x=a.x+(b.x-a.x)*t,y=a.y+(b.y-a.y)*t,along=a.along+(b.along-a.along)*t}
                if gap then player={x=px,y=py,along=cut.along-gap} end
            end
        end
        -- Include the join in the usual rotation, rim and player-arrow clipping.
        for i=player and first-1 or first,#piece.points-1 do
            if self.used>=MAX_LINES then break end
            local a,b=(i==first and cut) or piece.points[i],piece.points[i+1]
            if i<first then a,b=player,cut end
            local ax,ay=Pixel(a.x,a.y); local bx,by=Pixel(b.x,b.y)
            for _,part in ipairs(geometry.ClipShape(ax,ay,bx,by,rim,quarters)) do
                local function Draw(x1,y1,x2,y2)
                    local from=a.along/ypp+math.sqrt((x1-ax)^2+(y1-ay)^2)
                    local to=a.along/ypp+math.sqrt((x2-ax)^2+(y2-ay)^2)
                    self:Line(look,x1,y1,x2,y2,from,to,7*unit,done and .22 or active and 1 or .6,active and animate)
                end
                -- Keep the native player arrow readable in the center.
                local x1,y1,x2,y2=geometry.ClipCircle(part[1],part[2],part[3],part[4],8*unit)
                if x1 then Draw(part[1],part[2],x1,y1); Draw(x2,y2,part[3],part[4])
                else Draw(unpack(part)) end
            end
        end
    end
    for _,marker in ipairs(self.markers) do
        local x,y=Pixel(marker.x,marker.y)
        if x*x+y*y>(14*unit)^2 and geometry.InsideShape(x,y,rim-6*unit,quarters) then self:Marker(marker,x,y,current,unit) end
    end
    for i=self.used+1,#self.lines do self.lines[i][1]:Hide(); self.lines[i][2]:Hide() end
    for i=self.badgesUsed+1,#self.badges do self.badges[i][1]:Hide(); self.badges[i][2]:Hide() end
    if not InCombatLockdown() and self.frame:GetFrameLevel()~=Minimap:GetFrameLevel()+1 then self.frame:SetFrameLevel(Minimap:GetFrameLevel()+1) end
    self.frame:Show()
end
function host:InitializeRouteMinimap()
    if M.events then return end
    for _,name in ipairs({"Stop","Fail","Request"}) do hooksecurefunc(routes,name,function() M:Invalidate() end) end
    local frame=CreateFrame("Frame"); M.events=frame
    local elapsed=0
    frame:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<(M.error and 1 or .1) then return end
        local delta=elapsed; elapsed=0
        local ok,err=pcall(M.Tick,M,delta); M.error=not ok and tostring(err) or nil
        if not ok then M:Hide() end
    end)
end
