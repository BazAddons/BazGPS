-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local version, _, _, interface = GetBuildInfo()
-- Forever reports MAINLINE too. Do not enable on Retail or other Classic clients.
if not ((type(interface) == "number" and interface >= 16000 and interface < 17000)
    or (type(version) == "string" and version:match("^1%.60%."))) then return end
private.BazGPSRoutes = {}
BazGPS.Routes = { engine = private.BazGPSRoutes }
