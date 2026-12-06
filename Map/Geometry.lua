-- SPDX-License-Identifier: GPL-2.0-or-later
-- Terrain addressing follows OpenMap (MIT): see LICENSE-OpenMap.txt.
local _, private = ...
local host = BazGPS
local addon = host:GetModule("GPS")
local M = { tiles = private.MapTiles and private.MapTiles.MapMinimap or {},
    reveal = private.MapTiles and private.MapTiles.MapReveal or {}, TILE = 1600 / 3 }
host.WorldMap = M
private.MapTiles = nil

function M.Number(value) return addon:ReadableNumber(value) end
function M.HasZoomLevels(levels)
    local first = type(levels) == "table" and levels[1]
    local scale = type(first) == "table" and M.Number(first.scale)
    return scale and scale > 0
end
function M.Clamp(value, lo, hi) return math.max(lo, math.min(hi, value)) end
function M.Smooth(value, lo, hi)
    local t = M.Clamp((value - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)
end

local function World(mapID, u, v)
    local ok, instance, point = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(u, v))
    instance = M.Number(instance)
    if not ok or not instance or not point or (issecretvalue and issecretvalue(point)) then return end
    local read, north, west = pcall(point.GetXY, point)
    north, west = M.Number(north), M.Number(west)
    if read and north and west then return instance, north, west end
end

local function Region(mapID, left, right, top, bottom)
    local instance, north, west = World(mapID, 0, 0)
    if not instance or not M.tiles[instance] then return end
    local i2, n2, w2 = World(mapID, 1, 0)
    local i3, n3, w3 = World(mapID, 0, 1)
    if instance ~= i2 or instance ~= i3 then return end
    -- These tile indexes describe outdoor, north-up terrain. A rotated or
    -- zero-sized interior map keeps Blizzard's own artwork.
    if math.abs(n2 - north) > 1 or math.abs(w3 - west) > 1 or w2 >= west or n3 >= north then return end
    return { instance = instance, north = north, west = west, dn = n3 - north, dw = w2 - west,
        l = left or 0, r = right or 1, t = top or 0, b = bottom or 1 }
end

function M.ToWorld(region, u, v)
    return region.north + (v - region.t) / (region.b - region.t) * region.dn,
        region.west + (u - region.l) / (region.r - region.l) * region.dw
end
function M.FromWorld(region, north, west)
    return region.l + (west - region.west) / region.dw * (region.r - region.l),
        region.t + (north - region.north) / region.dn * (region.b - region.t)
end

function M:Geometry(mapID)
    if not (C_Map and C_Map.GetMapInfo and C_Map.GetMapArtLayers and C_Map.GetWorldPosFromMapPos) then return end
    local info, layers = C_Map.GetMapInfo(mapID), C_Map.GetMapArtLayers(mapID)
    local layer = layers and layers[1]
    if not info or not layer then return end
    local width, height = M.Number(layer.layerWidth), M.Number(layer.layerHeight)
    if not width or not height or width <= 0 or height <= 0 then return end
    local types = Enum and Enum.UIMapType
    if not types then return end
    -- The terrain above these underground cities is not their street map.
    local underground = { [1455] = true, [1458] = true, [87] = true, [90] = true }
    if underground[mapID] then return end
    local regions = {}
    if info.mapType == types.World then
        local children = C_Map.GetMapChildrenInfo(mapID, types.Continent, true) or {}
        for _, child in ipairs(children) do
            local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, child.mapID, mapID)
            if ok and M.Number(l) and M.Number(r) and M.Number(t) and M.Number(b) and r > l and b > t then
                local region = Region(child.mapID, l, r, t, b)
                if region then regions[#regions + 1] = region end
            end
        end
    elseif info.mapType == types.Zone or info.mapType == types.Continent then
        local region = Region(mapID)
        if region then regions[1] = region end
    end
    if #regions == 0 then return end
    return { mapID = mapID, width = width, height = height, regions = regions }
end
