-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local host = BazGPS
local addon = host:GetModule("GPS")
local trackingIcons = {
    mailbox = "Interface\\Minimap\\Tracking\\Mailbox", repair = "Interface\\Minimap\\Tracking\\Repair",
    bank = "Interface\\Minimap\\Tracking\\Banker", auction = "Interface\\Minimap\\Tracking\\Auctioneer",
    inn = "Interface\\Minimap\\Tracking\\Innkeeper", stable = "Interface\\Minimap\\Tracking\\StableMaster",
    profession = "Interface\\Minimap\\Tracking\\Profession", class = "Interface\\GossipFrame\\TrainerGossipIcon",
    trainer = "Interface\\GossipFrame\\TrainerGossipIcon",
    reagent = "Interface\\GossipFrame\\VendorGossipIcon", battlemaster = "Interface\\GossipFrame\\BattlemasterGossipIcon",
    waypoint = "Interface\\Icons\\INV_Misc_Map_01",
}

-- BazGPS's own 128px drawings, redrawn from the game's art. They win over
-- the game's atlas and minimap icons, which are 16-32px and blur at
-- compass size.
local ART = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\Tracking\\"
local ownIcons = {
    mailbox = ART .. "Mailbox", repair = ART .. "Repair", bank = ART .. "Banker", auction = ART .. "Auctioneer",
    inn = ART .. "Innkeeper", stable = ART .. "StableMaster", profession = ART .. "Profession",
    class = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\Trainers\\Trainer",
    trainer = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\Trainers\\Trainer",
}
-- Class trainers wear their class. Hunter pet and warlock demon trainers
-- are listed as classes too, though the game has no icon for either.
local TRAINERS = "Interface\\AddOns\\BazGPS\\Modules\\GPS\\Assets\\Trainers\\"
local classIcons = { PET = "HUNTER", DEMON = "WARLOCK" }
for _, token in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    classIcons[token] = token
end

