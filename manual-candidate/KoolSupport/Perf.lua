-- Opt-in, session-only instrumentation. No payloads, character names or secret combat values.
local KS=KoolSupport
local P={active=false,stats={},hooks={},counters={}}
KS.Perf=P
local function number(v)
 if type(issecretvalue)=='function' then local ok,s=pcall(issecretvalue,v);if not ok or s then return nil end end
 if type(v)=='number' and v==v and v>=0 and v<math.huge then return v end
end
local function clock()
 if type(debugprofilestop)~='function' then return nil end
 local ok,v=pcall(debugprofilestop);if ok then return number(v) end
end
function P:Count(label,n)
 if self.active then self.counters[label]=(self.counters[label] or 0)+(n or 1) end
end
function P:Finish(label,start,...)
 local stop=clock()
 if start and stop and stop>=start then
  local d=stop-start;local s=self.stats[label]
  if not s then s={calls=0,total=0,peak=0,over5=0};self.stats[label]=s end
  s.calls=s.calls+1;s.total=s.total+d;s.peak=math.max(s.peak,d);if d>=5 then s.over5=s.over5+1 end
 end
 return ...
end
function P:MakeWrapper(label,fn)
 return function(...)
  if not P.active then return fn(...) end
  return P:Finish(label,clock(),fn(...))
 end
end
function P:Wrap(obj,key,label)
 if type(obj)~='table' or type(obj[key])~='function' then return end
 local fn=obj[key];local wrap=self:MakeWrapper(label,fn)
 obj[key]=wrap;self.hooks[#self.hooks+1]={obj=obj,key=key,fn=fn,wrap=wrap}
end
function P:WrapScript(frame,script,label)
 if not frame or type(frame.GetScript)~='function' or type(frame.SetScript)~='function' then return end
 local fn=frame:GetScript(script);if type(fn)~='function' then return end
 local wrap=self:MakeWrapper(label,fn);frame:SetScript(script,wrap)
 self.hooks[#self.hooks+1]={frame=frame,key=script,fn=fn,wrap=wrap}
end
function P:Reset() self.stats={};self.counters={};self.started=clock();self.stopped=nil end
function P:Start()
 if self.active then return false,'Already measuring.' end
 if KS:IsInCombat() then return false,'Start outside combat.' end
 if not clock() then return false,'debugprofilestop unavailable; try /ksperf native.' end
 self:Reset()
 local V=KSVault;local R=KSProfessions
 local groups={{KS,'UI',{'ShowPage','Open'}},{V,'Vault',{'Scan','ScanMail','ScanProgress'}},{V,'Sync',{'Request','Receive','Serialize','Deserialize','Merge','MakeDelta','ApplyDelta','SyncTick','PrivateHello'}},{R,'Professions',{'ScanRanks','ScanRecipes','Search'}},{V and V.BigBag,'BigBag',{'Refresh','Render'}},{R and R.BigBook,'BigBook',{'Refresh','Render','Details'}},{KSAfflictions,'Afflictions',{'RefreshAll'}},{KSStealth,'Stealth',{'UpdateTargetNameplate'}},{KSThreat,'Threat',{'RefreshAll'}},{KSCombatText,'CombatText',{'Queue','Receive'}}}
 for _,g in ipairs(groups) do for _,key in ipairs(g[3]) do self:Wrap(g[1],key,g[2]..'.'..key) end end
 for label,frame in pairs(KS.PerfFrames or {}) do self:WrapScript(frame,'OnUpdate',label) end
 self.active=true;return true,'Measuring; run /ksperf stop after the scenario.'
end
function P:Stop()
 if not self.active then return false,'Not measuring.' end
 if KS:IsInCombat() then return false,'Stop outside combat.' end
 self.active=false;self.stopped=clock()
 for i=#self.hooks,1,-1 do local h=self.hooks[i]
  if h.obj and h.obj[h.key]==h.wrap then h.obj[h.key]=h.fn
  elseif h.frame and h.frame:GetScript(h.key)==h.wrap then h.frame:SetScript(h.key,h.fn) end
 end
 self.hooks={};return true,'Stopped; use /ksperf report.'
end
function P:Report()
 local t=self.stopped or clock();local duration=self.started and t and math.max(0,t-self.started)/1000 or 0
 print(('KoolSupport %s | %s | %.1fs | inclusive timings; do not sum'):format(KS.VERSION,self.active and 'recording' or 'stopped',duration))
 local keys={};for k in pairs(self.stats) do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do local s=self.stats[k];print(('%s: n=%d total=%.2fms mean=%.3fms peak=%.3fms >=5ms=%d'):format(k,s.calls,s.total,s.total/s.calls,s.peak,s.over5)) end
 keys={};for k in pairs(self.counters) do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do print(k,self.counters[k]) end
 local V,R=KSVault,KSProfessions
 for _,entry in ipairs({{'BigBag',V and V.BigBag},{'BigBook',R and R.BigBook}}) do local b=entry[2];if b then print(entry[1]..' pool: tiles='..#(b.tiles or {})..' headers='..#(b.headers or {})) end end
end
function P:Native()
 if KS:IsInCombat() then print('KoolSupport: native snapshot outside combat only.');return end
 local M=Enum and Enum.AddOnProfilerMetric;local api=C_AddOnProfiler
 for _,key in ipairs({'RecentAverageTime','SessionAverageTime','PeakTime','CountTimeOver5Ms'}) do
  local n;if M and M[key]~=nil and api and type(api.GetAddOnMetric)=='function' then local ok,v=pcall(api.GetAddOnMetric,'KoolSupport',M[key]);if ok then n=number(v) end end
  print('KoolSupport '..key,n or 'unavailable')
 end
 local update=UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
 local get=GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
 local n;if type(update)=='function' and type(get)=='function' and pcall(update) then local ok,v=pcall(get,'KoolSupport');if ok then n=number(v) end end
 print('KoolSupport memory MB',n and n/1024 or 'unavailable')
end
SLASH_KSPERF1='/ksperf';SlashCmdList=SlashCmdList or {}
SlashCmdList.KSPERF=function(raw)
 local cmd=(raw or ''):lower():match('^%s*(.-)%s*$')
 if cmd=='start' then local _,msg=P:Start();print('KoolSupport: '..msg)
 elseif cmd=='stop' then local _,msg=P:Stop();print('KoolSupport: '..msg)
 elseif cmd=='report' then P:Report()
 elseif cmd=='native' then P:Native()
 elseif cmd=='reset' and not P.active then P:Reset();print('KoolSupport: counters cleared.')
 else print('/ksperf start | stop | report | native | reset (while stopped)') end
end
