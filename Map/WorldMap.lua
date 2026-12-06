-- SPDX-License-Identifier: GPL-2.0-or-later
-- Cursor-anchored logarithmic zoom adapted from OpenMap/Map/WorldMap.lua (MIT).
-- Copyright (c) 2026 OpenMap contributors. See LICENSE-OpenMap.txt.
local host = BazGPS
local addon = host:GetModule("GPS")
local M = host.WorldMap
local STEP, RATE = 1.25, 14

local function HasZoomLevels(levels)
    local first = type(levels) == "table" and levels[1]
    local scale = type(first) == "table" and M.Number(first.scale)
    return scale and scale > 0
end

function M:ConflictingOwner()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("OpenMap")
end
function M:Wanted() return addon:GetSetting("terrainMap") == true and not self:ConflictingOwner() end

function M:Restore()
    self.active, self.anim, self.geometry = false, nil, nil
    self:HideTerrain()
    if not self.sc then return end
    if InCombatLockdown() then self.pending = true; return end
    if self.wheelMode ~= nil then
        if self.sc.mouseWheelZoomMode == MAP_CANVAS_MOUSE_WHEEL_ZOOM_BEHAVIOR_NONE then
            self.sc:SetMouseWheelZoomMode(self.wheelMode)
        end
        self.wheelMode = nil
    end
    -- Before the map's first opening both tables are nil. That is not
    -- ownership, and Blizzard's ResetZoom requires zoomLevels[1].
    if self.levels and self.sc.zoomLevels == self.levels and HasZoomLevels(self.nativeLevels) then
        self.sc.zoomLevels, self.sc.baseScale = self.nativeLevels, self.nativeBase
        self.sc:ResetZoom()
    end
    self.levels, self.nativeLevels, self.nativeBase = nil, nil, nil
end

