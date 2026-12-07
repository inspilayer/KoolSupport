-- KS Combat Text Studio: player-operated visual customization for Forever.
-- All event payload amounts may be protected secrets. Pass unchanged to
-- FontString:SetText; NEVER branch, compare, format, cache as numbers, or
-- calculate animations from combat payloads.
KSCombatText=KSCombatText or {}
local S=KSCombatText
local KS=KoolSupport

S.PRESETS={
 classic={pattern="float",font="blizzard",size=23,lifetime=1.65,speed=70,spread=22,critScale=1.3,outline="OUTLINE",palette="classic"},
 minimal={pattern="rise",font="arial",size=17,lifetime=1.20,speed=45,spread=4,critScale=1.15,outline="OUTLINE",palette="muted"},
 arcade={pattern="pop",font="skurri",size=27,lifetime=1.35,speed=35,spread=38,critScale=1.6,outline="THICKOUTLINE",palette="arcade"},
 fountain={pattern="fountain",font="morpheus",size=24,lifetime=1.8,speed=93,spread=55,critScale=1.4,outline="OUTLINE",palette="class"},
 cascade={pattern="cascade",font="blizzard",size=21,lifetime=1.8,speed=75,spread=18,critScale=1.3,outline="OUTLINE",palette="classic"},
 zen={pattern="pulse",font="blizzard",size=20,lifetime=1.4,speed=25,spread=2,critScale=1.17,outline="",palette="muted"},
}
S.FONTS={
 blizzard=STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
 friz="Fonts\\FRIZQT__.TTF", arial="Fonts\\ARIALN.TTF",
 morpheus="Fonts\\MORPHEUS.TTF", skurri="Fonts\\SKURRI.TTF",
}
S.PATTERNS={
 float=true,rise=true,drop=true,fountain=true,arc=true,wave=true,
 pop=true,burst=true,cascade=true,slide=true,pulse=true,static=true,
}
S.PALETTES={
 classic={incoming={1,.32,.27},heal={.36,1,.47},notification={1,.85,.38},target={1,.77,.37}},
 muted={incoming={.86,.69,.68},heal={.61,.87,.75},notification={.83,.82,.71},target={.83,.77,.70}},
 arcade={incoming={1,.23,.45},heal={.37,1,.56},notification={1,.89,.19},target={1,.51,.12}},
 class={incoming={1,.44,.32},heal={.40,.90,.66},notification={.67,.66,1},target={1,.79,.26}},
}
S.LANES={"incoming","heal","notification","target","periodic"}
S.EVENT_TYPES={
 DAMAGE={"incoming",false},DAMAGE_CRIT={"incoming",true},DAMAGE_SHIELD={"incoming",false},SPELL_DAMAGE={"incoming",false},SPELL_DAMAGE_CRIT={"incoming",true},
 HEAL={"heal",false},HEAL_CRIT={"heal",true},HEAL_ABSORB={"heal",false},HEAL_CRIT_ABSORB={"heal",true},PERIODIC_HEAL_ABSORB={"heal",false},PERIODIC_HEAL={"heal",false},PERIODIC_HEAL_CRIT={"heal",true},
 MISS={"notification",false},DODGE={"notification",false},PARRY={"notification",false},
 BLOCK={"notification",false},RESIST={"notification",false},IMMUNE={"notification",false},
 ENERGIZE={"notification",false},HONOR_GAINED={"notification",false},
 XP_GAIN={"notification",false},FACTION={"notification",false},
 SPELL_ACTIVE={"notification",false},SPELL_AURA_START={"notification",false},
}
local MAX_ACTIVE=20
local function ordinary(value)
 if type(issecretvalue)=="function" then
  local ok,secret=pcall(issecretvalue,value)
  if not ok or secret then return false end
 end
 return true
end
local function finite(v)
 return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge
end
local function clamp(n,lo,hi)
 return math.max(lo,math.min(hi,n))
