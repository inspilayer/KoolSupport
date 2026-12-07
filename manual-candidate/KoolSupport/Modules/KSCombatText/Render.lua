-- KS Combat Text visual layer: five movable lanes and an optional native dock.
-- Text payloads are ONLY handed unchanged to native FontString:SetText.
local S=KSCombatText
local KS=KoolSupport
local anchors,active,pools,elapsed,serial={}, {}, {},0,0
local nativeHandle,ticker,preview
local visibleScratch,placedScratch,collisionScratch,visibleDirty={},{},{},{}
local paletteOrder={incoming="incoming",heal="heal",notification="notification",target="target",periodic="target"}
local laneTitles={incoming="INCOMING DAMAGE",heal="HEALS",notification="NOTIFICATIONS",
 target="TARGET OBSERVED",periodic="DOTS / BLEEDS / POISONS",native="BLIZZARD TEXT DOCK"}
S.laneTitles=laneTitles

local function nativeFrame()
 return CombatText or CombatTextFrame
end
local oldPoints=nil
local oldFloating=nil
local changedFloating=false
local nativeMoved=false
-- Blizzard renders outgoing damage in world text, NOT the CombatText frame.
-- Forever exposes vertical world-text placement through these two CVars.
-- Native mode intentionally does not claim to restyle Blizzard fonts.
local WORLD_HIT="WorldTextScreenY_v2"
local WORLD_CRIT="WorldTextCritScreenY_v2"
local OUTGOING_CVARS={"floatingCombatTextCombatDamage_v2","floatingCombatTextCombatDamage","floatingCombatTextCombatLogPeriodicSpells","floatingCombatTextCombatLogPeriodicSpells_v2"}
local outgoingKey,outgoingBefore,outgoingChanged=nil,nil,false
local targetBaseline=nil
local targetMoved=false
local function getCvar(name)
 if C_CVar and type(C_CVar.GetCVar)=="function" then
  local ok,value=pcall(C_CVar.GetCVar,name)
  if ok then return value end
 end
 if type(GetCVar)=="function" then
  local ok,value=pcall(GetCVar,name)
  if ok then return value end
 end
 return nil
end
local function setCvar(name,value)
 if C_CVar and type(C_CVar.SetCVar)=="function" then
  return pcall(C_CVar.SetCVar,name,tostring(value))
 end
 if type(SetCVar)=="function" then return pcall(SetCVar,name,tostring(value)) end
 return false
end
function S:RestoreOutgoingVisibility()
 if KS:IsInCombat() then return false,"Wait until outside combat" end
 local savedOutgoing=self:Store().savedOutgoingV10 or {}
 local ok=true
 for key,value in pairs(savedOutgoing) do
  if setCvar(key,value) and getCvar(key)==value then savedOutgoing[key]=nil else ok=false end
 end
 outgoingChanged=next(savedOutgoing)~=nil
 return ok
end
function S:UpdateOutgoingVisibility()
 if KS:IsInCombat() then return false,"Change Blizzard damage visibility outside combat" end
 local db=self:Store()
 if not self:Enabled() or db.mode~="studio" then return self:RestoreOutgoingVisibility() end
 -- Personal mode has no attributable Studio damage feed; keep Blizzard output on.
 local desired=(db.showTarget and db.hideNativeOutgoing and db.lanes.target.enabled) and "0" or "1"
 db.savedOutgoingV10=db.savedOutgoingV10 or {}
 local savedOutgoing=db.savedOutgoingV10
 local found=false
 for _,key in ipairs(OUTGOING_CVARS) do
  local value=getCvar(key)
  if value~=nil and value~="" then
   if value~=desired then
    if savedOutgoing[key]==nil then savedOutgoing[key]=value end
    if setCvar(key,desired) and getCvar(key)==desired then found=true;outgoingKey=key end
   else found=true;outgoingKey=key end
  end
 end
 outgoingChanged=next(savedOutgoing)~=nil
 return found,not found and "Blizzard outgoing CVars unavailable or rejected" or nil
end
function S:ClearObservedText()
 for _,key in ipairs({"target","periodic"}) do
  for _,slot in ipairs(pools[key] or {}) do slot.active=false;slot.text:Hide() end
  visibleDirty[key]=true
 end
 self.recentTick=nil
