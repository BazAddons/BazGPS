-- SPDX-License-Identifier: GPL-2.0-or-later
local host = BazGPS
local gps = host:GetModule("GPS")
host.settingsSpec.sections.compassText = { label = "Compass text", order = 2.5 }
host.settingsSpec.sections.arrowText = { label = "Arrow text", order = 1.5 }
local function CaptionToggle(section, field, label, order, default)
    local key = section .. field
    gps.config.defaults[key] = default
    table.insert(host.settingsSpec.entries, {
        key = key, label = label, order = order, section = section, type = "toggle",
        get = function() return gps:GetSetting(key) end,
        set = function(_, value)
            gps:SetSetting(key, value)
            if section == "arrowText" then gps:RefreshArrowText() else host:UpdateCompass(0) end
        end,
    })
end
for _, section in ipairs({ "arrowText", "compassText" }) do
    CaptionToggle(section, "Title", "Destination or current instruction", 1, true)
    CaptionToggle(section, "Distance", "Distance", 2, true)
    CaptionToggle(section, "Status", "Travel status", 4, true)
    if host.Routes then CaptionToggle(section, "Step", "Route step count", 5, false) end
    if section == "arrowText" or host.Routes then
        CaptionToggle(section, "ETA", "Estimated time remaining", 6, false)
    end
end
CaptionToggle("compassText", "Behind", "Behind-you indicator", 3, true)
CaptionToggle("arrowText", "Guide", "Guide name", 8, false)
if host.Routes then
    CaptionToggle("arrowText", "Destination", "Final route destination", 7, false)
end

local function Label(parent, text, y, template)
    local label = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    label:SetPoint("TOPLEFT", 20, y)
    label:SetPoint("RIGHT", -24, 0)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

function host:RegisterBlizzardSettings()
    if self.settingsRegistered then return end
    self.settingsRegistered = true
    local spec = self.settingsSpec
    spec.sections.appearance.label = "Arrow"
    -- The long help block now lives in the User Manual.
    for i = #spec.entries, 1, -1 do
        if spec.entries[i].key == "help" then table.remove(spec.entries, i) end
    end
    self:RegisterOptionsTable("BazGPS", { name = "BazGPS", type = "group", args = {} })
    self:AddToSettings("BazGPS", "BazGPS")
    local pages = {
        { key = "General", sections = { pins = true, text = true, minimap = true }, intro = "Shift + right-click the world map to save a named pin with an icon. Right-click a saved pin to edit it or start guidance." },
        { key = "Arrow", sections = { appearance = true, arrowText = true }, intro = "Right-click the arrow to clear your destination. Hold Shift to drag it. Preview shows the text options below." },
        { key = "Compass", sections = { compass = true, compassText = true }, intro = "Choose which markers and text appear on the compass. Hover a marker for details or click it to choose a destination." },
        { key = "Map", section = "worldmap", intro = "Blizzard's normal world-map window, with smooth zoom and the game's terrain detail up close. Quest and waypoint pins stay on the same map. This setting does not change the HUD minimap." },
        { key = "Integrations", section = "integrations", intro = "BazGPS works on its own. Enable an integration to use that addon's destination and replace its arrow with your chosen BazGPS displays." },
    }
    if self.Routes then
        table.insert(pages, 5, { key = "Routes", section = "routes",
            intro = "Plan a trip on Forever using your character's travel options. Select a pin, quest, or named place, then follow the directions on your arrow or compass." })
    end
    for index, page in ipairs(pages) do
        local key = "BazGPS-" .. page.key
        self:RegisterOptionsTable(key, function()
            return self:BuildOptionsTableFromSpec("GPS", {
                name = page.key, only = page.sections or { [page.section] = true },
                headers = page.sections ~= nil, intro = page.intro,
            })
        end)
        self:AddToSettings(key, page.key, "BazGPS", index)
    end
end

function host:ShowOptions()
    self:OpenOptionsPanel("BazGPS")
end

