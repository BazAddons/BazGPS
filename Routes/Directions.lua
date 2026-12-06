-- SPDX-License-Identifier: GPL-2.0-or-later
local host, routes = BazGPS, BazGPS.Routes
if not routes then return end
local gps, engine = host:GetModule("GPS"), routes.engine
local D = { rows = {} }
routes.Directions = D
gps.config.defaults.routesDirections = true
local TOP_INSET, BOTTOM_INSET = 48, 44
local TAB_TOP = 28
local SLIDE_SECONDS = .22
local INK = {.14, .08, .035}
local MUTED_INK = {.29, .19, .11}
local names = { foot="Walk", flight="Flight", boat="Transport", ability="Portal / spell" }

local function Text(parent, font, x, y, color)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, y)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetShadowOffset(0, 0)
    text:SetTextColor(unpack(color or INK))
    return text
end

local function Fill(parent, layer, r,g,b,a)
    local t=parent:CreateTexture(nil,layer); t:SetAllPoints(); t:SetColorTexture(r,g,b,a); return t
end
local function Button(parent, label, width, action)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetText(label)
    button:SetScript("OnClick", action)
    return button
end

function D:PositionDrawer()
    local fraction = self.slide
    local eased = fraction * fraction * (3 - 2 * fraction)
    -- Leave the tab exposed at the map edge when the page is folded.
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", self.clip, "TOPLEFT", self.drawerWidth * (eased - 1), -4)
end

local function Slide(_, elapsed)
    local delta = elapsed / SLIDE_SECONDS
    D.slide = D.expanded and math.min(1, D.slide + delta) or math.max(0, D.slide - delta)
    D:PositionDrawer()
    if D.slide == 0 or D.slide == 1 then
        D.clip:SetScript("OnUpdate", nil)
        D.frame:SetShown(D.expanded)
    end
end

function D:DisplayDrawer(expanded, width, available, animate)
    local resized = self.drawerWidth ~= width
    if resized or available ~= self.clipHeight then
        self.drawerWidth, self.clipHeight = width, available
        self.clip:SetSize(width + self.toggle:GetWidth() + 12, math.max(available + 10, self.toggle:GetHeight() + TAB_TOP + 8))
        self.frame:SetWidth(width)
    end
    if not resized and expanded == self.expanded and self.slide ~= nil then return end
    self.clip:Show()
    self.toggle:Show()
    self.toggle.tooltipText = expanded and "Hide directions" or "Show directions"
    self.toggle.SelectedTexture:SetShown(expanded)
    if expanded ~= self.expanded or self.slide == nil then
        self.expanded = expanded
        if animate and self.slide ~= nil and not self.compact then
            self.frame:Show()
            self.clip:SetScript("OnUpdate", Slide)
        else
            self.clip:SetScript("OnUpdate", nil)
            self.slide = expanded and 1 or 0
            self.frame:SetShown(expanded)
        end
        self:PositionDrawer()
    elseif resized then
        self:PositionDrawer()
    end
end

function D:Hide()
    if not self.clip then return end
    self.clip:SetScript("OnUpdate", nil)
    self.slide, self.expanded = nil, nil
    self.frame:Hide()
    self.toggle:Hide()
    self.clip:Hide()
end

