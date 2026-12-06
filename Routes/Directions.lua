-- SPDX-License-Identifier: GPL-2.0-or-later
local host, routes = BazGPS, BazGPS.Routes
if not routes then return end
local gps, engine = host:GetModule("GPS"), routes.engine
local D = { rows = {} }
routes.Directions = D
gps.config.defaults.routesDirections = true
local names = { foot="Walk", flight="Flight", boat="Transport", ability="Portal / spell" }

local function Text(parent, font, x, y)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, y); text:SetJustifyH("LEFT"); text:SetJustifyV("TOP")
    return text
end
local function Fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetColorTexture(r,g,b,a); texture:SetAllPoints()
    return texture
end
local function Button(parent, label, width, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 24); b:SetText(label); b:SetScript("OnClick", action)
    return b
end

function D:Hide()
    if self.frame then self.frame:Hide(); self.toggle:Hide() end
end

function D:SetExpanded(expanded)
    gps:SetSetting("routesDirections", expanded)
    self:Update(routes.MapOverlay, true)
end

function D:Ensure(overlay)
    if self.frame then return true end
    if InCombatLockdown() then return false end
    local frame = CreateFrame("Frame", nil, overlay.sc)
    self.frame = frame
    frame:EnableMouse(true)
    Fill(frame, "BACKGROUND", .025,.04,.055,.97)
    local edge = Fill(frame, "BORDER", .95,.74,.32,1)
    edge:ClearAllPoints(); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT"); edge:SetWidth(2)
    self.heading = Text(frame, "GameFontNormal", 14, -12); self.heading:SetText("Directions")
    self.close = Button(frame, "<", 26, function() D:SetExpanded(false) end)
    self.close:SetPoint("TOPRIGHT", -8, -7)
    self.title = Text(frame, "GameFontHighlight", 14, -40)
    self.title:SetWordWrap(true); self.title:SetHeight(32)
    self.summary = Text(frame, "GameFontNormalSmall", 14, -79)
    self.status = Text(frame, "GameFontHighlightSmall", 14, -96)
    self.track = Fill(frame, "ARTWORK", .16,.20,.24,1)
    self.track:ClearAllPoints(); self.track:SetPoint("TOPLEFT", 14, -115); self.track:SetHeight(2)
    self.progress = Fill(frame, "OVERLAY", .22,.93,.82,1)
    self.progress:ClearAllPoints(); self.progress:SetPoint("TOPLEFT", 14, -115); self.progress:SetHeight(2)
    self.scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT", 8, -126)
    self.scroll:EnableMouseWheel(true)
    self.scroll:SetScript("OnMouseWheel", function(s, delta)
        s:SetVerticalScroll(math.max(0, math.min(s:GetVerticalScrollRange(), s:GetVerticalScroll()-delta*48)))
    end)
    self.content = CreateFrame("Frame", nil, self.scroll)
    self.content:SetSize(210, 1); self.scroll:SetScrollChild(self.content)
    self.empty = Text(self.content, "GameFontHighlightSmall", 8, -8); self.empty:SetWordWrap(true)
    self.recalculate = Button(frame, "Recalculate", 112, function() routes:Invalidate(); gps:RefreshNavigation() end)
    self.recalculate:SetPoint("BOTTOMLEFT", 12, 12)
    self.stop = Button(frame, "Stop", 66, function() gps:ClearNavigation() end)
    self.stop:SetPoint("BOTTOMRIGHT", -12, 12)
    self.hint = Text(frame, "GameFontDisableSmall", 14, 0)
    self.hint:ClearAllPoints(); self.hint:SetPoint("BOTTOMLEFT", 14, 44)
    self.hint:SetText("Click a step to view its map")
    self.toggle = Button(overlay.sc, "Directions  >", 112, function()
        if D.compact then host:ShowRoute() else D:SetExpanded(true) end
    end)
    self.toggle:SetPoint("TOPLEFT", overlay.sc, "TOPLEFT", 12, -48)
    self:Hide()
    return true
end