end
function S:RestoreNativeTargetHeight()
 if not targetMoved then return true end
 if KS:IsInCombat() then return false,"Wait until outside combat" end
 if not targetBaseline then return false,"Target text defaults unavailable" end
 if not setCvar(WORLD_HIT,targetBaseline.hit) or
    not setCvar(WORLD_CRIT,targetBaseline.crit) then
  return false,"Could not restore target text height"
 end
 targetMoved=false
 targetBaseline=nil
 self:Store().native.targetSteps=0
 return true
end
function S:NativeTextStatus()
 local hit=getCvar(WORLD_HIT)
 local crit=getCvar(WORLD_CRIT)
 local damage=getCvar(outgoingKey or OUTGOING_CVARS[1])
 local height=hit~=nil and crit~=nil and "available" or "unavailable"
 return ("Target height CVars: %s | Outgoing Blizzard: %s | Self frame: %s"):format(
  height,damage==nil and "unavailable" or damage,
  self.nativeMoveStatus or "unverified")
end
function S:SetNativeTargetHeight(steps)
 if KS:IsInCombat() then return false,"Adjust Blizzard target text out of combat" end
 if type(steps)~="number" or steps~=math.floor(steps) or steps< -40 or steps>40 then
  return false,"Native target text height must be -40 through 40"
 end
 local rawHit,rawCrit=getCvar(WORLD_HIT),getCvar(WORLD_CRIT)
 local hit,crit=tonumber(rawHit),tonumber(rawCrit)
 if not hit or not crit then
  return false,"Forever's native outgoing target-height CVars are unavailable"
 end
 if steps==0 then
  self:Store().native.targetSteps=0
  return self:RestoreNativeTargetHeight()
 end
 if not targetBaseline then
  targetBaseline={hit=rawHit,crit=rawCrit}
 end
 -- 1 screen-height step = 0.002 of the client coordinate fraction.
 local diff=(steps-(self:Store().native.targetSteps or 0))*.002
 if not setCvar(WORLD_HIT,hit+diff) or not setCvar(WORLD_CRIT,crit+diff) then
  return false,"Forever rejected the target height change"
 end
 self:Store().native.targetSteps=steps
 targetMoved=true
 return true
end
function S:RestoreBlizzardAnchor()
 if not nativeMoved or KS:IsInCombat() then return false end
 local frame=nativeFrame()
 if not frame then return false end
 local ok=pcall(function()
  frame:ClearAllPoints()
  if oldPoints and #oldPoints>0 then
   for _,a in ipairs(oldPoints) do frame:SetPoint(a[1],a[2],a[3],a[4],a[5]) end
  else frame:SetPoint("CENTER",UIParent,"CENTER",0,0) end
 end)
 if ok then nativeMoved=false end
 return ok