function M:Configure()
    if not self.sc then return end
    self:RefreshExploration()
    if InCombatLockdown() then
        self.pending = true
        if self.geometry and self.geometry.mapID ~= self.map:GetMapID() then
            self.active, self.anim, self.geometry = false, nil, nil
            self:HideTerrain()
        end
        return
    end
    self.pending = nil
    if not self:Wanted() then return self:Restore() end
    -- WorldMapFrame can exist at login before its native zoom setup. Wait
    -- for CreateZoomLevels (already hooked) before taking a restore snapshot.
    local sc = self.sc
    if not HasZoomLevels(sc.zoomLevels) or not M.Number(sc.baseScale) or sc.baseScale <= 0 then
        self.active, self.anim, self.geometry = false, nil, nil
        self:HideTerrain()
        return
    end
    local ok, geometry = pcall(self.Geometry, self, self.map:GetMapID())
    if not ok or not geometry then return self:Restore() end
    local base = math.min(sc:GetWidth() / geometry.width, sc:GetHeight() / geometry.height)
    if not M.Number(base) or base <= 0 then return self:Restore() end
    if sc.zoomLevels ~= self.levels then self.nativeLevels, self.nativeBase = sc.zoomLevels, sc.baseScale end
    self.wheelMode = self.wheelMode or sc.mouseWheelZoomMode
    self.geometry, self.active = geometry, true
    self.minimum, self.maximum = base, base * 64
    local levels, scale = {}, base
    while scale < self.maximum do
        levels[#levels + 1] = { scale = scale, layerIndex = 1 }
        scale = scale * STEP
    end
    levels[#levels + 1] = { scale = self.maximum, layerIndex = 1 }
    self.levels, sc.zoomLevels, sc.baseScale = levels, levels, base
    sc:SetMouseWheelZoomMode(MAP_CANVAS_MOUSE_WHEEL_ZOOM_BEHAVIOR_NONE)
    self:RenderTerrain(0)
end

function M:SetView(scale, x, y)
    if InCombatLockdown() or not self.active then return end
    if not M.Number(scale) or not M.Number(x) or not M.Number(y) or scale <= 0 then return end
    local sc = self.sc
    sc.currentScale, sc.targetScale, sc.zoomTarget = scale, scale, scale
    sc.Child:SetScale(scale)
    sc:CalculateScrollExtents()
    x = M.Clamp(x, sc.scrollXExtentsMin, sc.scrollXExtentsMax)
    y = M.Clamp(y, sc.scrollYExtentsMin, sc.scrollYExtentsMax)
    sc.currentScrollX, sc.targetScrollX, sc.currentScrollY, sc.targetScrollY = x, x, y, y
    sc:SetNormalizedHorizontalScroll(x)
    sc:SetNormalizedVerticalScroll(y)
    self.map:OnCanvasScaleChanged()
    self.map:OnCanvasPanChanged()
    sc:MarkAreaTriggersDirty()
    sc:MarkViewRectDirty()
end

function M:CursorOffset()
    local x, y = GetCursorPosition()
    x, y = M.Number(x), M.Number(y)
    local sc = self.sc
    local scale = M.Number(sc:GetEffectiveScale())
    local left, top = M.Number(sc:GetLeft()), M.Number(sc:GetTop())
    if not x or not y or not scale or scale <= 0 or not left or not top then return end
    return x / scale - left - sc:GetWidth() / 2, top - sc:GetHeight() / 2 - y / scale
end

function M:Wheel(delta)
    if not self.active or not self:Wanted() or InCombatLockdown() or delta == 0 then return end
    local sc, geometry = self.sc, self.geometry
    local scale = M.Number(sc:GetCanvasScale())
    local x, y = M.Number(sc:GetCurrentScrollX()), M.Number(sc:GetCurrentScrollY())
    local dx, dy = self:CursorOffset()
    if not scale or scale <= 0 or not x or not y or not dx then return end
    local target = (self.anim and self.anim.target or scale) * STEP ^ delta
    self.anim = { target = M.Clamp(target, self.minimum, self.maximum), mapID = geometry.mapID,
        u = x + dx / (geometry.width * scale), v = y + dy / (geometry.height * scale), dx = dx, dy = dy }
end

function M:Update(elapsed)
    self:UpdateExplorationLoads()
    if not self.active or not self.map:IsShown() then return end
    if self.map:GetMapID() ~= self.geometry.mapID then self.anim = nil; self:Configure(); return end
    if InCombatLockdown() then self.anim = nil; return end
    local a, sc = self.anim, self.sc
    if a then
        local old = sc:GetCanvasScale()
        local scale = math.exp(math.log(old) + (math.log(a.target) - math.log(old)) * (1 - math.exp(-elapsed * RATE)))
        local done = math.abs(math.log(a.target / scale)) < .003
        if done then scale = a.target end
        self:SetView(scale, a.u - a.dx / (self.geometry.width * scale), a.v - a.dy / (self.geometry.height * scale))
        if done then self.anim = nil end
    end
    self:RenderTerrain(elapsed)
end

function M:Attach()
    if self.map or not WorldMapFrame then return end
    local map, sc = WorldMapFrame, WorldMapFrame.ScrollContainer
    if not sc or not sc.CreateZoomLevels or not sc.GetCanvasScale or not sc.Child or not map.GetPinFrameLevelsManager then return end
    self.map, self.sc = map, sc
    hooksecurefunc(sc, "CreateZoomLevels", function() self:Configure() end)
    hooksecurefunc(map, "OnMapChanged", function() self.anim = nil; self:Configure() end)
    if map.OnCanvasSizeChanged then hooksecurefunc(map, "OnCanvasSizeChanged", function() self:RefreshExploration() end) end
    hooksecurefunc(map, "OnCanvasScaleChanged", function() self:RefreshExploration() end)
    if map.SetGlobalAlpha then hooksecurefunc(map, "SetGlobalAlpha", function(_, alpha)
        if self.exploration then self.exploration:SetAlpha(alpha) end
    end) end
    sc:HookScript("OnMouseWheel", function(_, delta) self:Wheel(delta) end)
    -- Native dragging keeps all normal click and waypoint handlers. A grab
    -- interrupts wheel easing rather than letting two pan animations compete.
    sc:HookScript("OnMouseDown", function() self.anim = nil end)
    sc:HookScript("OnSizeChanged", function() self.anim = nil; self:Configure() end)
    sc:HookScript("OnUpdate", function(_, elapsed) self:Update(elapsed) end)
    map:HookScript("OnShow", function() self:Configure() end)
    map:HookScript("OnHide", function() self.anim = nil; self:HideTerrain(); self:HideExploration() end)
    self:Configure()
end

function host:InitializeWorldMap()
    local events = CreateFrame("Frame")
    M.events = events
    for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "MAP_EXPLORATION_UPDATED" }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event)
        M:Attach()
        if M.sc then
            if event == "MAP_EXPLORATION_UPDATED" then M.explorationStamp = nil; M:RefreshExploration(true)
            else M:Configure() end
        end
    end)
    M:Attach()
end

addon.config.defaults.terrainMap = true
addon.config.defaults.removeFogOfWar = false
host.settingsSpec.sections.worldmap = { label = "World map", order = 7 }
table.insert(host.settingsSpec.entries, { key = "terrainMap", label = "Smooth terrain map", section = "worldmap", order = 1,
    type = "toggle",
    desc = "Smooth cursor-centered zoom in Blizzard's world-map window. Close zoom blends into stitched terrain tiles. Off restores the normal map. Disable OpenMap before using this feature; map changes wait until combat ends.",
    get = function() return addon:GetSetting("terrainMap") end,
    set = function(_, value)
        if value and M:ConflictingOwner() then
            host:Print("Disable OpenMap in the addon list and reload before enabling Smooth terrain map.")
            return
        end
        addon:SetSetting("terrainMap", value)
        M:Attach(); M:Configure()
    end })
table.insert(host.settingsSpec.entries, { key = "removeFogOfWar", label = "Remove fog of war", section = "worldmap", order = 2,
    type = "toggle",
    desc = "Reveal unexplored areas on supported world-map artwork. Does not grant exploration progress. Works with normal or smooth zoom; close-up terrain always shows the full landscape.",
    get = function() return addon:GetSetting("removeFogOfWar") end,
    set = function(_, value)
        addon:SetSetting("removeFogOfWar", value)
        M:Attach(); M:RefreshExploration(true)
    end })
