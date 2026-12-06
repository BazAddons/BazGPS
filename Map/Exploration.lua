-- SPDX-License-Identifier: GPL-2.0-or-later
-- Reveal indexes from OpenMap (MIT); see LICENSE-OpenMap.txt.
-- Draw only missing artwork beneath Blizzard's exploration pins. Never change
-- exploration APIs, achievements, or the native provider's texture pool.
local host = BazGPS
local addon = host:GetModule("GPS")
local M = host.WorldMap
local LEVEL = "PIN_FRAME_LEVEL_BAZGPS_REVEAL"
local MAX_TEXTURES = 512

function M:HideExploration()
    if self.exploration then self.exploration:Hide() end
    self.explorationStamp, self.explorationWaiting = nil, nil
end

function M:UpdateExplorationLoads()
    if not self.explorationWaiting then return end
    local waiting = false
    for _, texture in ipairs(self.explorationTextures or {}) do
        if texture:IsShown() then
            local loaded = not texture.IsObjectLoaded or texture:IsObjectLoaded()
            texture:SetAlpha(loaded and 1 or 0)
            waiting = waiting or not loaded
        end
    end
    self.explorationWaiting = waiting
end

local function PaddedSize(pixels)
    local size = 16
    while size < pixels do size = size * 2 end
    return size
end

function M:RefreshExploration(force)
    local map, sc = self.map, self.sc
    if not map or not sc or not map:IsShown() or addon:GetSetting("removeFogOfWar") ~= true
        or self:ConflictingOwner() then return self:HideExploration() end
    -- GetCurrentLayerIndex iterates Blizzard's zoomLevels. First-show/layout
    -- callbacks can run before CreateZoomLevels has assigned that table.
    -- Its completion hook retries Configure, including this reveal, even
    -- when smooth terrain is disabled. Hide stale art until then.
    if not M.HasZoomLevels(sc.zoomLevels) then return self:HideExploration() end
    local mapID = map:GetMapID()
    if InCombatLockdown() then
        self.pending = true
        if self.explorationMap ~= mapID then self:HideExploration() end
        return
    end
    self:RefreshArtworkFrameLevels()
    if not C_Map.GetMapArtID or not C_MapExplorationInfo or not C_MapExplorationInfo.GetExploredMapTextures then
        return self:HideExploration()
    end
    local ok, art = pcall(C_Map.GetMapArtID, mapID)
    art = ok and M.Number(art)
    local reveal = art and self.reveal[art]
    local index = sc.GetCurrentLayerIndex and sc:GetCurrentLayerIndex() or 1
    local layerOK, layers = pcall(C_Map.GetMapArtLayers, mapID)
    local layer = layerOK and layers and layers[1]
    -- The indexes describe the first artwork layer, never a dungeon floor or
    -- a different detail layer selected by Blizzard's native zoom.
    if not reveal or index ~= 1 or not layer then return self:HideExploration() end
    local width, height = M.Number(layer.layerWidth), M.Number(layer.layerHeight)
    local tw, th = M.Number(layer.tileWidth), M.Number(layer.tileHeight)
    local cw, ch = M.Number(sc.Child:GetWidth()), M.Number(sc.Child:GetHeight())
    if not width or not height or not tw or not th or not cw or not ch
        or math.min(width, height, tw, th, cw, ch) <= 0 then return self:HideExploration() end
    local stamp = table.concat({ mapID, art, cw, ch, tw, th }, ":")
    if not force and self.explorationStamp == stamp then return end
    local read, explored = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapID)
    if not read then return self:HideExploration() end
    local seen = {}
    for _, info in ipairs(explored or {}) do
        local w, h, x, y = M.Number(info.textureWidth), M.Number(info.textureHeight), M.Number(info.offsetX), M.Number(info.offsetY)
        if w and h and x and y then seen[table.concat({ w, h, x, y }, ":")] = true end
    end
    local levels = map:GetPinFrameLevelsManager()
    if not levels or not levels.InsertFrameLevelBelow then return self:HideExploration() end
    if not self.exploration then
        if not levels:InsertFrameLevelBelow(LEVEL, "PIN_FRAME_LEVEL_MAP_EXPLORATION", 1) then return end
        self.exploration = CreateFrame("Frame", nil, sc.Child)
        self.exploration:SetAllPoints(sc.Child)
        self.exploration:EnableMouse(false)
        self.explorationTextures = {}
        self:RefreshArtworkFrameLevels(true)
    end
    self.exploration:SetAlpha(map.GetGlobalAlpha and map:GetGlobalAlpha() or 1)
    local used, sx, sy = 0, cw / width, ch / height
    -- Stable piece order keeps transparent parchment edges deterministic.
    local keys = {}
    for key in pairs(reveal) do if not seen[key] then keys[#keys + 1] = key end end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local w, h, x, y = key:match("^(%d+):(%d+):(%-?%d+):(%-?%d+)$")
        w, h, x, y = tonumber(w), tonumber(h), tonumber(x), tonumber(y)
        if w and h and w > 0 and h > 0 then
            local files = {}
            for id in reveal[key]:gmatch("%d+") do files[#files + 1] = tonumber(id) end
            local cols, rows = math.ceil(w / tw), math.ceil(h / th)
            for row = 0, rows - 1 do
                for col = 0, cols - 1 do
                    local file = files[row * cols + col + 1]
                    if file and file > 0 and used < MAX_TEXTURES then
                        used = used + 1
                        local texture = self.explorationTextures[used]
                        if not texture then
                            texture = self.exploration:CreateTexture(nil, "ARTWORK")
                            self.explorationTextures[used] = texture
                            if map.AddMaskableTexture then map:AddMaskableTexture(texture) end
                        end
                        local pw, ph = math.min(tw, w - col * tw), math.min(th, h - row * th)
                        texture:SetTexture(file, nil, nil, "TRILINEAR")
                        texture:ClearAllPoints()
                        texture:SetPoint("TOPLEFT", sc.Child, "TOPLEFT", (x + col * tw) * sx, -(y + row * th) * sy)
                        texture:SetSize(pw * sx, ph * sy)
                        texture:SetTexCoord(0, pw / PaddedSize(pw), 0, ph / PaddedSize(ph))
                        texture:Show()
                    end
                end
            end
        end
    end
    for i = used + 1, #self.explorationTextures do self.explorationTextures[i]:Hide() end
    self.explorationStamp, self.explorationMap = stamp, mapID
    self.explorationWaiting = true
    self:UpdateExplorationLoads()
    self.exploration:SetShown(used > 0)
end
