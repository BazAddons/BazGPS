-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local List = { mutedInk = {.29, .19, .11} }
private.ParchmentList = List
local ink = {.14, .08, .035}

function List.Frame(name, parent, title)
    local frame = CreateFrame("Frame", name, parent, "ButtonFrameTemplate")
    ButtonFrameTemplate_HidePortrait(frame)
    ButtonFrameTemplate_HideButtonBar(frame)
    frame.Inset:Hide()
    frame:EnableMouse(true)
    local heading = frame.TitleContainer and frame.TitleContainer.TitleText or frame.TitleText
    if heading then heading:SetText(title) else frame:SetTitle(title) end

    local page = frame:CreateTexture(nil, "ARTWORK")
    page:SetPoint("BOTTOMRIGHT", -6, 6)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("QuestDetailsBackgrounds") then
        page:SetAtlas("QuestDetailsBackgrounds")
    else
        page:SetColorTexture(.78, .64, .43, 1)
    end
    return frame, page
end

function List.Scroll(parent, step)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:EnableMouseWheel(true)
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 4, 0)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 4, 0)
    ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
    scroll:SetPanExtent(step)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    return scroll, bar, content
end

function List.Text(parent, font, x, y, color)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, y)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    text:SetShadowOffset(0, 0)
    text:SetTextColor(unpack(color or ink))
    return text
end

function List.Row(parent)
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.bg:SetVertexColor(1, .77, .34, .6)
    row.bg:Hide()
    row.hover = row:CreateTexture(nil, "HIGHLIGHT")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(1, 1, 1, .18)
    row.hover:Hide()
    row:SetScript("OnEnter", function(r) r.hover:Show() end)
    local function Leave(r) r.hover:Hide() end
    row:SetScript("OnLeave", Leave)
    row:SetScript("OnHide", Leave)
    return row
end
