"""Validate extracted Lua 5.1 and exercise the real standalone navigation."""
import json
import hashlib
import re
import zipfile
import xml.etree.ElementTree as ET
from lupa.lua51 import LuaRuntime
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def rebrand(text):
    return (text.replace("BazUI", "BazGPS").replace("APS", "GPS")
            .replace("/aps", "/gps").replace('"aps"', '"gps"').replace("_aps", "_gps"))

dest = ROOT
toc = (dest / "BazGPS.toc").read_text()
entries = [line for line in toc.splitlines() if line and not line.startswith("#")]
assert "RequiredDeps:" not in toc
assert "## SavedVariables: BazGPSDB" in toc
assert toc.startswith("## Interface: 16001\n") and "120107" not in toc
route_manifest = json.loads((ROOT / "Routes/Vendor/UPSTREAM.json").read_text(encoding="utf-8"))
for name, record in route_manifest["media"].items():
    asset = (ROOT / "Routes/Media" / name).read_bytes()
    assert hashlib.sha256(asset).hexdigest() == record["sha256"], name
    assert asset[16] == 32, f"{name} must retain its alpha channel"
compiler = LuaRuntime().eval("function(code,name) local f,e=loadstring(code,name); return f~=nil,e end")
for file in dest.rglob("*.lua"):
    ok, error = compiler(file.read_text(encoding="utf-8"), str(file))
    assert ok, error
for name in entries:
    assert (dest / name).is_file(), name
    if name.endswith(".xml"): ET.parse(dest / name)
# Reuse BazUI's navigation behavioral suite against the built standalone,
# replacing only its original suite-host fixture and drawer-specific dispatch.
test = (ROOT / "tests/navigation_base.lua").read_text(encoding="utf-8")
start = test.index("local settings, logs = {}, {}")
end = test.index("check(TomTom==nil", start)
loader = '''
UIParent={}; UISpecialFrames={}
function IsLoggedIn() return true end
function Frame:CreateFontString() return CreateFrame() end
BazUI={sentinel=true}; BazUIDB={sentinel=true}; BazBars={sentinel=true}
'''
loader += "\ndofile(" + json.dumps((ROOT / "tests/ui_fixture.lua").as_posix()) + ")\nlocal private={}\n"
loader += "\n".join("assert(loadfile(" + json.dumps((dest / name).as_posix()) + "))('BazGPS', private)" for name in entries if name.endswith(".lua"))
loader += '''
local aps=BazGPS:GetModule('GPS')
check(BazGPSDB==nil,'saved variables not invented during file load')
BazGPS:Initialize()
local settings=BazGPSDB
-- Direct-guidance suite; dedicated route tests enable planning.
if BazGPS.Routes then check(settings.routesEnabled==true,'Forever routes default on'); settings.routesEnabled=false end
check(BazUI.sentinel and BazUIDB.sentinel and BazBars.sentinel,'suite and other standalone globals isolated')
check(settings.tomtom==false and settings.zygor==false,'provider integrations opt-in')
'''
test = test[:start] + loader + test[end:]
test = test.replace("BazUI.defs.onReady(aps)", "BazGPS:Initialize()")
test = test.replace("dofile('Modules/Drawers/Widgets/QuestTracker/Waypoints.lua')", "")
test = test.replace("drawers.QT.OnSuperTrackChanged()", "aps:FollowSuperTrackedQuest(tracked)")
test = test.replace("SlashCmdList.TOMTOM_WAY", "SlashCmdList.BAZGPS_WAY")
test = test.replace("SLASH_TOMTOM_WAY1", "SLASH_BAZGPS_WAY1")
test = test.replace("SLASH_TOMTOM_PASTE1", "SLASH_BAZGPS_PASTE1")
test = test.replace("local uid={37", "settings.tomtom=true; settings.zygor=true\nlocal uid={37")
# Only source-navigation assertions are rebranded; the loader's BazUI
# isolation sentinels and absolute generated paths must stay literal.
before, after = test.split(loader, 1)
test = rebrand(before) + loader + rebrand(after)

extra = '''
local providerCommands=function() end
SlashCmdList.TOMTOM_WAY=providerCommands
SLASH_TOMTOM_WAY1='/way'
aps:ScanIntegrations()
check(SlashCmdList.TOMTOM_WAY==providerCommands,'existing TomTom handler untouched')
check(SlashCmdList.BAZGPS_WAY==nil,'late provider releases conventional aliases')
SlashCmdList.BAZGPS('way #37 60 70 Own command')
check(aps:GetActiveWaypoint().title=='Own command','own command works with TomTom installed')
local saved=BazGPSDB
BazGPS:Initialize()
check(saved==BazGPSDB and aps:GetActiveWaypoint().title=='Own command','repeat initialization preserves data')
local atlas=aps.frame.arrow.texture
check(atlas:find('Interface\\\\AddOns\\\\BazGPS\\\\Modules\\\\GPS\\\\Assets\\\\',1,true),'arrow asset uses own addon path')
check(aps:ReadableNumber(0/0)==nil and aps:ReadableNumber(math.huge)==nil,'invalid numeric inputs rejected')
local apiPoint=BazGPS:AddWaypoint(37,.25,.75,'API target')
check(apiPoint==BazGPS:GetActiveWaypoint() and apiPoint.title=='API target','public waypoint API')
BazGPS:ClearNavigation(true)
check(BazGPS:GetActiveWaypoint()==nil,'public clear API')
BazGPS:TrackQuest(7)
check(aps.questExplicit and aps.questID==7,'public quest API')
'''
test = test.replace("print('GPS: '", extra + "\nprint('GPS: '")
for client in ("1.60.1",):
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.globals().clientVersion = client
    rt.execute(test)
    print(f"PASS: {client} standalone lifecycle, isolation, navigation, commands and provider tests")

