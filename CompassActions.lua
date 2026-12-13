-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local host, gps = BazGPS, BazGPS:GetModule("GPS")
local List = private.ParchmentList
local PICKER_WIDTH, LIST_TOP, LIST_BOTTOM = 240, 29, 9
local MAX_LIST_HEIGHT = 160

local function Coordinates(map, x, y)
    return gps:ReadableNumber(map) and map > 0 and gps:ReadableNumber(x) and gps:ReadableNumber(y)
        and x >= 0 and x <= 1 and y >= 0 and y <= 1 and C_Map.GetMapInfo(map)
end

function host:CompassDestination(point)
    if Coordinates(point.map, point.x, point.y) then return point.map, point.x, point.y end
    -- Some entrance records are world coordinates. Ask for a containing map;
    -- never reinterpret north/west world positions as normalized zone positions.
    if not (gps:ReadableNumber(point.instance) and gps:ReadableNumber(point.north)
        and gps:ReadableNumber(point.west) and C_Map.GetMapPosFromWorldPos) then return end
    local world, seen = CreateVector2D(point.north,point.west), {}
    local map = C_Map.GetBestMapForUnit("player")
    for _=1,12 do
        local ok, projected, pos = pcall(C_Map.GetMapPosFromWorldPos, point.instance, world, map)
        if ok and pos and not (issecretvalue and issecretvalue(pos)) then
            local read, x, y = pcall(pos.GetXY,pos)
            if read and Coordinates(projected,x,y) then return projected,x,y end
        end
        if not map or seen[map] then break end
        seen[map] = true
        local info = C_Map.GetMapInfo(map)
        map = info and gps:ReadableNumber(info.parentMapID)
        if map == 0 then map = nil end
    end
end

function host:RouteToCompassTarget(target)
    if not target then return end
    -- The gravestone goes back to guiding the ghost, without replacing the
    -- living character's saved destination.
    if target.corpse then
        self:OverrideCorpse(false)
        gps:RefreshNavigation()
        return
    end
    if target.savedID then
        for _, saved in ipairs(gps:WaypointStore().points) do
            if saved.id == target.savedID then self:ActivateMapPin(saved); return end
        end
        return
    end
    if gps:ReadableNumber(target.questID) then
        gps:TrackQuest(target.questID, true)
    else
        local point = target.point or target
        local map,x,y = self:CompassDestination(point)
        if not map then
            if target.selected == true then return end
            gps:Print("This destination's map position is currently unavailable."); return
        end
        -- Re-select an existing pin instead of accumulating duplicate saves.
        for _, saved in ipairs(gps:WaypointStore().points) do
            if saved.map == map and math.abs(saved.x-x) < .00001 and math.abs(saved.y-y) < .00001
                and saved.title == point.title then
                self:ActivateMapPin(saved); return
            end
        end
        gps:AddWaypoint(map,x,y,point.title or target.title)
    end
    self:UpdateCompass(0)
end

local function Snapshot(target)
    local copy = {}
    for k,v in pairs(target) do copy[k]=v end
    if target.point then
        copy.point = {}
        for k,v in pairs(target.point) do copy.point[k]=v end
    end
    return copy
end

local function CreatePicker()
    local picker, page = List.Frame("BazGPSCompassDestinationPicker", UIParent, "Choose destination")
    picker:SetFrameStrata("DIALOG")
    picker:SetClampedToScreen(true)
    picker.CloseButton:SetScript("OnClick", function() picker:Hide() end)
    UISpecialFrames[#UISpecialFrames+1] = picker:GetName()
    page:SetPoint("TOPLEFT", 6, -24)
    picker.rows = {}
    picker.scroll, picker.bar, picker.content = List.Scroll(picker, 30)
    picker.scroll:SetPoint("TOPLEFT", 9, -LIST_TOP)
    return picker
end

local function ChoiceRow(picker)
    local row = List.Row(picker.content)
    row.title = List.Text(row, "GameFontHighlight", 6, -3)
    row.title:SetWordWrap(true)
    row.title:SetNonSpaceWrap(true)
    row.category = List.Text(row, "GameFontNormalSmall", 0, 0, List.mutedInk)
    row.category:ClearAllPoints()
    row.category:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -1)
    row.distance = List.Text(row, "GameFontNormalSmall", 0, 0, List.mutedInk)
    row.distance:ClearAllPoints()
    row.distance:SetPoint("TOPRIGHT", row.title, "BOTTOMRIGHT", 0, -1)
    row.distance:SetJustifyH("RIGHT")
    row.distance:SetWordWrap(false)
    row:SetScript("OnClick", function(r)
        local target = r.target
        picker:Hide()
        host:RouteToCompassTarget(target)
    end)
    return row
end

local function LayoutChoices(picker, count, width)
    local y = 0
    for i = 1, count do
        local row = picker.rows[i]
        row.title:SetWidth(width - 12)
        row.category:SetWidth(math.max(1, width - 18 - row.distance:GetStringWidth()))
        local detailsHeight = math.max(row.category:GetStringHeight(), row.distance:GetStringHeight())
        local height = math.ceil(row.title:GetStringHeight() + detailsHeight) + 8
        row:SetSize(width, height)
        row:SetPoint("TOPLEFT", picker.content, "TOPLEFT", 0, -y)
        y = y + height
    end
    picker.content:SetSize(width, y)
    return y
end

function host:ClickCompassMarker(marker)
    local targets = marker.tooltipTargets or (marker.target and {marker.target}) or {}
    if #targets == 0 then return end
    self:HideCompassPreview()
    if #targets == 1 then
        if self.compassPicker then self.compassPicker:Hide() end
        self:RouteToCompassTarget(Snapshot(targets[1])); return
    end
    -- Take a snapshot before opening. Bearings and pooled marker assignments
    -- continue updating while the player chooses an item in this list.
    local picker = self.compassPicker or CreatePicker()
    self.compassPicker = picker
    for i, target in ipairs(targets) do
        local row = picker.rows[i] or ChoiceRow(picker)
        picker.rows[i] = row
        row.target = Snapshot(target)
        row.title:SetText(target.title or "Destination")
        row.category:SetText(target.category or (target.questID and "Quest") or "Destination")
        row.distance:SetText(target.distance and string.format("%d yd", target.distance + .5) or "")
        row.bg:SetShown(target.selected == true)
        row:Show()
    end
    for i = #targets + 1, #picker.rows do
        picker.rows[i]:Hide()
        picker.rows[i].target = nil
    end
    local width = PICKER_WIDTH - 18
    local height = LayoutChoices(picker, #targets, width)
    local overflow = height > MAX_LIST_HEIGHT
    if overflow then
        width = width - 16
        LayoutChoices(picker, #targets, width)
        height = MAX_LIST_HEIGHT
    end
    picker.scroll:SetSize(width, height)
    picker:SetSize(PICKER_WIDTH, LIST_TOP + height + LIST_BOTTOM)
    local compass = self.compassFrame
    local bottom = compass.GetBottom and compass:GetBottom()
    picker:ClearAllPoints()
    if bottom and bottom * compass:GetEffectiveScale() / picker:GetEffectiveScale() < picker:GetHeight() + 4 then
        picker:SetPoint("BOTTOM", compass, "TOP", 0, 4)
    else
        picker:SetPoint("TOP", compass, "BOTTOM", 0, -4)
    end
    picker:Show()
    picker.scroll:UpdateScrollChildRect()
    picker.scroll:SetVerticalScroll(0)
    picker.bar:SetShown(overflow)
end
