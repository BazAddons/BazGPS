-- SPDX-License-Identifier: GPL-2.0-or-later
-- Road geometry and tintable textures are from Mapzeroth (MIT), see Vendor/LICENSE.
local addonName = ...
local host, routes = BazGPS, BazGPS.Routes
if not routes then return end
local engine, gps = routes.engine, host:GetModule("GPS")
local M = { lines = {}, badges = {}, phase = 0 }
routes.MapOverlay = M
gps.config.defaults.routesMap = true
gps.config.defaults.routesMapAnimate = true

local LEVEL = "PIN_FRAME_LEVEL_BAZGPS_ROUTE"
local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Routes\\Media\\"
local MAX_LINES, MAX_BADGES = 1200, 96
local LOOK = {
    foot = { tile = "LineDot", period = 12, color = { .22, .93, .82 } },
    flight = { tile = "LineDash", period = 18, color = { 1, .77, .28 } },
    boat = { tile = "LineSolid", period = 8, color = { .30, .67, 1 } },
    ability = { color = { .78, .52, 1 } },
}
local SHAPES = { step = "Step", edge = "Ring", portOut = "PortOut", portIn = "PortIn", dest = "Dest", stop = "Ring" }
local SIZES = { step = 9, edge = 16, portOut = 20, portIn = 20, dest = 20, stop = 12 }
M.look = LOOK

local function Number(value) return gps:ReadableNumber(value) end
local function Inside(x, y, v) return x >= v.l and x <= v.r and y >= v.t and y <= v.b end

-- Liang-Barsky clipping keeps long off-screen roads out of the line pool. The
-- fractions also preserve the dot/dash phase when the viewport cuts a segment.
function M.Clip(ax, ay, bx, by, v)
    local dx, dy, lo, hi = bx - ax, by - ay, 0, 1
    local function Edge(p, q)
        if p == 0 then return q >= 0 end
        local t = q / p
        if p < 0 then lo = math.max(lo, t) else hi = math.min(hi, t) end
        return lo < hi
    end
    if Edge(-dx, ax-v.l) and Edge(dx, v.r-ax) and Edge(-dy, ay-v.t) and Edge(dy, v.b-ay) then return lo, hi end
end

function M:Project(point, mapID)
    if not point then return end
    local ok, x, y = pcall(function()
        if point.mapID == mapID then return point.x, point.y end
        local continent, world
        if point.mapID and Number(point.x) and Number(point.y) then
            continent, world = C_Map.GetWorldPosFromMapPos(point.mapID, CreateVector2D(point.x, point.y))
        elseif point.world and Number(point.world.x) and Number(point.world.y) then
            continent, world = point.world.continent, CreateVector2D(point.world.x, point.world.y)
        end
        if not world then return end
        local projected, position = C_Map.GetMapPosFromWorldPos(continent, world, mapID)
        -- Never connect coordinates returned for another floor or continent.
        if projected == mapID and position then return position:GetXY() end
    end)
    if ok and Number(x) and Number(y) then return x, y end
end

function M:Hide()
    if self.frame then self.frame:Hide(); self.card:Hide() end
    if routes.Directions then routes.Directions:Hide() end
    if self.hovered then GameTooltip:Hide(); self.hovered = nil end
    self.marching = {}
    self.viewKey = nil
end

function M:Invalidate()
    self.plan, self.viewKey = nil, nil
    self:Hide()
end

local function Label(parent, font, x, y)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, y)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

