-- SPDX-License-Identifier: MIT
-- A thin heading line, deliberately without a panel or ribbon background.
local host = BazGPS
local addon = host:GetModule("GPS")
local PI, TAU = math.pi, math.pi * 2
local labels = { "N", "NW", "W", "SW", "S", "SE", "E", "NE" }

-- WoW facing increases toward west. Screen positions increase toward east.
function host:CompassOffset(bearing, facing)
    return (facing - bearing + PI) % TAU - PI
end

-- Advance between position samples along the short arc, even across north.
-- Facing is applied afterward so turning the camera updates the line immediately.
function host:CompassBearing(motion, sample, elapsed, interval)
    if motion.value == nil or elapsed == 0 or elapsed >= interval then
        motion.value, motion.remaining = sample, 0
    elseif sample ~= motion.sample then
        motion.remaining = interval
    end
    motion.sample = sample
    if motion.remaining > 0 then
        local step = math.min(elapsed, motion.remaining)
        motion.value = motion.value + self:CompassOffset(motion.value, sample) * step / motion.remaining
        motion.remaining = motion.remaining - step
        if motion.remaining == 0 then motion.value = sample end
    end
    return motion.value
end

local function Solid(parent, r, g, b, alpha)
    local texture = parent:CreateTexture(nil, "OVERLAY")
    texture:SetColorTexture(r, g, b, alpha or 1)
    return texture
end

function host:ApplyArrowVisibility()
    if not addon.frame then return end
    local shown = addon:GetSetting("showArrow") ~= false
    if addon.frame.arrowVisible ~= shown then
        addon.frame.arrowVisible = shown
        addon.frame:SetAlpha(shown and 1 or 0)
        addon.frame:UpdateMouse()
    end
    -- Also called after RefreshNavigation: a new step or preview can
    -- change the action without changing the player's visibility setting.
    addon:RefreshAbility()
end

local function CenterAt(frame, topOffset, save)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "TOP", 0, topOffset / frame:GetScale())
    if save then
        addon:SetSetting("compassPosition", { point = "CENTER", relativePoint = "TOP", x = 0, y = topOffset })
    end
end

function host:CenterCompass(frame)
    local _, y = frame:GetCenter()
    if y then CenterAt(frame, y * frame:GetScale() - UIParent:GetHeight(), true) end
end

function host:UpdateCompassDrag(frame)
    if not (frame.dragging and frame.verticalDrag) then return end
    local _, cursorY = GetCursorPosition()
    local offset = frame.dragTop + (cursorY - frame.dragCursorY) / UIParent:GetEffectiveScale()
    -- Keep the whole draggable frame on screen, independent of its scale.
    local half = frame:GetHeight() * frame:GetScale() / 2
    offset = math.max(-UIParent:GetHeight() + half, math.min(-half, offset))
    CenterAt(frame, offset, false)
end