local function StepMap(step)
    local path = step and step.path
    local last = path and path[#path]
    if last and last.mapID then return last.mapID end
    local node = step and step.nodeID and engine.World:GetNode(step.nodeID)
    return node and node.mapID
end

function D:Row(index)
    if self.rows[index] then return self.rows[index] end
    if InCombatLockdown() then return end
    local row = CreateFrame("Button", nil, self.content)
    row:RegisterForClicks("LeftButtonUp")
    row.bg = Fill(row, "BACKGROUND", .10,.21,.23,.9)
    row.accent = Fill(row, "BORDER", .22,.93,.82,1)
    row.accent:ClearAllPoints(); row.accent:SetPoint("TOPLEFT"); row.accent:SetPoint("BOTTOMLEFT"); row.accent:SetWidth(2)
    row.number = Text(row, "GameFontNormal", 9, -12); row.number:SetWidth(23)
    row.mode = Text(row, "GameFontNormalSmall", 36, -10)
    row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.time:SetPoint("TOPRIGHT", -8, -10)
    row.time:SetWidth(58); row.time:SetJustifyH("RIGHT"); row.time:SetWordWrap(false)
    row.text = Text(row, "GameFontHighlightSmall", 36, -29); row.text:SetWordWrap(true)
    row.rule = Fill(row, "BORDER", .5,.58,.65,.14)
    row.rule:ClearAllPoints(); row.rule:SetPoint("BOTTOMLEFT", 36, 0); row.rule:SetPoint("BOTTOMRIGHT", -8, 0); row.rule:SetHeight(1)
    row:SetScript("OnClick", function(r)
        local mapID = StepMap(r.step)
        if not InCombatLockdown() and mapID and C_Map.GetMapInfo(mapID) then routes.MapOverlay.map:SetMapID(mapID) end
    end)
    row:SetScript("OnEnter", function(r)
        if not GameTooltip or not r.step then return end
        GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
        GameTooltip:SetText(r.step.text or r.step.name or "Travel step", 1,1,1,1,true)
        if StepMap(r.step) then GameTooltip:AddLine("Click to view this step's map", .95,.74,.32) end
        GameTooltip:Show()
    end)
    local function Leave(r) if GameTooltip and GameTooltip:IsOwned(r) then GameTooltip:Hide() end end
    row:SetScript("OnLeave", Leave); row:SetScript("OnHide", Leave)
    self.rows[index] = row
    return row
end

function D:Update(overlay, force)
    if not routes.point or not overlay.map or not overlay.map:IsShown() or not gps:GetSetting("routesEnabled")
        or gps:GetSetting("routesMap") == false then self:Hide(); return end
    if not self:Ensure(overlay) then return end
    local width = math.floor(math.min(280, math.max(220, overlay.sc:GetWidth()*.32)))
    local height = math.min(520, overlay.sc:GetHeight()-140)
    self.compact = height < 240 or overlay.sc:GetWidth() < 540
    local expanded = gps:GetSetting("routesDirections") ~= false and not self.compact
    -- Fixed to the viewport, not the zoomed canvas. Leave the native map
    -- controls and bottom coordinate/summary area clear; never resize its canvas.
    if not InCombatLockdown() then
        local level = overlay.card:GetFrameLevel()
        if self.frame:GetFrameLevel() ~= level then self.frame:SetFrameLevel(level) end
        if self.toggle:GetFrameLevel() ~= level then self.toggle:SetFrameLevel(level) end
    end
    self.toggle:SetText(self.compact and "Directions..." or "Directions  >")
    self.toggle:SetShown(not expanded); self.frame:SetShown(expanded)
    if not expanded then return end
    local plan, model = routes.plan, routes.model
    if model and model.replan then plan = nil end
    local total = plan and #plan.steps or 0
    local current = model and (model.finished and total+1 or model.index) or 1
    local changed = self.plan ~= plan or self.current ~= current or self.width ~= width or self.height ~= height or self.reason ~= routes.reason
    self.title:SetWidth(width-28); self.title:SetText(routes.point.title or "Destination")
    local remaining = model and model.remaining or plan and plan.cost
    local summary = remaining and "~"..engine.Journey:FormatTime(remaining).." remaining" or "Planning route..."
    local unavailable = not plan and not routes.worker and routes.reason and routes.reason ~= "Planning route..."
    if unavailable then summary = "Direct guidance" end
    if model and model.finished then summary = "Arrived at your destination"
    elseif plan and (plan.fare or 0) > 0 then summary = summary.."  ·  "..engine.Journey:FormatMoney(plan.fare) end
    self.summary:SetWidth(width-28); self.summary:SetWordWrap(false); self.summary:SetText(summary)
    self.status:SetText(total > 0 and ("Step "..math.min(current,total).." of "..total)
        or unavailable and "No itinerary available" or "Finding your directions")
    if not changed and not force and not self.pending then return end
    local follow = self.plan ~= plan or self.current ~= current or self.pending
    self.plan, self.current, self.width, self.height = plan, current, width, height
    self.reason = routes.reason
    self.frame:ClearAllPoints(); self.frame:SetPoint("TOPLEFT", overlay.sc, "TOPLEFT", 12, -48)
    self.frame:SetSize(width,height)
    self.track:SetWidth(width-28)
    self.progress:SetWidth(math.max(.01,(width-28)*math.min(1,(current-1)/math.max(1,total))))
    self.scroll:SetSize(width-36,height-188); self.content:SetWidth(width-36)
    self.empty:SetWidth(width-52); self.empty:SetText(routes.reason or "Planning route...")
    self.empty:SetShown(total == 0)
    self.hint:SetShown(total > 0)
    local y, activeY, used = 0, 0, 0
    self.pending = nil
    for i, step in ipairs(plan and plan.steps or {}) do
        local row = self:Row(i)
        if not row then self.pending = true; break end
        local active, done = i == current, i < current
        local style = engine.MapRoute:StyleOf(step.method)
        local color = (overlay.look[style] or overlay.look.foot).color
        row.step = step
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -y)
        row:SetWidth(width-36); row.text:SetWidth(width-80)
        row.text:SetText(step.text or step.name or "Travel to next stop")
        local h = math.max(64,row.text:GetStringHeight()+42)
        row:SetHeight(h); row:SetAlpha(done and .45 or 1)
        row.number:SetText(i); row.mode:SetText(active and "NOW · "..(names[style] or "Travel") or names[style] or "Travel")
        row.mode:SetWidth(width-148); row.mode:SetWordWrap(false)
        row.mode:SetTextColor(color[1],color[2],color[3])
        row.time:SetText(step.seconds and engine.Journey:FormatTime(step.seconds) or "")
        row.bg:SetShown(active); row.accent:SetShown(active)
        row.accent:SetColorTexture(color[1],color[2],color[3],1)
        row:Show(); used = i
        if active or (current > total and i == total) then activeY = y end
        y = y+h
    end
    for i=used+1,#self.rows do self.rows[i]:Hide(); self.rows[i].step=nil end
    self.content:SetHeight(math.max(y, total == 0 and self.empty:GetStringHeight()+16 or 1))
    local offset = follow and math.max(0,activeY-8) or self.scroll:GetVerticalScroll()
    self.scroll:SetVerticalScroll(math.min(offset,math.max(0,self.content:GetHeight()-self.scroll:GetHeight())))
end