end
local defaultOffsets={
 incoming={x=-195,y=35},heal={x=0,y=75},
 notification={x=0,y=-90},target={x=195,y=35},periodic={x=405,y=35},
}
function S:Store()
 local db=KS:GetDatabase()
 db.modules=db.modules or {}
 db.modules.ks_combat_text=db.modules.ks_combat_text or {}
 local s=db.modules.ks_combat_text
 -- RC1 mistakenly defaulted to Native, which ignores Studio style edits.
 -- One-time RC3 migration. Later explicit Native selections are preserved.
 if s.combatTextV3~=true then
  s.mode="studio"
  s.combatTextV3=true
 end
 if s.mode~="native" and s.mode~="studio" then s.mode="studio" end
 if type(s.unlocked)~="boolean" then s.unlocked=false end
 if type(s.nativeHidden)~="boolean" then s.nativeHidden=false end
 -- UNIT_COMBAT target damage is observed, not attributed to the player.
 if type(s.showTarget)~="boolean" then s.showTarget=false end
 if s.targetLaneV3~=true then s.targetLaneV3=true end
 -- RC10: existing observed-target preference was never informed consent.
 if s.damageSourceV10~=true then s.showTarget=false;s.damageSourceV10=true end
 if type(s.matchedDamage)~="boolean" then s.matchedDamage=false end
 if type(s.lanes)~="table" then s.lanes={} end
 if type(s.preset)~="string" or not self.PRESETS[s.preset] then s.preset="classic" end
 if type(s.native)~="table" then s.native={x=0,y=0} end
 if type(s.native.targetSteps)~="number" then s.native.targetSteps=0 end
 if s.combatTextV4~=true then
  s.hideNativeOutgoing=true; s.nativeHidden=true; s.combatTextV4=true
  for _,l in pairs(s.lanes) do if type(l)=="table" then l.critScale=math.max(1.65,tonumber(l.critScale) or 1) end end
 end
 if type(s.hideNativeOutgoing)~="boolean" then s.hideNativeOutgoing=true end
 for _,key in ipairs(self.LANES) do
  local o=defaultOffsets[key]
  if type(s.lanes[key])~="table" then s.lanes[key]={} end
  local l=s.lanes[key]
  if not finite(l.x) then l.x=o.x end
  if not finite(l.y) then l.y=o.y end
  if type(l.enabled)~="boolean" then l.enabled=true end
  if key=="target" and s.targetLaneV3==true and l.targetLaneV3~=true then
   l.enabled=true;l.targetLaneV3=true
  end
  if not self.PATTERNS[l.pattern] then l.pattern=self.PRESETS[s.preset].pattern end
  if not self.FONTS[l.font] then l.font=self.PRESETS[s.preset].font end
  if not self.PALETTES[l.palette] then l.palette=self.PRESETS[s.preset].palette end
  if not finite(l.size) then l.size=self.PRESETS[s.preset].size end
  if not finite(l.lifetime) then l.lifetime=self.PRESETS[s.preset].lifetime end
  if not finite(l.speed) then l.speed=self.PRESETS[s.preset].speed end
  if not finite(l.spread) then l.spread=self.PRESETS[s.preset].spread end
  if not finite(l.critScale) then l.critScale=math.max(1.65,self.PRESETS[s.preset].critScale) end
  if l.outline~="" and l.outline~="OUTLINE" and l.outline~="THICKOUTLINE" then l.outline=self.PRESETS[s.preset].outline end
  if l.layout~="stream" and l.layout~="grid" then l.layout=key=="target" and "stream" or "grid" end
  if l.direction~="up" and l.direction~="down" and l.direction~="left" and l.direction~="right" then l.direction="up" end
  if not finite(l.spacing) then l.spacing=6 end
  l.spacing=clamp(l.spacing,0,40)
  if not finite(l.opacity) then l.opacity=1 end
  if not finite(l.limit) then l.limit=4 end
  if not s.combatTextV5 and l.limit==12 then l.limit=4 end
  l.size=clamp(l.size,10,54); l.lifetime=clamp(l.lifetime,.5,4)
  l.speed=clamp(l.speed,0,190);l.spread=clamp(l.spread,0,100)
  l.critScale=clamp(l.critScale,1,2.5);l.opacity=clamp(l.opacity,.3,1)
  l.limit=clamp(math.floor(l.limit),2,MAX_ACTIVE)
  l.x=clamp(l.x,-1500,1500);l.y=clamp(l.y,-1000,1000)
 end
 s.combatTextV5=true
 if not finite(s.native.x) then s.native.x=0 end
 if not finite(s.native.y) then s.native.y=0 end
 return s
end
function S:Enabled()
 return KS:IsModuleEnabled("ks_combat_text")
end
function S:SetMode(mode)
 if KS:IsInCombat() then return false,"Change modes out of combat" end
 if mode~="native" and mode~="studio" then return false,"Unknown mode" end
 local db=self:Store()
 if db.mode=="native" and mode~="native" then self:RestoreBlizzardAnchor() end
 db.mode=mode
 self:Refresh()
 return true
end
function S:SetUnlocked(enabled)
 if KS:IsInCombat() then return false,"Move zones out of combat" end
 self:Store().unlocked=not not enabled
 self:Refresh()
 return true
