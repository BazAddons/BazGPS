-- SPDX-License-Identifier: GPL-2.0-or-later
local host = BazGPS
local addon = host:GetModule("GPS")
local Theme = host.Skin.Theme
local outlines = { [""] = "None", OUTLINE = "Outline", THICKOUTLINE = "Thick outline" }

function host:StyleNavigationText(text, value)
    if not text then return end
    if not text._bazGPSFontHook then
        text._bazGPSFontHook = true
        hooksecurefunc(text, "SetText", function(self, newText) host:StyleNavigationText(self, newText) end)
    end
    local size = math.max(8, math.min(24, addon:ReadableNumber(addon:GetSetting("fontSize")) or 12))
    local flags = addon:GetSetting("fontOutline")
    if not outlines[flags] then flags = "" end
    local face = Theme.FaceFor(value or text:GetText() or "")
    local oldFace, oldSize, oldFlags = text:GetFont()
    if face ~= oldFace or size ~= oldSize or flags ~= oldFlags then text:SetFont(face, size, flags) end
end

function host:RefreshDisplayFonts()
    if addon.frame then
        self:StyleNavigationText(addon.frame.title)
        self:StyleNavigationText(addon.frame.detail)
        self:StyleNavigationText(addon.frame.source)
    end
    if self.compassFrame then
        self:StyleNavigationText(self.compassFrame.title)
        self:StyleNavigationText(self.compassFrame.marker.count)
        for _, marker in ipairs(self.compassFrame.questMarkers or {}) do self:StyleNavigationText(marker.count) end
        for _, tick in ipairs(self.compassFrame.ticks) do self:StyleNavigationText(tick.label) end
    end
end

function host:ApplyFontSettings()
    self.fontSettings.fontFace = addon:GetSetting("fontFace")
    Theme.RefreshFontObjects()
    self:RefreshDisplayFonts()
end

function host:InitializeFonts()
    hooksecurefunc(self, "CreateCompass", function() host:RefreshDisplayFonts() end)
    hooksecurefunc(addon, "CreateNavigationFrame", function() host:RefreshDisplayFonts() end)
    self:ApplyFontSettings()
end

addon.config.defaults.fontFace = "baz"
addon.config.defaults.fontSize = 12
addon.config.defaults.fontOutline = ""
host.settingsSpec.sections.text = { label = "Navigation text", order = 5 }
local function Setting(key, label, order, kind, extra)
    local entry = extra or {}
    entry.key, entry.label, entry.order, entry.type, entry.section = key, label, order, kind, "text"
    entry.get = function() return addon:GetSetting(key) end
    entry.set = function(_, value) addon:SetSetting(key, value); host:ApplyFontSettings() end
    table.insert(host.settingsSpec.entries, entry)
end
Setting("fontFace", "Font", 1, "select", {
    desc = "Used by the arrow and compass. Fonts are checked against this client's language.",
    values = function()
        local values = { game = "Game default" }
        for _, face in ipairs(Theme.FontFaces()) do values[face.key] = face.key == "baz" and "DorisPP" or face.label end
        return values
    end,
})
Setting("fontSize", "Text size", 2, "slider", { min = 8, max = 24, step = 1,
    desc = "Text size before compass scaling. Applies to both navigation displays." })
Setting("fontOutline", "Text outline", 3, "select", { values = outlines })