# Existing conventional aliases are never replaced on first initialization.
rt = LuaRuntime(unpack_returned_tuples=True)
fixture = test[:test.index("check(TomTom==nil")]
fixture = fixture.replace("BazGPS:Initialize()", "SLASH_OTHERWAY1='/way'; SlashCmdList.OTHERWAY=function() end; BazGPS:Initialize()")
for source, expected in [("nil", "command group OTHERWAY"), ("'OtherMaps'", "OtherMaps")]:
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.execute(fixture.replace("BazGPS:Initialize()", f"""
        function issecurevariable(tbl,key)
            if tbl == _G and key == 'SLASH_OTHERWAY1' then return false, {source} end
            return true
        end
        local notices = 0
        function BazGPS:Print(message)
            if message:find('/way', 1, true) then
                assert(message:find('{expected}', 1, true), message)
                notices = notices + 1
            end
        end
        BazGPS:Initialize()
        BazGPS:RegisterWaypointCommands()
        assert(notices == 1)
    """))
rt.execute("assert(SLASH_OTHERWAY1=='/way'); assert(SLASH_BAZGPS_WAY1=='/tway')")
print("PASS: Lua syntax, TOC files and pre-existing alias ownership")

# Construct the actual options and paste UI using template parent keys from
# the client's XML. Exercise callbacks, including avoiding writes on refresh.
ui = r'''
local categories = SettingsTestInstallAPI()
BazGPS:ShowOptions()
local panel = BazGPS:GetSettingsCanvas("BazGPS")
assert(panel.activeKey == "BazGPS-General")
assert(#panel.tabStrip.tabs == 6)
for i, label in ipairs({"General", "Arrow", "Compass", "Map", "Routes", "Integrations"}) do
    assert(panel.tabStrip.tabs[i].Text:GetText() == label)
end
local function FindControl(frame, label, kind)
    local function FindKind(node)
        if node.kind == kind then return node end
        for _, child in ipairs({node:GetChildren()}) do
            local found = FindKind(child); if found then return found end
        end
    end
    if frame.label and frame.label:GetText() == label then return FindKind(frame) end
    for _, child in ipairs({frame:GetChildren()}) do
        local found = FindControl(child, label, kind); if found then return found end
    end
end
local function SelectDropdown(label, wanted)
    local dropdown = assert(FindControl(panel.content, label, "DropdownButton"))
    local choices = {}
    dropdown.menuBuilder(dropdown, { CreateRadio = function(_, text, _, callback) choices[text] = callback end })
    assert(choices[wanted], wanted)()
end
SelectDropdown("Font", "Game default")
SelectDropdown("Settings launcher", "Off")
assert(BazGPSDB.launcherMode == "off")
local textSize = assert(FindControl(panel.content, "Text size", "Slider"))
textSize:SetValue(18)
SelectDropdown("Text outline", "Outline")
assert(BazGPSDB.fontFace == "game" and BazGPSDB.fontSize == 18 and BazGPSDB.fontOutline == "OUTLINE")
local face, size, flags = aps.frame.title:GetFont()
assert(size == 18 and flags == "OUTLINE" and face == "Fonts\\FRIZQT__.TTF")
panel.tabStrip:GetTab(panel.tabIDs["BazGPS-Arrow"]):Click()
assert(panel.activeKey == "BazGPS-Arrow")
local arrowDistance = assert(FindControl(panel.content, "Distance", "CheckButton"))
arrowDistance:Click()
assert(BazGPSDB.arrowTextDistance == false and BazGPSDB.compassTextDistance == true)
arrowDistance:Click()
local size = assert(FindControl(panel.content, "Arrow size", "Slider"))
size:SetValue(120)
assert(BazGPSDB.size == 120 and aps.frame.width == 120)
local arrow = assert(FindControl(panel.content, "Show navigation arrow", "CheckButton"))
arrow:Click()
assert(BazGPSDB.showArrow == false and aps.frame:GetAlpha() == 0)
BazGPS:OpenOptionsPanel("BazGPS-Compass")
assert(panel.activeKey == "BazGPS-Compass")
local compass = assert(FindControl(panel.content, "Show compass line", "CheckButton"))
compass:Click()
assert(BazGPSDB.compass == true and BazGPS.compassFrame:IsShown())
local lock = assert(FindControl(panel.content, "Lock compass", "CheckButton"))
assert(lock:GetChecked() and not BazGPS.compassFrame.mouse)
lock:Click(); assert(BazGPSDB.compassLocked == false and BazGPS.compassFrame.mouse)
local scale = assert(FindControl(panel.content, "Scale", "Slider"))
scale:SetValue(1.5)
assert(BazGPSDB.compassScale == 1.5 and BazGPS.compassFrame:GetScale() == 1.5)
local _, compassFontSize, compassFlags = BazGPS.compassFrame.title:GetFont()
assert(compassFontSize == 18 and compassFlags == "OUTLINE")
local width = assert(FindControl(panel.content, "Line width", "Slider"))
width:SetValue(640)
assert(BazGPSDB.compassWidth == 640 and BazGPS.compassFrame:GetWidth() == 640)
local center = assert(FindControl(panel.content, "Keep horizontally centered", "CheckButton"))
center:Click(); assert(BazGPSDB.compassCentered and BazGPS.compassFrame.point[4] == 0)
local thickness = assert(FindControl(panel.content, "Line thickness", "Slider"))
thickness:SetValue(3)
assert(BazGPSDB.compassThickness == 3 and BazGPS.compassFrame.rule:GetHeight() == 3)
local quests = assert(FindControl(panel.content, "Show other quests", "CheckButton"))
quests:Click(); assert(BazGPSDB.compassShowQuests == false)
for _, label in ipairs({"Flight masters", "Dungeon entrances", "Guard directions", "Profession trainers", "Mailboxes"}) do
    local control = assert(FindControl(panel.content, label, "CheckButton"))
    assert(not control:GetChecked()); control:Click(); assert(control:GetChecked()); control:Click()
end
local placesRange = assert(FindControl(panel.content, "Tracking range (yards)", "Slider"))
placesRange:SetValue(2500); assert(BazGPSDB.compassPlaceRange == 2500)
local savedWidth = BazGPSDB.compassWidth
panel:OnRefresh()
assert(BazGPSDB.compassWidth == savedWidth)
BazGPS:OpenOptionsPanel("BazGPS-Map")
assert(panel.activeKey == "BazGPS-Map")
local terrain = assert(FindControl(panel.content, "Smooth terrain map", "CheckButton"))
assert(terrain:GetChecked())
terrain:Click(); assert(not BazGPSDB.terrainMap)
terrain:Click(); assert(BazGPSDB.terrainMap)
local reveal = assert(FindControl(panel.content, "Remove fog of war", "CheckButton"))
assert(not reveal:GetChecked())
reveal:Click(); assert(BazGPSDB.removeFogOfWar)
reveal:Click(); assert(not BazGPSDB.removeFogOfWar)
BazGPS:OpenOptionsPanel("BazGPS-Integrations")
local tomtom = assert(FindControl(panel.content, "Use BazGPS for TomTom's arrow", "CheckButton"))
tomtom:Click()
assert(BazGPSDB.tomtom == true)
BazGPS:OpenOptionsPanel("UserGuide_BazGPS")
local manual = BazGPS:GetSettingsCanvas("UserManual")
assert(manual.activeKey == "UserGuide_BazGPS" and manual:IsShown())
assert(manual.content._renderTarget:GetHeight() > 550)
assert(categories[1]:GetName() == "BazGPS")
assert(categories[1]:GetSubcategories()[1]:GetName() == "User Manual")
-- Slash changes are reflected when the same tab is opened again.
BazGPS:Command("arrow")
BazGPS:OpenOptionsPanel("BazGPS-Arrow")
assert(FindControl(panel.content, "Show navigation arrow", "CheckButton"):GetChecked() == true)
BazGPS:Command("compass")
BazGPS:OpenCopyDialog({onAccept=function(text) assert(text=='/way 20 30'); pasteAccepted=true end})
assert(BazGPS.pasteWindow.bazClose and BazGPS.pasteWindow.NineSlice.layoutName=='ButtonFrameTemplateNoPortrait')
BazGPS.pasteWindow.edit:SetText('/way 20 30')
for _, frame in ipairs(SettingsTestFrames) do
    if frame.template == 'UIPanelButtonTemplate' and frame.text == 'Add waypoints' then frame:Click() end
end
assert(pasteAccepted and not BazGPS.pasteWindow:IsShown())
local priorSettings = Settings
Settings = nil
BazGPS:ShowOptions()
assert(BazGPS.settingsWindow:IsShown() and BazGPS.settingsWindow.bazClose)
BazGPS.settingsWindow.manual:Click()
assert(BazGPS.settingsWindow.moduleKey == "UserManual")
BazGPS.settingsWindow.manual:Click()
assert(BazGPS.settingsWindow.moduleKey == "BazGPS")
BazGPS.settingsWindow:Hide()
Settings = priorSettings
'''
rt.execute("aps=BazGPS:GetModule('GPS')")
rt.execute(ui)
print("PASS: shared settings tabs, native callbacks, manual, saved values, fallback and paste dialog")