-- Party members far enough away that the game can't draw their face wear
-- their class's round icon instead.
local CLASS_CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local CIRCLE_COORDS = {
    WARRIOR = { 0, .25, 0, .25 }, MAGE = { .25, .49609375, 0, .25 }, ROGUE = { .49609375, .7421875, 0, .25 },
    DRUID = { .7421875, .98828125, 0, .25 }, HUNTER = { 0, .25, .25, .5 }, SHAMAN = { .25, .49609375, .25, .5 },
    PRIEST = { .49609375, .7421875, .25, .5 }, WARLOCK = { .7421875, .98828125, .25, .5 }, PALADIN = { 0, .25, .5, .75 },
}
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- A party member's face in the minimap button's round frame (shared with
-- the launcher's button, from BazLib). Made the first time it's needed.
local RING_SIZE = 28
local function Portrait(marker)
    if marker.portrait then return marker.portrait end
    local ring = private.BazLauncher.Ring(marker, RING_SIZE)
    marker.portrait, marker.ring, marker.ringBg = ring.icon, ring.border, ring.bg
    -- The class icon is cut from a sheet of them, which takes texture
    -- coordinates, and a masked texture refuses those. The icons are round
    -- already, so this one goes unmasked in the same spot.
    marker.classIcon = marker:CreateTexture(nil, "ARTWORK")
    marker.classIcon:SetSize(ring.icon:GetSize())
    marker.classIcon:SetPoint("CENTER")
    marker.classIcon:SetTexture(CLASS_CIRCLES)
    return marker.portrait
end

local function HidePortrait(marker)
    if not marker.portrait then return end
    marker.portrait:Hide(); marker.classIcon:Hide(); marker.ring:Hide(); marker.ringBg:Hide()
end

local function Atlas(texture, name, maxSize)
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    if not info then return false end
    texture:SetAtlas(name, false)
    local width, height = info.width or maxSize, info.height or maxSize
    local scale = maxSize / math.max(width, height, 1)
    texture:SetSize(width * scale, height * scale)
    return true
end

function host:CreateCompassMarker(parent)
    local marker = CreateFrame("Button", nil, parent)
    marker:SetSize(24, 24)
    marker:EnableMouse(false)
    marker.icon = marker:CreateTexture(nil, "ARTWORK")
    marker.icon:SetPoint("CENTER")
    marker.badge = marker:CreateTexture(nil, "OVERLAY")
    marker.badge:SetPoint("CENTER")
    host:EnableCompassTooltip(marker)
    return marker
end

function host:UpdateCompassMarker(marker, target, elapsed)
    marker.target = target
    local selected = not target or target.selected ~= false
    local corpse = target and target.corpse == true or false
    local questID = target and addon:ReadableNumber(target.questID)
    local placeKind = target and target.placeKind
    local classToken = placeKind == "class" and target.classToken
    local custom = target and host.PinIconTexture(target.pinIcon)
    local iconKey = custom or classToken or (placeKind and (placeKind .. ":" .. tostring(target.atlas) .. ":" .. tostring(target.textureIndex)
        .. ":" .. tostring(target.partyClass) .. ":" .. tostring(target.leader)
        .. ":" .. tostring(target.unit) .. ":" .. tostring(target.title) .. ":" .. tostring(target.visible)))
    marker.elapsed = (marker.elapsed or 0) + elapsed
    if marker.ready and marker.questID == questID and marker.corpse == corpse and marker.selected == selected and marker.iconKey == iconKey and marker.elapsed < .1 then return end
    marker.elapsed, marker.questID = 0, questID
    local complete = false
    if questID and C_QuestLog and C_QuestLog.IsComplete then
        local ok, result = pcall(C_QuestLog.IsComplete, questID)
        complete = ok and not (issecretvalue and issecretvalue(result)) and result == true
    end
    local kind = corpse and "corpse" or (questID and (complete and "complete" or "quest") or placeKind or "waypoint")
    -- Use the native POI button for quest classifications, campaign frames,
    -- in-progress dots and turn-in question marks, just like the quest tracker.
    if questID and not marker.poi and POIButtonMixin and POIButtonUtil then
        local ok, poi = pcall(CreateFrame, "Button", nil, marker, "POIButtonTemplate")
        if ok then
            marker.poi = poi
            poi:SetPoint("CENTER")
            poi:SetSize(32, 32)
            -- Blizzard draws the circle well inside the button; this size makes
            -- it about 22 of 24px tall, level with BazGPS's own icons.
            poi:SetScale(.97)
            poi:EnableMouse(false)
        end
    end
    if marker.ready and marker.kind == kind and marker.paintedQuest == questID
        and marker.selected == selected
        and marker.iconKey == iconKey
        and marker.usedPOI == (marker.poi ~= nil) then return end
    marker.ready, marker.kind, marker.paintedQuest = true, kind, questID
    marker.selected = selected
    marker.iconKey = iconKey
    marker.corpse = corpse
    marker.usedPOI = marker.poi ~= nil
    marker.badge:Hide()
    marker.badge:ClearAllPoints()
    marker.badge:SetPoint("CENTER")
    marker.icon:Show()
    HidePortrait(marker)
    marker.icon:SetTexCoord(0, 1, 0, 1)
    marker.icon:SetVertexColor(1, 1, 1)
    if marker.poi then marker.poi:Hide() end
    if corpse then
        -- BazGPS's own gravestone, drawn after the one on Blizzard's corpse pin.
        marker.icon:SetTexture(ART .. "Corpse", "CLAMP", "CLAMP", "TRILINEAR")
        -- The stone runs nearly edge to edge and is tall and narrow, so it
        -- reads bigger than the round icons; drawn smaller to sit level.
        marker.icon:SetSize(21, 21)
    elseif questID and marker.poi then
        marker.icon:Hide()
        marker.poi:SetQuestID(questID)
        marker.poi:SetStyle(complete and POIButtonUtil.Style.QuestComplete or POIButtonUtil.Style.QuestInProgress)
        marker.poi:SetSelected(selected)
        marker.poi:UpdateButtonStyle()
        marker.poi:Show()
    elseif questID then
        -- Clients without the POI template can still use Blizzard's atlases.
        marker.icon:SetShown(Atlas(marker.icon, selected and "UI-QuestPoi-QuestNumber-SuperTracked" or "UI-QuestPoi-QuestNumber", 24))
        local glyph = complete and "UI-QuestIcon-TurnIn-Normal" or (selected and "Quest-In-Progress-Icon-Brown" or "Quest-In-Progress-Icon-yellow")
        if Atlas(marker.badge, glyph, complete and 20 or 14) then
            marker.badge:Show()
        else
            marker.icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
            marker.icon:SetSize(24, 24)
            marker.icon:Show()
        end
    elseif custom then
        marker.icon:SetTexture(custom)
        marker.icon:SetSize(24, 24)
    elseif classToken and classIcons[classToken] then
        marker.icon:SetTexture(TRAINERS .. classIcons[classToken], "CLAMP", "CLAMP", "TRILINEAR")
        marker.icon:SetSize(24, 24)
    elseif classToken then
        -- A class this set has no drawing for (another client's classes).
        marker.icon:SetTexture("Interface\\Icons\\ClassIcon_" .. classToken)
        marker.icon:SetSize(24, 24)
    elseif placeKind == "party" then
        -- Their face in the minimap button's frame (their class icon when
        -- they're too far away to draw), in gray tinted with their class
        -- color, so the group reads at a glance; the leader wears a crown.
        marker.icon:Hide()
        local portrait = Portrait(marker)
        local coords = CIRCLE_COORDS[target.partyClass or ""]
        local face = target.unit and target.visible and SetPortraitTexture
        local color = target.partyClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[target.partyClass]
        local r, g, b = 1, 1, 1
        if color then r, g, b = color.r, color.g, color.b end
        if face then
            SetPortraitTexture(portrait, target.unit)
            portrait:SetDesaturated(true)
            portrait:SetVertexColor(r, g, b)
        elseif coords then
            marker.classIcon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            marker.classIcon:SetDesaturated(true)
            marker.classIcon:SetVertexColor(r, g, b)
        else
            portrait:SetTexture(CIRCLE)
            portrait:SetDesaturated(false)
            portrait:SetVertexColor(.15, .15, .17)
        end
        portrait:SetShown(face or not coords)
        marker.classIcon:SetShown(not face and coords ~= nil)
        marker.ring:Show(); marker.ringBg:Show()
        if target.leader then
            marker.badge:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
            marker.badge:SetSize(12, 12)
            marker.badge:ClearAllPoints()
            marker.badge:SetPoint("BOTTOM", marker, "CENTER", 0, RING_SIZE / 2 - 3)
            marker.badge:Show()
        end
    elseif placeKind and ownIcons[placeKind] then
        marker.icon:SetTexture(ownIcons[placeKind], "CLAMP", "CLAMP", "TRILINEAR")
        marker.icon:SetSize(24, 24)
    elseif placeKind then
        local painted = target.atlas and Atlas(marker.icon, target.atlas, 24)
        if not painted and target.textureIndex and C_Minimap and C_Minimap.GetPOITextureCoords then
            local ok, l, r, t, b = pcall(C_Minimap.GetPOITextureCoords, target.textureIndex)
            l, r, t, b = addon:ReadableNumber(l), addon:ReadableNumber(r), addon:ReadableNumber(t), addon:ReadableNumber(b)
            if ok and l and r and t and b then
                marker.icon:SetTexture("Interface\\Minimap\\POIIcons")
                marker.icon:SetTexCoord(l, r, t, b)
                marker.icon:SetSize(24, 24)
                painted = true
            end
        end
        if not painted then
            local texture = trackingIcons[placeKind] or placeKind == "flight" and "Interface\\TaxiFrame\\UI-Taxi-Icon-Green"
                or placeKind == "dungeon" and "Interface\\LFGFrame\\LFGIcon-Dungeon"
                or "Interface\\GossipFrame\\VendorGossipIcon"
            marker.icon:SetTexture(texture)
            marker.icon:SetSize(24, 24)
        end
    elseif not Atlas(marker.icon, "Waypoint-MapPin-Tracked", 24) then
        host.SetArrowTexture(marker.icon, "UP", 20)
    end
end

function host:CreateCompassEndcaps(frame)
    for _, side in ipairs({ "Left", "Right" }) do
        local texture = frame:CreateTexture(nil, "ARTWORK")
        local atlas = "Minimal_SliderBar_Button_" .. side
        local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
        if info then
            texture:SetAtlas(atlas, true)
        else
            host.SetArrowTexture(texture, side, 18)
        end
        local left = side == "Left"
        texture:SetPoint(left and "RIGHT" or "LEFT", frame.rule, left and "LEFT" or "RIGHT", left and -4 or 4, 0)
        frame["endcap" .. side] = texture
    end
end