function D:SetExpanded(expanded)
    gps:SetSetting("routesDirections", expanded)
    self:Update(routes.MapOverlay, true)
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
    self.clip = CreateFrame("Frame", nil, overlay.sc)
    self.clip:SetPoint("TOPLEFT", overlay.sc, "TOPLEFT", 0, -TOP_INSET)
    self.clip:SetClipsChildren(true)
    self.clip:EnableMouse(false)

    local f = CreateFrame("Frame", "BazGPSMapDirections", self.clip, "ButtonFrameTemplate")
    self.frame = f
    f:EnableMouse(true)
    f:SetClampedToScreen(false)
    f:SetMovable(false)
    ButtonFrameTemplate_HidePortrait(f)
    ButtonFrameTemplate_HideButtonBar(f)
    f.Inset:Hide()
    local heading = f.TitleContainer and f.TitleContainer.TitleText or f.TitleText
    if heading then heading:SetText("Directions") else f:SetTitle("Directions") end
    self.close = f.CloseButton
    self.close:SetScript("OnClick", function() D:SetExpanded(false) end)

    local page = f:CreateTexture(nil, "ARTWORK")
    page:SetPoint("TOPLEFT", 6, -22)
    page:SetPoint("BOTTOMRIGHT", -6, 6)
    local bookPage = C_Texture.GetAtlasInfo("spellbook-Page-Right-C60")
    if bookPage then
        page:SetAtlas("spellbook-Page-Right-C60")
        -- Skip the strip of artwork normally tucked under the spellbook tabs.
        if bookPage.topTexCoord and bookPage.bottomTexCoord and not bookPage.tilesVertically then
            local top = bookPage.topTexCoord + (bookPage.bottomTexCoord - bookPage.topTexCoord) * .07
            page:SetTexCoord(bookPage.leftTexCoord, bookPage.rightTexCoord, top, bookPage.bottomTexCoord)
        end
    elseif C_Texture.GetAtlasInfo("QuestDetailsBackgrounds") then
        page:SetAtlas("QuestDetailsBackgrounds")
    else
        page:SetColorTexture(.78, .64, .43, 1)
    end
    self.title = Text(f, "GameFontNormalLarge", 18, -39)
    self.title:SetWordWrap(true)
    self.summary = Text(f, "GameFontNormalLarge", 18, 0)
    self.summary:SetWordWrap(false)
    self.etaLabel = Text(f, "GameFontNormalSmall", 18, 0, MUTED_INK)
    self.status = Text(f, "GameFontNormal", 0, 0)
    self.status:SetJustifyH("RIGHT")
    self.stepLabel = Text(f, "GameFontNormalSmall", 0, 0, MUTED_INK)
    self.stepLabel:SetJustifyH("RIGHT")
    self.stepLabel:SetText("steps")
    self.track=Fill(f,"OVERLAY",.35,.23,.09,.5); self.track:ClearAllPoints(); self.track:SetHeight(2)
    self.progress=Fill(f,"OVERLAY",.48,.28,.06,1); self.progress:ClearAllPoints(); self.progress:SetHeight(2)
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
    self.empty=Text(self.content,"GameFontHighlight",8,-8); self.empty:SetWordWrap(true)
    self.recalculate=Button(f,"Recalculate",140,function() routes:Invalidate(); gps:RefreshNavigation() end)
    self.recalculate:SetPoint("BOTTOMLEFT",12,12)
    self.stop=Button(f,"Stop",80,function() gps:ClearNavigation() end)
    self.stop:SetPoint("BOTTOMRIGHT",-12,12)
    self.hint=Text(f,"GameFontNormalSmall",0,0,MUTED_INK); self.hint:ClearAllPoints(); self.hint:SetPoint("BOTTOMLEFT",16,49)
    self.hint:SetText("Select a step to view its map")
    local tab = CreateFrame("Frame", nil, self.clip, "LargeSideTabButtonTemplate")
    self.toggle = tab
    tab:SetPoint("TOPLEFT", f, "TOPRIGHT", -3, -TAB_TOP)
    tab.Icon:SetTexture(gps.config.icon)
    if tab.SetFillToInterior then tab:SetFillToInterior(true, 40) else tab.Icon:SetSize(30, 30) end
    tab.Icon:SetTexCoord(.04, .96, .04, .96)
    tab:EnableMouse(true)
    tab:SetCustomOnMouseUpHandler(function(_, button, inside)
        if button ~= "LeftButton" or inside == false then return end
        if D.compact then host:ShowRoute() else D:SetExpanded(not D.expanded) end
    end)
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
    row.bg=Fill(row,"BACKGROUND",1,.78,.32,.30)
    row.bg:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.bg:SetVertexColor(1,.77,.34,.6)
    row.hover=Fill(row,"HIGHLIGHT",1,1,1,.18); row.hover:Hide()
    row.accent=Fill(row,"BORDER",.22,.93,.82,1)
    row.accent:ClearAllPoints(); row.accent:SetPoint("TOPLEFT"); row.accent:SetPoint("BOTTOMLEFT"); row.accent:SetWidth(2)
    row.circle=row:CreateTexture(nil,"ARTWORK"); row.circle:SetAtlas("UI-QuestPoi-QuestNumber")
    row.circle:SetSize(24,24); row.circle:SetPoint("TOPLEFT",8,-8)
    row.number=Text(row,"GameFontNormalSmall",0,0,{1,.91,.65})
    row.number:ClearAllPoints()
    row.number:SetSize(24,24)
    -- The narrow 1 sits right of center in the native font's character cell.
    row.number:SetPoint("CENTER",row.circle,"CENTER",index == 1 and -.75 or 0,-.5)
    row.number:SetJustifyH("CENTER")
    row.number:SetJustifyV("MIDDLE")
    row.number:SetWordWrap(false)
    row.connector=Fill(row,"ARTWORK",.27,.39,.41,.45)
    row.connector:ClearAllPoints(); row.connector:SetPoint("TOPLEFT",19,-34); row.connector:SetWidth(1)
    row.mode=Text(row,"GameFontNormalSmall",42,-10,MUTED_INK)
    row.time=Text(row,"GameFontNormalSmall",0,0,MUTED_INK); row.time:ClearAllPoints(); row.time:SetPoint("TOPRIGHT",-10,-10)
    row.time:SetWidth(58); row.time:SetJustifyH("RIGHT"); row.time:SetWordWrap(false)
    row.text=Text(row,"GameFontHighlight",42,-30); row.text:SetWordWrap(true)
    row:SetScript("OnClick",function(r)
        local mapID=StepMap(r.step)
        if not InCombatLockdown() and mapID and C_Map.GetMapInfo(mapID) then routes.MapOverlay.map:SetMapID(mapID) end
    end)
    row:SetScript("OnEnter",function(r) r.hover:Show() end)
    local function Leave(r) r.hover:Hide() end
    row:SetScript("OnLeave",Leave); row:SetScript("OnHide",Leave)
    self.rows[index]=row; return row
