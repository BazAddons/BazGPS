-- SPDX-License-Identifier: GPL-2.0-or-later
-- Extracted from BazUI QuestTracker/Data.lua.
local addon = BazGPS:GetModule("GPS")
function addon.GetCompassQuestIDs()
    local ids = {}

    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for index = 1, (C_QuestLog.GetNumQuestLogEntries() or 0) do
            local ok, info = pcall(C_QuestLog.GetInfo, index)
            if ok and info and not info.isHeader and not info.isHidden
                and info.questID and info.questID > 0 then
                ids[#ids + 1] = info.questID
            end
        end
        if #ids > 0 then return ids end
    end

    -- Classic Era, where that pair is missing and these two are not - the
    -- mirror of Forever, which is why both get asked.
    if GetNumQuestLogEntries and GetQuestLogTitle then
        for index = 1, (GetNumQuestLogEntries() or 0) do
            local _, _, _, isHeader, _, _, _, questID = GetQuestLogTitle(index)
            if not isHeader and questID and questID > 0 then
                ids[#ids + 1] = questID
            end
        end
    end
    return ids
end
