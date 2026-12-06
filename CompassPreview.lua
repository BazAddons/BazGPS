-- SPDX-License-Identifier: GPL-2.0-or-later
local host = BazGPS
local MAX_ROWS, DELAY = 3, .25

local function Targets(marker)
    return marker.tooltipTargets or (marker.target and {marker.target}) or {}
end

local function Key(targets)
    local parts = {}
    for _, target in ipairs(targets) do
        local point = target.point or target
        parts[#parts+1] = table.concat({target.questID or target.placeID or "", target.title or "",
            point.map or "", point.x or "", point.y or "", tostring(target.corpse)}, ":")
    end
    return table.concat(parts, "\n")
end

local function Label(parent, font)
    local text = host.Skin.Theme.FontString(parent, "OVERLAY", font)
    text:SetJustifyH("LEFT"); text:SetJustifyV("TOP")
    return text
end

local function Details(target)
    local parts = {}
    if target.category then parts[#parts+1] = target.category end
    if target.distance then parts[#parts+1] = string.format("%d yd", target.distance+.5) end
    if target.questID and C_QuestLog and C_QuestLog.IsComplete then
        local ok, complete = pcall(C_QuestLog.IsComplete,target.questID)
        if ok and not (issecretvalue and issecretvalue(complete)) and complete == true then
            parts[#parts+1] = "Ready for turn-in"
        end
    end
    if target.note then parts[#parts+1] = target.note end
    if target.selected ~= false then parts[#parts+1] = "Tracked destination" end
    if target.behind then parts[#parts+1] = "Behind you" end
    return table.concat(parts, " · ")
end

function host:HideCompassPreview(marker)
    if marker and self.compassHover ~= marker then return end
    self.compassHover, self.compassHoverKey = nil, nil
    self.compassHoverTime, self.compassPreviewPoll = 0, 0
    self.compassPreviewAge = 0
    if self.compassPreview then self.compassPreview:Hide() end
end

function host:BeginCompassPreview(marker)
    self:HideCompassPreview()
    if self.compassFrame.dragging or (self.compassPicker and self.compassPicker:IsShown()) then return end
    self.compassHover, self.compassHoverKey = marker, Key(Targets(marker))
end

function host:CreateCompassPreview()
    if self.compassPreview then return self.compassPreview end
    -- Separate from GameTooltip and compass scaling: tooltip addons cannot
    -- pull it onto the cursor, and enlarging the heading line keeps this compact.
    local frame = CreateFrame("Frame", nil, UIParent)
    self.compassPreview = frame
    frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true); frame:EnableMouse(false)
    local bg = frame:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(.025,.04,.055,.97)
    local accent = frame:CreateTexture(nil,"BORDER")
    accent:SetPoint("TOPLEFT"); accent:SetPoint("BOTTOMLEFT"); accent:SetWidth(2)
    accent:SetColorTexture(.95,.74,.32,1)
    frame.heading = Label(frame,"GameFontNormalSmall")
    frame.heading:SetPoint("TOPLEFT",12,-12)
    frame.hint = Label(frame,"GameFontHighlightSmall")
    frame.hint:SetTextColor(.35,.95,.83)
    frame.rows = {}
    for i=1,MAX_ROWS do
        local row = CreateFrame("Frame",nil,frame); row:EnableMouse(false)
        row.name = Label(row,"GameFontHighlight"); row.name:SetPoint("TOPLEFT")
        row.name:SetWordWrap(true)
        row.detail = Label(row,"GameFontHighlightSmall"); row.detail:SetTextColor(.72,.77,.81)
        row.detail:SetWordWrap(true)
        frame.rows[i] = row
    end
    frame:Hide()
    return frame
end

function host:RenderCompassPreview(targets)
    local frame = self:CreateCompassPreview()
    local width, y = math.min(300,UIParent:GetWidth()-24), 12
    frame:SetWidth(width)
    frame.heading:SetWidth(width-24); frame.heading:SetShown(#targets>1)
    if #targets>1 then frame.heading:SetText(#targets.." destinations in this direction"); y=32 end
    for i,row in ipairs(frame.rows) do
        local target = targets[i]
        row:SetShown(target ~= nil)
        if target then
            row:ClearAllPoints(); row:SetPoint("TOPLEFT",frame,"TOPLEFT",12,-y)
            row:SetWidth(width-24)
            row.name:SetWidth(width-24); row.name:SetHeight(0); row.name:SetText(target.title or "Destination")
            local titleHeight = math.min(30,row.name:GetStringHeight())
            row.name:SetHeight(titleHeight)
            row.detail:ClearAllPoints(); row.detail:SetPoint("TOPLEFT",0,-titleHeight-3)
            row.detail:SetWidth(width-24); row.detail:SetHeight(0); row.detail:SetText(Details(target))
            local detailHeight = math.min(26,row.detail:GetStringHeight())
            row.detail:SetHeight(detailHeight)
            row:SetHeight(titleHeight+detailHeight+3)
            y=y+row:GetHeight()+12
        end
    end
    local hidden = math.max(0,#targets-MAX_ROWS)
    local hint = #targets>1 and "Click icon to choose" or "Click icon to route"
    if hidden>0 then hint="+"..hidden.." more · "..hint end
    if #targets==1 and targets[1].corpse then hint="Guiding to your corpse" end
    frame.hint:ClearAllPoints(); frame.hint:SetPoint("TOPLEFT",12,-y)
    frame.hint:SetWidth(width-24); frame.hint:SetText(hint)
    frame:SetHeight(y+frame.hint:GetStringHeight()+12)

    local compass = self.compassFrame
    local scale = compass:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local gap = math.max(12,compass.title:GetStringHeight()*scale)
    local bottom = compass.GetBottom and compass:GetBottom()
    frame:ClearAllPoints()
    if bottom and bottom*scale < frame:GetHeight()+gap+12 then
        frame:SetPoint("BOTTOMLEFT",compass,"TOPLEFT",0,math.max(24,24*scale))
    else
        frame:SetPoint("TOPLEFT",compass,"BOTTOMLEFT",0,-gap)
    end
    frame:Show()
end

function host:UpdateCompassPreview(elapsed)
    local marker = self.compassHover
    if not marker then return end
    if not marker:IsShown() or not self.compassFrame:IsShown() or self.compassFrame.dragging
        or (self.compassPicker and self.compassPicker:IsShown()) then self:HideCompassPreview(); return end
    self.compassHoverTime = (self.compassHoverTime or 0)+elapsed
    self.compassPreviewPoll = (self.compassPreviewPoll or 0)+elapsed
    self.compassPreviewAge = (self.compassPreviewAge or 0)+elapsed
    if self.compassPreviewPoll < .05 then return end
    self.compassPreviewPoll = 0
    local targets = Targets(marker)
    if #targets==0 then self:HideCompassPreview(); return end
    local key = Key(targets)
    if self.compassHoverKey ~= key then
        -- A moving/recycled marker now represents something else. Restart
        -- the dwell instead of flashing unrelated names under a stationary mouse.
        self.compassHoverKey, self.compassHoverTime = key, 0
        if self.compassPreview then self.compassPreview:Hide() end
        return
    end
    if self.compassHoverTime >= DELAY and (not self.compassPreview or not self.compassPreview:IsShown()
        or self.compassPreviewAge >= .2) then
        self:RenderCompassPreview(targets)
        self.compassPreviewAge = 0
    end
end
