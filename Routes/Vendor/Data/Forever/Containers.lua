-- Adapted from Mapzeroth, Copyright (c) 2026 tr0tsky. MIT; see LICENSE.
-- BazGPS: private namespace and saved-variable isolation; see UPSTREAM.json.
-- Containers.lua (Forever)
--
-- Per-container flag overrides. The container TREE itself is derived from the
-- dotted `container` paths on the nodes (see World.lua); this file only holds
-- what a container overrides. A flag not set on a container is inherited from
-- the nearest ancestor that sets it, and the root ("") sets the defaults.
--
--   fly    - flying mounts allowed. Forever has no flying at all.
--   indoor - mounts / outdoor-only speed forms unusable inside.
--   phaseGroup / phaseSide - phased zones (none exist in Forever).

local addonName, private = ...
local addon = private.BazGPSRoutes
if not addon then return end
if addon.RULESET ~= "forever" then return end   -- one addon for both games: this data is Forever's (Constants.lua)

addon.Containers = addon.Containers or {}

addon.Containers[""] = { fly = false, indoor = false }

-- The Wizard's Sanctum is an interior off Stormwind's map: no mounted speed inside.
addon.Containers["easternkingdoms.elwynn_forest.stormwind_wizards_sanctum"] = { indoor = true }
-- Blackrock Mountain's instance approaches are indoors too.
addon.Containers["easternkingdoms.blackrock_mountain"] = { indoor = true }
