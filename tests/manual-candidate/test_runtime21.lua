local root=arg[1] or '/tmp/ks21/KoolSupport'
local frames,timers={},{}
local unpack=table.unpack or unpack
local methods={}
local function noop() end
local function new(kind,parent,name)
 local f=setmetatable({kind=kind,children={},regions={},scripts={},events={},shown=true,name=name},{__index=function(_,k) return methods[k] or noop end})
 if parent then table.insert(parent.children,f) end
 if name then _G[name]=f end
 frames[#frames+1]=f;return f
end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetShown(v) self.shown=v end
function methods:IsShown() return self.shown end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:GetScript(k) return self.scripts[k] end
function methods:RegisterEvent(e) self.events[e]=true end
function methods:RegisterUnitEvent(e,unit) self.events[e]=unit end
function methods:UnregisterEvent(e) self.events[e]=nil end
function methods:CreateFontString() local f=new('FontString');table.insert(self.regions,f);return f end
function methods:CreateTexture() local f=new('Texture');table.insert(self.regions,f);return f end
function methods:GetChildren() return unpack(self.children) end
function methods:GetRegions() return unpack(self.regions) end
function methods:GetObjectType() return self.kind end
function methods:SetText(v) self.text=v end
function methods:GetText() return rawget(self,'text') end
function methods:SetFontString(f) self.fontString=f end
function methods:GetFontString() return rawget(self,'fontString') end
function methods:GetFont() return 'font',12,'' end
function methods:GetWidth() return 1920 end
function methods:GetHeight() return 1080 end
function methods:GetFrameLevel() return 1 end
function methods:GetCenter() return 0,0 end
function methods:SetValue(v) self.value=v end
function CreateFrame(kind,name,parent) return new(kind,parent,name) end
UIParent=new('Frame');UISpecialFrames={}; C_Timer={After=function(delay,cb) timers[#timers+1]={delay,cb} end}
local function fire(f,event,...) assert(f.events[event],event);f.scripts.OnEvent(f,event,...) end
local function flush() local q=timers;timers={};for _,v in ipairs(q) do v[2]() end end
local function tick(f,dt) if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f,dt) end end
local N=0;local function check(x,msg) N=N+1;assert(x,msg or ('assertion '..N)) end
local combat=false;local class='DRUID';local db={};local enabled={ks_stealth=true,ks_threat=true,ks_afflictions=true,ks_combat_text=true}
function issecretvalue(v) return v=='SECRET' end
function UnitClass() return 'Druid',class end
function GetTime() return 100 end
function InCombatLockdown() return combat end
KoolSupport={VERSION='test',GetDatabase=function() return db end,IsInCombat=function() return combat end,IsModuleEnabled=function(_,k) return enabled[k] end}
-- stealth: irrelevant events do not force repaint; relevant bursts are coalesced; fallback retained.
dofile(root..'/Modules/KSStealth/Stealth.lua');local S=KSStealth;local f=S.comboEventFrame
local updates=0;S.UpdateTargetNameplate=function() updates=updates+1 end
fire(f,'PLAYER_LOGIN');check(f.shown and f.events.UNIT_POWER_FREQUENT=='player');check(updates==1)
for i=1,100 do fire(f,'UNIT_POWER_FREQUENT','raid1') end;tick(f,.05);check(updates==1)
for i=1,100 do fire(f,'UNIT_POWER_UPDATE','player') end;tick(f,.01);check(updates==2)
for i=1,100 do fire(f,'UNIT_POWER_UPDATE','player') end;tick(f,.02);check(updates==2);tick(f,.03);check(updates==3)
tick(f,.15);check(updates==4);fire(f,'PLAYER_TARGET_CHANGED');check(updates==5)
enabled.ks_stealth=false;S:OnModuleDisabled();check(not f.shown and not f.events.UNIT_POWER_UPDATE);tick(f,1);check(updates==5)
enabled.ks_stealth=true;class='MAGE';S:OnModuleEnabled();check(not f.shown);class='DRUID';S:OnModuleEnabled();check(f.shown)
-- threat targeted update with no full enumeration, remove/reuse, global batch, disable cancels.
dofile(root..'/Modules/KSThreat/Threat.lua');local T=KSThreat;f=frames[#frames];local full,paint,hide=0,{},{}
local p1={unitToken='nameplate1'};local p2={unitToken='nameplate2'}
C_NamePlate={GetNamePlateForUnit=function(u) return ({nameplate1=p1,nameplate2=p2,target=p1})[u] end}
T.RefreshAll=function(self) full=full+1;self.tokenPlates={nameplate1=p1,nameplate2=p2};return {visible=2,colored=2} end
T.PaintPlate=function(self,p) paint[#paint+1]=p;self.tokenPlates[p.unitToken]=p;return true end
T.HidePlate=function(_,p) hide[#hide+1]=p end
fire(f,'PLAYER_LOGIN');check(full==1)
for i=1,100 do fire(f,'UNIT_HEALTH','nameplate1');fire(f,'UNIT_HEALTH','raid1') end;check(#timers==1);flush();check(#paint==1 and paint[1]==p1 and full==1)
fire(f,'UNIT_HEALTH','target');flush();check(#paint==2 and paint[2]==p1)
fire(f,'UNIT_THREAT_SITUATION_UPDATE','player');fire(f,'UNIT_THREAT_LIST_UPDATE','player');flush();check(full==2)
fire(f,'NAME_PLATE_UNIT_REMOVED','nameplate1');check(hide[#hide]==p1 and not T.tokenPlates.nameplate1)
fire(f,'NAME_PLATE_UNIT_ADDED','nameplate1');flush();check(paint[#paint]==p1 and T.tokenPlates.nameplate1==p1)
fire(f,'UNIT_HEALTH','nameplate2');enabled.ks_threat=false;T:Disable();local n=#paint;flush();check(#paint==n and not f.events.UNIT_HEALTH)
enabled.ks_threat=true;T:Enable();check(f.events.UNIT_HEALTH)
-- vendor subscriptions lifecycle, Afflictions renderer filtering; use real public defaults.
local ns={locale={T=function(x)return x end,addNames=function()end}};assert(loadfile(root..'/Modules/KSAfflictions/Vendor/Tracker.lua'))('KoolSupport',ns);local vendor=frames[#frames]
check(not vendor.shown and not vendor.events.UNIT_COMBAT);ns.setTrackingEnabled(true);check(vendor.shown and vendor.events.UNIT_COMBAT and vendor.events.UNIT_SPELLCAST_SENT=='player');ns.setTrackingEnabled(false);check(not vendor.shown and not vendor.events.UNIT_COMBAT)
assert(loadfile(root..'/Modules/KSAfflictions/Afflictions.lua'))('KoolSupport',ns);assert(loadfile(root..'/Modules/KSAfflictions/Renderer.lua'))('KoolSupport',ns);local A=KSAfflictions;f=frames[#frames];local refresh=0
A.RefreshAll=function()refresh=refresh+1 end;A.TrackerReady=function()return true end
UnitIsUnit=function(a,b)return a=='nameplate1' and b=='target' end
fire(f,'PLAYER_LOGIN');check(refresh==1 and vendor.shown and f.events.UNIT_HEALTH)
for i=1,100 do fire(f,'UNIT_HEALTH','raid1');fire(f,'UNIT_HEALTH','nameplate2');fire(f,'UNIT_SPELLCAST_SUCCEEDED','raid1') end;check(#timers==0)
for i=1,100 do fire(f,'UNIT_HEALTH','target');fire(f,'UNIT_HEALTH','nameplate1') end;check(#timers==1);flush();check(refresh==2)
fire(f,'UNIT_HEALTH','SECRET');check(#timers==0);fire(f,'PLAYER_TARGET_CHANGED');check(#timers==1);flush();check(refresh==3)
enabled.ks_afflictions=false;A:Disable();check(not vendor.shown and not f.events.UNIT_HEALTH)
enabled.ks_afflictions=true;A:Enable();check(vendor.shown and f.events.UNIT_HEALTH)
-- actual Combat Text frame pool + ticker, preview, native/disable subscriptions
local start=#frames;dofile(root..'/Modules/KSCombatText/CombatText.lua');dofile(root..'/Modules/KSCombatText/Render.lua');local C=KSCombatText;local ticker=KoolSupport.PerfFrames['CombatText.OnUpdate']
check(not ticker.shown);local settings=C:Store();settings.mode='studio';C:Refresh();check(C.framesReady and C.targetEventFrame.events.UNIT_COMBAT=='target');check(not ticker.shown)
check(C:Queue('target','23',false,'physical'));check(ticker.shown)
check(C:Queue('target','44',true,'spell'));for i=1,100 do tick(ticker,.05) end;check(not ticker.shown)
check(C:Preview('incoming'));check(ticker.shown);for i=1,100 do tick(ticker,.05) end;check(not ticker.shown)
C:SetMode('native');check(not C.targetEventFrame.events.UNIT_COMBAT and not ticker.shown);C:SetMode('studio');check(C.targetEventFrame.events.UNIT_COMBAT=='target');C:Queue('incoming','5',false);enabled.ks_combat_text=false;C:OnModuleDisabled();check(not ticker.shown and not C.targetEventFrame.events.UNIT_COMBAT)
-- profiler snapshots at stop/logout, history bounded and survives fresh profiler load.
local timer=0;function debugprofilestop()timer=timer+2;return timer end
KSVault={Scan=function(_,v)return nil,v,nil,42 end};local original=KSVault.Scan
local function loadperf() dofile(root..'/Perf.lua');return KoolSupport.Perf,frames[#frames] end
local P,logout=loadperf();check(P:Start());local a,b,c,d=KSVault:Scan('test');check(a==nil and b=='test' and c==nil and d==42);check(P:Stop());check(KSVault.Scan==original and #db.performanceHistory==1 and db.performanceHistory[1].stats['Vault.Scan'].calls==1)
for i=1,6 do check(P:Start());KSVault:Scan('test');check(P:Stop()) end;check(#db.performanceHistory==5)
check(P:Start());KSVault:Scan('test');fire(logout,'PLAYER_LOGOUT');check(#db.performanceHistory==5 and db.performanceHistory[1].reason=='logout/reload');check(P:Stop());check(#db.performanceHistory==5 and db.performanceHistory[1].reason=='logout/reload');local P2=loadperf();check(not P2.active and #db.performanceHistory==5)
-- UI page reuse with fresh data. Reload actual Core to get registry and normal module manager.
KoolSupport=nil;KoolSupportDB={};dofile(root..'/Core.lua');local KS=KoolSupport
KS:RegisterModule({id='ks_threat',title='Threat',apiVersion=1,defaultEnabled=true});KS.CollectLaunchChecks=function()return {{title='Example',status='OK',detail='fresh'}} end
KS.XPReminder={Status=function()return 'status' end,Settings=function()return {enabled=true} end};dofile(root..'/UIWidgets.lua');dofile(root..'/UI.lua')
KS:Open('home');KS:ShowPage('faq');KS:ShowPage('modules');KS:ShowPage('xp_reminder');KS:ShowPage('launch_checks');local before=#frames
for i=1,30 do for _,p in ipairs({'home','faq','modules','xp_reminder','launch_checks'}) do KS:ShowPage(p) end end
check(#frames==before,'cached pages unexpectedly allocated frames: '..#frames..'/'..before)
KS:ShowPage('modules');check(KS:SetModuleEnabled('ks_threat',false));check(#frames==before)
print('rc.21 runtime regression PASS: '..N..' assertions')
