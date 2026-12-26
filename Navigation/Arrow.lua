-- SPDX-License-Identifier: MIT
local addon = BazGPS:GetModule("GPS")
local ATLAS = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\ForeverPointerMapGold.tga"
-- Shown instead of the arrow when there's nowhere to point: the quest is
-- somewhere in a zone, or on another continent.
local NO_DIRECTION = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\NoDirection.tga"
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
    if texture._gpsLost then
        texture._gpsLost, texture._gpsCell = nil, nil
        texture:SetTexture(ATLAS)
    end
    local cell = math.floor(angle / TAU * COUNT + 0.5) % COUNT
    if texture._gpsCell == cell then return end
    texture._gpsCell = cell
    local column, row = cell % COLS, math.floor(cell / COLS)
    texture:SetTexCoord(column / COLS, (column + 1) / COLS, row / ROWS, (row + 1) / ROWS)
end

-- With nowhere to point, show the magnifying glass rather than an arrow
-- pointing the wrong way.
function addon:ShowNoDirection(texture)
    if texture._gpsLost then return end
    texture._gpsLost, texture._gpsCell = true, nil
    texture:SetTexture(NO_DIRECTION)
    texture:SetTexCoord(0, 1, 0, 1)
end

local function ArrowVisible(frame)
    return frame.arrowVisible ~= false and frame:IsShown()
end

-- ZoneText.xml centers 512-wide strings, including a subzone anchored
-- outside its own frame. Compare the actual lines and pointer separately in
-- common screen units, not their layout boxes or the smaller drag target.
local function Bounds(region, pointer)
    if not region or not region:IsShown() then return end
    local x, y = region:GetCenter()
    local scale = addon:ReadableNumber(region:GetEffectiveScale())
    if not (scale and addon:ReadableNumber(x) and addon:ReadableNumber(y)) then return end
    local width = addon:ReadableNumber(region:GetWidth())
    local height = addon:ReadableNumber(pointer and region:GetHeight() or region:GetStringHeight())
    if not width or not height or height <= 0 then return end
    if not pointer then
        width = math.min(width, addon:ReadableNumber(region:GetStringWidth()) or 0)
    end
    if width > 0 then return x * scale, y * scale, width * scale / 2, height * scale / 2 end
end

local function Intersects(region, x, y, halfW, halfH, pointer)
    local cx, cy, w, h = Bounds(region, pointer)
    return cx and math.abs(cx - x) < w + halfW and math.abs(cy - y) < h + halfH
end

local function CoversLine(f, line)
    if not line or not line:IsVisible() or (addon:ReadableNumber(line:GetAlpha()) or 0) <= 0 then return end
    local x, y, w, h = Bounds(line)
    if not x then return end
    local pointer = f.ability and f.ability:IsShown() and f.ability or f.arrow
    return Intersects(pointer, x, y, w, h, true)
        or Intersects(f.title, x, y, w, h) or Intersects(f.detail, x, y, w, h)
        or Intersects(f.source, x, y, w, h)
end

local function CoversTitle(f, parent, title, pvp)
    return (addon:ReadableNumber(parent:GetEffectiveAlpha()) or 0) > 0
        and (CoversLine(f, title) or CoversLine(f, pvp))
end

-- Fade just the artwork. The navigation frame keeps its own opacity and
-- keeps updating the route. Its separate secure action must not stay live.
local function SetZoneAlpha(f, alpha)
    local old = f.zoneAlpha
    if old == alpha then return end
    f.zoneAlpha = alpha
    f.art:SetAlpha(alpha)
    if f.ability and not InCombatLockdown() then f.ability:SetAlpha(alpha) end
    if (old == 0 or alpha == 0) and f:IsShown() then
        f:UpdateMouse()
        addon:RefreshAbility()
    end
end