end
function S:SetOption(key,value)
 if KS:IsInCombat() then return false,"Change combat text outside combat" end
 local s=self:Store()
 if key=="showTarget" then
  s.showTarget=not not value
  s.matchedDamage=false
  self.matchSignals={}
 elseif key=="matchedDamage" then
  s.showTarget=true; s.matchedDamage=true; self.matchSignals={}
  if type(self.ClearObservedText)=="function" then self:ClearObservedText() end
 elseif key=="hideNativeOutgoing" then
  local before=s.hideNativeOutgoing
  s.hideNativeOutgoing=not not value
  local ok,why=self:UpdateOutgoingVisibility()
  if not ok then s.hideNativeOutgoing=before;return false,why end
 elseif key=="nativeHidden" then
  local before=s.nativeHidden
  s.nativeHidden=not not value
  local ok,why=self:UpdateBlizzardVisibility()
  if not ok then s.nativeHidden=before;return false,why end
 else return false,"Unknown setting" end
 self:Refresh()
 return true
end
function S:SetLaneOption(lane,key,value)
 if KS:IsInCombat() then return false,"Change lanes out of combat" end
 if not defaultOffsets[lane] then return false,"Unknown lane" end
 local opts=self:Store().lanes[lane]
 if key=="enabled" then
  if type(value)~="boolean" then return false,"Expected boolean" end
 elseif key=="pattern" then
  if not self.PATTERNS[value] then return false,"Unknown animation" end
 elseif key=="font" then
  if not self.FONTS[value] then return false,"Unknown font" end
 elseif key=="palette" then
  if not self.PALETTES[value] then return false,"Unknown palette" end
 elseif key=="layout" then
  if value~="stream" and value~="grid" then return false,"Unknown layout" end
 elseif key=="direction" then
  if value~="up" and value~="down" and value~="left" and value~="right" then return false,"Unknown direction" end
 elseif key=="outline" then
  if value~="" and value~="OUTLINE" and value~="THICKOUTLINE" then return false,"Unknown outline" end
 else
  local limits={
   size={10,54,1},lifetime={.5,4,.1},speed={0,190,5},spread={0,100,5},
   spacing={0,40,1},x={-1500,1500,1},y={-1000,1000,1},critScale={1,2.5,.05},opacity={.3,1,.05},limit={2,MAX_ACTIVE,1},
  }
  local range=limits[key]
  if not range or not finite(value) then return false,"Invalid lane option" end
  value=clamp(math.floor(value/range[3]+.5)*range[3],range[1],range[2])
 end
 opts[key]=value
 -- Style edits always select Studio: Blizzard Native cannot apply these
 -- custom fonts/animations, and RC2 silently showed no change.
 if key~="enabled" then self:Store().mode="studio" end
 self:Refresh()
 return true
end
function S:Preset(name)
 if KS:IsInCombat() then return false,"Presets unavailable in combat" end
 local p=self.PRESETS[name]
 if not p then return false,"Unknown preset" end
 local s=self:Store()
 s.preset=name
 s.mode="studio"
 for _,k in ipairs(self.LANES) do
  local lane=s.lanes[k]
  for _,field in ipairs({"pattern","font","size","lifetime","speed","spread","critScale","outline","palette"}) do
   lane[field]=p[field]
  end
 end
 self:Refresh()
 return true
end
function S:Reset()
 if KS:IsInCombat() then return false,"Reset outside combat" end
 KS:GetDatabase().modules.ks_combat_text=nil
 self:RestoreBlizzardAnchor()
 self:RestoreBlizzardVisibility()
 self:Refresh()
 return true
end
function S:MoveLane(lane,x,y)
 if KS:IsInCombat() then return false,"Move zones out of combat" end
 if not defaultOffsets[lane] or not finite(x) or not finite(y) then return false,"Invalid position" end
 local s=self:Store().lanes[lane]
 s.x=clamp(x,-1500,1500);s.y=clamp(y,-1000,1000)
 self:Refresh()
 return true
end
function S:MoveNative(x,y)
 if KS:IsInCombat() then return false,"Move Blizzard text outside combat" end
 if not finite(x) or not finite(y) then return false,"Invalid position" end
 self:Store().native.x=clamp(x,-1500,1500)
 self:Store().native.y=clamp(y,-1000,1000)
 self:Refresh()
 return true
end

-- A native-font fallback only. The addon does not bundle third-party fonts.
function S:FontFor(lane)
 return self.FONTS[lane.font] or self.FONTS.blizzard