function M:EnsureFrame()
    if self.frame then return true end
    if InCombatLockdown() then return false end
    local map, sc = self.map, self.sc
    local levels = map:GetPinFrameLevelsManager()
    if not levels or not sc.Child.CreateLine then return false end
    local relative = host.WorldMap and host.WorldMap.terrain and "PIN_FRAME_LEVEL_BAZGPS_TERRAIN" or "PIN_FRAME_LEVEL_MAP_EXPLORATION"
    -- Lines, marker container, then its hover frames: all below native pins.
    if not levels:InsertFrameLevelAbove(LEVEL, relative, 3) then return false end
    local frame = CreateFrame("Frame", nil, sc.Child)
    frame:SetAllPoints(sc.Child)
    frame:EnableMouse(false)
    self.frame = frame
    self.top = CreateFrame("Frame", nil, frame)
    self.top:SetAllPoints(frame); self.top:EnableMouse(false)
    self.beacon = self.top:CreateTexture(nil, "BACKGROUND")
    self.beacon:SetTexture(MEDIA .. "Ring", "CLAMP", "CLAMP", "TRILINEAR")
    self.card = CreateFrame("Frame", nil, sc)
    -- Clear the zone title and leave room for the native quest-pane toggle.
    self.card:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -44, 12)
    self.card:SetSize(320, 61); self.card:EnableMouse(false)
    local bg = self.card:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(.025, .04, .055, .94)
    local accent = self.card:CreateTexture(nil, "BORDER")
    accent:SetPoint("TOPLEFT"); accent:SetPoint("BOTTOMLEFT"); accent:SetWidth(2)
    accent:SetColorTexture(.95, .74, .32, 1)
    self.card.title = Label(self.card, "GameFontNormalSmall", 12, -9)
    self.card.eta = self.card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    self.card.eta:SetPoint("TOPRIGHT", -12, -9)
    self.card.detail = Label(self.card, "GameFontHighlightSmall", 12, -26)
    self.card.legend = Label(self.card, "GameFontHighlightSmall", 12, -44)
    self.card.legend:SetText("|cff38edd1Walk|r   |cffffc447Flight|r   |cff4dabffTransport|r   |cffc785ffPortal|r")
    -- New definitions shift existing pin levels, including quest/player pins.
    if map.ExecuteOnAllPins then map:ExecuteOnAllPins(function(pin) if pin.ApplyFrameLevel then pin:ApplyFrameLevel() end end) end
    if host.WorldMap then host.WorldMap:RefreshArtworkFrameLevels() end
    return true
end

function M:SyncLevels()
    if InCombatLockdown() then return end
    local levels = self.map:GetPinFrameLevelsManager()
    local low, high = levels:GetValidFrameLevel(LEVEL), levels:GetValidFrameLevel(LEVEL, 2)
    if self.frame:GetFrameLevel() ~= low then self.frame:SetFrameLevel(low) end
    if self.top:GetFrameLevel() ~= high then self.top:SetFrameLevel(high) end
    -- This is a fixed HUD card, not part of the zoomed map artwork.
    if self.card:GetFrameLevel() ~= high+10 then self.card:SetFrameLevel(high+10) end
end

function M:Cache(plan, mapID)
    self.pieces, self.markers = engine.MapRoute:Pieces(plan, mapID, function(p) return self:Project(p, mapID) end)
    self.walked = {}
    local ok, sx, sy = pcall(engine.Navigation.YardsPerUnit, mapID)
    self.yardsX, self.yardsY = ok and Number(sx), ok and Number(sy)
    if self.yardsX and self.yardsY then
        for _, piece in ipairs(self.pieces) do
            piece.yards = {}
            local along = 0
            for i, p in ipairs(piece.points) do
                local x, y = p.x*sx, p.y*sy
                local last = piece.yards[i-1]
                if last then along = along + math.sqrt((x-last.x)^2 + (y-last.y)^2) end
                piece.yards[i] = { x=x, y=y, along=along }
            end
        end
    end
    self.plan, self.mapID, self.viewKey = plan, mapID, nil
end

function M:View()
    local sc, child = self.sc, self.sc.Child
    local w, h = Number(child:GetWidth()), Number(child:GetHeight())
    local scale = Number(sc:GetCanvasScale())
    local cx, cy = Number(sc:GetCurrentScrollX()), Number(sc:GetCurrentScrollY())
    if not w or not h or not scale or not cx or not cy or math.min(w,h,scale) <= 0 then return end
    local hw, hh = sc:GetWidth()/(2*w*scale), sc:GetHeight()/(2*h*scale)
    return { w=w, h=h, scale=scale, l=math.max(0,cx-hw), r=math.min(1,cx+hw),
        t=math.max(0,cy-hh), b=math.min(1,cy+hh) }
end

