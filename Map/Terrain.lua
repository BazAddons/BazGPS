-- SPDX-License-Identifier: GPL-2.0-or-later
-- OpenMap's native minimap tile addressing, adapted to Blizzard's canvas.
-- Copyright (c) 2026 OpenMap contributors. See LICENSE-OpenMap.txt.
local M = BazGPS.WorldMap
local MAX_TILES = 128
local TERRAIN_LEVEL = "PIN_FRAME_LEVEL_BAZGPS_TERRAIN"
local REVEAL_LEVEL = "PIN_FRAME_LEVEL_BAZGPS_REVEAL"

local function SyncFrameLevel(frame, levels, key)
    if not frame then return end
    local level = levels:GetValidFrameLevel(key)
    if frame:GetFrameLevel() ~= level then frame:SetFrameLevel(level) end
end

local function ReapplyPinFrameLevel(pin)
    if pin.ApplyFrameLevel then pin:ApplyFrameLevel() end
end

function M:RefreshArtworkFrameLevels(reapplyPins)
    if not self.map or not self.map:IsShown() or InCombatLockdown() then return end
    local levels = self.map:GetPinFrameLevelsManager()
    if not levels then return end
    -- Inserting a definition renumbers existing layers. Our plain frames do
    -- not participate in Blizzard's pin refresh, and layout can move them too.
    -- Resolve the current levels, even when the artwork itself is cached.
    if reapplyPins and self.map.ExecuteOnAllPins then
        self.map:ExecuteOnAllPins(ReapplyPinFrameLevel)
    end
    SyncFrameLevel(self.exploration, levels, REVEAL_LEVEL)
    SyncFrameLevel(self.terrain, levels, TERRAIN_LEVEL)
end

function M:HideTerrain()
    if self.terrain then self.terrain:Hide() end
    for _, texture in ipairs(self.texturePool or {}) do texture:Hide() end
    self.visibleTiles = 0
end

function M:CreateTerrain()
    if self.terrain then return true end
    if InCombatLockdown() then return false end
    local levels = self.map:GetPinFrameLevelsManager()
    if not levels then return false end
    -- Insert one artwork layer below the game's quest/player/pin layers.
    if not levels:InsertFrameLevelAbove(TERRAIN_LEVEL, "PIN_FRAME_LEVEL_MAP_EXPLORATION", 1) then return false end
    self.terrain = CreateFrame("Frame", nil, self.sc.Child)
    self.terrain:SetAllPoints(self.sc.Child)
    self.terrain:EnableMouse(false)
    self.texturePool = {}
    self:RefreshArtworkFrameLevels(true)
    return true
end

function M:DrawTile(key, fileID, u0, v0, u1, v1, region, alpha, elapsed)
    local l, r = math.max(region.l, u0, 0), math.min(region.r, u1, 1)
    local t, b = math.max(region.t, v0, 0), math.min(region.b, v1, 1)
    if r <= l or b <= t then return false end
    local texture = self.tileTextures[key]
    if not texture then
        if InCombatLockdown() then return false end
        texture = table.remove(self.freeTextures)
        if not texture then
            if #self.texturePool >= MAX_TILES then return false end
            texture = self.terrain:CreateTexture(nil, "ARTWORK")
            self.texturePool[#self.texturePool + 1] = texture
        end
        self.tileTextures[key] = texture
        texture.fade, texture.fileID = 0, nil
    end
    texture.seen = self.tilePass
    if texture.fileID ~= fileID then
        texture:SetTexture(fileID, nil, nil, "LINEAR")
        texture.fileID, texture.fade = fileID, 0
    end
    -- A file loading asynchronously leaves the painted map underneath it.
    local loaded = not texture.IsObjectLoaded or texture:IsObjectLoaded()
    texture.fade = loaded and math.min(1, (texture.fade or 0) + elapsed * 8) or 0
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", self.sc.Child, "TOPLEFT", l * self.geometry.width, -t * self.geometry.height)
    texture:SetSize((r - l) * self.geometry.width, (b - t) * self.geometry.height)
    texture:SetTexCoord((l - u0) / (u1 - u0), (r - u0) / (u1 - u0), (t - v0) / (v1 - v0), (b - v0) / (v1 - v0))
    texture:SetAlpha(alpha * texture.fade)
    texture:Show()
    return true
end

function M:RenderTerrain(elapsed)
    if not self.active or not self.geometry or not self.map:IsShown() then return self:HideTerrain() end
    if not self:CreateTerrain() then return end
    local sc, geometry = self.sc, self.geometry
    local scale = M.Number(sc:GetCanvasScale())
    local cx, cy = M.Number(sc:GetCurrentScrollX()), M.Number(sc:GetCurrentScrollY())
    if not scale or scale <= 0 or not cx or not cy then return self:HideTerrain() end
    local hu, hv = sc:GetWidth() / (2 * geometry.width * scale), sc:GetHeight() / (2 * geometry.height * scale)
    -- The fitted overview is always parchment. Allow the full terrain blend
    -- by 2x zoom, once tiles are also large enough to show useful detail.
    local zoomAlpha = M.Smooth(scale / self.minimum, 1, 2)
    local used = 0
    self.tileTextures, self.freeTextures = self.tileTextures or {}, self.freeTextures or {}
    self.tilePass = (self.tilePass or 0) + 1
    for regionIndex, region in ipairs(geometry.regions) do
        local l, r = math.max(cx - hu, region.l, 0), math.min(cx + hu, region.r, 1)
        local t, b = math.max(cy - hv, region.t, 0), math.min(cy + hv, region.b, 1)
        local tilePixels = M.TILE / -region.dw * (region.r - region.l) * geometry.width * scale
        local alpha = math.min(zoomAlpha, M.Smooth(tilePixels, 200, 400))
        if r > l and b > t and alpha > .001 then
            local north, west = M.ToWorld(region, l, t)
            local south, east = M.ToWorld(region, r, b)
            local col0, col1 = math.max(0, math.floor(32 - west / M.TILE)), math.min(63, math.floor(32 - east / M.TILE))
            local row0, row1 = math.max(0, math.floor(32 - north / M.TILE)), math.min(63, math.floor(32 - south / M.TILE))
            if (col1 - col0 + 1) * (row1 - row0 + 1) <= MAX_TILES then
                local list = self.tiles[region.instance]
                for col = col0, col1 do
                    for row = row0, row1 do
                        local fileID = list[col * 64 + row]
                        if fileID and used < MAX_TILES then
                            local u0, v0 = M.FromWorld(region, (32 - row) * M.TILE, (32 - col) * M.TILE)
                            local u1, v1 = M.FromWorld(region, (31 - row) * M.TILE, (31 - col) * M.TILE)
                            local key = geometry.mapID .. ":" .. regionIndex .. ":" .. col .. ":" .. row
                            if self:DrawTile(key, fileID, u0, v0, u1, v1, region, alpha, elapsed) then used = used + 1 end
                        end
                    end
                end
            end
        end
    end
    for key, texture in pairs(self.tileTextures) do
        if texture.seen ~= self.tilePass then
            texture:Hide()
            self.tileTextures[key] = nil
            self.freeTextures[#self.freeTextures + 1] = texture
        end
    end
    self.visibleTiles = used
    self.terrain:SetShown(used > 0)
end
