-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazGPS: host
--
-- Saved settings, slash commands and start-up come from BazLib's BazHost.
-- This file adds the navigation module, the public API other addons call,
-- and the TomTom-style waypoint commands.
---------------------------------------------------------------------------
local _, private = ...
local module, config

BazGPS = private.BazHost:Create({
    title = "BazGPS",
    db = "BazGPSDB",
    slash = { "/gps", "/bazgps" },
    migrate = function(db)
        BazGPS:UpgradeCompassTracking(db)
        if type(db.position) ~= "table" then db.position = nil end
    end,
})
local host = BazGPS

-- The navigation module. Its defaults and commands are the host's own, so
-- every file that adds a setting or a command adds it in one place.
function host:RegisterModule(_, definition)
    assert(not module, "BazGPS has only one navigation module")
    config = definition
    for key, value in pairs(host.defaults) do
        if definition.defaults[key] == nil then definition.defaults[key] = value end
    end
    host.defaults = definition.defaults
    for name, entry in pairs(host.commands) do
        if definition.commands[name] == nil then definition.commands[name] = entry end
    end
    host.commands = definition.commands
    module = { config = config }
    function module:GetSetting(key) return host:Get(key) end
    function module:SetSetting(key, value) host:Set(key, value) end
    function module:Print(message) host:Print(message) end
    function module:RegisterWaypointCommands() host:RegisterWaypointCommands() end
    return module
end

local GetModule = host.GetModule
function host:GetModule(name)
    if name == "GPS" then return module end
    return GetModule(self, name)
end

-- Public integration API. Coordinates are normalized (0..1), like C_Map.
function host:AddWaypoint(mapID, x, y, title)
    if not self:IsReady() then return nil, "BazGPS is not ready" end
    return module:AddWaypoint(mapID, x, y, title)
end
function host:GetActiveWaypoint()
    if self:IsReady() then return module:GetActiveWaypoint() end
end
function host:ClearNavigation(remove)
    if self:IsReady() then module:ClearNavigation(remove) end
end
function host:TrackQuest(questID)
    if self:IsReady() then module:TrackQuest(questID, true) end
end

-- Navigation adds its settings before the display extensions append theirs.
local RegisterSpec = host.RegisterSettingsSpec
function host:RegisterSettingsSpec(key, spec)
    RegisterSpec(self, key, spec)
    self.settingsSpec = spec
end

host:AddCommand("help", "list every command", function()
    module:CommandHelp()
    host:Print("/gps preview toggles the arrow preview. Hold Shift to drag the arrow.")
    host:Print("/gps compass toggles the compass line; /gps arrow toggles the arrow independently.")
    host:Print("/gps settings | /gps clear | /gps list | /gps status")
end)

---------------------------------------------------------------------------
-- TomTom-style waypoint commands
---------------------------------------------------------------------------

local owned = {}
local aliases = {
    BAZGPS_WAY = { "/way", "/tway", "/tomtomway" },
    BAZGPS_CLOSEST = { "/cway", "/closestway" },
    BAZGPS_BACK = { "/wayb", "/wayback" },
    BAZGPS_PASTE = { "/ttpaste", "/tomtompaste", "/ttp" },
}
local reportedWay
local function ReportWayOwner(key)
    if reportedWay then return end
    reportedWay = true
    local owner
    if issecurevariable then
        local _, source = issecurevariable(_G, key)
        owner = source
    end
    if type(owner) == "string" and owner ~= "" and owner ~= "UNKNOWN" and owner ~= "BazGPS" then
        host:Print(owner .. " already registered /way. BazGPS left it unchanged.")
    else
        local group = key:match("^SLASH_(.-)%d+$") or key
        host:Print("/way is already registered by command group " .. group .. ". BazGPS left it unchanged.")
    end
end

local function AliasInUse(alias, ownGroup)
    for key, value in pairs(_G) do
        if type(key) == "string" and key:match("^SLASH_") and value == alias
            and not key:match("^SLASH_" .. ownGroup .. "%d+$") then
            if alias == "/way" then ReportWayOwner(key) end
            return true
        end
    end
    return false
end

function host:RegisterWaypointCommands()
    -- TomTom owns its conventional aliases whenever it is installed. Never
    -- replace another addon's handler or repeatedly rewrite cached dispatch.
    if _G.TomTom then
        AliasInUse("/way", "BAZGPS_WAY")
        for group in pairs(aliases) do
            if owned[group] then
                for index = 1, #aliases[group] do _G["SLASH_" .. group .. index] = nil end
                SlashCmdList[group] = nil
                owned[group] = nil
            end
        end
        return
    end
    local handlers = {
        BAZGPS_WAY = function(msg) module:WayCommand(msg) end,
        BAZGPS_CLOSEST = function() module:SelectClosest() end,
        BAZGPS_BACK = function(msg) module:SaveCurrentPosition(msg) end,
        BAZGPS_PASTE = function() module:OpenWaypointPaste() end,
    }
    for group, list in pairs(aliases) do
        if not owned[group] then
            local index = 0
            for _, alias in ipairs(list) do
                if not AliasInUse(alias, group) then
                    index = index + 1
                    _G["SLASH_" .. group .. index] = alias
                end
            end
            if index > 0 then SlashCmdList[group] = handlers[group]; owned[group] = true end
        end
    end
end

---------------------------------------------------------------------------
-- Start-up, in the order the displays depend on each other
---------------------------------------------------------------------------

host:OnInitialize(function()
    if host.InitializeRoutes then host:InitializeRoutes() end
    config.onReady(module)
    host:InitializeMapPins()
    host:InitializeCompassQuests()
    host:InitializeCompassPlaces()
    host:InitializeCompassCorpse()
    host:InitializeCompass()
    host:InitializeFonts()
    host:InitializeMinimapVisibility()
    host:InitializeWorldMap()
    if host.InitializeRouteMap then host:InitializeRouteMap() end
    if host.InitializeRouteMinimap then host:InitializeRouteMinimap() end
    host.launcher:Initialize()
    host:RegisterBlizzardSettings()
end)
