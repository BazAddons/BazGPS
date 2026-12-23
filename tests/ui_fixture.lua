-- Test-only model of native templates used by the real shared renderer.
-- Extends the navigation fixture; does not replace any library implementation.
local Frame = getmetatable(CreateFrame()).__index
local baseCreate = CreateFrame
SettingsTestFrames = {}
function Frame:SetWidth(w) self.width = w end
function Frame:SetHeight(h) self.height = h end
function Frame:GetWidth() return self.width or (self.parent and self.parent:GetWidth()) or 680 end
function Frame:GetHeight() return self.height or 500 end
function Frame:GetLeft() return 0 end
function Frame:GetScale() return self.scale or 1 end
function Frame:SetToplevel(value) self.toplevel=value end
function Frame:SetMovable(value) self.movable = value end
function Frame:StartMoving() self.moving = true end
function Frame:StopMovingOrSizing() self.moving = false end
function Frame:SetScale(scale) self.scale = scale end
function Frame:GetEffectiveScale() return self:GetScale() * (self.parent and self.parent:GetEffectiveScale() or 1) end
function Frame:GetCenter()
    if self == UIParent then return self:GetWidth() / 2, self:GetHeight() / 2 end
    if not self.point then return nil end
    local anchor, relative, relativePoint, x, y = unpack(self.point)
    if relative ~= UIParent then return nil end
    local scale = self:GetScale()
    local px, py = relative:GetWidth() / 2, relative:GetHeight() / 2
    if relativePoint == 'BOTTOMLEFT' then px, py = 0, 0
    elseif relativePoint == 'TOP' then py = relative:GetHeight() end
    local cx, cy = px / scale + (x or 0), py / scale + (y or 0)
    if anchor == 'TOP' then cy = cy - self:GetHeight() / 2 end
    return cx, cy
end
NineSliceUtil = {ApplyLayoutByName=function(f,name) f.layoutName=name end}
function Frame:GetFrameLevel() return 1 end
function Frame:SetParent(parent)
    if self.parent then
        for i, child in ipairs(self.parent.children or {}) do
            if child == self then table.remove(self.parent.children, i); break end
        end
    end
    self.parent = parent
    if parent then parent.children = parent.children or {}; table.insert(parent.children, self) end
end
function Frame:GetParent() return self.parent end
function Frame:GetChildren() return unpack(self.children or {}) end
function Frame:GetRegions() return unpack(self.regions or {}) end
function Frame:HookScript(key, fn)
    local old = self.scripts[key]
    self.scripts[key] = function(...) if old then old(...) end; fn(...) end
end
function Frame:GetScript(key) return self.scripts[key] end
function Frame:RegisterEvent(event)
    self.events = self.events or {}
    self.events[event] = true
end
function Frame:UnregisterEvent(event)
    if self.events then self.events[event] = nil end
end
function Frame:SetChecked(v) self.checked = v end
function Frame:GetChecked() return self.checked end
function Frame:SetEnabled(v) self.enabled = v end
function Frame:IsEnabled() return self.enabled ~= false end
function Frame:EnableMouseMotion(value) self.mouseMotion = value end
function Frame:SetPropagateMouseClicks(value) self.propagateClicks = value end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end
function Frame:SetupMenu(builder) self.menuBuilder = builder end
function Frame:SetDefaultText(text) self.defaultText = text end
function Frame:SetHighlightTexture(texture) self.highlightTexture = texture end
function Frame:SetPassThroughButtons(...) self.passThroughButtons = {...} end
function Frame:OverrideText(text) self.overrideText = text end
function Frame:Click(button)
    if self.kind == 'CheckButton' then self.checked = not self.checked end
    if self.scripts.OnClick then self.scripts.OnClick(self, button or 'LeftButton') end
end
function Frame:GetText() return self.text or '' end
function Frame:GetStringWidth() return #self:GetText() * 7 end
function Frame:GetStringHeight() return 14 * math.max(1, math.ceil(self:GetStringWidth() / self:GetWidth())) end
function Frame:SetValue(v)
    local changed = self.value ~= v
    self.value = v
    if changed and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end