function host:CreateCompass()
    if self.compassFrame then return self.compassFrame end
    local frame = CreateFrame("Frame", "BazGPSCompassLine", UIParent)
    self.compassFrame = frame
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetHitRectInsets(-20, -20, -16, -16)
    frame:RegisterForDrag("LeftButton")
    frame:EnableMouse(false)
    frame.rule = Solid(frame, .72, .65, .47, .75)
    frame.rule:SetHeight(1)
    frame.rule:SetPoint("LEFT", frame, "CENTER")
    host:CreateCompassEndcaps(frame)
    host:CreateCompassTrackingButton(frame)
    frame.center = Solid(frame, 1, .88, .55)
    frame.center:SetSize(1, 12)
    frame.center:SetPoint("CENTER", frame, "CENTER", 0, 0)
    frame.ticks = {}
    for i = 0, 23 do
        local major = i % 3 == 0
        local tick = Solid(frame, .86, .8, .64, major and .95 or .5)
        tick:SetSize(1, major and 7 or 3)
        tick.bearing = i * TAU / 24
        if major then
            tick.label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            tick.label:SetText(labels[i / 3 + 1])
        end
        frame.ticks[#frame.ticks + 1] = tick
    end
    frame.marker = host:CreateCompassMarker(frame)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.title:SetJustifyH("CENTER")
    frame.title:SetPoint("TOP", frame, "CENTER", 0, -17)

    local function StopDragging(f)
        if not f.dragging then return end
        host:UpdateCompassDrag(f)
        f.dragging = nil
        if not f.verticalDrag then f:StopMovingOrSizing() end
        f.verticalDrag = nil
        local point, _, relativePoint, x, y = f:GetPoint()
        -- Store offsets in UIParent units so they survive scale changes.
        local scale = f:GetScale()
        addon:SetSetting("compassPosition", { point = point, relativePoint = relativePoint,
            x = (x or 0) * scale, y = (y or 0) * scale })
        f:UpdateMouse()
    end
    local function UpdateMouse(f)
        local unlocked = f:IsShown() and host.CanMoveWindow(addon:GetSetting("compassLocked"))
        if not f:IsShown() and host.compassPicker then host.compassPicker:Hide() end
        if not f:IsShown() then host:HideCompassPreview() end
        if not unlocked then StopDragging(f) end
        f:SetMovable(unlocked)
        f:EnableMouse(unlocked)
    end
    frame:RegisterEvent("MODIFIER_STATE_CHANGED")
    frame:SetScript("OnEvent", function(f)
        if not f.dragging then UpdateMouse(f) end
    end)
    frame.StopDragging = StopDragging
    frame.UpdateMouse = UpdateMouse
    frame:SetScript("OnDragStart", function(f)
        if not f:IsShown() or not host.CanMoveWindow(addon:GetSetting("compassLocked")) then return end
        f.dragging = true
        if addon:GetSetting("compassCentered") then
            host:CenterCompass(f)
            local _, y = f:GetCenter()
            if not y then f.dragging = nil; return end
            f.verticalDrag = true
            f.dragTop = y * f:GetScale() - UIParent:GetHeight()
            local _, cursorY = GetCursorPosition()
            f.dragCursorY = cursorY
        else
            f:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", StopDragging)
    frame:SetScript("OnShow", UpdateMouse)
    frame:SetScript("OnHide", function(f)
        f.primaryMotion, f.targetMotions = nil, nil
        UpdateMouse(f)
    end)
    frame:SetScript("OnUpdate", function(_, elapsed) host:UpdateCompass(elapsed) end)
    return frame
end

local function CompassCaption(target, delta)
    if not target then return "" end
    local parts = {}
    if addon:GetSetting("compassTextTitle") and target.title ~= "" then parts[#parts + 1] = target.title end
    local distance = addon:ReadableNumber(target.distance)
    if distance and addon:GetSetting("compassTextDistance") then
        parts[#parts + 1] = string.format("%d yd", math.floor(distance + .5))
    end
    if addon:GetSetting("compassTextBehind") and delta and math.abs(delta) > PI / 2 then
        parts[#parts + 1] = "behind"
    end
    if target.route and addon:GetSetting("compassTextStep") then parts[#parts + 1] = target.routeStep end
    if addon:GetSetting("compassTextStatus") and target.status and target.status ~= "" then
        parts[#parts + 1] = target.status
    end
    if target.route and addon:GetSetting("compassTextETA") then parts[#parts + 1] = target.routeETA end
    return table.concat(parts, "  ·  ")
end

local function LayoutTicks(frame, facing, width)
    if frame.tickFacing == facing and frame.tickWidth == width then return end
    frame.tickFacing, frame.tickWidth = facing, width
    for _, tick in ipairs(frame.ticks) do
        local delta = host:CompassOffset(tick.bearing, facing)
        local visible = math.abs(delta) <= PI / 2 + .000001
        tick:SetShown(visible)
        if tick.label then tick.label:SetShown(visible) end
        if visible then
            local x = delta * width / PI
            tick:ClearAllPoints()
            tick:SetPoint("BOTTOM", frame, "CENTER", x, 0)
            if tick.label then
                tick.label:ClearAllPoints()
                tick.label:SetPoint("BOTTOM", frame, "CENTER", x, 17)
            end
        end
    end
end

function host:UpdateCompass(elapsed)
    local frame = self.compassFrame
    if not frame or not frame:IsShown() then return end
    self:UpdateCompassDrag(frame)
    self:UpdateCompassTrackingButton(frame, elapsed)
    self.compassElapsed = (self.compassElapsed or 0) + elapsed
    if self.compassElapsed >= .1 then
        self.compassElapsed = 0
        -- The arrow keeps its normal update loop while visually disabled.
        -- Also poll for a new destination if its frame currently has none.
        if addon.frame and not addon.frame:IsShown() then addon:RefreshNavigation() end
    end
    local facing = addon:ReadableNumber(GetPlayerFacing())
    if not facing then self:HideCompassPreview(); return end
    local width = frame:GetWidth()
    LayoutTicks(frame, facing, width)
    local corpse = self:GetCompassCorpse(elapsed)
    local target = (corpse and self:GuidingToCorpse() and corpse) or addon.displayTarget
    local point = target and not target.corpse and (addon:GetActiveWaypoint() or addon.questTarget) or nil
    self:UpdateCompassMarker(frame.marker, target, elapsed)
    local bearing = target and addon:ReadableNumber(target.bearing)
    local angle = target and addon:ReadableNumber(target.angle)
    local delta
    if bearing or angle then
        local motion = frame.primaryMotion
        local id = target.questID or (point and point.id)
        if not motion or motion.id ~= id or motion.title ~= target.title or motion.step ~= target.routeStep
            or motion.absolute ~= (bearing ~= nil) or motion.source ~= target.source or motion.corpse ~= target.corpse then
            motion = { id = id, title = target.title, step = target.routeStep, absolute = bearing ~= nil,
                source = target.source, corpse = target.corpse }
            frame.primaryMotion = motion
        end
        local direction = self:CompassBearing(motion, bearing or angle, elapsed, target.corpse and .2 or .05)
        delta = self:CompassOffset(direction, bearing and facing or 0)
    else
        frame.primaryMotion = nil
    end
    self:LayoutCompassQuests(frame, facing, elapsed, target, delta, point)
    frame.title:SetText(CompassCaption(target, delta))
    self:UpdateCompassPreview(elapsed)
end

function host:ApplyCompassSettings()
    self:ApplyArrowVisibility()
    if addon:GetSetting("compass") ~= true then
        if self.compassFrame then self.compassFrame:Hide() end
        return
    end
    local frame = self:CreateCompass()
    frame:StopDragging()
    local scale = math.max(.5, math.min(2, addon:ReadableNumber(addon:GetSetting("compassScale")) or 1))
    if frame._compassScale and frame._compassScale ~= scale then
        -- Keep the visual center fixed, as BazUI:SetScaleFromCenter does,
        -- and persist the new anchor for the next login.
        local x, y = frame:GetCenter()
        if x and y then
            addon:SetSetting("compassPosition", { point = "CENTER", relativePoint = "BOTTOMLEFT",
                x = x * frame:GetScale(), y = y * frame:GetScale() })
        end
    end
    frame:SetScale(scale)
    frame._compassScale = scale
    local width = math.max(200, math.min(1000, tonumber(addon:GetSetting("compassWidth")) or 420))
    local thickness = math.max(1, math.min(4, addon:ReadableNumber(addon:GetSetting("compassThickness")) or 2))
    frame:SetSize(width, 58)
    frame.rule:ClearAllPoints()
    frame.rule:SetPoint("CENTER", frame, "CENTER")
    frame.rule:SetSize(width, thickness)
    frame.center:SetWidth(thickness)
    for _, tick in ipairs(frame.ticks) do tick:SetWidth(thickness) end
    frame.title:SetWidth(width)
    frame:ClearAllPoints()
    local pos = addon:GetSetting("compassPosition")
    if type(pos) == "table" then
        frame:SetPoint(pos.point or "TOP", UIParent, pos.relativePoint or pos.point or "TOP",
            (pos.x or 0) / scale, (pos.y or -95) / scale)
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -95 / scale)
    end
    frame:Show()
    if addon:GetSetting("compassCentered") then self:CenterCompass(frame) end
    frame:UpdateMouse()
    self:UpdateCompass(0)
end

function host:InitializeCompass()
    hooksecurefunc(addon, "ApplySettings", function() host:ApplyCompassSettings() end)
    hooksecurefunc(addon, "RefreshNavigation", function() host:ApplyArrowVisibility() end)
    self:ApplyCompassSettings()
end

addon.config.defaults.compass = false
addon.config.defaults.compassWidth = 420
addon.config.defaults.compassScale = 1
addon.config.defaults.compassLocked = true
addon.config.defaults.compassCentered = false
addon.config.defaults.compassThickness = 2
addon.config.defaults.showArrow = true
host.settingsSpec.sections.compass = { label = "Compass line", order = 2 }
host.settingsSpec.sections.pins.order = 3
host.settingsSpec.sections.integrations.order = 4
local function Toggle(key)
    addon:SetSetting(key, not addon:GetSetting(key))
    host:ApplyCompassSettings()
end
addon.config.commands.compass = { desc = "Toggle the compass line", handler = function() Toggle("compass") end }
addon.config.commands.arrow = { desc = "Toggle the navigation arrow", handler = function() Toggle("showArrow") end }
local function Setting(key, label, section, order, kind, extra)
    local entry = extra or {}
    entry.key, entry.label, entry.section, entry.order, entry.type = key, label, section, order, kind
    entry.get = function() return addon:GetSetting(key) end
    entry.set = function(_, value) addon:SetSetting(key, value); host:ApplyCompassSettings() end
    table.insert(host.settingsSpec.entries, entry)
end
Setting("showArrow", "Show navigation arrow", "appearance", 0, "toggle")
Setting("compass", "Show compass line", "compass", 1, "toggle")
Setting("compassLocked", "Lock compass", "compass", 2, "toggle", {
    desc = "Shift-drag to move while locked. Otherwise the locked line is click-through.",
})
Setting("compassCentered", "Keep horizontally centered", "compass", 3, "toggle", {
    desc = "Stay centered across the screen. When unlocked, drag up or down to set the height.",
})
Setting("compassScale", "Scale", "compass", 4, "slider", {
    min = .5, max = 2, step = .05, format = "percent",
    desc = "Resize the line, headings and destination text together.",
})
Setting("compassWidth", "Line width", "compass", 5, "slider", { min = 200, max = 1000, step = 20 })
Setting("compassThickness", "Line thickness", "compass", 6, "slider", { min = 1, max = 4, step = 1,
    desc = "Thickness of the line and heading ticks before compass scaling." })
table.insert(host.settingsSpec.entries, { key = "resetCompass", label = "Reset compass position", section = "compass", order = 8,
    type = "execute", func = function()
        if host.compassFrame then host.compassFrame:StopDragging() end
        addon:SetSetting("compassPosition", nil)
        host:ApplyCompassSettings()
    end })
