-- SPDX-License-Identifier: GPL-2.0-or-later
-- Standalone additions around the extracted navigation API.
local host = BazGPS
local addon = host:GetModule("GPS")
local TEMPLATE = "BazGPSMapPinTemplate"

local function Coordinates(x, y)
    return addon:ReadableNumber(x) and addon:ReadableNumber(y)
        and x >= 0 and x <= 1 and y >= 0 and y <= 1
end

local function PointOnMap(point, mapID)
    if point.map == mapID then return point.x, point.y end
    if not C_Map.GetMapPosFromWorldPos then return end
    local continent, world = C_Map.GetWorldPosFromMapPos(point.map, CreateVector2D(point.x, point.y))
    if not world then return end
    local projectedMap, position = C_Map.GetMapPosFromWorldPos(continent, world, mapID)
    if projectedMap == mapID and position then
        local x, y = position:GetXY()
        if Coordinates(x, y) then return x, y end
    end
end

function host:RefreshMapPins(force)
    local map = self.pinMap
    if not map then return end
    local store, mapID = addon:WaypointStore(), map:GetMapID()
    local enabled = addon:GetSetting("mapPins") ~= false
    local old = self.pinState
    if not force and old and old.points == store.points and old.count == #store.points
        and old.active == store.active and old.map == mapID and old.enabled == enabled then return end
    self.pinState = { points = store.points, count = #store.points, active = store.active, map = mapID, enabled = enabled }
    map:RemoveAllPinsByTemplate(TEMPLATE)
    self.mapPins = {}
    if not enabled or not mapID then return end
    for _, point in ipairs(store.points) do
        local x, y = PointOnMap(point, mapID)
        if Coordinates(x, y) then
            self.mapPins[#self.mapPins + 1] = map:AcquirePin(TEMPLATE, point, x, y, store.active == point.id)
        end
    end
end

function host:ActivateMapPin(point)
    local store = addon:WaypointStore()
    for _, saved in ipairs(store.points) do
        if saved == point then
            store.active = point.id
            addon.questID, addon.questTarget, addon.questExplicit = nil, nil, nil
            addon.navigationMuted, addon.previewing = false, false
            addon:RefreshNavigation()
            return
        end
    end
end

function host:RenameMapPin(point, title)
    title = type(title) == "string" and title:gsub("%c", " "):match("^%s*(.-)%s*$") or ""
    if title == "" then return false, "Enter a name for this pin." end
    for _, saved in ipairs(addon:WaypointStore().points) do
        if saved == point then
            point.title = title
            addon:RefreshNavigation()
            self:RefreshMapPins(true)
            GameTooltip:Hide()
            return true
        end
    end
    return false, "This pin has already been removed."
end

function host:OpenPinMenu(point, anchor)
    GameTooltip:Hide()
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return self:ShowPinEditor(point) end
    -- Capture the saved point, never a pooled pin's mutable .point field.
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        root:CreateTitle(point.title or "BazGPS waypoint")
        root:CreateButton("Track", function() host:ActivateMapPin(point) end)
        if addon:GetActiveWaypoint() == point then
            root:CreateButton("Stop tracking", function()
                if addon:GetActiveWaypoint() == point then addon:ClearNavigation() end
            end)
        end
        root:CreateButton("Rename...", function() host:ShowPinEditor(point) end)
        root:CreateDivider()
        root:CreateButton("Remove pin", function() addon:RemoveWaypoint(point) end)
    end)
end

function host:OnMapClick(map, button, x, y)
    if addon:GetSetting("mapPins") == false or button ~= "RightButton"
        or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) then return false end
    -- Pins pass right clicks to this handler: only a saved pin consumes a
    -- plain right click. Empty map areas retain their normal zoom-out.
    for _, pin in ipairs(self.mapPins or {}) do
        if pin:IsShown() and pin:IsMouseOver() then
            if IsShiftKeyDown() then
                addon:RemoveWaypoint(pin.point)
                GameTooltip:Hide()
            else
                self:OpenPinMenu(pin.point, pin)
            end
            return true
        end
    end
    if not IsShiftKeyDown() then return false end
    if not Coordinates(x, y) then return false end
    local mapID = map:GetMapID()
    local info = mapID and C_Map.GetMapInfo(mapID)
    if not info then return false end
    local title = string.format("%s %.1f, %.1f", info.name or "Waypoint", x * 100, y * 100)
    local point = addon:AddWaypoint(mapID, x, y, title)
    if point then addon:Print("Tracking " .. title) end
    return point ~= nil