end
function Frame:GetValue() return self.value or 0 end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:SetScrollChild(child) self.scrollChild = child end
function Frame:GetScrollChild() return self.scrollChild end
function Frame:SetVerticalScroll(v) self.scroll = v end
function Frame:SetOrientation(value) self.orientation=value end
function Frame:SetThumbTexture(texture) self.thumb=texture end
function Frame:GetVerticalScroll() return self.scroll or 0 end
function Frame:GetVerticalScrollRange() return math.max(0, (self.scrollChild and self.scrollChild:GetHeight() or 0) - self:GetHeight()) end
function Frame:UpdateScrollChildRect() end -- Fixture geometry is evaluated synchronously.
function Frame:IsMouseOver() return false end
function Frame:SetFont(file, size, flags) self.font = {file, size, flags} end
function Frame:GetFont() return unpack(self.font or {'Fonts\\FRIZQT__.TTF', 12, ''}) end
function Frame:GetFontString() return self.Text end
function Frame:GetTextColor() return 1, 1, 1, 1 end
function Frame:GetShadowColor() return 0, 0, 0, 1 end
function Frame:GetShadowOffset() return 1, -1 end
function Frame:GetJustifyH() return 'LEFT' end
function Frame:GetJustifyV() return 'MIDDLE' end
function Frame:GetBackdrop() return nil end
function Frame:GetObjectType() return self.kind end
function Frame:GetName() return self.name end
for _, key in ipairs({'SetMinMaxValues','SetValueStep','SetObeyStepOnDrag','SetWordWrap',
    'SetMultiLine','SetAutoFocus','SetFontObject','SetFocus','ClearFocus','SetMaxLetters','HighlightText',
    'SetAllPoints','SetTextColor','SetShadowColor','SetShadowOffset','SetJustifyV',
    'SetNormalFontObject','SetHighlightFontObject','SetDisabledFontObject','SetColorTexture',
    'SetFrameLevel','EnableMouseWheel','RegisterForClicks','SetHighlightAtlas','SetPushedAtlas','SetCooldown','Clear','SetDrawSwipe','SetClipsChildren','SetRotation',
    'SetTextInsets','SetBackdrop','SetDrawLayer','SetAtlas','SetHorizTile','SetVertTile','SetSpacing','SetNonSpaceWrap','SetHitRectInsets','SetMask','SetBlendMode','AddMaskTexture'}) do
    Frame[key] = function() end
end
function Frame:SetAttribute(key, value)
    self.attributes = self.attributes or {}
    self.attributes[key] = value
end
function Frame:GetAttribute(key) return self.attributes and self.attributes[key] end
function RegisterStateDriver(frame, state, condition)
    assert(not InCombatLockdown(), "installed a secure driver in combat")
    frame.stateDrivers = frame.stateDrivers or {}
    frame.stateDrivers[state] = condition
end
function Frame:SetVertexColor(r, g, b) self.color = {r, g, b} end
function Frame:SetDesaturated(on) self.desaturated = on end
function Frame:GetSize() return self:GetWidth(), self:GetHeight() end
-- Like the game: a masked texture refuses texture coordinates.
function Frame:SetMask() self.masked = true end
function Frame:AddMaskTexture() self.masked = true end
function Frame:SetTexCoord(...)
    assert(not self.masked, "Cannot set tex coords when texture has mask")
    self.uv = {...}
end
function Frame:CreateFontString(_, _, font)
    local fs = baseCreate(); fs.kind = 'FontString'; fs.regions = {}; fs.children = {}
    self.regions = self.regions or {}; table.insert(self.regions, fs)
    return fs
end
function Frame:CreateTexture()
    local region = self:CreateFontString(); region.kind = 'Texture'; return region
