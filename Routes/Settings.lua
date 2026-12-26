-- SPDX-License-Identifier: MIT
local host, routes = BazGPS, BazGPS.Routes
if not routes then return end
local gps = host:GetModule("GPS")
host.settingsSpec.sections.routes = { label = "Routes", order = 6 }
local function Setting(key, label, order, kind, extra)
    local entry = extra or {}
    entry.key, entry.label, entry.section, entry.order, entry.type = key, label, "routes", order, kind
    entry.get = function() return gps:GetSetting(key) end
    entry.set = function(_, value)
        gps:SetSetting(key, value)
        if key == "routesMinimap" then routes.MinimapOverlay:Invalidate(); return end
        if key == "routesMap" or key == "routesMapAnimate" or key == "routesDirections" then
            routes.MapOverlay:Invalidate()
            return
        end
        if key == "routesRoads" then routes.engine.RoadNet:Reset() end
        routes:Invalidate()
        gps:RefreshNavigation()
    end
    table.insert(host.settingsSpec.entries, entry)
end
Setting("routesEnabled", "Plan travel routes", 1, "toggle", {
    desc = "Guide saved pins and quests along roads and transport connections. Turn off for direct guidance." })
Setting("routesFlights", "Use known flight paths", 2, "toggle", {
    desc = "Visit flight masters to learn this character's available connections. Unknown flights are not assumed usable." })
Setting("routesTransport", "Use boats, zeppelins and trams", 3, "toggle")
Setting("routesPortals", "Use world portals", 4, "toggle")
Setting("routesSpells", "Use learned teleport spells", 5, "toggle", {
    desc = "Only suggests spells you know and can currently use, including required reagents. You cast them yourself." })
Setting("routesHearth", "Use hearthstone and Astral Recall", 6, "toggle", {
    desc = "Skips the hearth when you're in your bound city or within 500 yards of your inn. Bind at an inn to record its exact location." })
Setting("routesHearthSaving", "Minimum hearth time saved (seconds)", 6.5, "slider", {
    min = 0, max = 300, step = 15,
    desc = "Save your cooldown unless hearthing beats the best available alternative by this much. Set to zero to ignore time savings." })
Setting("routesRoads", "Walking preference", 7, "select", {
    values = { [1] = "Mostly across country", [2] = "Prefer short paths", [3] = "Balanced", [4] = "Prefer roads", [5] = "Stay near roads" },
    desc = "Adjusts the walking directions. The transport comparison uses the database's balanced walking estimates." })
Setting("routesLoadingTime", "Estimated loading time (seconds)", 8, "slider", {
    min = 0, max = 60, step = 1, desc = "Added for each loading screen when comparing travel options." })
Setting("routesMap", "Show route on the world map", 9, "toggle", {
    desc = "Draw walking trails, travel connections and portal stops. Hover a stop for directions. Completed sections fade as you travel." })
Setting("routesMinimap", "Show route on the minimap", 9.2, "toggle", {
    desc = "Show nearby route trails and stops around your position, following minimap zoom, rotation and shape. Independent of the world-map overlay." })
Setting("routesMapAnimate", "Animate the active route", 9.5, "toggle", {
    desc = "Animate the current leg on the world map and minimap, with a destination beacon on the world map. Turn off for still routes." })
Setting("routesDirections", "Expand map directions", 9.6, "toggle", {
    desc = "Show the itinerary along the map's left edge, with travel steps, estimates and current progress. Collapse it from the panel to see more of the map." })
local entries = host.settingsSpec.entries
entries[#entries + 1] = { key = "routeSearch", label = "Find a place", section = "routes", order = 10, type = "input",
    desc = "Enter at least two letters of a town, inn or other named place. Shows up to 40 matches; refine your search for more.",
    get = function() return routes.search or "" end,
    set = function(_, value) routes.search, routes.selectedPlace = value, nil end }
entries[#entries + 1] = { key = "routeDestination", label = "Matching places", section = "routes", order = 11, type = "select",
    values = function() return routes:FindPlaces(routes.search) end,
    get = function() return routes.selectedPlace end,
    set = function(_, value) routes.selectedPlace = value end }
entries[#entries + 1] = { key = "routeGo", label = "Track selected place", section = "routes", order = 12, type = "execute",
    disabled = function() return routes.selectedPlace == nil end,
    func = function() if routes.selectedPlace then routes:TrackPlace(routes.selectedPlace) end end }
entries[#entries + 1] = { key = "routeSteps", label = "Show current route", section = "routes", order = 14, type = "execute",
    func = function() host:ShowRoute() end }
entries[#entries + 1] = { key = "routeRecalculate", label = "Recalculate route", section = "routes", order = 15, type = "execute",
    func = function() routes:Invalidate() end }
entries[#entries + 1] = { key = "routeHelp", section = "routes", order = 16, type = "note",
    text = "Forever routes use Mapzeroth's MIT-licensed engine and travel data. Times are estimates; terrain and transport data can be incomplete. This version covers roads, flights, public transports, portals, class teleports and hearthstones, not every travel toy or item. You move, cast and choose transport yourself." }

function host:ShowRoute()
    if not routes.window then
        local frame = self:CreateWindow({
            name = "BazGPSRouteWindow", title = "BazGPS route",
            width = 620, height = 480, strata = "DIALOG",
        })
        local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 20, -40)
        scroll:SetPoint("BOTTOMRIGHT", -38, 58)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(550, 350)
        scroll:SetScrollChild(content)
        local text = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("TOPLEFT")
        text:SetWidth(550)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
        frame.text = text
        local function Refresh()
            text:SetText(routes:Description())
            content:SetHeight(math.max(350, text:GetStringHeight() + 12))
        end
        local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        button:SetSize(160, 26)
        button:SetPoint("BOTTOMRIGHT", -20, 18)
        button:SetText("Recalculate")
        button:SetScript("OnClick", function() routes:Invalidate(); Refresh() end)
        local elapsed = 0
        frame:SetScript("OnShow", Refresh)
        frame:SetScript("OnUpdate", function(_, delta)
            elapsed = elapsed + delta
            if elapsed >= 1 then elapsed = 0; Refresh() end
        end)
        routes.window = frame
    end
    routes.window:Show()
    routes.window.text:SetText(routes:Description())
end
gps.config.commands.route = { desc = "Show current travel route", handler = function() host:ShowRoute() end }
gps.config.commands.reroute = { desc = "Recalculate the travel route", handler = function() routes:Invalidate() end }