end

function D:Update(overlay,animate)
    if not routes.point or not overlay.map or not overlay.map:IsShown() or not gps:GetSetting("routesEnabled")
        or gps:GetSetting("routesMap")==false then self:Hide(); return end
    if not self:Ensure(overlay) then return end
    local width=math.floor(math.min(300,math.max(240,overlay.sc:GetWidth()*.32)))
    local available=math.max(0,overlay.sc:GetHeight()-TOP_INSET-BOTTOM_INSET-4)
    self.compact=available<260 or overlay.sc:GetWidth()<width+self.toggle:GetWidth()+20
    local expanded=gps:GetSetting("routesDirections")~=false and not self.compact
    if not InCombatLockdown() then
        local level=overlay.top:GetFrameLevel()+10
        if self.frame:GetFrameLevel()~=level then self.frame:SetFrameLevel(level) end
        if self.toggle:GetFrameLevel()~=level+1 then self.toggle:SetFrameLevel(level+1) end
    end
    self:DisplayDrawer(expanded, width, available, animate)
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
    if not changed and not self.pending then return end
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
    local bodyHeight = available - self.bodyTop - 72
    local rowHeight = 68
    if total > 1 then
        -- Give longer trips room to breathe while keeping short trips compact.
        local share = math.floor((bodyHeight - (total - 1) * 4) / total)
        rowHeight = math.max(rowHeight, math.min(share, 48 + total * 20))
    end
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
        local naturalHeight=math.max(68,row.text:GetStringHeight()+44)
        local h=math.max(rowHeight,naturalHeight)
        local inset=math.floor((h-naturalHeight)/2)
        row.circle:SetPoint("TOPLEFT",8,-8-inset)
        row.mode:SetPoint("TOPLEFT",42,-10-inset)
        row.time:SetPoint("TOPRIGHT",-10,-10-inset)
        row.text:SetPoint("TOPLEFT",42,-30-inset)
        row.connector:SetPoint("TOPLEFT",19,-34-inset)
        row:SetHeight(h); row:SetAlpha(done and .7 or 1)
        row.number:SetText(i)
        row.connector:SetHeight(h-32-inset); row.connector:SetShown(i<total)
        row.mode:SetText(active and "NOW · "..(names[style] or "Travel") or names[style] or "Travel")
        row.mode:SetWidth(width-150); row.mode:SetWordWrap(false); row.mode:SetTextColor(unpack(MUTED_INK))
        row.time:SetText(step.seconds and engine.Journey:FormatTime(step.seconds) or "")
        row.bg:SetShown(active); row.accent:SetShown(active); row.accent:SetColorTexture(color[1],color[2],color[3],1)
        row:Show(); used=i
        if active or (current>total and i==total) then activeY=y end
        y=y+h+4
    end
    for i=used+1,#self.rows do self.rows[i]:Hide(); self.rows[i].step=nil end
    self.content:SetHeight(math.max(y>0 and y-4 or 0,total==0 and self.empty:GetStringHeight()+20 or 1))
    -- Short itineraries hug their contents; only long ones need scrolling.
    local viewport=math.min(self.content:GetHeight(),math.max(48,bodyHeight))
    self.height=self.bodyTop+viewport+72
    self.frame:SetSize(width,self.height)
    self.scroll:ClearAllPoints(); self.scroll:SetPoint("TOPLEFT",12,-self.bodyTop); self.scroll:SetSize(width-32,viewport)
    self.bar:ClearAllPoints(); self.bar:SetPoint("TOPRIGHT",-9,-self.bodyTop); self.bar:SetHeight(viewport)
    self.recalculate:SetWidth(math.floor((width-32)*.64)); self.stop:SetWidth(math.floor((width-32)*.36))
    local offset=follow and math.max(0,activeY-8) or self.scroll:GetVerticalScroll()
    self:ScrollTo(offset)
end
