-- SPDX-License-Identifier: GPL-2.0-or-later
local addonName = ...
local host, routes = BazGPS, BazGPS.Routes
if not routes then return end
local gps, engine, Theme = host:GetModule("GPS"), routes.engine, host.Skin.Theme
local D = { rows = {} }
routes.Directions = D
gps.config.defaults.routesDirections = true
local MEDIA = "Interface\\AddOns\\"..addonName.."\\Routes\\Media\\"
local names = { foot="Walk", flight="Flight", boat="Transport", ability="Portal / spell" }

local function Text(parent, size, x, y, color)
    local text = Theme.FontString(parent,"OVERLAY","GameFontHighlight")
    text:SetPoint("TOPLEFT",x,y); text:SetJustifyH("LEFT"); text:SetJustifyV("TOP")
    text:SetFont(Theme.FaceFor(""),size,"")
    hooksecurefunc(text,"SetText",function(self,value) self:SetFont(Theme.FaceFor(value or ""),size,"") end)
    if color then text:SetTextColor(unpack(color)) end
    return text
end
local function Fill(parent, layer, r,g,b,a)
    local t=parent:CreateTexture(nil,layer); t:SetAllPoints(); t:SetColorTexture(r,g,b,a); return t
end
local function Outline(parent,r,g,b,a)
    for _,side in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local t=Fill(parent,"BORDER",r,g,b,a); t:ClearAllPoints()
        if side=="TOP" or side=="BOTTOM" then
            t:SetPoint(side.."LEFT"); t:SetPoint(side.."RIGHT"); t:SetHeight(1)
        else
            t:SetPoint("TOP"..side); t:SetPoint("BOTTOM"..side); t:SetWidth(1)
        end
    end
end
local function Button(parent,label,width,action,primary)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(width,28); b:RegisterForClicks("LeftButtonUp")
    local bg=Fill(b,"BACKGROUND",primary and .16 or .07,primary and .14 or .09, .09,1)
    Outline(b,.66,.56,.35,primary and .55 or .25)
    b.Text=Text(b,11,0,0,primary and {.96,.80,.48} or {.76,.80,.82})
    b.Text:ClearAllPoints(); b.Text:SetPoint("CENTER"); b.Text:SetJustifyH("CENTER")
    -- These quiet buttons use their own label, independent of native red skins.
    function b:SetText(value) self.Text:SetText(value) end
    b:SetText(label); b:SetScript("OnClick",action)
    b:SetScript("OnEnter",function() bg:SetColorTexture(.16,.23,.24,1) end)
    b:SetScript("OnLeave",function() bg:SetColorTexture(primary and .16 or .07,primary and .14 or .09,.09,1) end)
    return b
end

function D:Hide()
    if self.frame then self.frame:Hide(); self.toggle:Hide() end
end
function D:SetExpanded(expanded)
    gps:SetSetting("routesDirections",expanded); self:Update(routes.MapOverlay,true)
end
function D:ScrollTo(offset)
    local range=math.max(0,self.content:GetHeight()-self.scroll:GetHeight())
    offset=math.max(0,math.min(range,offset))
    self.scroll:SetVerticalScroll(offset)
    self.syncing=true
    self.bar:SetMinMaxValues(0,math.max(1,range)); self.bar:SetValue(offset)
    self.syncing=nil
    self.bar:SetShown(range>1)
    self.thumb:SetHeight(math.max(24,self.scroll:GetHeight()^2/math.max(1,self.content:GetHeight())))
end