end
function Frame:CreateMaskTexture() local mask = self:CreateTexture(); mask.kind = 'MaskTexture'; return mask end
function CreateFrame(kind, name, parent, template)
    local frame = baseCreate(kind, name)
    frame.kind, frame.template = kind or 'Frame', template
    frame.children, frame.regions = {}, {}
    frame:SetParent(parent)
    SettingsTestFrames[#SettingsTestFrames + 1] = frame
    if template then
        frame.Text = frame:CreateFontString()
        frame.TitleText = frame:CreateFontString()
    end
    if kind == 'GameTooltip' then
        function frame:SetOwner(owner, anchor) self.owner, self.ownerAnchor=owner, anchor end
        function frame:IsOwned(owner) return self.owner==owner end
        function frame:ClearLines() self.lines={} end
        function frame:AddLine(text) self.lines[#self.lines+1]=text end
        function frame:AddDoubleLine(left,right) self.lines[#self.lines+1]=left.."\t"..right end
        function frame:GetHeight() return 16+14*#self.lines end
    elseif template == 'ButtonFrameTemplate' then
        frame.Inset = CreateFrame('Frame', nil, frame)
        frame.CloseButton = CreateFrame('Button', nil, frame)
        function frame:SetTitle(value) self.TitleText:SetText(value) end
    elseif template == 'LargeSideTabButtonTemplate' then
        frame:SetSize(43, 55)
        frame.Icon = frame:CreateTexture()
        frame.SelectedTexture = frame:CreateTexture()
        function frame:SetCustomOnMouseUpHandler(fn) self.mouseUp=fn end
    end
    if template == 'MinimalScrollBar' then
        frame.Back = CreateFrame('Button', nil, frame)
        frame.Forward = CreateFrame('Button', nil, frame)
        frame.Track = CreateFrame('Frame', nil, frame)
        function frame:GetBackStepper() return self.Back end
        function frame:GetForwardStepper() return self.Forward end
        function frame:GetTrack() return self.Track end
    elseif template == 'MinimalSliderWithSteppersTemplate' then
        frame.Slider = CreateFrame('Slider', nil, frame)
        frame.Back = CreateFrame('Button', nil, frame)
        frame.Forward = CreateFrame('Button', nil, frame)
    end
    return frame
end
function ButtonFrameTemplate_HidePortrait(frame) frame.noPortrait=true end
function ButtonFrameTemplate_HideButtonBar(frame) frame.noButtonBar=true end
function Frame:SetJustifyH(value) self.justifyH=value end
function Frame:SetJustifyV(value) self.justifyV=value end
function CreateFont(name) return CreateFrame('Font', name) end
for _, name in ipairs({'GameFontNormal','GameFontNormalLarge','GameFontNormalSmall',
    'GameFontHighlight','GameFontHighlightSmall','GameFontDisable','ChatFontNormal'}) do
    _G[name] = CreateFont(name)
end
function GetLocale() return 'enUS' end
function GetBuildInfo() return clientVersion or '1.60.1' end
function Mixin(target, ...)
    for _, mixin in ipairs({...}) do for key, value in pairs(mixin) do target[key] = value end end
    return target
end
function PlaySound() end
ScrollUtil = {}
function ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
    function scroll:SetPanExtent(step) self.panExtent=step end
    scroll:SetPanExtent(30)
    function bar:SetScrollPercentage(percent) scroll:SetVerticalScroll(percent*scroll:GetVerticalScrollRange()) end
    function bar:ScrollStepInDirection(direction)
        local offset=scroll:GetVerticalScroll()+direction*scroll.panExtent
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScrollRange(),offset)))
    end
    scroll:SetScript("OnMouseWheel",function(_,delta) bar:ScrollStepInDirection(-delta) end)
end
UIParent = CreateFrame('Frame')
function SettingsTestInstallAPI()
    local categories = {}
    local function Category(panel, name, parent)
        local category = { panel = panel, name = name, id = #categories + 1, children = {}, parent = parent }
        function category:GetID() return self.id end
        function category:GetName() return self.name end
        function category:SetName(value) self.name = value end
        function category:GetSubcategories() return self.children end
        function category:SetShouldSortAlphabetically() end
        categories[#categories + 1] = category
        if parent then table.insert(parent.children, category) end
        panel:SetSize(680, 550)
        return category
    end
    Settings = {
        RegisterCanvasLayoutCategory = function(panel, name) return Category(panel, name) end,
        RegisterCanvasLayoutSubcategory = function(parent, panel, name) return Category(panel, name, parent) end,
        RegisterAddOnCategory = function() end,
        OpenToCategory = function(id)
            for _, category in ipairs(categories) do if category.id ~= id then category.panel:Hide() end end
            categories[id].panel:Show()
        end,
    }
    return categories
end

wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end
