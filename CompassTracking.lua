-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local host = BazGPS
local gps = host:GetModule("GPS")

local function Refresh()
    host.compassQuestDirty, host.compassPlaceDirty = true, true
    host:HideCompassPreview()
    if host.compassPicker then host.compassPicker:Hide() end
    host:UpdateCompass(0)
end

-- The menu and Settings use the same entries, including the original saved
-- switches for players upgrading with their own selection.
local function Option(key, label, order, default, description, values, parent)
    gps.config.defaults[key] = default
    local entry = { key = key, label = label, section = "compass", order = order,
        type = values and "select" or "toggle", values = values, desc = description,
        get = function() return gps:GetSetting(key) end,
        set = function(_, value)
            gps:SetSetting(key, value)
            Refresh()
        end }
    if parent then entry.disabled = function() return not parent.get() end end
    table.insert(host.settingsSpec.entries, entry)
    return entry
end

local quests = Option("compassShowQuests", "Show other quests", 20, true,
    "Show quests from your log that have a known map location.")
local questFilter = Option("compassQuestFilter", "Quest filter", 21, "all",
    "Choose which quests appear alongside your tracked destination.",
    { all = "All quests", watched = "Watched quests", complete = "Ready for turn-in" }, quests)
local flights = Option("compassFlights", "Flight masters", 22, false,
    "Show nearby flight masters available to your faction.")
local flightFilter = Option("compassFlightFilter", "Flight path filter", 23, "all",
    "Show all flight masters or just the flight paths your character can still learn.",
    { all = "All flight masters", unlearned = "Unlearned only" }, flights)