end
function S:DockBlizzard()
 if KS:IsInCombat() then return false,"Blizzard frame can only move outside combat" end
 local frame=nativeFrame()
 if not frame or type(frame.SetPoint)~="function" or type(frame.GetPoint)~="function" then
  self.nativeMoveStatus="self frame unavailable (outgoing uses target CVars)"
  return false,"The Blizzard CombatText frame is unavailable on this client"
 end
 if not nativeMoved then
  oldPoints={}
  local ok,count=pcall(frame.GetNumPoints,frame)
  if not ok or type(count)~="number" then count=1 end
  for i=1,math.min(count,8) do
   local safe,a,b,c,d,e=pcall(frame.GetPoint,frame,i)
   if safe and a then oldPoints[#oldPoints+1]={a,b,c,d,e} end
  end
 end
 local db=self:Store()
 local ok=pcall(function()
  frame:ClearAllPoints()
  frame:SetPoint("CENTER",UIParent,"CENTER",db.native.x,db.native.y)
 end)
 if ok then nativeMoved=true;self.nativeMoveStatus="self frame moved";return true end
 self.nativeMoveStatus="self frame movement rejected"
 return false,"Forever blocked moving the Blizzard self-combat-text frame"
end
function S:RestoreBlizzardVisibility()
 if not changedFloating or KS:IsInCombat() then return false end
 if type(SetCVar)=="function" and oldFloating~=nil then
  local ok=pcall(SetCVar,"enableFloatingCombatText",oldFloating)
  if ok then changedFloating=false;return true end
 end
 return false
end
function S:UpdateBlizzardVisibility()
 local db=self:Store()
 if KS:IsInCombat() then return false,"Change Blizzard text outside combat" end
 if type(SetCVar)~="function" or type(GetCVar)~="function" then
  return false,"Forever does not expose Blizzard's floating-text CVar"
 end
 if db.nativeHidden and self:Enabled() and db.mode=="studio" and db.lanes.incoming.enabled and db.lanes.heal.enabled and db.lanes.notification.enabled then
  if not changedFloating then
   local ok,previous=pcall(GetCVar,"enableFloatingCombatText")
   if not ok then return false,"Could not read Blizzard's current setting" end
   oldFloating=previous
  end
  local ok=pcall(SetCVar,"enableFloatingCombatText","0")
  if ok then changedFloating=true;return true end
  return false,"Could not hide Blizzard's text"
 end
 return self:RestoreBlizzardVisibility()
end
local function fontFor(text,db,crit)
 local path=S:FontFor(db)
 local size=db.size*(crit and db.critScale or 1)
 local ok,res=pcall(text.SetFont,text,path,size,db.outline)
 if not ok or res==false then
  pcall(text.SetFont,text,STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,db.outline)
 end
end
-- Shared editor/render geometry. Values are UI units, never screen pixels.
-- Reserve room for critical text, outline, and animation scale.
local function laneGeometry(style,key)
 local peak=style.size*style.critScale*1.12
 if style.layout=="stream" then
  local textW=math.max(105,peak*3.4+16)
  local reach=math.max(style.speed,style.spread)+18
  -- Editor shows the nominal animation footprint, not the transient collision tail.
  return math.max(210,textW+2*reach+12),math.max(115,peak*1.18+2*reach+28),1,textW,peak,peak
 end
 local cols=style.limit>2 and 2 or 1
 local rows=math.ceil(style.limit/cols)
 local cellW=math.max(105,peak*3.4+16)
 local cellH=math.max(44,peak*1.18+12)
 local width=math.max(210,cols*cellW+12)
 local height=math.max(115,rows*cellH+28)
 return width,height,cols,cellW,cellH,peak
end
local function cellPosition(index,count,style)
 local width,height,cols,cellW,cellH,peak=laneGeometry(style)
 -- Center each occupied row, including a lone hit. Leave room for the editor label.
 local usedCols=math.min(cols,count)
 local rows=math.ceil(count/usedCols)
 local row=math.floor((index-1)/usedCols)
 local inRow=math.min(usedCols,count-row*usedCols)
 local col=(index-1)%usedCols
 local x=(col-(inRow-1)/2)*cellW
 local y=((rows-1)/2-row)*cellH-8
 local textW=cellW-20
 local freeX=(count==1 and width or cellW)
 local freeY=(count==1 and height-28 or cellH)
 return x,y,math.max(0,(freeX-textW)/2-4),math.max(0,(freeY-peak*1.18)/2-4),textW
end
local function orderedSlots(key)
 local visible=visibleScratch[key]
 if visible and not visibleDirty[key] then return visible end
 visible=visible or {};visibleScratch[key]=visible;visibleDirty[key]=false
 for i=#visible,1,-1 do visible[i]=nil end
 for _,slot in ipairs(pools[key] or {}) do
  if slot.active then visible[#visible+1]=slot end
 end
 if #visible>1 then table.sort(visible,function(a,b) return a.serial<b.serial end) end
 return visible
end
-- Collision geometry uses font settings only, never protected combat amounts or text measurements.
-- Oldest messages keep priority. New messages are displaced behind existing ones on the chosen axis.
function S:StreamPosition(style,slot,placed)
 local x,y,alpha,scale=self:Animation(style.pattern,slot.age,style.lifetime,style.speed,style.spread,slot.serial)
 local sx,sy=self:Animation(style.pattern,0,style.lifetime,style.speed,style.spread,slot.serial)
 x=x-sx; y=y-sy
 local jitter=(slot.serial%5-2)*math.min(4,style.spread/10)*math.min(1,slot.age/.22)
 x=x+jitter
 local horizontal=style.direction=="left" or style.direction=="right"
 local sign=(style.direction=="down" or style.direction=="left") and -1 or 1
 if horizontal then x,y=y*sign,x else y=y*sign end
 local peak=slot.base*math.min(scale,1.12)
 local w,h=math.max(24,peak*3.4),peak*1.18
 local axis=horizontal and x*sign or y*sign
 local cross=horizontal and y or x
 local half=(horizontal and w or h)/2
 local crossHalf=(horizontal and h or w)/2
 -- Monotonic backward displacement terminates even with mixed critical sizes.
 for pass=1,#placed+1 do
  local moved=false
  for _,other in ipairs(placed) do
   if math.abs(cross-other.cross)<crossHalf+other.crossHalf+style.spacing and
      math.abs(axis-other.axis)<half+other.half+style.spacing-.001 then
    axis=other.axis-other.half-half-style.spacing
    moved=true
   end
  end
  if not moved then break end
 end
 local i=#placed+1
 local cache=collisionScratch[placed]
 if not cache then cache={} end
 local entry=cache[i] or {};cache[i]=entry
 entry.axis,entry.cross,entry.half,entry.crossHalf=axis,cross,half,crossHalf
 placed[i]=entry
 if horizontal then x,y=axis*sign,cross else x,y=cross,axis*sign end
 return x,y,alpha,scale
end
local function placementScratch(key)
 local placed=placedScratch[key]
 if not placed then placed={};placedScratch[key]=placed;collisionScratch[placed]={} end
 for i=#placed,1,-1 do placed[i]=nil end
 return placed
end
local function placeSlot(key,slot,index,count,style,placed)
 if style.layout=="stream" then
  local dx,dy,a,z=S:StreamPosition(style,slot,placed)
  local _,_,_,textW=laneGeometry(style,key)
  local text=slot.text
  text:ClearAllPoints()
  text:SetPoint("CENTER",anchors[key],"CENTER",dx,dy)
  text:SetWidth(textW)
  text:SetAlpha(a*style.opacity)
  if text.SetTextHeight then pcall(text.SetTextHeight,text,slot.base*math.min(z,1.12)) end
  return
 end
 local x,y,alpha,scale=S:Animation(style.pattern,slot.age,style.lifetime,style.speed,style.spread,slot.serial)
 local cx,cy,mx,my,maxWidth=cellPosition(index,count,style)
 -- Compress the requested motion into the free space rather than letting it escape.
 local dx=x/(math.max(1,style.speed+style.spread))*mx
 local dy=y/math.max(1,style.speed)*my
 dx=math.max(-mx,math.min(mx,dx));dy=math.max(-my,math.min(my,dy))
 local text=slot.text
 text:ClearAllPoints()
 text:SetPoint("CENTER",anchors[key],"CENTER",cx+dx,cy+dy)
 text:SetWidth(maxWidth)
 text:SetAlpha(alpha*style.opacity)
 if text.SetTextHeight then pcall(text.SetTextHeight,text,slot.base*math.min(scale,1.12)) end
end
local function createAnchor(key)
 local frame=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
 frame:SetSize(210,115)
 frame:SetFrameStrata("HIGH")
 frame:SetClampedToScreen(true)
 frame:SetMovable(true)
 frame:EnableMouse(false)
 frame:RegisterForDrag("LeftButton")
 frame:SetPoint("CENTER",UIParent,"CENTER",0,0)
 if frame.SetBackdrop then
  frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",
    edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
  frame:SetBackdropColor(.05,.09,.11,.78)
  frame:SetBackdropBorderColor(.91,.71,.38,.92)
 end
 local caption=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
 caption:SetPoint("TOP",frame,"TOP",0,-10)
 caption:SetText("|cffffd87a"..laneTitles[key].."|r")
 frame.caption=caption
 frame:SetScript("OnDragStart",function(self)
  if not KS:IsInCombat() and S:Store().unlocked then self:StartMoving() end
 end)
 frame:SetScript("OnDragStop",function(self)
  self:StopMovingOrSizing()
  local cx,cy=self:GetCenter()
  local ux,uy=UIParent:GetCenter()
  if type(cx)=="number" and type(cy)=="number" and type(ux)=="number" and type(uy)=="number" then
   S:MoveLane(key,cx-ux,cy-uy)
  end
 end)
 return frame
end
function S:EnsureFrames()
 if self.framesReady then return true end
 if KS:IsInCombat() then return false end
 -- Preallocate entire pool OUTSIDE combat. Nothing is allocated in Queue.
 nativeHandle=createAnchor("native")
 nativeHandle:SetScript("OnDragStop",function(self)
  self:StopMovingOrSizing()
  local cx,cy=self:GetCenter()
  local ux,uy=UIParent:GetCenter()
  if type(cx)=="number" and type(cy)=="number" and
     type(ux)=="number" and type(uy)=="number" then S:MoveNative(cx-ux,cy-uy) end
 end)
 nativeHandle:Hide()
 for _,key in ipairs(self.LANES) do
  local anchor=createAnchor(key)
  anchors[key]=anchor
  pools[key]={};active[key]={}
 end
 -- Explicit constant avoids secret values controlling pool size.
 for _,key in ipairs(self.LANES) do
  for i=1,20 do
   local line=UIParent:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
   line:SetPoint("CENTER",anchors[key],"CENTER",0,0)
   if line.SetWordWrap then line:SetWordWrap(false) end
   line:SetJustifyH("CENTER")
   line:SetJustifyV("MIDDLE")
   line:Hide()
   pools[key][i]={text=line,active=false,age=0,serial=0}
  end
 end
 self.framesReady=true
 return true
end
local function sleepTicker()
 preview=nil;elapsed=0
 if ticker then ticker:Hide() end
end
local function hasActive()
 if preview then return true end
 for _,list in pairs(pools) do for _,slot in ipairs(list) do if slot.active then return true end end end
 return false
end
function S:Refresh()
 if self.UpdateEventSubscriptions then self:UpdateEventSubscriptions() end
 for _,key in ipairs(self.LANES) do visibleDirty[key]=true end
 if not self:Enabled() then
  sleepTicker()
  self:RestoreBlizzardAnchor()
  self:RestoreNativeTargetHeight()
  self:RestoreBlizzardVisibility()
  self:RestoreOutgoingVisibility()
  for _,frame in pairs(anchors) do frame:Hide();frame:EnableMouse(false) end
  if nativeHandle then nativeHandle:Hide();nativeHandle:EnableMouse(false) end
  for _,queue in pairs(pools) do
   for _,slot in ipairs(queue) do slot.active=false;slot.text:Hide() end
  end
  return
 end
 local db=self:Store()
 if db.mode~="studio" then
  sleepTicker()
  -- OnUpdate intentionally stops Studio animations in Native mode.
  -- Expire all Studio slots first or the last visible numbers would freeze.
  for _,queue in pairs(pools) do
   for _,slot in ipairs(queue) do slot.active=false;slot.text:Hide() end
  end
 end
 -- A previously enabled native-hide preference is reapplied only when
 -- the player explicitly re-enables this optional module outside combat.
 if not KS:IsInCombat() and (db.nativeHidden or changedFloating) then
  self:UpdateBlizzardVisibility()
 end
 if not KS:IsInCombat() then
  self:UpdateOutgoingVisibility()
 end
 if db.mode=="native" and not KS:IsInCombat() then
  self:DockBlizzard()
 else
  self:RestoreBlizzardAnchor()
 end
 if not self:EnsureFrames() then return end
 if nativeHandle then
  if not KS:IsInCombat() then
   nativeHandle:ClearAllPoints()
   nativeHandle:SetPoint("CENTER",UIParent,"CENTER",db.native.x,db.native.y)
  end
  local editing=db.unlocked and db.mode=="native"
  nativeHandle:EnableMouse(editing)
  if editing then nativeHandle:Show() else nativeHandle:Hide() end
 end
 for _,key in ipairs(self.LANES) do
  local anchor=anchors[key]
  local style=db.lanes[key]
  if not KS:IsInCombat() then
   local width,height=laneGeometry(style,key)
   anchor:SetSize(width,height)
   anchor:ClearAllPoints()
   anchor:SetPoint("CENTER",UIParent,"CENTER",style.x,style.y)
  end
  for i,slot in ipairs(pools[key]) do
   if not style.enabled or i>style.limit then slot.active=false;slot.text:Hide() end
  end
  local showEditor=db.unlocked and db.mode=="studio"
  anchor:EnableMouse(showEditor)
  if showEditor then anchor:Show() else anchor:Hide() end
 end
end
function S:Queue(key,value,critical,kind)
 if not self:Enabled() or self:Store().mode~="studio" then return false end
 local style=self:Store().lanes[key]
 if not style or not style.enabled then return false end
 if not pools[key] then
  self.stats.dropped=self.stats.dropped+1
  return false
 end
 local slot
 local list=pools[key]
 local oldest
 local slotIndex,oldestIndex
 for i=1,style.limit do
  local item=list[i]
  if not item.active then slot=item;slotIndex=i;break end
  if not oldest or item.age>oldest.age then oldest=item;oldestIndex=i end
 end
 if not slot then slot=oldest;slotIndex=oldestIndex;self.stats.dropped=self.stats.dropped+1 end
 if not slot then return false end
 local text=slot.text
 -- The possibly-secret value goes directly into the native sink.
 local ok=pcall(text.SetText,text,value)
 if not ok then
  self.stats.errors=self.stats.errors+1
  return false
 end
 serial=serial+1
 slot.active=true
 visibleDirty[key]=true
 slot.age=0
 slot.serial=serial
 slot.index=slotIndex
 slot.critical=critical==true
 slot.base=style.size*(slot.critical and style.critScale or 1)
 fontFor(text,style,slot.critical)
 local color=(self.PALETTES[style.palette] or self.PALETTES.classic)[paletteOrder[key]]
 if kind=="physical" then color={.95,.95,.95}
 elseif kind=="spell" then color={1,.84,.10}
 elseif kind=="unknown" then color={1,.84,.10} -- ambiguous direct hits: yellow display preference, not a spell attribution
 elseif kind=="periodic" or key=="periodic" then color={.65,.92,.30}
 elseif kind=="targetHeal" then color={.35,1,.48} end
 if slot.critical then color=key=="heal" and {.55,1,.85} or {1,.36,.12} end
 text:SetTextColor(color[1],color[2],color[3],1)
 text:SetAlpha(style.opacity)
 local visible=orderedSlots(key)
 local placed=placementScratch(key)
 for i,item in ipairs(visible) do placeSlot(key,item,i,#visible,style,placed) end
 text:Show()
 if ticker then ticker:Show() end
 return true
end
function S:Preview(onlyLane)
 if onlyLane and not self:Store().lanes[onlyLane].enabled then return false,"Enable the selected text area first" end
 if not self:Enabled() then return false,"Enable KS Combat Text first" end
 if self:Store().mode~="studio" then
  local ok,why=self:SetMode("studio")
  if not ok then return false,why end
 end
 if not self:EnsureFrames() then return false,"Preview outside combat" end
 preview={age=0,index=1,events={
  {0,"target","158",false,"physical"},{.10,"incoming","-842",false},
  {.18,"target","296",false,"spell"},{.25,"heal","+375",false},
  {.36,"target","842",true,"spell"},{.40,"periodic","71",false,"periodic"},
  {.54,"target","158",false,"physical"},{.62,"notification","DODGE",false},
  {.72,"target","296",false,"spell"},{.80,"periodic","85",false,"periodic"},
  {.90,"target","842",true,"spell"},{1.02,"heal","+1,275",true},
  {1.15,"incoming","-2,461",true},{1.35,"periodic","90",false,"periodic"},
 }}
 if onlyLane then
  local filtered={}
  local first
  for _,event in ipairs(preview.events) do
   if event[2]==onlyLane then
    first=first or event[1];event[1]=event[1]-first;filtered[#filtered+1]=event
   end
  end
  preview.events=filtered
 end
 if ticker then ticker:Show() end
 return true
end
ticker=CreateFrame("Frame",nil,UIParent)
ticker:Hide()
KS.PerfFrames=KS.PerfFrames or {};KS.PerfFrames["CombatText.OnUpdate"]=ticker
ticker:SetScript("OnUpdate",function(_,dt)
 if not S.framesReady or not S:Enabled() then sleepTicker();return end
 if type(dt)~="number" or dt<=0 then return end
 elapsed=elapsed+dt
 if elapsed<.016 then return end
 local delta=math.min(elapsed,.07)
 elapsed=0
 local settings=S:Store()
 if settings.mode~="studio" then sleepTicker();return end
 if preview then
  if KS:IsInCombat() then preview=nil else
   preview.age=preview.age+delta
   while preview.events[preview.index] and preview.events[preview.index][1]<=preview.age do
    local e=preview.events[preview.index]
    S:Queue(e[2],e[3],e[4],e[5]);preview.index=preview.index+1
   end
   if not preview.events[preview.index] then preview=nil end
  end
 end
 for _,key in ipairs(S.LANES) do
  local style=settings.lanes[key]
  for _,slot in ipairs(pools[key]) do
   if slot.active then
    slot.age=slot.age+delta
    if slot.age>=style.lifetime then
     slot.active=false
     visibleDirty[key]=true
     slot.text:Hide()
    end
   end
  end
  local visible=orderedSlots(key)
  local placed=placementScratch(key)
  for i,slot in ipairs(visible) do placeSlot(key,slot,i,#visible,style,placed) end
 end
 if not hasActive() then sleepTicker() end
end)
function S:OnModuleDisabled()
 self:Refresh()
end