end

function host:AttachWorldMap()
    local map = WorldMapFrame
    if self.pinMap or not map or not map.AddCanvasClickHandler or not map.AddDataProvider
        or not MapCanvasDataProviderMixin or not MapCanvasPinMixin then return end
    self.pinMap = map
    local provider = CreateFromMixins(MapCanvasDataProviderMixin)
    function provider:RefreshAllData() host:RefreshMapPins(true) end
    function provider:RemoveAllData()
        map:RemoveAllPinsByTemplate(TEMPLATE)
        host.mapPins, host.pinState = {}, nil
    end
    function provider:OnShow() host:RefreshMapPins(true) end
    map:AddDataProvider(provider)
    self.pinProvider = provider
    map:AddCanvasClickHandler(function(canvas, button, x, y)
        return host:OnMapClick(canvas, button, x, y)
    end, 2000)
    self:RefreshMapPins(true)
end

function host:InitializeMapPins()
    if self.mapPinEvents then return end
    hooksecurefunc(addon, "RefreshNavigation", function() host:RefreshMapPins() end)
    local events = CreateFrame("Frame")
    self.mapPinEvents = events
    events:RegisterEvent("ADDON_LOADED")
    events:SetScript("OnEvent", function() host:AttachWorldMap() end)
    self:AttachWorldMap()
end

-- The base mixin is supplied when Blizzard instantiates the virtual template,
-- after its load-on-demand world map has initialized.
BazGPSMapPinMixin = {}
function BazGPSMapPinMixin:OnLoad()
    self:SetScalingLimits(1, 1, 1.2)
end
function BazGPSMapPinMixin:OnAcquired(point, x, y, active)
    self.point = point
    self:UseFrameLevelType("PIN_FRAME_LEVEL_WAYPOINT_LOCATION")
    local atlas = active and "Waypoint-MapPin-Tracked" or "Waypoint-MapPin-Untracked"
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        self.Icon:SetAtlas(atlas)
    else
        self.Icon:SetTexture("Interface\\Minimap\\Tracking\\FlightMaster")
    end
    self:SetPosition(x, y)
end
function BazGPSMapPinMixin:OnMouseClickAction(button)
    if button == "LeftButton" then host:ActivateMapPin(self.point) end
end
function BazGPSMapPinMixin:OnMouseEnter()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.point.title or "BazGPS waypoint")
    GameTooltip:AddLine("Left-click to track", 1, 1, 1)
    GameTooltip:AddLine("Right-click for pin options", 1, 1, 1)
    GameTooltip:AddLine("Shift + right-click to remove", 1, 1, 1)
    GameTooltip:Show()
end
function BazGPSMapPinMixin:OnMouseLeave() GameTooltip:Hide() end

addon.config.defaults.mapPins = true
host.settingsSpec.sections.pins = { label = "World map", order = 2 }
host.settingsSpec.sections.integrations.order = 3
table.insert(host.settingsSpec.entries, {
    key = "mapPins", label = "Map pins (Shift + right-click to add)", type = "toggle", section = "pins", order = 1,
    get = function() return addon:GetSetting("mapPins") ~= false end,
    set = function(_, value) addon:SetSetting("mapPins", value); host:RefreshMapPins(true) end,
})
