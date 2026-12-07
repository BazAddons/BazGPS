-- SPDX-License-Identifier: GPL-2.0-or-later
local addon = BazGPS:GetModule("GPS")
local ATLAS = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\ForeverPointerMapGold.tga"
local COUNT, COLS, ROWS = 108, 9, 12
local TAU = math.pi * 2

-- Check accessibility before any comparison, arithmetic or formatting.
-- Protected values cannot be converted back into ordinary Lua numbers.
function addon:ReadableNumber(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return value
end

function addon:ArrowSize()
    return math.max(48, math.min(192, tonumber(self:GetSetting("size")) or 96))
end

function addon:PaintDirection(texture, angle)
    angle = self:ReadableNumber(angle)
    if not angle then return end
    local cell = math.floor(angle / TAU * COUNT + 0.5) % COUNT
    if texture._gpsCell == cell then return end
    texture._gpsCell = cell
    local column, row = cell % COLS, math.floor(cell / COLS)
    texture:SetTexCoord(column / COLS, (column + 1) / COLS, row / ROWS, (row + 1) / ROWS)
end

function addon:CreateNavigationFrame()
    if self.frame then return self.frame end
    local frame = CreateFrame("Frame", "BazGPSGPSArrow", UIParent)
    self.frame = frame
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    local pos = self:GetSetting("position")
    frame:SetPoint(pos and pos.point or "TOP", UIParent, pos and pos.point or "TOP",
        pos and pos.x or 0, pos and pos.y or -160)
    frame:SetMovable(true)
    frame:EnableMouse(false)
    local clear = CreateFrame("Button", nil, frame)
    frame.clearButton = clear
    clear:SetPoint("CENTER")
    clear:RegisterForClicks("RightButtonUp")
    if clear.SetPassThroughButtons then
        local function PassOtherClicks()
            clear:SetPassThroughButtons("LeftButton", "MiddleButton", "Button4", "Button5")
        end
        if InCombatLockdown() then
            clear:RegisterEvent("PLAYER_REGEN_ENABLED")
            clear:SetScript("OnEvent", function(f)
                f:UnregisterEvent("PLAYER_REGEN_ENABLED")
                PassOtherClicks()
            end)
        else
            PassOtherClicks()
        end
    end
    clear:SetScript("OnClick", function(_, button)
        if button == "RightButton" and not addon.previewing and addon.displayTarget then addon:ClearNavigation() end
    end)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(f)
        if not IsShiftKeyDown() then return end
        f._gpsDragging = true
        f:StartMoving()
    end)
    local function StopDragging(f)
        if not f._gpsDragging then return end
        f._gpsDragging = nil
        f:StopMovingOrSizing()
        local point, _, _, x, y = f:GetPoint()
        addon:SetSetting("position", { point = point, x = x, y = y })
    end
    local function UpdateMouse(f)
        local visible = addon:GetSetting("showArrow") ~= false and f:IsShown()
        local shift = visible and IsShiftKeyDown()
        if not shift then StopDragging(f) end
        f:EnableMouse(shift)
        clear:SetShown(visible and not shift)
    end
    frame.UpdateMouse = UpdateMouse
    frame:SetScript("OnDragStop", StopDragging)
    frame:RegisterEvent("MODIFIER_STATE_CHANGED")
    frame:SetScript("OnEvent", UpdateMouse)
    frame:SetScript("OnShow", UpdateMouse)
    frame:SetScript("OnHide", function(f)
        StopDragging(f)
        f:EnableMouse(false)
    end)
    frame.arrow = frame:CreateTexture(nil, "ARTWORK")
    frame.arrow:SetTexture(ATLAS)
    self:PaintDirection(frame.arrow, 0)
    frame.arrow:SetPoint("CENTER")
    frame.textAnchor = frame:CreateTexture(nil, "ARTWORK")
    frame.textAnchor:SetSize(1, 1)
    frame.title = BazGPS.Skin.Theme.FontString(frame, "OVERLAY", "GameFontNormal")
    frame.title:SetWidth(280)
    frame.title:SetJustifyH("CENTER")
    frame.detail = BazGPS.Skin.Theme.FontString(frame, "OVERLAY", "GameFontHighlightSmall")
    frame.detail:SetWidth(280)
    frame.detail:SetJustifyH("CENTER")
    frame.source = BazGPS.Skin.Theme.FontString(frame, "OVERLAY", "GameFontHighlightSmall")
    frame.source:SetWidth(280)
    frame.source:SetJustifyH("CENTER")
    frame:SetScript("OnUpdate", function(_, elapsed) addon:UpdateArrow(elapsed) end)
    self:ResizeArrow()
    frame:Hide()
    return frame