# Model MapCanvas's data-provider/pin protocol and consumable click handlers.
# Exercise the built addon with a load-on-demand map, never replacing the
# client's mouse scripts or another provider's pin pool.
rt.execute('''
    local shift,control,alt=false,false,false
    IsShiftKeyDown=function() return shift end
    IsControlKeyDown=function() return control end
    IsAltKeyDown=function() return alt end
    GameTooltip={Hide=function() end}
    MouseIsOver=nil -- The Forever client has no legacy global hover helper.
    function CreateFromMixins(...)
        local object={}
        for i=1,select('#',...) do for k,v in pairs(select(i,...)) do object[k]=v end end
        return object
    end
    MapCanvasDataProviderMixin={}
    MapCanvasPinMixin={}
    local map={id=37,pins={},handlers={},fallbacks=0,removals=0}
    function map:GetMapID() return self.id end
    function map:AddDataProvider(provider) self.provider=provider end
    function map:RemoveAllPinsByTemplate(template)
        assert(template=='BazGPSMapPinTemplate')
        self.pins={}; self.removals=self.removals+1
    end
    local pinBase={
        SetScalingLimits=function() end,UseFrameLevelType=function() end,
        SetPosition=function(self,x,y) self.x=x;self.y=y end,
        IsShown=function() return true end,
        IsMouseOver=function(self) return self.hovered or false end,
    }
    function map:AcquirePin(template,point,x,y,active)
        assert(template=='BazGPSMapPinTemplate')
        local pin=CreateFromMixins(pinBase,BazGPSMapPinMixin)
        pin.Icon=CreateFrame():CreateTexture()
        pin.OuterGlow=CreateFrame():CreateTexture()
        pin.InnerGlow=CreateFrame():CreateTexture()
        pin:OnLoad(); pin:OnAcquired(point,x,y,active)
        self.pins[#self.pins+1]=pin
        return pin
    end
    function map:AddCanvasClickHandler(fn,priority)
        self.handlers[#self.handlers+1]={fn=fn,priority=priority}
    end
    function map:Click(button,x,y)
        for _,handler in ipairs(self.handlers) do if handler.fn(self,button,x,y) then return true end end
        self.fallbacks=self.fallbacks+1
        return false
    end
    WorldMapFrame=map
    BazGPS:AttachWorldMap(); BazGPS:AttachWorldMap()
    assert(#map.handlers==1 and BazGPS.pinProvider)
    local module=BazGPS:GetModule('GPS')
    module:WayCommand('reset all')
    local count=#module:WaypointStore().points
    assert(not map:Click('RightButton',.3,.4))
    shift=true
    assert(not map:Click('LeftButton',.3,.4))
    assert(map:Click('RightButton',.3,.4))
    local editor=BazGPS.pinEditor
    assert(editor:IsShown() and #module:WaypointStore().points==count)
    editor.cancel:Click()
    assert(#module:WaypointStore().points==count)
    assert(map:Click('RightButton',.3,.4))
    editor.edit:SetText('Camp')
    editor.icons[1]:Click()
    editor.track:Click()
    local point=BazGPS:GetActiveWaypoint()
    assert(point.title=='Camp' and point.icon==1)
    local pooled=map.pins[1]
    assert(pooled.InnerGlow:IsShown() and pooled.OuterGlow:IsShown())
    assert(pooled.InnerGlow.texture==pooled.Icon.texture and pooled.OuterGlow.texture==pooled.Icon.texture)
    assert(map.pins[1].Icon.texture==BazGPS.PinIconTexture(1))
    assert(module.displayTarget.pinIcon==1)
    assert(#module:WaypointStore().points==count+1)
    assert(point.map==37 and point.x==.3 and point.y==.4)
    assert(#map.pins==1 and map.pins[1].point==point)
    assert(map.fallbacks==2)
    assert(not map:Click('RightButton',-0.1,.4))
    control=true; assert(not map:Click('RightButton',.3,.4)); control=false
    alt=true; assert(not map:Click('RightButton',.3,.4)); alt=false
    assert(#module:WaypointStore().points==count+1)
    -- An ordinary command adds a map pin; a pin click selects that exact
    -- saved destination, without duplicating it or changing its coordinates.
    assert(map:Click('RightButton',.6,.7))
    editor.edit:SetText('Other')
    editor.icons[8]:Click()
    editor.save:Click()
    assert(module:GetActiveWaypoint()==point and module:WaypointStore().points[2].icon==8)
    assert(not map.pins[2].InnerGlow:IsShown() and not map.pins[2].OuterGlow:IsShown())
    assert(map.pins[2].Icon.texture==BazGPS.PinIconTexture(8))
    pooled:OnAcquired(map.pins[2].point,.6,.7,true)
    assert(pooled.InnerGlow.texture==BazGPS.PinIconTexture(8) and pooled.OuterGlow.texture==pooled.InnerGlow.texture)
    pooled:OnAcquired({map=37,x=.6,y=.7},.6,.7,true)
    assert(not pooled.InnerGlow:IsShown() and not pooled.OuterGlow:IsShown())
    assert(#map.pins==2)
    map.pins[1]:OnMouseClickAction('LeftButton')
    assert(BazGPS:GetActiveWaypoint()==point and #map.pins==2)
    local removals=map.removals
    module:RefreshNavigation(); module:RefreshNavigation()
    assert(map.removals==removals)
    -- Menu callbacks capture saved destinations, not pooled frame contents.
    local menu
    MenuUtil={CreateContextMenu=function(anchor,builder)
        menu={anchor=anchor,buttons={}}
        local root={CreateTitle=function(_,text) menu.title=text end,CreateDivider=function() end,
            CreateButton=function(_,text,callback) menu.buttons[text]=callback end}
        builder(anchor,root)
    end}
    shift=false; map.pins[1].hovered=true
    assert(map:Click('RightButton',.3,.4))
    assert(menu.title==point.title and menu.buttons['Edit pin...'] and menu.buttons['Stop tracking'])
    local anchor=menu.anchor
    anchor.point=module:WaypointStore().points[2]
    menu.buttons['Edit pin...']()
    assert(BazGPS.pinEditor.point==point)
    local original=point.title
    BazGPS.pinEditor.edit:SetText('Canceled name')
    BazGPS.pinEditor.cancel.scripts.OnClick()
    assert(point.title==original and BazGPS.pinEditor.point==nil)
    menu.buttons['Edit pin...']()
    BazGPS.pinEditor.edit:SetText('   ')
    BazGPS.pinEditor.save.scripts.OnClick()
    assert(point.title==original and BazGPS.pinEditor:IsShown() and BazGPS.pinEditor.error.text~='')
    BazGPS.pinEditor.edit:SetText('  Ore route  ')
    editor.icons[3]:Click()
    BazGPS.pinEditor.edit.scripts.OnEnterPressed()
    assert(point.title=='Ore route' and point.icon==3 and not BazGPS.pinEditor:IsShown())
    assert(module.frame.title.text=='Ore route' and map.pins[1].point.title=='Ore route')
    assert(point.x==.3 and point.y==.4 and #module:WaypointStore().points==2)
    menu.buttons['Stop tracking'](); assert(BazGPS:GetActiveWaypoint()==nil)
    assert(#module:WaypointStore().points==2)
    menu.buttons.Track(); assert(BazGPS:GetActiveWaypoint()==point)
    -- The editor also supplies options if native menus are unavailable.
    MenuUtil=nil
    BazGPS:OpenPinMenu(point,map.pins[1]); assert(BazGPS.pinEditor.point==point)
    BazGPS.pinEditor.edit.scripts.OnEscapePressed()
    assert(point.title=='Ore route' and not BazGPS.pinEditor:IsShown())
    shift=true
    map.pins[1].hovered=true
    assert(map:Click('RightButton',.3,.4))
    local ok= BazGPS:RenameMapPin(point,'Deleted pin')
    assert(not ok)
    assert(#module:WaypointStore().points==1 and #map.pins==1)
    map.id=52; map.provider:RefreshAllData(); assert(#map.pins==0)
    -- A client's map projection exposes the same point on a parent map.
    C_Map.GetMapPosFromWorldPos=function(_,_,mapID) return mapID,CreateVector2D(.2,.25) end
    map.id=947; map.provider:RefreshAllData()
    assert(#map.pins==1 and map.pins[1].x==.2 and map.pins[1].y==.25)
    C_Map.GetMapPosFromWorldPos=function(_,_,mapID) return mapID,CreateVector2D(2,.25) end
    map.provider:RefreshAllData(); assert(#map.pins==0)
    C_Map.GetMapPosFromWorldPos=nil
    map.id=37; map.provider:RefreshAllData(); assert(#map.pins==1)
    local toggle
    for _,entry in ipairs(BazGPS.settingsSpec.entries) do if entry.key=='mapPins' then toggle=entry end end
    toggle.set(nil,false)
    assert(#map.pins==0 and not map:Click('RightButton',.5,.5))
    assert(#module:WaypointStore().points==1)
    toggle.set(nil,true); assert(#map.pins==1)
    local saved=BazGPSDB.waypointSets
    map.provider:RemoveAllData(); map.provider:OnShow()
    assert(#map.pins==1 and BazGPSDB.waypointSets==saved)
''')
print("PASS: map pins, naming, menu/editor callbacks, retarget/removal, projection and settings")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture)
rt.execute('''
    local Frame=getmetatable(CreateFrame()).__index
    function Frame:SetColorTexture(...) self.color={...} end
    function Frame:SetRotation(angle) self.rotation=angle end
    function Frame:SetShown(shown) if shown then self:Show() else self:Hide() end end
    local facing,shift=0,false
    GetPlayerFacing=function() return facing end
    IsShiftKeyDown=function() return shift end
    issecretvalue=function(value) return value==12345 end
    local module=BazGPS:GetModule('GPS')
    assert(not BazGPS.compassFrame and BazGPSDB.compass==false)
    SlashCmdList.BAZGPS('compass')
    local compass=BazGPS.compassFrame
    assert(compass:IsShown() and compass:GetWidth()==420 and not compass.mouse)
    assert(compass.rule.height==2 and compass.rule.width==420)
    assert(compass.ticks[1].label.text=='N' and math.abs(compass.ticks[1].point[4])<.00001)
    assert(math.abs(compass.ticks[7].point[4]+210)<.00001)
    assert(math.abs(compass.ticks[19].point[4]-210)<.00001)
    module.displayTarget={title='East target',bearing=math.pi*1.5,distance=125}
    BazGPS:UpdateCompass(0)
    assert(compass.marker.shown and math.abs(compass.marker.point[4]-210)<.00001)
    assert(compass.title.text=='East target  ·  125 yd')
    facing=math.pi*1.5; BazGPS:UpdateCompass(0)
    assert(math.abs(compass.marker.point[4])<.00001)
    facing=math.rad(10); module.displayTarget.bearing=math.rad(350)
    BazGPS:UpdateCompass(0)
    assert(math.abs(compass.marker.point[4]-420/9)<.00001)
    facing=0; module.displayTarget.bearing=math.pi
    BazGPS:UpdateCompass(0)
    assert(not compass.marker:IsShown() and compass.title.text:find('behind',1,true))
    BazGPSDB.compassOffscreenMarkers=true; BazGPS:UpdateCompass(0)
    assert(compass.marker:IsShown() and math.abs(compass.marker.point[4])==210)
    module.displayTarget={title='Guide',angle=.5}
    BazGPS:UpdateCompass(0)
    assert(compass.marker.point[4]<0)
    module.displayTarget={title='Unavailable',distance=12345,angle=12345}
    BazGPS:UpdateCompass(0)
    assert(not compass.marker.shown and compass.title.text=='Unavailable')
    facing=12345; BazGPS:UpdateCompass(0) -- no protected arithmetic
    facing=0; module.displayTarget=nil; BazGPS:UpdateCompass(0)
    assert(compass:IsShown() and not compass.marker.shown and compass.title.text=='')
    SlashCmdList.BAZGPS('arrow')
    assert(module.frame.alpha==0 and not module.frame.mouse and not module.frame.clearButton:IsShown() and compass:IsShown())
    shift=true; module.frame.scripts.OnEvent(module.frame)
    assert(not module.frame.mouse)
    compass.scripts.OnEvent(compass, "MODIFIER_STATE_CHANGED")
    assert(compass.mouse and compass.movable)
    compass.scripts.OnDragStart(compass)
    assert(compass.dragging and BazGPSDB.compassLocked)
    shift=false
    compass.scripts.OnEvent(compass, "MODIFIER_STATE_CHANGED")
    assert(compass.dragging)
    compass.scripts.OnDragStop(compass)
    assert(not compass.dragging and not compass.mouse and BazGPSDB.compassLocked)
    BazGPSDB.compassLocked=false; BazGPS:ApplyCompassSettings()
    shift=false
    assert(compass.mouse and compass.movable)
    compass.scripts.OnDragStart(compass)
    assert(compass.dragging)
    compass:SetPoint('CENTER',UIParent,'CENTER',18,24)
    compass.scripts.OnDragStop(compass)
    assert(BazGPSDB.compassPosition.x==18 and BazGPSDB.compassPosition.y==24)
    assert(compass.mouse) -- Ordinary left-drag, with no modifier required.
    BazGPSDB.compassWidth=600; BazGPS:ApplyCompassSettings()
    assert(compass.width==600 and compass.point[4]==18)
    local x,y=compass:GetCenter()
    BazGPSDB.compassScale=1.5; BazGPS:ApplyCompassSettings()
    local sx,sy=compass:GetCenter()
    assert(math.abs(sx*1.5-x)<.00001 and math.abs(sy*1.5-y)<.00001)
    assert(compass:GetScale()==1.5)
    compass.scripts.OnDragStart(compass)
    compass:SetPoint('CENTER',UIParent,'CENTER',20,30)
    BazGPSDB.compassLocked=true; BazGPS:ApplyCompassSettings()
    assert(not compass.dragging and not compass.mouse and not compass.movable)
    assert(BazGPSDB.compassPosition.x==30 and BazGPSDB.compassPosition.y==45)
    assert(compass.point[4]==20 and compass.point[5]==30)
    BazGPSDB.compassLocked=false; BazGPS:ApplyCompassSettings()
    compass.scripts.OnDragStart(compass)
    SlashCmdList.BAZGPS('compass'); assert(not compass:IsShown())
    assert(not compass.dragging and not compass.mouse)
    SlashCmdList.BAZGPS('compass'); assert(compass.mouse and compass:GetScale()==1.5)
    for _,entry in ipairs(BazGPS.settingsSpec.entries) do
        if entry.key=='resetCompass' then entry.func() end
    end
    assert(BazGPSDB.compassPosition==nil and compass.point[1]=='TOP' and compass.point[5]==-95/1.5)
    SlashCmdList.BAZGPS('arrow'); assert(module.frame.alpha==1)
''')
print("PASS: compass headings, drag/lock, scale without drift, reset and independent toggles")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture)
rt.execute(r'''
    local module=BazGPS:GetModule('GPS')
    local Frame=getmetatable(CreateFrame()).__index
    function Frame:SetAtlas(name) self.atlas=name end
    C_Texture={GetAtlasInfo=function(name)
        return {width=name=='Waypoint-MapPin-Tracked' and 20 or 24,height=24}
    end}
    SlashCmdList.BAZGPS('compass')
    local frame=BazGPS.compassFrame
    assert(frame.endcapLeft.atlas=='Minimal_SliderBar_Button_Left')
    assert(frame.endcapRight.atlas=='Minimal_SliderBar_Button_Right')
    assert(frame.endcapLeft.point[2]==frame.rule and frame.endcapRight.point[2]==frame.rule)
    module:AddWaypoint(37,.5,.4,'Named pin')
    BazGPS:UpdateCompass(.2)
    assert(frame.marker.icon.atlas=='Waypoint-MapPin-Tracked' and not frame.marker.badge:IsShown())
    assert(frame.marker.icon:GetWidth()/frame.marker.icon:GetHeight()==20/24)
    local complete=false
    C_QuestLog.IsComplete=function() return complete end
    module:TrackQuest(7,true)
    assert(module.displayTarget.questID==7)
    BazGPS:UpdateCompass(.2)
    assert(frame.marker.badge.atlas=='Quest-In-Progress-Icon-Brown')
    complete=true; BazGPS:UpdateCompass(.2)
    assert(frame.marker.badge.atlas=='UI-QuestIcon-TurnIn-Normal')
    -- The native POI template may load later; it takes over when available.
    POIButtonMixin={}
    POIButtonUtil={Style={QuestInProgress=2,QuestComplete=3}}
    local create=CreateFrame
    function CreateFrame(kind,name,parent,template)
        local f=create(kind,name,parent,template)
        if template=='POIButtonTemplate' then
            function f:SetQuestID(id) self.quest=id end
            function f:SetStyle(style) self.style=style end
            function f:SetSelected(selected) self.selected=selected end
            function f:UpdateButtonStyle() self.updates=(self.updates or 0)+1 end
        end
        return f
    end
    BazGPS:UpdateCompass(.2)
    local poi=assert(frame.marker.poi)
    assert(poi.quest==7 and poi.style==3 and poi.selected and not poi.mouse)
    complete=false; BazGPS:UpdateCompass(.2)
    assert(poi.style==2 and not frame.marker.icon:IsShown())
    module:AddWaypoint(37,.6,.5,'Another pin'); BazGPS:UpdateCompass(.2)
    assert(not poi:IsShown() and frame.marker.icon:IsShown())
    assert(frame.marker.icon.atlas=='Waypoint-MapPin-Tracked')
    C_Texture.GetAtlasInfo=function() return nil end
    local fallback=BazGPS:CreateCompassMarker(frame)
    BazGPS:UpdateCompassMarker(fallback,{title='Fallback pin'},0)
    assert(fallback.icon.texture==[[Interface\Buttons\ActionBarFlyoutButton]])
    -- Font changes apply to existing, changing and lazily created labels.
    BazGPSDB.fontFace='game'; BazGPSDB.fontSize=20; BazGPSDB.fontOutline='THICKOUTLINE'
    BazGPS:ApplyFontSettings()
    module:RefreshNavigation()
    for _, text in ipairs({module.frame.title,module.frame.detail,frame.title,frame.ticks[1].label}) do
        local face,size,flags=text:GetFont()
        assert(face==[[Fonts\FRIZQT__.TTF]] and size==20 and flags=='THICKOUTLINE')
    end
    local ownTheme=BazGPS.Skin.Theme
    local previous=ownTheme.FaceFor
    ownTheme.FaceFor=function(text) return text=='Foreign name' and [[Fonts\ARIALN.TTF]] or previous(text) end
    frame.title:SetText('Foreign name'); assert(frame.title:GetFont()==[[Fonts\ARIALN.TTF]])
    frame.title:SetText('Home'); assert(frame.title:GetFont()==[[Fonts\FRIZQT__.TTF]])
    ownTheme.FaceFor=previous
    assert(BazBars.sentinel and BazUIDB.sentinel)
''')
print("PASS: Blizzard waypoint/quest icons, quest state changes, endcaps and display font updates")

