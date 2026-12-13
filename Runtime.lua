-- SPDX-License-Identifier: GPL-2.0-or-later
-- Small standalone host; navigation and arrow implementation come from BazUI APS.
BazGPS = {}
local host = BazGPS
local _, private = ...
local module, config
local initialized = false
local loginCallbacks = {}
function host:QueueForLogin(callback)
    if initialized then callback() else loginCallbacks[#loginCallbacks + 1] = callback end
end
host.fontSettings = {}
private.BazSettings:Install(host, { addonName = "BazGPS", fontSettings = host.fontSettings })
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

function host:Print(message)
    print("|cffffcc66BazGPS|r: " .. tostring(message))
end

function host:RegisterModule(_, definition)
    assert(not module, "BazGPS has only one navigation module")
    config = definition
    module = { config = config }
    function module:GetSetting(key) return BazGPSDB[key] end
    function module:SetSetting(key, value) BazGPSDB[key] = value end
    function module:Print(message) host:Print(message) end
    function module:RegisterWaypointCommands() host:RegisterWaypointCommands() end
    return module
end

function host:GetModule(name)
    if name == "GPS" then return module end
end

-- Public integration API. Coordinates are normalized (0..1), like C_Map.
function host:AddWaypoint(mapID, x, y, title)
    if not initialized then return nil, "BazGPS is not ready" end
    return module:AddWaypoint(mapID, x, y, title)
end
function host:GetActiveWaypoint()
    if initialized then return module:GetActiveWaypoint() end
end
function host:ClearNavigation(remove)
    if initialized then module:ClearNavigation(remove) end
end
function host:TrackQuest(questID)
    if initialized then module:TrackQuest(questID, true) end
end

-- Navigation adds its settings before the display extensions append theirs.
local RegisterSpec = host.RegisterSettingsSpec
function host:RegisterSettingsSpec(key, spec)
    RegisterSpec(self, key, spec)
    self.settingsSpec = spec
end

function host:Command(message)
    local command, rest = (message or ""):match("^%s*(%S+)%s*(.-)%s*$")
    command = command and command:lower() or ""
    if command == "" or command == "settings" then return self:ShowOptions() end
    if command == "help" then
        module:CommandHelp()
        self:Print("/gps preview toggles the arrow preview. Hold Shift to drag the arrow.")
        self:Print("/gps compass toggles the compass line; /gps arrow toggles the arrow independently.")
        self:Print("/gps settings | /gps clear | /gps list | /gps status")
        return
    end
    local entry = config.commands[command]
    if entry then return entry.handler(rest) end
    self:Print("Unknown command. Use /gps help.")
end

local owned = {}
local aliases = {
    BAZGPS_WAY = { "/way", "/tway", "/tomtomway" },
    BAZGPS_CLOSEST = { "/cway", "/closestway" },
    BAZGPS_BACK = { "/wayb", "/wayback" },
    BAZGPS_PASTE = { "/ttpaste", "/tomtompaste", "/ttp" },
}
local function AliasInUse(alias, ownGroup)
    for key, value in pairs(_G) do
        if type(key) == "string" and key:match("^SLASH_") and value == alias
            and not key:match("^SLASH_" .. ownGroup .. "%d+$") then return true end
    end
    return false
end

function host:RegisterWaypointCommands()
    -- TomTom owns its conventional aliases whenever it is installed. Never
    -- replace another addon's handler or repeatedly rewrite cached dispatch.
    if _G.TomTom then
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

function host:Initialize()
    if initialized then return end
    initialized = true
    BazGPSDB = type(BazGPSDB) == "table" and BazGPSDB or {}
    self:UpgradeCompassTracking(BazGPSDB)
    for key, value in pairs(config.defaults) do
        if BazGPSDB[key] == nil or type(BazGPSDB[key]) ~= type(value) then BazGPSDB[key] = Copy(value) end
    end
    if type(BazGPSDB.position) ~= "table" then BazGPSDB.position = nil end
    SLASH_BAZGPS1, SLASH_BAZGPS2 = "/gps", "/bazgps"
    SlashCmdList.BAZGPS = function(msg) self:Command(msg) end
    if self.InitializeRoutes then self:InitializeRoutes() end
    config.onReady(module)
    self:InitializeMapPins()
    self:InitializeCompassQuests()
    self:InitializeCompassPlaces()
    self:InitializeCompassCorpse()
    self:InitializeCompass()
    self:InitializeFonts()
    self:InitializeMinimapVisibility()
    self:InitializeWorldMap()
    if self.InitializeRouteMap then self:InitializeRouteMap() end
    if self.InitializeRouteMinimap then self:InitializeRouteMinimap() end
    self.launcher:Initialize()
    self:RegisterBlizzardSettings()
    for _, callback in ipairs(loginCallbacks) do callback() end
    loginCallbacks = {}
    if C_AddOns and C_AddOns.IsAddOnLoaded("BazUI") then
        self:Print("Another addon is also running a navigation arrow. Turn off its arrow and reload to avoid two arrows and competing /way commands.")
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and name == "BazGPS" and IsLoggedIn()) then
        host:Initialize()
    end
end)