end
-- Scripted purely by age and message sequence. Never by the combat value.
function S:Animation(pattern,age,life,speed,spread,serial)
 local t=clamp(age/life,0,1)
 local dir=serial%2==0 and 1 or -1
 local phase=(serial%5-2)/2
 local dx,dy,scale=0,0,1
 if pattern=="rise" then dy=t*speed
 elseif pattern=="drop" then dy=-t*speed
 elseif pattern=="float" then dy=t*speed;dx=dir*spread*t*.45
 elseif pattern=="fountain" then dy=4*speed*t*(1-t);dx=dir*spread*t
 elseif pattern=="arc" then dy=t*speed;dx=dir*math.sin(t*math.pi)*spread
 elseif pattern=="wave" then dy=t*speed;dx=math.sin(t*math.pi*3+serial)*spread
 elseif pattern=="pop" then dy=t*speed*.5;scale=1+.42*math.sin(math.pi*math.min(1,t*3))
 elseif pattern=="burst" then dy=t*speed;dx=phase*spread*t;scale=1+.45*math.max(0,1-t*4)
 elseif pattern=="cascade" then dy=t*speed;dx=dir*spread*.3
 elseif pattern=="slide" then dx=dir*t*speed
 elseif pattern=="pulse" then scale=1+.20*math.sin(t*math.pi*2)
 end
 local alpha=t<.12 and t/.12 or t>.67 and (1-t)/.33 or 1
 return dx,dy,clamp(alpha,0,1),scale
end
function S:SourceStats()
 local a=self.stats or {}
 local s=self:Store()
 local reg=self.registration or {}
 return ("Module: %s | Mode: %s | Damage source: %s | COMBAT_TEXT_UPDATE: %s (%d) | UNIT_COMBAT: %s (%d) | Dropped: %d | Text errors: %d | Native dock: %s"):format(
  self:Enabled() and "ON" or "OFF",s.mode,s.matchedDamage and "matched (experimental)" or s.showTarget and "all observed" or "personal native",
  reg.COMBAT_TEXT_UPDATE and "registered" or "unavailable",a.nativeEvents or 0,
  reg.UNIT_COMBAT and "registered" or "unavailable",a.targetEvents or 0,
  a.dropped or 0,a.errors or 0,self.nativeMoveStatus or "unverified")
end
function S:ObserveEstimatedTick(amount,school)
 self.recentTick={at=GetTime(),amount=amount,school=school}
