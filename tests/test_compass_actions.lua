local gps = BazGPS:GetModule('GPS')
local function setting(key,value)
    for _,e in ipairs(BazGPS.settingsSpec.entries) do if e.key==key then e.set(nil,value); return end end
end
setting('compass',true)
local frame = BazGPS.compassFrame
local function marker(targets)
    local m = BazGPS:CreateCompassMarker(frame); m.tooltipTargets=targets; return m
end
-- Hover details stay docked, bounded and independent of the shared tooltip.
local originalTooltip=GameTooltip
GameTooltip={Hide=function() error('compass must not hide another UI tooltip') end}
local hover=marker({{questID=7,title='Hover quest',distance=42,selected=false}})
hover.scripts.OnEnter(hover); BazGPS:UpdateCompassPreview(.1)
assert(not BazGPS.compassPreview or not BazGPS.compassPreview:IsShown())
hover.scripts.OnLeave(hover); BazGPS:UpdateCompassPreview(.5)
assert(not BazGPS.compassPreview or not BazGPS.compassPreview:IsShown(), 'quick passes never show a card')
hover.scripts.OnEnter(hover); BazGPS:UpdateCompassPreview(.24)
assert(not BazGPS.compassPreview or not BazGPS.compassPreview:IsShown())
BazGPS:UpdateCompassPreview(.06)
local preview=BazGPS.compassPreview
assert(preview:IsShown() and preview.point[2]==frame and preview.point[3]=='BOTTOMLEFT' and not preview.mouse)
assert(preview.kind=='GameTooltip' and preview.template=='GameTooltipTemplate')
assert(preview:IsOwned(frame) and preview.ownerAnchor=='ANCHOR_NONE' and preview.lines[1]=='Hover quest')
local anchor=preview.point[2]
frame:SetScale(2); BazGPS:UpdateCompassPreview(.3)
assert(preview:GetScale()==1 and preview.point[2]==anchor, 'preview does not grow with compass scaling')
frame:SetScale(1)
local groupHover=marker({})
for i=1,64 do groupHover.tooltipTargets[i]={questID=i,title='Destination '..i,distance=i,selected=false,behind=true} end
groupHover.scripts.OnEnter(groupHover); hover.scripts.OnLeave(hover)
BazGPS:UpdateCompassPreview(.3)
assert(preview.lines[1]=='64 destinations\tBehind you')
assert(preview.lines[3]=='Destination 1\t1 yd' and preview.lines[#preview.lines]=='+61 more\tClick to choose')
local text=table.concat(preview.lines,'\n')
assert(select(2,text:gsub('Behind you',''))==1 and not text:find('Destination 4',1,true))
groupHover.tooltipTargets[1].behind=false
BazGPS:UpdateCompassPreview(.3)
assert(preview.lines[1]=='64 destinations\t' and select(2,table.concat(preview.lines):gsub('Behind you',''))==2)
assert(preview:GetHeight()<260, 'crowded directions cannot fill the screen')
groupHover.tooltipTargets={{questID=100,title='Changed group',selected=false}}
BazGPS:UpdateCompassPreview(.1)
assert(not preview:IsShown(), 'recycled markers restart the hover delay')
BazGPS:UpdateCompassPreview(.3); assert(preview.lines[1]=='Changed group')
local getBottom=frame.GetBottom; frame.GetBottom=function() return 10 end
BazGPS:UpdateCompassPreview(.3); assert(preview.point[1]=='BOTTOMLEFT' and preview.point[3]=='TOPLEFT')
frame.GetBottom=getBottom
local previewFrames=#SettingsTestFrames
for _=1,20 do BazGPS:UpdateCompassPreview(.3) end
assert(#SettingsTestFrames==previewFrames)
groupHover:Click(); assert(not preview:IsShown() and not BazGPS.compassHover)
hover.scripts.OnEnter(hover); BazGPS:UpdateCompassPreview(.3)
frame:Hide(); assert(not preview:IsShown() and not BazGPS.compassHover); frame:Show()
GameTooltip=originalTooltip

local one = marker({{questID=7,title='Quest seven',selected=false}})
local selected = gps:AddWaypoint(37,.3,.2,'Old pin')
one:Click()
assert(gps.questID==7 and gps.questExplicit and not gps:GetActiveWaypoint())
gps:FollowSuperTrackedQuest(7)
assert(gps.questExplicit and C_SuperTrack.GetSuperTrackedQuestID()==7, 'native and compass selection agree')

local group = marker({{questID=8,title='Eight',distance=430,selected=false},{questID=9,title='Nine',selected=false}})
frame:SetScale(2)
group:Click()
local picker = BazGPS.compassPicker
assert(picker:IsShown() and #picker.rows==2 and gps.questID==7)
assert(picker.template=='ButtonFrameTemplate' and picker.noPortrait and picker.noButtonBar)
assert(picker:GetEffectiveScale()==UIParent:GetEffectiveScale() and picker.point[2]==frame)
assert(picker.bar.template=='MinimalScrollBar' and not picker.bar:IsShown())
local row=picker.rows[1]
assert(not row.template and row.title:GetText()=='Eight' and row.category:GetText()=='Quest' and row.distance:GetText()=='430 yd')
assert(not row.bg:IsShown())
row.scripts.OnEnter(row); assert(row.hover:IsShown())
row.scripts.OnLeave(row); assert(not row.hover:IsShown())
local smallHeight=picker:GetHeight()
picker.CloseButton:Click(); assert(not picker:IsShown() and gps.questID==7)
frame:SetScale(1)
frame.GetBottom=function() return 8 end
group:Click()
assert(picker.point[1]=='BOTTOM' and picker.point[3]=='TOP' and picker:GetHeight()==smallHeight)
frame.GetBottom=getBottom
frame:Hide(); assert(not picker:IsShown()); frame:Show()
group:Click()
one.scripts.OnEnter(one); BazGPS:UpdateCompassPreview(.3)
assert(not BazGPS.compassPreview:IsShown(), 'the picker suppresses hover previews')
group.tooltipTargets[2].questID=10
group.tooltipTargets={{questID=11,title='Eleven'}}
picker.rows[2]:Click()
assert(gps.questID==9 and not picker:IsShown(), 'open choices do not follow changing pooled markers')
group:Click(); assert(gps.questID==11, 'single targets route directly')

local flight = marker({{map=37,x=.6,y=.4,title='Flight master',placeKind='flight',selected=false}})
flight:Click()
local destination=gps:GetActiveWaypoint()
assert(destination.title=='Flight master' and gps.questID==nil and not gps.navigationMuted)
local count=#gps:WaypointStore().points
flight:Click(); assert(gps:GetActiveWaypoint()==destination and #gps:WaypointStore().points==count)

local oldProjection=C_Map.GetMapPosFromWorldPos
C_Map.GetMapPosFromWorldPos=function(instance,world,hint)
    assert(instance==0)
    if hint==37 then return 37,CreateVector2D(1.8,-.2) end
    return 947,CreateVector2D(.3,.4)
end
local entrance = marker({{title='World entrance',instance=0,north=50,west=60,selected=false}})
entrance:Click()
assert(gps:GetActiveWaypoint().map==947 and gps:GetActiveWaypoint().x==.3)
C_Map.GetMapPosFromWorldPos=function() error('unavailable') end
local before=gps:GetActiveWaypoint()
entrance:Click(); assert(gps:GetActiveWaypoint()==before, 'failed projection preserves the destination')
C_Map.GetMapPosFromWorldPos=oldProjection

-- Choosing the original destination from an overlap never saves an intermediate leg.
local primary=marker({{title='Original destination',point=selected,selected=true}, {questID=8,title='Other quest'}})
primary:Click(); selected.x=.9
assert(picker.rows[1].bg:IsShown())
picker.rows[1]:Click()
assert(gps:GetActiveWaypoint().x==.3, 'saved-pin choice snapshots its coordinates')
local corpse=marker({{corpse=true,title='Corpse',selected=true}})
before=gps:GetActiveWaypoint(); corpse:Click(); assert(gps:GetActiveWaypoint()==before)

-- Dragging an unlocked icon moves the compass without selecting it.
setting('compassLocked',false)
one.scripts.OnMouseDown(one); one.scripts.OnDragStart(one)
assert(frame.dragging)
one.scripts.OnDragStop(one); one:Click()
assert(not frame.dragging and gps:GetActiveWaypoint()==before)
one.scripts.OnMouseDown(one); one:Click(); assert(gps.questID==7)
setting('compassLocked',true)
assert(not frame.mouse and one.mouse and not one.propagateClicks)

local choices={}; for i=1,30 do choices[i]={questID=i,title='Quest '..i} end
group.tooltipTargets=choices; group:Click()
assert(picker:GetHeight()<=200 and picker.bar:IsShown() and picker.scroll:GetVerticalScrollRange()>0)
picker.bar:SetScrollPercentage(1)
assert(picker.scroll:GetVerticalScroll()==picker.scroll:GetVerticalScrollRange())
picker.bar:SetScrollPercentage(0)
picker.scroll.scripts.OnMouseWheel(picker.scroll,-30)
assert(picker.scroll:GetVerticalScroll()>0)
local frames=#SettingsTestFrames
for _=1,10 do group:Click() end
assert(#SettingsTestFrames==frames, 'choice buttons are pooled')
group.tooltipTargets={choices[1],choices[2]}; group:Click()
assert(not picker.rows[3]:IsShown() and not picker.bar:IsShown() and picker.scroll:GetVerticalScroll()==0)
choices[1].title=string.rep('Long destination name ',4)
group:Click()
assert(picker.rows[1]:GetHeight()>picker.rows[2]:GetHeight() and picker:GetHeight()>smallHeight)

if BazGPS.Routes then
    setting('routesEnabled',true)
    flight:Click()
    assert(BazGPS.Routes.point.title=='Flight master' and BazGPS.Routes.worker,
        'Forever compass selection starts the real route controller')
else
    assert(BazGPS.Routes==nil, 'Retail clicks retain direct guidance without route UI')
end