end

function addon:ResizeArrow()
    local f = self.frame
    if not f then return end
    local size = self:ArrowSize()
    f:SetSize(size, size * .78)
    f.arrow:SetSize(size, size)
    f.clearButton:SetSize(size * .65, size * .55)
    f.textAnchor:ClearAllPoints()
    f.textAnchor:SetPoint("BOTTOM", f, "CENTER", 0, -size * .27 - 10)
end

local function CaptionLine(region, text, previous, anchor)
    text = text or ""
    if (region:GetText() or "") ~= text then region:SetText(text) end
    if text == "" then
        if region:IsShown() then region:Hide() end
        return previous
    end
    if region.captionAnchor ~= previous then
        region:ClearAllPoints()
        region:SetPoint("TOP", previous, "BOTTOM", 0, previous == anchor and 0 or -3)
        region.captionAnchor = previous
    end
    if not region:IsShown() then region:Show() end
    return region
end

local previewWaypoint = { title = "GPS preview", distance = 140 }
local previewRoute = { title = "Walk to the Deeprun Tram", distance = 140, route = true,
    routeStep = "Step 1/3", routeETA = "~4m 20s", routeTitle = "Ironforge" }

function addon:RefreshArrowText()
    local f, target = self.frame, self.displayTarget
    if self.previewing then target = BazGPS.Routes and previewRoute or previewWaypoint end
    if not f or not target then return end

    local title = self:GetSetting("arrowTextTitle") and (target.title or "Waypoint")
    local distance = self:ReadableNumber(target.distance)
    local status = target.status
    if not target.route and not status and distance and distance <= 10 then status = "Arrived" end
    local showStatus = self:GetSetting("arrowTextStatus")
    local parts = {}
    if distance and self:GetSetting("arrowTextDistance") and not (showStatus and status == "Arrived") then
        parts[#parts + 1] = string.format(target.route and "%d yd" or "%d yards", math.floor(distance + .5))
    end
    if self:GetSetting("arrowTextStep") then parts[#parts + 1] = target.routeStep end
    if showStatus and status and status ~= "" then parts[#parts + 1] = status end
    if self:GetSetting("arrowTextETA") then
        local eta = target.routeETA
        if not target.route and distance and not status then
            local speed = self.previewing and 7 or self:ReadableNumber(GetUnitSpeed("player"))
            if speed and speed > .5 then
                local seconds = math.floor(distance / speed)
                eta = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
            end
        end
        parts[#parts + 1] = eta
    end
    local footer
    if target.routeTitle and self:GetSetting("arrowTextDestination") then
        local name = target.routeTitle
        if not title or (title ~= name and title:sub(-#name - 1) ~= " " .. name) then footer = name end
    elseif target.source == "zygor" and self:GetSetting("arrowTextGuide") then
        footer = "|cffb8a58aZygor|r"
    end
    local last = CaptionLine(f.title, title, f.textAnchor, f.textAnchor)
    last = CaptionLine(f.detail, table.concat(parts, "  ·  "), last, f.textAnchor)
    CaptionLine(f.source, footer, last, f.textAnchor)
end

function addon:TogglePreview()
    self.previewing = not self.previewing
    self:RefreshNavigation()
end

function addon:UpdateArrow(elapsed)
    self.updateElapsed = (self.updateElapsed or 0) + elapsed
    if self.previewing then
        self.previewAngle = (self.previewAngle or 0) + elapsed * .8
        self:PaintDirection(self.frame.arrow, self.previewAngle)
        return
    end
    if self.updateElapsed >= .05 then
        self.updateElapsed = 0
        self:RefreshNavigation()
    end
    local target = self.displayTarget
    if target then
        local angle = self:ReadableNumber(target.angle)
        local bearing = self:ReadableNumber(target.bearing)
        local facing = self:ReadableNumber(GetPlayerFacing())
        if bearing and facing then angle = bearing - facing end
        self:PaintDirection(self.frame.arrow, angle)
    end
end
