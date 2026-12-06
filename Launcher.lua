-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local host = BazGPS
host.launcher = private.BazLauncher:Create({
    name = "BazGPS", icon = "Interface\\Icons\\INV_Misc_Map_01",
    store = function() return BazGPSDB end,
    show = function() host:RegisterMinimapEntry(); host:ShowMinimapButton() end,
    hide = function() host:HideMinimapButton() end,
    click = function() host:ShowOptions() end,
})
table.insert(host.settingsSpec.entries, { key = "launcherMode", label = "Settings launcher",
    section = "minimap", order = 0, type = "select", values = host.launcher.values,
    desc = host.launcher.description,
    get = function() return host.launcher:GetMode() end,
    set = function(_, value) host.launcher:SetMode(value) end,
})
