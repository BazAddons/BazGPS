-- SPDX-License-Identifier: GPL-2.0-or-later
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
    local iconKey = custom or classToken or (placeKind and (placeKind .. ":" .. tostring(target.atlas) .. ":" .. tostring(target.textureIndex)))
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
            poi:SetScale(.75)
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
    marker.icon:Show()
    marker.icon:SetTexCoord(0, 1, 0, 1)
    if marker.poi then marker.poi:Hide() end
    if corpse then
        -- Exact gravestone cell used by Blizzard's CorpsePinTemplate.
        marker.icon:SetTexture("Interface\\Minimap\\POIIcons")
        marker.icon:SetTexCoord(.56640625, .6328125, .001953125, .03515625)
        marker.icon:SetSize(20, 20)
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
    elseif classToken then
        marker.icon:SetTexture("Interface\\Icons\\ClassIcon_" .. classToken)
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