function D:Ensure(overlay)
    if self.frame then return true end
    if InCombatLockdown() then return false end
    local f=CreateFrame("Frame",nil,overlay.sc); self.frame=f; f:EnableMouse(true)
    Fill(f,"BACKGROUND",.025,.04,.048,.98); Outline(f,.66,.56,.35,.48)
    self.heading=Text(f,10,16,-14,{.78,.68,.47}); self.heading:SetText("DIRECTIONS")
    self.close=Button(f,"<",24,function() D:SetExpanded(false) end)
    self.close:SetSize(24,22); self.close:SetPoint("TOPRIGHT",-10,-8)
    self.title=Text(f,17,16,-37,{.95,.96,.94}); self.title:SetWordWrap(true)
    self.summary=Text(f,21,16,0,{.96,.82,.52}); self.summary:SetWordWrap(false)
    self.etaLabel=Text(f,10,16,0,{.58,.65,.68})
    self.status=Text(f,13,0,0,{.82,.87,.87}); self.status:SetJustifyH("RIGHT")
    self.stepLabel=Text(f,10,0,0,{.58,.65,.68}); self.stepLabel:SetJustifyH("RIGHT")
    self.stepLabel:SetText("steps")
    self.track=Fill(f,"ARTWORK",.16,.21,.23,1); self.track:ClearAllPoints(); self.track:SetHeight(2)
    self.progress=Fill(f,"OVERLAY",.22,.93,.82,1); self.progress:ClearAllPoints(); self.progress:SetHeight(2)
    -- A bare scroll frame avoids the oversized native arrow buttons; the slim
    -- slider is shown only when this itinerary actually overflows.
    self.scroll=CreateFrame("ScrollFrame",nil,f); self.scroll:EnableMouseWheel(true)
    self.scroll:SetScript("OnMouseWheel",function(s,delta) D:ScrollTo(s:GetVerticalScroll()-delta*48) end)
    self.content=CreateFrame("Frame",nil,self.scroll); self.content:SetSize(220,1); self.scroll:SetScrollChild(self.content)
    self.bar=CreateFrame("Slider",nil,f); self.bar:SetOrientation("VERTICAL"); self.bar:SetWidth(8)
    self.bar:SetValueStep(1); self.bar:SetObeyStepOnDrag(true)
    local rail=Fill(self.bar,"BACKGROUND",.15,.20,.22,.7)
    rail:ClearAllPoints(); rail:SetPoint("TOP"); rail:SetPoint("BOTTOM"); rail:SetWidth(2)
    self.thumb=self.bar:CreateTexture(nil,"ARTWORK"); self.thumb:SetColorTexture(.39,.54,.55,.9)
    self.thumb:SetSize(6,28); self.bar:SetThumbTexture(self.thumb)
    self.bar:SetScript("OnValueChanged",function(_,value) if not D.syncing then D:ScrollTo(value) end end)
    self.empty=Text(self.content,12,8,-8,{.7,.77,.79}); self.empty:SetWordWrap(true)
    self.recalculate=Button(f,"Recalculate",140,function() routes:Invalidate(); gps:RefreshNavigation() end,true)
    self.recalculate:SetPoint("BOTTOMLEFT",12,12)
    self.stop=Button(f,"Stop",80,function() gps:ClearNavigation() end)
    self.stop:SetPoint("BOTTOMRIGHT",-12,12)
    self.hint=Text(f,10,0,0,{.55,.62,.65}); self.hint:ClearAllPoints(); self.hint:SetPoint("BOTTOMLEFT",16,49)
    self.hint:SetText("Select a step to view its map")
    self.toggle=Button(overlay.sc,"Directions  >",116,function()
        if D.compact then host:ShowRoute() else D:SetExpanded(true) end
    end,true)
    self.toggle:SetPoint("TOPLEFT",overlay.sc,"TOPLEFT",12,-48)
    self:Hide(); return true
end