function M:Line(look, ax, ay, bx, by, from, to, thickness, color, alpha, animate)
    if self.usedLines >= MAX_LINES then return end
    local index = self.usedLines + 1
    local pair = self.lines[index]
    if not pair then
        if InCombatLockdown() then return end
        pair = { self.frame:CreateLine(nil, "ARTWORK"), self.frame:CreateLine(nil, "OVERLAY") }
        self.lines[index] = pair
    end
    self.usedLines = index
    local period = thickness * look.period / 8
    local u, v = from/period, to/period
    local shift = animate and self.phase or 0
    for i, line in ipairs(pair) do
        line:SetTexture(MEDIA .. look.tile .. (i == 1 and "Edge" or ""), "REPEAT", "CLAMP", "TRILINEAR")
        line:SetThickness(thickness)
        line:SetStartPoint("TOPLEFT", self.frame, ax, -ay)
        line:SetEndPoint("TOPLEFT", self.frame, bx, -by)
        line:SetTexCoord(u-shift, v-shift, 0, 1)
        if i == 1 then line:SetVertexColor(.025,.035,.045,alpha*.95)
        else line:SetVertexColor(color[1],color[2],color[3],alpha) end
        line:Show()
        if animate then self.marching[#self.marching+1] = {line,u,v} end
    end
end

function M:Tooltip(badge)
    local marker, step = badge.marker, badge.step
    GameTooltip:SetOwner(badge, "ANCHOR_RIGHT")
    if marker.kind == "dest" then
        GameTooltip:SetText(routes.point and routes.point.title or "Destination")
        GameTooltip:AddLine("Route destination", .95,.76,.35)
    else
        local index = marker.step or marker.index
        GameTooltip:SetText("Step " .. (index or "") .. " · " .. (step and (step.text or step.name) or "Travel connection"))
        if marker.kind == "portIn" then GameTooltip:AddLine("Arrival point", .78,.52,1)
        elseif marker.kind == "portOut" then GameTooltip:AddLine("Use the portal, spell or item here", .78,.52,1) end
        if step and Number(step.seconds) then GameTooltip:AddLine("Estimated: " .. engine.Journey:FormatTime(step.seconds), 1,1,1) end
        if step and step.method == "taxi" then GameTooltip:AddLine("Flight connection; actual flight path may vary.", .8,.8,.8,true) end
    end
    GameTooltip:Show(); self.hovered = badge
end

function M:Marker(marker, v, current, shrink)
    if not Inside(marker.x,marker.y,v) or self.usedBadges >= MAX_BADGES then return end
    local index = self.usedBadges+1
    local badge = self.badges[index]
    if not badge then
        if InCombatLockdown() then return end
        badge = CreateFrame("Frame", nil, self.top)
        badge.edge = badge:CreateTexture(nil,"ARTWORK"); badge.edge:SetAllPoints()
        badge.fill = badge:CreateTexture(nil,"OVERLAY"); badge.fill:SetAllPoints()
        badge:SetScript("OnEnter", function() M:Tooltip(badge) end)
        badge:SetScript("OnLeave", function() if M.hovered == badge then GameTooltip:Hide(); M.hovered=nil end end)
        -- SetScript can enable mouse input; set these flags after the scripts.
        -- Hover details must never consume dragging or Shift + right-click pins.
        badge:EnableMouse(false)
        if badge.SetMouseMotionEnabled and badge.SetMouseClickEnabled then
            badge:SetMouseMotionEnabled(true); badge:SetMouseClickEnabled(false)
        elseif badge.EnableMouseMotion then
            badge:EnableMouseMotion(true)
            if badge.SetPropagateMouseClicks then badge:SetPropagateMouseClicks(true) end
        end
        self.badges[index] = badge
    end
    self.usedBadges = index
    local stepIndex = marker.step or marker.index or #self.plan.steps
    local step = self.plan.steps[stepIndex]
    local style = marker.style or (step and engine.MapRoute:StyleOf(step.method)) or "foot"
    local color = marker.kind == "dest" and {1,.86,.43} or (LOOK[style] or LOOK.foot).color
    local shape, size = SHAPES[marker.kind] or "Step", (SIZES[marker.kind] or 9)*shrink/v.scale
    badge.marker, badge.step = marker, step
    badge:ClearAllPoints(); badge:SetPoint("CENTER", self.frame, "TOPLEFT", marker.x*v.w, -marker.y*v.h)
    badge:SetSize(size,size)
    badge.edge:SetTexture(MEDIA..shape.."Edge"); badge.edge:SetVertexColor(.025,.035,.045,1)
    badge.fill:SetTexture(MEDIA..shape); badge.fill:SetVertexColor(color[1],color[2],color[3],1)
    badge:SetAlpha(stepIndex < current and .3 or 1); badge:Show()
end

function M:Render(v, current, playerX, playerY)
    self.usedLines, self.usedBadges, self.marching = 0, 0, {}
    local hoveredMarker = self.hovered and self.hovered.marker
    local info = C_Map.GetMapInfo(self.mapID)
    local shrink = info and ((info.mapType == 1 and .65) or (info.mapType == 2 and .8)) or 1
    local animate = gps:GetSetting("routesMapAnimate") ~= false
    -- Reserve the bounded drawing budget for the current leg before distant
    -- future or completed roads, while retaining each piece's progress key.
    local order = {}
    for key,piece in ipairs(self.pieces) do if piece.step == current then order[#order+1]=key end end
    for key,piece in ipairs(self.pieces) do if piece.step > current then order[#order+1]=key end end
    for key,piece in ipairs(self.pieces) do if piece.step < current then order[#order+1]=key end end
    for _, key in ipairs(order) do
        local piece = self.pieces[key]
        local look = LOOK[piece.style] or LOOK.foot
        local active, done = piece.step == current, piece.step < current
        local seg, cut
        if active and piece.style == "foot" and piece.yards and playerX then
            seg, cut = engine.MapRoute.Walked(piece.yards, playerX*self.yardsX, playerY*self.yardsY, self.walked[key])
            if seg then self.walked[key] = {seg=seg,t=cut} end
        end
        local along, thickness = 0, (active and 8 or 7)*shrink/v.scale
        for i=1,#piece.points-1 do
            local a, b = piece.points[i], piece.points[i+1]
            local dx,dy = (b.x-a.x)*v.w, (b.y-a.y)*v.h
            local length = math.sqrt(dx*dx+dy*dy)
            local lo,hi = self.Clip(a.x,a.y,b.x,b.y,v)
            if lo and length > .001 then
                local passed = done or (seg and i < seg)
                local split = seg == i and math.max(lo,math.min(hi,cut)) or lo
                local function Draw(start, finish, past)
                    if finish-start < .00001 then return end
                    self:Line(look,a.x*v.w+dx*start,a.y*v.h+dy*start,a.x*v.w+dx*finish,a.y*v.h+dy*finish,
                        along+length*start,along+length*finish,thickness,look.color,
                        past and .22 or (active and 1 or .65),active and not past and animate and piece.style ~= "boat")
                end
                Draw(lo,split,true); Draw(split,hi,passed)
            end
            along = along+length
        end
    end
    for _, marker in ipairs(self.markers) do
        if marker.kind == "dest" or (marker.step or marker.index) == current then self:Marker(marker,v,current,shrink) end
    end
    for _, marker in ipairs(self.markers) do
        if marker.kind ~= "dest" and (marker.step or marker.index) ~= current then self:Marker(marker,v,current,shrink) end
    end
    for i=self.usedLines+1,#self.lines do self.lines[i][1]:Hide(); self.lines[i][2]:Hide() end
    for i=self.usedBadges+1,#self.badges do self.badges[i]:Hide() end
    if self.hovered and (not self.hovered:IsShown() or self.hovered.marker ~= hoveredMarker) then
        GameTooltip:Hide(); self.hovered=nil
    end
    self.beacon:Hide()
    local step = self.plan.steps[current]
    local path = step and step.path
    local x,y = self:Project(path and path[#path],self.mapID)
    if x and Inside(x,y,v) then
        local color = (LOOK[engine.MapRoute:StyleOf(step.method)] or LOOK.foot).color
        local size = 32*shrink/v.scale
        self.beacon:ClearAllPoints(); self.beacon:SetPoint("CENTER",self.frame,"TOPLEFT",x*v.w,-y*v.h)
        self.beacon:SetSize(size,size); self.beacon:SetVertexColor(color[1],color[2],color[3],1); self.beacon:Show()
    end
end

function M:UpdateCard(model)
    local width = math.max(180,math.min(340,self.sc:GetWidth()-32))
    self.card:SetWidth(width)
    self.card.title:SetWidth(width-85); self.card.detail:SetWidth(width-24)
    self.card.title:SetText(routes.point.title or "Destination")
    self.card.eta:SetText(model and model.remaining and "~"..engine.Journey:FormatTime(model.remaining) or "")
    local text = routes.reason or "Planning route..."
    if model and model.finished then text = "Arrived at your destination"
    elseif model and model.step then text = model.index.."/"..model.total.."  "..(model.step.text or model.step.name or "Travel to next stop") end
    self.card.detail:SetText(text)
    self.card:Show()
end

function M:Tick(elapsed)
    self:Attach()
    if not self.map or not self.map:IsShown() or not routes.point or not gps:GetSetting("routesEnabled")
        or gps:GetSetting("routesMap") == false then self:Hide(); return end
    if not self:EnsureFrame() then return end
    self:SyncLevels()
    local plan, model, mapID = routes.plan, routes.model, self.map:GetMapID()
    self:UpdateCard(model)
    routes.Directions:Update(self)
    if not plan or (model and model.replan) then self.frame:Hide(); return end
    if self.plan ~= plan or self.mapID ~= mapID then self:Cache(plan,mapID) end
    local v = self:View()
    if not v then self:Hide(); return end
    local current = model and (model.finished and #plan.steps+1 or model.index) or 1
    local playerX,playerY
    local playerMap = C_Map.GetBestMapForUnit("player")
    local pos = playerMap and C_Map.GetPlayerMapPosition(playerMap,"player")
    if pos then
        local x,y = pos:GetXY()
        playerX,playerY = self:Project({mapID=playerMap,x=x,y=y},mapID)
    end
    local key = table.concat({v.w,v.h,v.scale,v.l,v.r,v.t,v.b,current,playerX or "",playerY or "",
        tostring(gps:GetSetting("routesMapAnimate")),tostring(InCombatLockdown())},":")
    if self.viewKey ~= key then self:Render(v,current,playerX,playerY); self.viewKey=key end
    self.frame:SetAlpha(self.map.GetGlobalAlpha and self.map:GetGlobalAlpha() or 1)
    self.frame:Show()
    if gps:GetSetting("routesMapAnimate") ~= false then self.phase = self.phase+elapsed*.65 end
    for _, item in ipairs(self.marching or {}) do item[1]:SetTexCoord(item[2]-self.phase,item[3]-self.phase,0,1) end
    self.beacon:SetAlpha(gps:GetSetting("routesMapAnimate") ~= false and (.45+.2*math.sin(self.phase*5)) or .5)
end

function M:Attach()
    if self.map or not WorldMapFrame then return end
    local map, sc = WorldMapFrame, WorldMapFrame.ScrollContainer
    if not sc or not sc.Child or not map.GetPinFrameLevelsManager or not sc.GetCanvasScale then return end
    self.map, self.sc = map, sc
    map:HookScript("OnShow", function() M.viewKey=nil end)
    map:HookScript("OnHide", function() M:Hide(); M.viewKey=nil end)
    if map.OnMapChanged then hooksecurefunc(map,"OnMapChanged",function() M:Invalidate() end) end
end

function host:InitializeRouteMap()
    if M.events then return end
    for _, name in ipairs({"Stop","Fail","Request"}) do hooksecurefunc(routes,name,function() M:Invalidate() end) end
    local frame = CreateFrame("Frame")
    M.events = frame
    frame:RegisterEvent("ADDON_LOADED")
    frame:SetScript("OnEvent",function() M:Attach() end)
    local elapsed = 0
    frame:SetScript("OnUpdate",function(_,delta)
        elapsed=elapsed+delta
        if elapsed < (M.error and 1 or .05) then return end
        local dt=elapsed; elapsed=0
        local ok,err=pcall(M.Tick,M,dt)
        M.error = not ok and tostring(err) or nil
        if not ok then M:Hide() end
    end)
    M:Attach()
end
