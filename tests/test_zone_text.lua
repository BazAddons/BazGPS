-- Forever ZoneText.xml: both 512-wide strings can lie outside their 128-wide
-- parent, and subzone text actually anchors below the *other* frame's text.
local gps = BazGPS:GetModule("GPS")
local f = gps.frame
local reads = 0
local function Heading(name)
    local parent = CreateFrame("Frame", name .. "Frame", UIParent)
    parent:Hide()
    function parent:IsVisible() return self:IsShown() end
    function parent:GetEffectiveAlpha() return self:GetAlpha() * UIParent:GetAlpha() end
    local function Line()
        local line = parent:CreateFontString()
        line:SetWidth(512)
        function line:GetEffectiveScale() return parent:GetEffectiveScale() end
        function line:IsVisible() return self:IsShown() and parent:IsVisible() end
        function line:GetCenter() reads = reads + 1; return self.x, self.y end
        function line:GetStringHeight() return 24 end
        return line
    end
    return parent, Line(), Line()
end
ZoneTextFrame, ZoneTextString, PVPInfoTextString = Heading("ZoneText")
SubZoneTextFrame, SubZoneTextString, PVPArenaTextString = Heading("SubZoneText")
local zone, sub = ZoneTextFrame, SubZoneTextFrame
local function Event(name)
    if f.events[name] then f.scripts.OnEvent(f, name) end
end
local function Tick(count)
    for i = 1, count do
        if f:IsShown() then f.scripts.OnUpdate(f, .025) end
    end
end
-- Resolve the same anchors as ResizeArrow and CaptionLine, including a hidden
-- title and a wrapped caption. Positions are local to each region's scale.
UIParent:SetScale(.8)
f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 500, 500)
function f.arrow:GetCenter() return f:GetCenter() end
function f.textAnchor:GetCenter()
    local x,y = f:GetCenter()
    return x, y + self.point[5] + .5
end
for _, line in ipairs({f.arrow, f.textAnchor, f.title, f.detail, f.source}) do
    function line:GetEffectiveScale() return f:GetEffectiveScale() end
end
for _, line in ipairs({f.title, f.detail, f.source}) do
    function line:GetCenter()
        local prev = self.captionAnchor
        local x,y = prev:GetCenter()
        local h = prev == f.textAnchor and 1 or prev:GetStringHeight()
        return x, y - h / 2 + self.point[5] - self:GetStringHeight() / 2
    end
end
local function Opacity() return f:GetAlpha() * (f.art and f.art:GetAlpha() or 1) end
local function Close(a,b) return math.abs(a-b) < .0001 end
local function Place(line,x,y,text)
    line.x,line.y = x,y
    line:SetText(text)