local function StepMap(step)
    local path=step and step.path; local last=path and path[#path]
    if last and last.mapID then return last.mapID end
    local node=step and step.nodeID and engine.World:GetNode(step.nodeID)
    return node and node.mapID
end
function D:Row(index)
    if self.rows[index] then return self.rows[index] end
    if InCombatLockdown() then return end
    local row=CreateFrame("Button",nil,self.content); row:RegisterForClicks("LeftButtonUp")
    row.bg=Fill(row,"BACKGROUND",.07,.17,.18,.85)
    row.hover=Fill(row,"HIGHLIGHT",.35,.58,.59,.10); row.hover:Hide()
    row.accent=Fill(row,"BORDER",.22,.93,.82,1)
    row.accent:ClearAllPoints(); row.accent:SetPoint("TOPLEFT"); row.accent:SetPoint("BOTTOMLEFT"); row.accent:SetWidth(2)
    row.circle=row:CreateTexture(nil,"ARTWORK"); row.circle:SetTexture(MEDIA.."Ring")
    row.circle:SetSize(24,24); row.circle:SetPoint("TOPLEFT",8,-8)
    row.number=Text(row,10,0,0); row.number:ClearAllPoints(); row.number:SetPoint("CENTER",row.circle,"CENTER")
    row.connector=Fill(row,"ARTWORK",.27,.39,.41,.45)
    row.connector:ClearAllPoints(); row.connector:SetPoint("TOPLEFT",19,-34); row.connector:SetWidth(1)
    row.mode=Text(row,10,42,-10)
    row.time=Text(row,10,0,0,{.67,.74,.76}); row.time:ClearAllPoints(); row.time:SetPoint("TOPRIGHT",-10,-10)
    row.time:SetWidth(58); row.time:SetJustifyH("RIGHT"); row.time:SetWordWrap(false)
    row.text=Text(row,12,42,-30); row.text:SetWordWrap(true)
    row:SetScript("OnClick",function(r)
        local mapID=StepMap(r.step)
        if not InCombatLockdown() and mapID and C_Map.GetMapInfo(mapID) then routes.MapOverlay.map:SetMapID(mapID) end
    end)
    row:SetScript("OnEnter",function(r) r.hover:Show() end)
    local function Leave(r) r.hover:Hide() end
    row:SetScript("OnLeave",Leave); row:SetScript("OnHide",Leave)
    self.rows[index]=row; return row
end

function D:Update(overlay,force)
    if not routes.point or not overlay.map or not overlay.map:IsShown() or not gps:GetSetting("routesEnabled")
        or gps:GetSetting("routesMap")==false then self:Hide(); return end
    if not self:Ensure(overlay) then return end
    local width=math.floor(math.min(300,math.max(240,overlay.sc:GetWidth()*.32)))
    local available=math.min(540,overlay.sc:GetHeight()-140)
    self.compact=available<260 or overlay.sc:GetWidth()<540
    local expanded=gps:GetSetting("routesDirections")~=false and not self.compact
    if not InCombatLockdown() then
        local level=overlay.card:GetFrameLevel()
        if self.frame:GetFrameLevel()~=level then self.frame:SetFrameLevel(level) end
        if self.toggle:GetFrameLevel()~=level then self.toggle:SetFrameLevel(level) end
    end
    self.toggle:SetText(self.compact and "Directions..." or "Directions  >")
    self.toggle:SetShown(not expanded); self.frame:SetShown(expanded)
    if not expanded then return end
    local plan,model=routes.plan,routes.model
    if model and model.replan then plan=nil end
    local total=plan and #plan.steps or 0
    local current=model and (model.finished and total+1 or model.index) or 1
    local title=routes.point.title or "Destination"
    local changed=self.plan~=plan or self.current~=current or self.width~=width or self.available~=available
        or self.reason~=routes.reason or self.titleValue~=title
    self.title:SetWidth(width-32); self.title:SetText(title)
    local remaining=plan and (model and model.remaining or plan.cost)
    local unavailable=not plan and not routes.worker and routes.reason and routes.reason~="Planning route..."
    local summary=remaining and "~"..engine.Journey:FormatTime(remaining) or "Planning..."
    local caption="Estimated remaining"
    if unavailable then summary,caption="Direct","No itinerary available" end
    if model and model.finished then summary,caption="Arrived","Destination reached"
    elseif plan and (plan.fare or 0)>0 then caption=caption.." · "..engine.Journey:FormatMoney(plan.fare) end
    self.summary:SetText(summary); self.etaLabel:SetText(caption)
    self.status:SetText(total>0 and math.min(current,total).." / "..total or "")
    self.stepLabel:SetShown(total>0)
    if not changed and not force and not self.pending then return end
    local follow=self.plan~=plan or self.current~=current or self.pending
    self.plan,self.current,self.width,self.available=plan,current,width,available
    self.reason,self.titleValue=routes.reason,title
    self.title:SetHeight(0); local titleHeight=math.min(42,self.title:GetStringHeight()); self.title:SetHeight(titleHeight)
    local etaY=37+titleHeight+12
    self.summary:ClearAllPoints(); self.summary:SetPoint("TOPLEFT",16,-etaY); self.summary:SetWidth(width-100)
    self.etaLabel:ClearAllPoints(); self.etaLabel:SetPoint("TOPLEFT",16,-etaY-26); self.etaLabel:SetWidth(width-100)
    self.etaLabel:SetWordWrap(false)
    self.status:ClearAllPoints(); self.status:SetPoint("TOPRIGHT",-16,-etaY-3)
    self.stepLabel:ClearAllPoints(); self.stepLabel:SetPoint("TOPRIGHT",-16,-etaY-26)
    self.bodyTop=etaY+56
    self.track:ClearAllPoints(); self.track:SetPoint("TOPLEFT",16,-self.bodyTop+10); self.track:SetWidth(width-32)
    self.progress:ClearAllPoints(); self.progress:SetPoint("TOPLEFT",16,-self.bodyTop+10)
    self.progress:SetWidth(math.max(.01,(width-32)*math.min(1,(current-1)/math.max(1,total))))
    self.content:SetWidth(width-32); self.empty:SetWidth(width-48)
    self.empty:SetText(routes.reason or "Finding the best way to your destination..."); self.empty:SetShown(total==0)
    self.hint:SetShown(total>0)
    local y,activeY,used=0,0,0; self.pending=nil
    for i,step in ipairs(plan and plan.steps or {}) do
        local row=self:Row(i)
        if not row then self.pending=true; break end
        local active,done=i==current,i<current
        local style=engine.MapRoute:StyleOf(step.method)
        local color=(overlay.look[style] or overlay.look.foot).color
        row.step=step; row:ClearAllPoints(); row:SetPoint("TOPLEFT",self.content,"TOPLEFT",0,-y)
        row:SetWidth(width-32); row.text:SetWidth(width-84)
        row.text:SetText(step.text or step.name or "Travel to next stop")
        local h=math.max(68,row.text:GetStringHeight()+44)
        row:SetHeight(h); row:SetAlpha(done and .46 or 1)
        row.number:SetText(i); row.number:SetTextColor(color[1],color[2],color[3])
        row.circle:SetVertexColor(color[1],color[2],color[3],active and 1 or .65)
        row.connector:SetHeight(h-32); row.connector:SetShown(i<total)
        row.mode:SetText(active and "NOW · "..(names[style] or "Travel") or names[style] or "Travel")
        row.mode:SetWidth(width-150); row.mode:SetWordWrap(false); row.mode:SetTextColor(color[1],color[2],color[3])
        row.time:SetText(step.seconds and engine.Journey:FormatTime(step.seconds) or "")
        row.bg:SetShown(active); row.accent:SetShown(active); row.accent:SetColorTexture(color[1],color[2],color[3],1)
        row:Show(); used=i
        if active or (current>total and i==total) then activeY=y end
        y=y+h+4
    end
    for i=used+1,#self.rows do self.rows[i]:Hide(); self.rows[i].step=nil end
    self.content:SetHeight(math.max(y>0 and y-4 or 0,total==0 and self.empty:GetStringHeight()+20 or 1))
    -- Short itineraries hug their contents; only long ones need scrolling.
    local viewport=math.min(self.content:GetHeight(),math.max(48,available-self.bodyTop-72))
    self.height=self.bodyTop+viewport+72
    self.frame:ClearAllPoints(); self.frame:SetPoint("TOPLEFT",overlay.sc,"TOPLEFT",12,-48)
    self.frame:SetSize(width,self.height)
    self.scroll:ClearAllPoints(); self.scroll:SetPoint("TOPLEFT",12,-self.bodyTop); self.scroll:SetSize(width-32,viewport)
    self.bar:ClearAllPoints(); self.bar:SetPoint("TOPRIGHT",-9,-self.bodyTop); self.bar:SetHeight(viewport)
    self.recalculate:SetWidth(math.floor((width-32)*.64)); self.stop:SetWidth(math.floor((width-32)*.36))
    local offset=follow and math.max(0,activeY-8) or self.scroll:GetVerticalScroll()
    self:ScrollTo(offset)
end