rt.execute('''
    local Frame=getmetatable(CreateFrame()).__index
    local combat=false
    InCombatLockdown=function() return combat end
    local calls={hide=0,show=0}
    MinimapCluster=CreateFrame('Frame')
    local cluster=MinimapCluster
    function cluster:HideBase() assert(not combat); calls.hide=calls.hide+1; Frame.Hide(self) end
    function cluster:ShowBase() assert(not combat); calls.show=calls.show+1; Frame.Show(self) end
    function cluster:Hide() error('Edit Mode override should not be called') end
    function cluster:Show() error('Edit Mode override should not be called') end
    securecallfunction=function(fn,...) return fn(...) end
    local toggle
    for _,entry in ipairs(BazGPS.settingsSpec.entries) do if entry.key=='hideMinimap' then toggle=entry end end
    assert(toggle.get()==false)
    BazGPS:ApplyMinimapVisibility()
    assert(cluster:IsShown() and calls.hide==0 and calls.show==0)
    toggle.set(nil,true); assert(not cluster:IsShown())
    cluster:ShowBase(); assert(not cluster:IsShown()) -- Native re-show stays suppressed.
    toggle.set(nil,false); assert(cluster:IsShown())
    combat=true; toggle.set(nil,true)
    assert(cluster:IsShown() and BazGPS.minimapPending)
    combat=false; BazGPS.minimapEvents.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
    assert(not cluster:IsShown() and not BazGPS.minimapPending)
    combat=true; toggle.set(nil,false)
    assert(not cluster:IsShown())
    combat=false; BazGPS.minimapEvents.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
    assert(cluster:IsShown())
    -- A cluster already hidden by another owner stays hidden.
    cluster:HideBase(); toggle.set(nil,true); toggle.set(nil,false)
    assert(not cluster:IsShown())
    -- A deferred request uses the latest setting, not the first request.
    cluster:ShowBase(); combat=true; toggle.set(nil,true); toggle.set(nil,false)
    combat=false; BazGPS.minimapEvents.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
    assert(cluster:IsShown())
    MinimapCluster=nil; toggle.set(nil,true)
    MinimapCluster=CreateFrame('Frame')
    BazGPS.minimapEvents.scripts.OnEvent(nil,'ADDON_LOADED')
    assert(not MinimapCluster:IsShown())
    toggle.set(nil,false); assert(MinimapCluster:IsShown())
''')
print("PASS: minimap opt-in, restore, native re-show, combat deferral and late loading")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture)
rt.execute((ROOT / "tests/test_zone_text.lua").read_text(encoding="utf-8"))
print("PASS: zone and subzone overlap, captions, scale, dragging, fade recovery, visibility and secure actions")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture)
rt.execute((ROOT / "tests/test_compass.lua").read_text(encoding="utf-8"))
print("PASS: centered scaling/vertical drag, all-log quest tooltips/clustering, corpse priority/restoration")