end
S.stats=S.stats or {nativeEvents=0,targetEvents=0,dropped=0,errors=0}
-- S.Queue is injected by Render.lua after its UI pools are initialized.
-- Timing evidence only: a successful cast or swing is not proof of damage ownership.
-- Never read protected amounts or identities. Consume each signal once.
function S:RecordSignal(kind)
 local now=GetTime()
 local signals=self.matchSignals or {}; self.matchSignals=signals
 for i=#signals,1,-1 do if now-signals[i].at>.35 then table.remove(signals,i) end end
 signals[#signals+1]={kind=kind,at=now}
 if #signals>16 then table.remove(signals,1) end
end
function S:MatchSignal(at,school)
 local signals=self.matchSignals or {}; local best,index,dist
 for i,v in ipairs(signals) do
  local delta=math.abs(v.at-at)
  if delta<=.22 and (v.kind~="physical" or school==1) and (not dist or delta<dist) then best,index,dist=v,i,delta end
 end
 if best then table.remove(signals,index); return best.kind end
end
function S:Receive(event,...)
 if not self:Enabled() or self:Store().mode~="studio" then return end
 if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED" then
  self.matchSignals={}; self.matchGeneration=(self.matchGeneration or 0)+1; return
 elseif event=="PLAYER_SWING" then
  self:RecordSignal("physical"); return
 elseif event=="UNIT_SPELLCAST_SUCCEEDED" then
  local unit=...
  if ordinary(unit) and unit=="player" then self:RecordSignal("spell") end
  return
 elseif event=="COMBAT_TEXT_UPDATE" then
  local kind,value,second=...
  if not ordinary(kind) or type(kind)~="string" then return end
  local entry=self.EVENT_TYPES[kind]
  if not entry then return end
  self.stats.nativeEvents=self.stats.nativeEvents+1
  -- Healing payloads are (source name, amount), unlike damage.
  -- Preserve opaque amounts and pass them unchanged to the text sink.
  local getter=GetCurrentCombatTextEventInfo
  if type(getter)~="function" and type(C_CombatText)=="table" then getter=C_CombatText.GetCurrentEventInfo end
  local healing=entry[1]=="heal"
  if type(getter)=="function" and ((healing and ordinary(second) and second==nil) or (not healing and ordinary(value) and value==nil)) then
   local ok,v,w=pcall(getter)
   if ok then
    if healing then second=w else value=v end
   end
  end
  if healing then value=second end
  -- A missing heal amount must never fall back to the healer name.
  if healing and ordinary(value) and (value==nil or type(value)~="number") then
   self.stats.dropped=self.stats.dropped+1; return
  end
  if type(self.Queue)=="function" then self:Queue(entry[1],value,entry[2]) end
 elseif event=="UNIT_COMBAT" then
  local unit,action,descriptor,amount,school=...
  if not ordinary(unit) or unit~="target" or not self:Store().showTarget then return end
  -- UNIT_COMBAT does NOT attribute target damage to a player. This is an
  -- observed-target text lane only; do not label it "your hits".
  if not ordinary(action) or type(action)~="string" then return end
  if action~="WOUND" and action~="HEAL" then return end
  self.stats.targetEvents=self.stats.targetEvents+1
  local flag=ordinary(descriptor) and type(descriptor)=="string" and descriptor or ""
  local crit=flag=="CRITICAL" or flag=="PERIODIC_CRITICAL"
  local kind="unknown"
  if action=="HEAL" then kind="targetHeal"
  elseif flag=="PERIODIC" or flag=="PERIODIC_CRITICAL" then kind="periodic"
  elseif ordinary(school) and type(school)=="number" then
   if school>1 then kind="spell" end
  end
  -- Only readable metadata is inspected; never inspect protected amounts.
  -- A matching Afflictions tick is an estimate, not authoritative attribution.
  if action=="WOUND" and kind~="periodic" and ordinary(amount) and ordinary(school) and type(amount)=="number" and type(school)=="number" then
   local match=self.recentTick
   if match and match.at==GetTime() and match.amount==amount and match.school==school then
    kind="periodic"; self.recentTick=nil
   end
  end
  if type(self.Queue)~="function" then return end
  local db=self:Store()
  local at=GetTime(); local generation=self.matchGeneration or 0
  local readableSchool=ordinary(school) and type(school)=="number" and school or nil
  local dbMatched=db.matchedDamage
  local function deliver()
   local current=self:Store()
   if not self:Enabled() or current.mode~="studio" or not current.showTarget or (self.matchGeneration or 0)~=generation or current.matchedDamage~=dbMatched then return end
   local matched=action=="WOUND" and kind~="periodic" and self:MatchSignal(at,readableSchool) or nil
   if current.matchedDamage and not matched then self.stats.dropped=self.stats.dropped+1; return end
   local resolved=matched or kind
   self:Queue(resolved=="periodic" and "periodic" or "target",amount,crit,resolved)
  end
  -- A short delay allows either event ordering. Opaque amounts must not be retained.
  if ordinary(amount) and C_Timer and type(C_Timer.After)=="function" then C_Timer.After(.12,deliver) else deliver() end
 end
end
local events=CreateFrame("Frame")
local targetListener=CreateFrame("Frame")
local studioEvents={"COMBAT_TEXT_UPDATE","PLAYER_TARGET_CHANGED","PLAYER_SWING","UNIT_SPELLCAST_SUCCEEDED"}
local subscribed=false
S.registration={}
S.targetEventFrame=targetListener
function S:UpdateEventSubscriptions()
 local want=self:Enabled() and self:Store().mode=="studio"
 if want==subscribed then return end
 subscribed=want
 self.matchSignals={};self.matchGeneration=(self.matchGeneration or 0)+1
 if want then
  -- Preserve the Forever-specific unit subscription and general fallback.
  local ok=type(targetListener.RegisterUnitEvent)=="function" and pcall(targetListener.RegisterUnitEvent,targetListener,"UNIT_COMBAT","target")
  if not ok then ok=pcall(events.RegisterEvent,events,"UNIT_COMBAT") end
  self.registration.UNIT_COMBAT=ok
  for _,event in ipairs(studioEvents) do self.registration[event]=pcall(events.RegisterEvent,events,event) end
 else
  pcall(targetListener.UnregisterEvent,targetListener,"UNIT_COMBAT")
  pcall(events.UnregisterEvent,events,"UNIT_COMBAT")
  self.registration.UNIT_COMBAT=false
  for _,event in ipairs(studioEvents) do pcall(events.UnregisterEvent,events,event);self.registration[event]=false end
 end
end
targetListener:SetScript("OnEvent",function(_,event,...) S:Receive(event,...) end)
for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED"}) do
 S.registration[event]=pcall(events.RegisterEvent,events,event)
end
events:SetScript("OnEvent",function(_,event,...)
 if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" then
  S.matchSignals={}; S.matchGeneration=(S.matchGeneration or 0)+1
  if type(S.Refresh)=="function" then S:Refresh() end
 else S:Receive(event,...) end
end)
S.eventFrame=events
