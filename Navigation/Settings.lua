-- SPDX-License-Identifier: GPL-2.0-or-later
local addon = BazGPS:GetModule("GPS")
local function Get(key) return function() return addon:GetSetting(key) end end
local function Set(key)
    return function(_, value) addon:SetSetting(key, value); addon:ApplySettings() end
end

BazGPS:RegisterSettingsSpec("GPS", {
    sections = {
        appearance = { label = "BazGPS", order = 1 },
        integrations = { label = "Navigation addons", order = 2 },
    },
    entries = {
        { key = "size", label = "Arrow size", type = "slider", section = "appearance", order = 1,
          min = 48, max = 192, step = 4, get = Get("size"), set = Set("size") },
        { key = "preview", label = "Show or hide preview", type = "execute", section = "appearance", order = 2,
          func = function() addon:TogglePreview() end },
        { key = "tomtom", label = "Use BazGPS for TomTom's arrow", type = "toggle", section = "integrations", order = 1,
          get = Get("tomtom"), set = Set("tomtom") },
        { key = "zygor", label = "Use BazGPS for Zygor's arrow", type = "toggle", section = "integrations", order = 2,
          get = Get("zygor"), set = Set("zygor") },
        { key = "help", type = "note", section = "integrations", order = 3,
          text = "Use /way [zone or #mapID] x y [name], /wayb, /cway or /ttpaste. Supertracked quests and saved waypoints share one active destination. Hold Shift to drag the arrow. Right-click the arrow or use /gps clear to stop guidance and keep your saved pins." },
    },
})