function host:OpenCopyDialog(options)
    if not self.pasteWindow then
        local frame = CreateFrame("Frame", "BazGPSWaypointPaste", UIParent, "BasicFrameTemplateWithInset")
        frame:SetSize(530, 340)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame.TitleText:SetText("BazGPS waypoints")
        local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 20, -40)
        scroll:SetPoint("BOTTOMRIGHT", -40, 52)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(460)
        edit:SetHeight(230)
        edit:SetScript("OnEscapePressed", function() frame:Hide() end)
        scroll:SetScrollChild(edit)
        local accept = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        accept:SetPoint("BOTTOMRIGHT", -20, 15)
        accept:SetSize(160, 26)
        accept:SetText("Add waypoints")
        accept:SetScript("OnClick", function()
            frame.onAccept(edit:GetText())
            frame:Hide()
        end)
        frame.edit = edit
        self.pasteWindow = frame
        UISpecialFrames[#UISpecialFrames + 1] = "BazGPSWaypointPaste"
    end
    self.pasteWindow.onAccept = options.onAccept
    self.pasteWindow.edit:SetText("")
    self.pasteWindow:Show()
    self.pasteWindow.edit:SetFocus()
end

function host:ShowPinEditor(point)
    if not self.pinEditor then
        local frame = CreateFrame("Frame", "BazGPSPinEditor", UIParent, "BasicFrameTemplateWithInset")
        frame:SetSize(360, 235)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("FULLSCREEN_DIALOG")
        frame.TitleText:SetText("BazGPS pin")
        frame.location = Label(frame, "", -38, "GameFontHighlightSmall")
        local edit = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        edit:SetPoint("TOPLEFT", 28, -59)
        edit:SetSize(306, 24)
        edit:SetAutoFocus(false)
        edit:SetMaxLetters(80)
        frame.edit = edit
        frame.iconLabel = Label(frame, "", -93, "GameFontNormalSmall")
        frame.icons = {}
        local function Choose(icon)
            frame.icon = icon
            frame.iconLabel:SetText("Icon  ·  " .. (host.pinIconNames[icon] or "Waypoint"))
            for key, button in pairs(frame.icons) do button.border:SetShown(key == (icon or 0)) end
        end
        for index = 0, #host.pinIconNames do
            local icon = index > 0 and index or nil
            local button = CreateFrame("Button", nil, frame)
            button:SetSize(30, 30)
            button:SetPoint("TOPLEFT", 22 + index * 35, -112)
            button.border = button:CreateTexture(nil, "BACKGROUND")
            button.border:SetAllPoints()
            button.border:SetColorTexture(.86, .65, .22, .95)
            local art = button:CreateTexture(nil, "ARTWORK")
            art:SetSize(24, 24)
            art:SetPoint("CENTER")
            if not icon and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Waypoint-MapPin-Tracked") then
                art:SetAtlas("Waypoint-MapPin-Tracked")
            else
                art:SetTexture(host.PinIconTexture(icon) or "Interface\\Icons\\INV_Misc_Map_01")
            end
            button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            button:SetScript("OnClick", function() Choose(icon) end)
            button:SetScript("OnEnter", function(b)
                GameTooltip:SetOwner(b, "ANCHOR_TOP")
                GameTooltip:SetText(host.pinIconNames[icon] or "Waypoint")
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
            frame.icons[index] = button
        end
        frame.ChooseIcon = Choose
        frame.error = Label(frame, "", -150, "GameFontHighlightSmall")
        local function Save(track)
            if not frame.point then return end
            local ok, message = host:SaveMapPin(frame.point, edit:GetText(), frame.icon, track)
            if ok then frame:Hide() else frame.error:SetText(message) end
        end
        edit:SetScript("OnEnterPressed", function() Save(not frame.point.id) end)
        edit:SetScript("OnEscapePressed", function() frame:Hide() end)
        local function Button(key, text, x, y, callback)
            local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            button:SetPoint("BOTTOMLEFT", x, y)
            button:SetSize(102, 24)
            button:SetText(text)
            button:SetScript("OnClick", callback)
            frame[key] = button
        end
        Button("track", "Save & track", 20, 14, function() Save(true) end)
        Button("remove", "Remove pin", 20, 44, function()
            host:GetModule("GPS"):RemoveWaypoint(frame.point)
            frame:Hide()
        end)
        Button("save", "Save pin", 129, 14, function() Save(false) end)
        Button("cancel", "Cancel", 238, 14, function() frame:Hide() end)
        frame:SetScript("OnHide", function(self) self.point = nil end)
        self.pinEditor = frame
        UISpecialFrames[#UISpecialFrames + 1] = "BazGPSPinEditor"
    end
    local frame = self.pinEditor
    frame.point = point
    frame.TitleText:SetText(point.id and "Edit map pin" or "New map pin")
    frame.remove:SetShown(point.id ~= nil)
    frame.save:SetText(point.id and "Save changes" or "Save pin")
    frame.ChooseIcon(host.PinIconTexture(point.icon) and point.icon or nil)
    local map = C_Map.GetMapInfo(point.map)
    frame.location:SetText(string.format("%s   %.1f, %.1f", map and map.name or "Map", point.x * 100, point.y * 100))
    frame.error:SetText("")
    frame.edit:SetText(point.title or "Waypoint")
    frame:Show()
    frame.edit:SetFocus()
    frame.edit:HighlightText()
end