end
SlashCmdList.BAZGPS("way #37 60 70 Darkshore boat landing")
local point = assert(gps:GetActiveWaypoint())
local _, titleY = f.title:GetCenter()
f:SetAlpha(.65)
Tick(8)
assert(Close(Opacity(),.65))
-- The title reaches this announcement. The arrow and short distance do not.
Place(ZoneTextString, 598, titleY, "Darkshore")
zone:Show()
Event("ZONE_CHANGED_NEW_AREA")
Tick(2)
assert(Opacity() < .65 and Opacity() > 0, "destination-only overlap should start a smooth fade")
Tick(8)
assert(Opacity()==0 and not f.clearButton:IsShown() and not f:IsMouseEnabled())
assert(zone:GetAlpha()==1 and zone:IsShown() and ZoneTextString:GetText()=="Darkshore")
assert(f:IsShown() and gps:GetActiveWaypoint()==point and gps.displayTarget.title==point.title)
-- Widths of the text boxes alone would still intersect here.
Place(ZoneTextString, 652, titleY, "Darkshore")
Tick(6)
assert(Opacity()>0 and Opacity()<.65)
Tick(8)
assert(Close(Opacity(),.65) and f.clearButton:IsShown())
-- Only distance, only the pointer, then the optional final destination.
local _, detailY = f.detail:GetCenter()
Place(ZoneTextString, 500, detailY - 8, "Darkshore")
Tick(12)
assert(Opacity()==0,"distance below arrow")
BazGPSDB.arrowTextDistance=false
gps:RefreshArrowText()
Tick(14)
assert(Close(Opacity(),.65))
Place(ZoneTextString, 500, 544, "Darkshore")
Tick(10)
assert(Opacity()==0,"tip above the short draggable frame")
BazGPSDB.arrowTextDistance=true
BazGPSDB.arrowTextDestination=true
SlashCmdList.BAZGPS("preview")
local _, footerY = f.source:GetCenter()
Place(ZoneTextString, 500, footerY-8, "Darkshore")
Tick(12)
assert(Opacity()==0 and f.source:IsShown() and gps.previewing)
zone:Hide()
Tick(12)
assert(Close(Opacity(),.65) and gps.previewing)
SlashCmdList.BAZGPS("preview")
-- A new announcement can arrive with a shown, zero-alpha or empty frame.
-- The subzone can outlive the zone, and PvP text has its own line.
zone:Show()
zone:SetAlpha(0)
Place(ZoneTextString, 500, 500, "Darkshore")
Event("ZONE_CHANGED")
Tick(10)
assert(Close(Opacity(),.65))
zone:SetAlpha(.4)
Tick(10)
assert(Opacity()==0)
zone:SetAlpha(0)
Event("ZONE_CHANGED_NEW_AREA")
Tick(1)
assert(Opacity()==0,"a restart must not flash the arrow")
zone:SetAlpha(1)
Place(ZoneTextString,500,500,"Ashenvale")
Tick(8)
assert(Opacity()==0)
sub:Show()
Place(SubZoneTextString,500,500,"Auberdine")
zone:Hide()
Event("ZONE_CHANGED_INDOORS")
Tick(12)
assert(Opacity()==0)
SubZoneTextString:SetText("")
Tick(14)
assert(Close(Opacity(),.65),"empty subzone")
Place(PVPArenaTextString,500,500,"Combat zone")
Tick(10)
assert(Opacity()==0)
PVPArenaTextString:SetAlpha(0)
Tick(14)
assert(Close(Opacity(),.65),"transparent line")
-- Compare common coordinates and follow movement, resizing and user alpha.
sub:Hide()
zone:SetScale(2)
zone:Show()
Place(ZoneTextString,500,500,"Darkshore")
Place(PVPInfoTextString,250,250,"Contested territory")
Event("ZONE_CHANGED")
Tick(10)
assert(Opacity()==0,"effective scale")
PVPInfoTextString:Hide()
Tick(14)
assert(Close(Opacity(),.65),"hidden string and nonoverlapping scaled title")
zone:SetScale(1)
f:SetScale(.5)
Tick(10)
assert(Close(Opacity(),.65))
f:SetScale(1)
local shift = false
function IsShiftKeyDown() return shift end
shift=true
Event("MODIFIER_STATE_CHANGED")
f.scripts.OnDragStart(f)
Tick(10)
assert(Opacity()==0 and f.moving, "must not cancel an in-progress drag")
f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 780, 500)
Tick(14)
assert(Close(Opacity(),.65) and f.moving)
f.scripts.OnDragStop(f)
shift=false
Event("MODIFIER_STATE_CHANGED")
assert(not f.moving and BazGPSDB.position.x==780)
Place(ZoneTextString,780,584,"Darkshore")
BazGPSDB.size=192
gps:ApplySettings()
Tick(12)
assert(Opacity()==0)
f:SetAlpha(.48)
BazGPSDB.size=48
gps:ApplySettings()
Tick(14)
assert(Close(Opacity(),.48))
-- Ordinary visibility still wins. Clearing or re-enabling during a title
-- must not resurrect the wrong route, a click target or the old opacity.
Place(ZoneTextString,780,500,"Darkshore")
Tick(10)
assert(Opacity()==0)
SlashCmdList.BAZGPS("arrow")
zone:Hide()
Tick(15)
assert(Opacity()==0 and not f.clearButton:IsShown() and gps:GetActiveWaypoint()==point)
SlashCmdList.BAZGPS("arrow")
assert(Opacity()==1)
zone:Show()
Event("ZONE_CHANGED")
Tick(10)
SlashCmdList.BAZGPS("clear")
assert(not f:IsShown() and not gps:GetActiveWaypoint())
Tick(12)
assert(not f:IsShown())
SlashCmdList.BAZGPS("way #37 60 70 New pin")
Tick(10)
assert(Opacity()==0,"show while an announcement is already running")
zone:Hide()
Tick(12)
assert(Opacity()==1 and f.clearButton:IsShown() and gps:GetActiveWaypoint().title=="New pin")
local before=reads
Tick(100)
assert(reads==before,"idle arrow should not measure title geometry")

-- A routed spell is a separate protected button on UIParent. Use the real
-- state driver, asserting no protected writes during the transition.
local b = f.ability
function BazGPS.Routes:Target(pin,target)
    target.ability={spellID=18960}
    return target
end
gps:RefreshNavigation()
assert(b:IsShown() and b:GetAttribute("spell")==18960)
zone:Show()
Event("ZONE_CHANGED")
Tick(2)
assert(b:GetAlpha()>0 and b:GetAlpha()<1)
Tick(8)
assert(not b:IsShown() and not b:GetAttribute("spell") and not f.clearButton:IsShown())
zone:Hide()
Tick(12)
assert(b:IsShown() and b:GetAlpha()==1 and b:GetAttribute("spell")==18960)
local locked=false
function InCombatLockdown() return locked end
for _,method in ipairs({"SetAlpha","SetAttribute","Show","Hide","SetSize","SetPoint","ClearAllPoints"}) do
    local original=b[method]
    b[method]=function(...)
        assert(not locked,"insecure "..method.." in combat")
        return original(...)
    end
end
local driver=assert(loadstring("return function(self,newstate) "..b:GetAttribute("_onstate-combat").." end"))()
zone:Show()
Event("ZONE_CHANGED")
Tick(2)
driver(b,"hide")
locked=true
Event("PLAYER_REGEN_DISABLED")
Tick(10)
assert(Opacity()==0 and not b:IsShown())
zone:Hide()
Tick(12)
assert(Opacity()==1 and not b:IsShown())
locked=false
driver(b,"idle")
Event("PLAYER_REGEN_ENABLED")
assert(b:IsShown() and b:GetAlpha()==1 and b:GetAttribute("spell")==18960)