local function UpdateZoneFade(f, elapsed)
    if f.zoneCheck then
        f.zoneCheck = f.zoneCheck - elapsed
        if f.zoneCheck <= 0 then
            local zone = ZoneTextFrame and ZoneTextFrame:IsShown()
            local sub = SubZoneTextFrame and SubZoneTextFrame:IsShown()
            local covered = (zone and CoversTitle(f, ZoneTextFrame, ZoneTextString, PVPInfoTextString))
                or (sub and CoversTitle(f, SubZoneTextFrame, SubZoneTextString, PVPArenaTextString))
            -- An already-shown title can restart at zero alpha. Wait one
            -- sample before reversing, unless both announcements are gone.
            f.zoneCheck = (zone or sub) and .05 or nil
            f.zoneBlocked = covered or (f.zoneCheck and f.zonePrevious)
            f.zonePrevious = covered
        end
    end
    if f.zoneBlocked then
        SetZoneAlpha(f, math.max(0, f.zoneAlpha - elapsed / .14))
    elseif f.zoneAlpha < 1 then
        SetZoneAlpha(f, math.min(1, f.zoneAlpha + elapsed / .20))
    end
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
        local visible = ArrowVisible(f)
        local shift = visible and IsShiftKeyDown() and (f.zoneAlpha > 0 or f._gpsDragging == true)
        if not shift then StopDragging(f) end
        f:EnableMouse(shift)
        clear:SetShown(visible and not shift and f.zoneAlpha > 0)
    end
    frame.UpdateMouse = UpdateMouse
    frame:SetScript("OnDragStop", function(f) StopDragging(f); UpdateMouse(f) end)
    frame:RegisterEvent("ZONE_CHANGED")
    frame:RegisterEvent("ZONE_CHANGED_INDOORS")
    frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    frame:RegisterEvent("MODIFIER_STATE_CHANGED")
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent", function(f, event)
        if event == "PLAYER_REGEN_DISABLED" then
            f.arrow:Show() -- the secure driver hides the ability
        elseif event == "PLAYER_REGEN_ENABLED" then
            if not f.ability then addon:CreateAbilityButton(f) end
            addon:RefreshAbility()
        elseif event == "MODIFIER_STATE_CHANGED" then
            UpdateMouse(f)
        else
            f.zoneCheck = 0 -- sample after Blizzard has handled the event
        end
    end)
    frame:SetScript("OnShow", function(f)
        f.zoneCheck = 0 -- the arrow may appear halfway through a title
        UpdateMouse(f)
    end)
    frame:SetScript("OnHide", function(f)
        f.zoneCheck, f.zoneBlocked, f.zonePrevious = nil, nil, nil
        SetZoneAlpha(f, 1)
        UpdateMouse(f)
        addon:RefreshAbility()
    end)
    frame.zoneAlpha = 1
    frame.art = CreateFrame("Frame", nil, frame)
    frame.art:SetAllPoints(frame)
    frame.arrow = frame.art:CreateTexture(nil, "ARTWORK")
    frame.arrow:SetTexture(ATLAS)
    self:PaintDirection(frame.arrow, 0)
    frame.arrow:SetPoint("CENTER")
    frame.textAnchor = frame:CreateTexture(nil, "ARTWORK")
    frame.textAnchor:SetSize(1, 1)
    frame.title = BazGPS.Skin.Theme.FontString(frame.art, "OVERLAY", "GameFontNormal")
    frame.title:SetWidth(280)
    frame.title:SetJustifyH("CENTER")
    frame.detail = BazGPS.Skin.Theme.FontString(frame.art, "OVERLAY", "GameFontHighlightSmall")
    frame.detail:SetWidth(280)
    frame.detail:SetJustifyH("CENTER")
    frame.source = BazGPS.Skin.Theme.FontString(frame.art, "OVERLAY", "GameFontHighlightSmall")
    frame.source:SetWidth(280)
    frame.source:SetJustifyH("CENTER")
    self:CreateAbilityButton(frame)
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
    if f.ability then f.ability.placed = nil end -- PlaceAbility resizes it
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
    if self.frame.zoneCheck or self.frame.zoneAlpha < 1 then UpdateZoneFade(self.frame, elapsed) end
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
    if target and self.frame.ability and self.frame.ability:IsShown() then
        self:PlaceAbility() -- follow a drag between navigation updates
    elseif target then
        local angle = self:ReadableNumber(target.angle)
        local bearing = self:ReadableNumber(target.bearing)
        local facing = self:ReadableNumber(GetPlayerFacing())
        if bearing and facing then angle = bearing - facing end
        -- No direction at all: the glass. A direction the game is hiding
        -- for the moment (a secret value) keeps the last heading.
        if target.angle == nil and target.bearing == nil then
            self:ShowNoDirection(self.frame.arrow)
        else
            self:PaintDirection(self.frame.arrow, angle)
        end
    end
