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
        -- A party member is the same person wherever they walk to; keyed by
        -- place, their hover would start over at every step and never show.
        if target.placeKind == "party" then point = {} end
        parts[#parts+1] = table.concat({target.questID or target.placeID or "", target.title or "",
            point.map or "", point.x or "", point.y or "", tostring(target.corpse)}, ":")
    end
    return table.concat(parts, "\n")
end

local function Distance(target)
    return target.distance and string.format("%d yd", target.distance+.5)
end

local function Details(target, grouped, sharedBehind)
    local parts = {}
    if target.category and (not grouped or target.category ~= target.title) then parts[#parts+1] = target.category end
    if not grouped and target.distance then parts[#parts+1] = Distance(target) end
    if target.questID and C_QuestLog and C_QuestLog.IsComplete then
        local ok, complete = pcall(C_QuestLog.IsComplete,target.questID)
        if ok and not (issecretvalue and issecretvalue(complete)) and complete == true then
            parts[#parts+1] = "Ready for turn-in"
        end
    end
    if target.note then parts[#parts+1] = target.note end
    if target.selected ~= false then parts[#parts+1] = "Tracked destination" end
    if target.behind and not sharedBehind then parts[#parts+1] = "Behind you" end
    return table.concat(parts, " · ")
end

-- A party member, read fresh each time the hover redraws: name in their
-- class color, level and class, health, and leader.
local function Readable(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function PartyLines(frame, target)
    local unit = target.unit
    local color = target.partyClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[target.partyClass]
    frame:AddLine(target.title or "Party member", color and color.r or 1, color and color.g or .82, color and color.b or 0, true)
    if not unit or not UnitExists(unit) then return end
    local level = Readable(UnitLevel(unit))
    local className = Readable((UnitClass(unit)))
    local who = {}
    if type(level) == "number" and level > 0 then who[#who+1] = "Level "..level end
    if type(className) == "string" then who[#who+1] = className end
    if #who > 0 then frame:AddLine(table.concat(who, " "), 1,1,1) end
    local health, most = Readable(UnitHealth(unit)), Readable(UnitHealthMax(unit))
    if Readable(UnitIsDeadOrGhost(unit)) == true then
        frame:AddLine("Dead", 1,.3,.3)
    elseif type(health) == "number" and type(most) == "number" and most > 0 then
        frame:AddLine(string.format("Health %d%%", health / most * 100 + .5), .3,1,.3)
    end
    local parts = {}
    if target.leader then parts[#parts+1] = "Group leader" end
    if target.distance then parts[#parts+1] = Distance(target) end
    if target.behind then parts[#parts+1] = "Behind you" end
    if #parts > 0 then frame:AddLine(table.concat(parts, " · "), .76,.76,.76, true) end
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
    local frame = CreateFrame("GameTooltip", "BazGPSCompassTooltip", UIParent, "GameTooltipTemplate")
    self.compassPreview = frame
    frame:SetClampedToScreen(true)
    frame:EnableMouse(false)
    frame:Hide()
    return frame
end

function host:RenderCompassPreview(targets)
    local frame = self:CreateCompassPreview()
    local compass = self.compassFrame
    if not frame:IsOwned(compass) then frame:SetOwner(compass, "ANCHOR_NONE") end
    frame:ClearLines()
    local grouped = #targets > 1
    local allBehind = grouped
    if grouped then
        for _, target in ipairs(targets) do
            if not target.behind then allBehind = false; break end
        end
        frame:AddDoubleLine(#targets.." destinations", allBehind and "Behind you" or "", 1,.82,0, .78,.78,.78)
        frame:AddLine(" ")
    end
    for i=1,math.min(MAX_ROWS,#targets) do
        local target = targets[i]
        local title = target.title or "Destination"
        if not grouped and target.placeKind == "party" then
            PartyLines(frame, target)
        else
            if grouped then
                frame:AddDoubleLine(title, Distance(target) or "", 1,1,1, .85,.8,.68)
            else
                frame:AddLine(title,1,.82,0,true)
            end
            local detail = Details(target, grouped, allBehind)
            if detail ~= "" then frame:AddLine(grouped and ("  "..detail) or detail,.76,.76,.76,true) end
        end
    end
    local hidden = math.max(0,#targets-MAX_ROWS)
    local hint = grouped and "Click to choose" or "Click icon to route"
    if #targets==1 and targets[1].corpse then hint="Guiding to your corpse" end
    if grouped then
        frame:AddLine(" ")
        if hidden > 0 then
            frame:AddDoubleLine("+"..hidden.." more", hint, .78,.78,.78, .25,1,.5)
        else
            frame:AddLine(hint,.25,1,.5)
        end
    else
        frame:AddLine(hint,.25,1,.5,true)
    end
    frame:Show()

    local scale = compass:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local gap = math.max(12,compass.title:GetStringHeight()*scale)
    local bottom = compass.GetBottom and compass:GetBottom()
    frame:ClearAllPoints()
    if bottom and bottom*scale < frame:GetHeight()+gap+12 then
        frame:SetPoint("BOTTOMLEFT",compass,"TOPLEFT",0,math.max(24,24*scale))
    else
        frame:SetPoint("TOPLEFT",compass,"BOTTOMLEFT",0,-gap)
    end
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
