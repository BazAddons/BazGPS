-- SPDX-License-Identifier: GPL-2.0-or-later
local host, gps = BazGPS, BazGPS:GetModule("GPS")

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
    -- The corpse marker already guides the ghost without replacing the living
    -- character's saved destination or suggesting unavailable travel abilities.
    if target.corpse then return end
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
    local choices = {}
    for _, target in ipairs(targets) do choices[#choices+1]=Snapshot(target) end
    local picker = self.compassPicker
    if not picker then
        picker = CreateFrame("Frame", nil, self.compassFrame, "BasicFrameTemplateWithInset")
        self.compassPicker = picker
        picker:SetFrameStrata("DIALOG"); picker:SetClampedToScreen(true); picker:EnableMouse(true)
        picker.TitleText:SetText("Choose destination")
        picker.rows = {}
        picker.scroll = CreateFrame("ScrollFrame", nil, picker, "UIPanelScrollFrameTemplate")
        picker.scroll:SetPoint("TOPLEFT", 10, -32)
        picker.content = CreateFrame("Frame", nil, picker.scroll)
        picker.content:SetWidth(250); picker.scroll:SetScrollChild(picker.content)
        picker.scroll:EnableMouseWheel(true)
        picker.scroll:SetScript("OnMouseWheel",function(s,delta)
            s:SetVerticalScroll(math.max(0,math.min(s:GetVerticalScrollRange(),s:GetVerticalScroll()-delta*44)))
        end)
    end
    -- Anchor to the compass, not a moving/recycled icon; choices stay still.
    picker:ClearAllPoints(); picker:SetPoint("TOP", self.compassFrame, "BOTTOM", 0, -4)
    local height = math.min(352, #choices*44+42)
    picker:SetSize(290,height); picker.scroll:SetSize(250,height-42)
    picker.content:SetHeight(#choices*44); picker.scroll:SetVerticalScroll(0)
    for index,target in ipairs(choices) do
        local row = picker.rows[index]
        if not row then
            row = CreateFrame("Button", nil, picker.content, "UIPanelButtonTemplate")
            row:SetSize(250,40); row:SetPoint("TOPLEFT",0,-(index-1)*44)
            local text = row:GetFontString()
            if text then text:SetWidth(230); text:SetHeight(34); text:SetWordWrap(true) end
            row:SetScript("OnClick",function(r) local destination=r.target; picker:Hide(); host:RouteToCompassTarget(destination) end)
            picker.rows[index]=row
        end
        row.target=target
        local detail = target.category or (target.questID and "Quest") or "Destination"
        if target.distance then detail=detail..string.format(" · %d yd",target.distance+.5) end
        row:SetText((target.title or "Destination").."\n|cffb9c4cc"..detail.."|r")
        row:Show()
    end
    for index=#choices+1,#picker.rows do picker.rows[index]:Hide(); picker.rows[index].target=nil end
    picker:Show()
end