end

---------------------------------------------------------------------------
-- A route step that says "use your hearthstone" (or a teleport) turns the
-- arrow into a button that uses it. It's a secure button, so it can only
-- change out of combat; a change that comes in combat waits until after.
---------------------------------------------------------------------------
local HEARTHSTONE = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\Hearthstone.tga"
local FALLBACK_ICON = 134414   -- the game's hearthstone icon

local function AbilityKey(source)
    if type(source) ~= "table" then return nil end
    return tostring(source.itemID) .. ":" .. tostring(source.spellID) .. ":" .. tostring(source.toy)
end

-- The hearthstone is drawn as a stone of its own; anything else shows its
-- icon in an action-button frame.
local function IsHearthstone(source) return source.method == "hearthstone" and source.itemID == 6948 end

local function AbilityIcon(source)
    if source.itemID then
        local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(source.itemID)
        if icon then return icon end
    end
    if source.spellID then
        local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(source.spellID)
        if info and info.iconID then return info.iconID end
    end
    return FALLBACK_ICON
end

local function Cooldown(source)
    if source.itemID then
        local GetCooldown = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        if GetCooldown then return GetCooldown(source.itemID) end
    elseif source.spellID and C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(source.spellID)
        if info then return info.startTime, info.duration end
    end
end

-- The button is its own frame on UIParent, not a child of the arrow: a
-- secure child would lock the arrow itself in combat. Out of combat it
-- sits over the arrow and follows it; in combat (when nothing here can
-- be used anyway) it steps aside and the arrow shows again.
function addon:CreateAbilityButton(frame)
    if InCombatLockdown() or not RegisterStateDriver then return end
    local button = CreateFrame("Button", "BazGPSAbilityButton", UIParent,
        "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    frame.ability = button
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(frame:GetFrameLevel() + 10)
    button:RegisterForClicks("LeftButtonUp", "LeftButtonDown", "RightButtonUp", "RightButtonDown")
    -- Right-click clears the waypoint, as it does on the arrow. The secure
    -- template calls button.clearWaypoint for a type it doesn't know.
    button:SetAttribute("type2", "clearWaypoint")
    button.clearWaypoint = function()
        if not addon.previewing and addon.displayTarget then addon:ClearNavigation() end
    end
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.border = button:CreateTexture(nil, "OVERLAY")
    button.border:SetAtlas("UI-HUD-ActionBar-IconFrame")
    button.border:SetPoint("TOPLEFT", -1, 1)
    button.border:SetPoint("BOTTOMRIGHT", 1, -1)
    -- Hover brightens the icon (the stone has no square frame to light up).
    button.glow = button:CreateTexture(nil, "HIGHLIGHT")
    button.glow:SetAllPoints(button.icon)
    button.glow:SetBlendMode("ADD")
    button.glow:SetAlpha(.35)
    button:SetScript("OnMouseDown", function(b) b.icon:SetVertexColor(.75, .75, .75) end)
    button:SetScript("OnMouseUp", function(b) b.icon:SetVertexColor(1, 1, 1) end)
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(button.icon)
    button:SetScript("OnEnter", function(b)
        local source = b.source
        if not source then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        if source.itemID then GameTooltip:SetItemByID(source.itemID)
        elseif source.spellID then GameTooltip:SetSpellByID(source.spellID) end
        GameTooltip:AddLine("Click to use it for this step of the route.", .2, 1, .2, true)
        GameTooltip:AddLine("Right-click to clear the waypoint.", .2, 1, .2, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Hide securely on combat entry. Do not auto-show on exit: the route
    -- or visibility preference may have changed while the button was locked.
    button:SetAttribute("_onstate-combat", [[if newstate == "hide" then self:Hide() end]])
    RegisterStateDriver(button, "combat", "[combat] hide; idle")
    button:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    button:RegisterEvent("BAG_UPDATE_COOLDOWN")
    button:SetScript("OnEvent", function(b)
        if b:IsShown() and b.source then addon:UpdateAbilityCooldown() end
    end)
    button:Hide()
end

function addon:UpdateAbilityCooldown()
    local button = self.frame and self.frame.ability
    if not button or not button.source then return end
    local start, duration = Cooldown(button.source)
    start, duration = self:ReadableNumber(start), self:ReadableNumber(duration)
    local cooling = start and duration and duration > 1.5
    if cooling then
        button.cooldown:SetCooldown(start, duration)
    else
        button.cooldown:Clear()
    end
    button.icon:SetDesaturated(cooling and button.stone or false)
end

-- Puts the button over the arrow, at the arrow's size. Out of combat only.
function addon:PlaceAbility()
    local frame = self.frame
    local button = frame and frame.ability
    if not button or not button.source or InCombatLockdown() then return end
    local x, y = frame:GetCenter()
    if not x then return end
    local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local size = self:ArrowSize() * (button.stone and .75 or .5) * ratio
    x, y = x * ratio, y * ratio
    if button.placed ~= x .. ":" .. y .. ":" .. size then
        button.placed = x .. ":" .. y .. ":" .. size
        button:ClearAllPoints()
        button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        button:SetSize(size, size)
    end
    if not button:IsShown() then
        button:SetAlpha(frame.zoneAlpha) -- also reconcile on leaving combat
        button:Show()
    end
end

function addon:RefreshAbility()
    local frame = self.frame
    local button = frame and frame.ability
    if not button or InCombatLockdown() then return end
    -- Recompute from current navigation on regen, never replay a stale step.
    local source
    if ArrowVisible(frame) and frame.zoneAlpha > 0 and not self.previewing and self.displayTarget then
        source = self.displayTarget.ability
    end
    local key = AbilityKey(source)
    if key == button.key then
        if source and not button:IsShown() then
            frame.arrow:Hide()
            self:PlaceAbility()
            self:UpdateAbilityCooldown()
        end
        return
    end
    button:Hide()
    button:SetAttribute("type", nil)
    button:SetAttribute("item", nil)
    button:SetAttribute("toy", nil)
    button:SetAttribute("spell", nil)
    button.key, button.source, button.placed = key, source, nil
    if not source then
        frame.arrow:Show()
        return
    end
    if source.toy and source.itemID then
        button:SetAttribute("type", "toy")
        button:SetAttribute("toy", source.itemID)
    elseif source.itemID then
        button:SetAttribute("type", "item")
        button:SetAttribute("item", "item:" .. source.itemID)
    else
        button:SetAttribute("type", "spell")
        button:SetAttribute("spell", source.spellID)
    end
    local stone = IsHearthstone(source)
    local texture = stone and HEARTHSTONE or AbilityIcon(source)
    button.icon:SetTexture(texture)
    button.glow:SetTexture(texture)
    local inset = stone and 0 or .07
    button.icon:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
    button.glow:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
    button.border:SetShown(not stone)
    -- A dark swipe would show as a square over the stone; it grays out instead.
    button.cooldown:SetDrawSwipe(not stone)
    button.stone = stone
    frame.arrow:Hide()
    self:PlaceAbility()
    self:UpdateAbilityCooldown()
end
