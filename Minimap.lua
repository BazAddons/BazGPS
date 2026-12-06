-- SPDX-License-Identifier: GPL-2.0-or-later
local host = BazGPS
local addon = host:GetModule("GPS")
local states = setmetatable({}, { __mode = "k" })

-- The same native-method approach used by BazUI's suppression helpers:
-- bypass Edit Mode's layout-changing Show/Hide overrides when available.
local function SetShown(frame, shown)
    local method = shown and (frame.ShowBase or frame.Show) or (frame.HideBase or frame.Hide)
    if securecallfunction then securecallfunction(method, frame) else method(frame) end
end

function host:ApplyMinimapVisibility()
    if InCombatLockdown() then self.minimapPending = true; return end
    self.minimapPending = nil
    local frame = _G.MinimapCluster
    if not frame then return end
    local hide = addon:GetSetting("hideMinimap") == true
    local state = states[frame]
    if hide then
        if not state then
            state = {}; states[frame] = state
            frame:HookScript("OnShow", function()
                if addon:GetSetting("hideMinimap") == true then host:ApplyMinimapVisibility() end
            end)
        end
        if frame:IsShown() then
            state.restore = true
            SetShown(frame, false)
        end
    elseif state and state.restore then
        state.restore = nil
        SetShown(frame, true)
    end
end

function host:InitializeMinimapVisibility()
    local events = CreateFrame("Frame")
    self.minimapEvents = events
    for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ADDON_LOADED" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function() host:ApplyMinimapVisibility() end)
    self:ApplyMinimapVisibility()
end

addon.config.defaults.hideMinimap = false
host.settingsSpec.sections.minimap = { label = "Minimap", order = 6 }
table.insert(host.settingsSpec.entries, { key = "hideMinimap", label = "Hide minimap cluster",
    section = "minimap", order = 1, type = "toggle",
    desc = "Hide the minimap and its attached controls. Changes during combat apply when combat ends.",
    get = function() return addon:GetSetting("hideMinimap") end,
    set = function(_, value)
        addon:SetSetting("hideMinimap", value)
        host:ApplyMinimapVisibility()
    end,
})