local services = {
    { "profession", "Profession trainers", "Profession trainer" },
    { "class", "Class trainers", "Class trainer" },
    { "mailbox", "Mailboxes", "Mailbox" },
    { "repair", "Repair vendors", "Repair vendor" },
    { "bank", "Banks", "Bank" },
    { "auction", "Auction houses", "Auction house" },
    { "inn", "Inns", "Inn" },
    { "stable", "Stable masters", "Stable master" },
    { "reagent", "Reagent vendors", "Reagent vendor" },
    { "battlemaster", "Battlemasters", "Battlemaster" },
    { "trainer", "Other trainers", "Trainer" },
    { "vendor", "Other marked vendors", "Vendor" },
}
local serviceOptions = {}
private.CompassServiceTypes = {}
for index, service in ipairs(services) do
    local key = "compassService_" .. service[1]
    local entry = Option(key, service[2], 27 + index, false, "Show nearby " .. service[2]:lower() .. " on the compass.")
    private.CompassServiceTypes[service[1]] = { key = key, label = service[3] }
    serviceOptions[#serviceOptions + 1] = entry
    if service[1] == "profession" then
        serviceOptions[#serviceOptions + 1] = Option("compassMyProfessionsOnly", "Only my professions",
            entry.order + .1, true, "Show trainers for professions this character has learned, including secondary professions.", nil, entry)
    elseif service[1] == "class" then
        serviceOptions[#serviceOptions + 1] = Option("compassMyClassOnly", "Only my class",
            entry.order + .1, true, "Show trainers for this character's class.", nil, entry)
    end
end
local guards = Option("compassServices", "Guard directions", 40, false, "Remember and show locations you ask city guards about.")
local dungeons = Option("compassDungeons", "Dungeon entrances", 25, false, "Show nearby dungeon and raid entrances.")
local pins = Option("compassSavedPins", "Saved waypoints", 26, false, "Show your other saved waypoints within the tracking range.")
local graveyards = Option("compassGraveyards", "Graveyards while dead", 26.5, true,
    "While you are dead, show the graveyards and spirit healers near you, alongside your corpse.")
local party = Option("compassParty", "Party and raid members", 26.6, true,
    "Show where your group is, in their class colors, with the leader crowned. The game only shares their positions outdoors, not in dungeons.")
local offscreen = Option("compassOffscreenMarkers", "Show off-screen markers", 18, false,
    "Group destinations outside the compass view at its left and right ends.")

-- The old Town services checkbox included these map POIs under one switch.
function host:UpgradeCompassTracking(db)
    if db.compassServices ~= true then return end
    for _, kind in ipairs({ "profession", "class", "trainer", "repair", "mailbox", "bank", "auction", "inn", "stable", "reagent", "vendor" }) do
        local key = private.CompassServiceTypes[kind].key
        if db[key] == nil then db[key] = true end
    end
end

function host:GetCompassRange()
    return math.max(100, math.min(10000, gps:ReadableNumber(gps:GetSetting("compassPlaceRange")) or 2000))
end
gps.config.defaults.compassPlaceRange = 2000
local function SetRange(_, value)
    gps:SetSetting("compassPlaceRange", value)
    host.compassPlaceVectors = .2
    Refresh()
end
table.insert(host.settingsSpec.entries, { key = "compassPlaceRange", label = "Tracking range (yards)", section = "compass", order = 19,
    type = "slider", min = 100, max = 10000, step = 100,
    desc = "Maximum distance for nearby quests, services and saved waypoints. Your current destination stays visible.",
    get = function() return host:GetCompassRange() end, set = SetRange })

local function Checkbox(menu, entry)
    menu:CreateCheckbox(entry.label, entry.get, function() entry.set(nil, not entry.get()) end)
end

local function FilterMenu(root, title, switch, filter, modes)
    local menu = root:CreateButton(title)
    menu:CreateRadio("Off", function() return not switch.get() end, function() switch.set(nil, false) end)
    for _, mode in ipairs(modes) do
        menu:CreateRadio(filter.values[mode], function() return switch.get() and filter.get() == mode end,
            function()
                gps:SetSetting(switch.key, true)
                filter.set(nil, mode)
            end)
    end
end

function host:CreateCompassTrackingButton(frame)
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(22, 22)
    button:SetPoint("TOPLEFT", frame, "LEFT", 0, -13)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:SetSize(18, 18)
    local atlas = "ui-hud-minimap-tracking-button"
    if not (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)) then atlas = "ui-hud-minimap-tracking-up" end
    icon:SetAtlas(atlas)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local function ResetFade()
        button:SetAlpha(0)
        button:EnableMouse(false)
    end
    button:SetScript("OnHide", ResetFade)
    ResetFade()
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText("Compass tracking")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    button:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        host:HideCompassPreview()
        if host.compassPicker then host.compassPicker:Hide() end
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle("Compass tracking")
            FilterMenu(root, "Quests", quests, questFilter, { "all", "watched", "complete" })
            FilterMenu(root, "Flight paths", flights, flightFilter, { "all", "unlearned" })
            local town = root:CreateButton("Town services")
            for _, entry in ipairs(serviceOptions) do Checkbox(town, entry) end
            Checkbox(town, guards)
            Checkbox(root, dungeons)
            Checkbox(root, pins)
            Checkbox(root, graveyards)
            Checkbox(root, party)
            root:CreateDivider()
            Checkbox(root, offscreen)
            local range = root:CreateButton(("Tracking range (%d yd)"):format(host:GetCompassRange()))
            for _, yards in ipairs({ 100, 500, 1000, 2000, 5000, 10000 }) do
                range:CreateRadio(yards .. " yd", function() return host:GetCompassRange() == yards end,
                    function() SetRange(nil, yards) end)
            end
        end)
    end)
    frame.trackingButton = button
end

function host:UpdateCompassTrackingButton(frame, elapsed)
    local button = frame.trackingButton
    local hovered = frame:IsMouseOver() or button:IsMouseOver()
    if button:IsMouseEnabled() ~= hovered then button:EnableMouse(hovered) end
    local alpha = button:GetAlpha()
    if hovered and alpha < 1 then
        button:SetAlpha(math.min(1, alpha + elapsed / .15))
    elseif not hovered and alpha > 0 then
        button:SetAlpha(math.max(0, alpha - elapsed / .20))
    end
end
