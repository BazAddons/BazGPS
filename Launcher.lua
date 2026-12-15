-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazGPS: where its settings open from (BazLib's launcher): a minimap
-- button, the addon compartment menu, or off.
---------------------------------------------------------------------------
local _, private = ...
local host = BazGPS
host.launcher = private.BazLauncher:Create({
    name = "BazGPS", icon = "Interface\\Icons\\INV_Misc_Map_01",
    version = function() return C_AddOns.GetAddOnMetadata("BazGPS", "Version") end,
    store = function() return BazGPSDB end,
    settings = function() host:ShowOptions() end,
    defaultAngle = 200,
})
host.launcher:AddToSettings(host.settingsSpec)