for client in ("1.60.1",):
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.globals().clientVersion = client
    rt.execute(fixture)
    rt.execute((ROOT / "tests/test_compass_actions.lua").read_text(encoding="utf-8"))
    print(f"PASS: {client} compass selection, frozen group choices, place projection, pin reuse, drag, pooling and routing")

for client in ("1.60.1",):
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.globals().clientVersion = client
    rt.execute(fixture)
    rt.execute((ROOT / "tests/test_places.lua").read_text(encoding="utf-8"))
    print(f"PASS: {client} places filters, faction/continent/range checks, native icons, service memory, clustering and navigation isolation")
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.globals().clientVersion = client
    rt.execute(fixture)
    rt.execute((ROOT / "tests/test_compass_tracking.lua").read_text(encoding="utf-8"))
    print(f"PASS: {client} tracking menu, quest scopes, unlearned flights, Forever services, distance limits and saved-pin identity")

for client in ("1.60.1",):
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.globals().clientVersion = client
    rt.execute(fixture)
    rt.execute((ROOT / "tests/test_worldmap.lua").read_text(encoding="utf-8"))
    print(f"PASS: {client} uninitialized map startup, repeated loads, terrain mapping/pooling, anchored zoom, native restore, combat deferral and map changes")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture.replace("BazGPS:Initialize()", "BazGPSDB={terrainMap=false,removeFogOfWar=true}; BazGPS:Initialize()"))
rt.execute("assert(BazGPSDB.terrainMap==false and BazGPSDB.removeFogOfWar==true)")
print("PASS: saved map preferences survive the new terrain default")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture)
rt.execute((ROOT / "tests/test_routes.lua").read_text(encoding="utf-8"))
print("PASS: Forever route controller, cooldown/preferences, pin preservation, cancellation, shared UI and fallback")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture)
rt.execute((ROOT / "tests/test_route_map.lua").read_text(encoding="utf-8"))
print("PASS: map route geometry, layers, clipping, zoom, progress, animations; directions scrolling, collapse, resize, selection, lifecycle and pooling")

rt = LuaRuntime(unpack_returned_tuples=True)
rt.execute(fixture)
rt.execute((ROOT / "tests/test_route_minimap.lua").read_text(encoding="utf-8"))
print("PASS: minimap route projection, zoom, rotation, masks, player clearance, toggle, progress, lifecycle, combat and bounded pools")

from routes_engine import run as validate_route_engine
validate_route_engine()
