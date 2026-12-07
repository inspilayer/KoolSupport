-- Opt-in instrumentation. Up to five local, per-character aggregate reports survive logout/reload.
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
function P:Reset() self.stats={};self.counters={};self.started=clock();self.stopped=nil;self.saved=false end
local function history()
 local db=KS:GetDatabase()
 if type(db.performanceHistory)~='table' then db.performanceHistory={} end
 return db.performanceHistory
end
local function copyCounts(source)
 local out={}
 for k,v in pairs(source) do
  if type(k)=='string' then
   if type(v)=='table' then out[k]={calls=v.calls,total=v.total,peak=v.peak,over5=v.over5}
   elseif type(v)=='number' then out[k]=v end
  end
 end
 return out
end
function P:Duration()
 local t=self.stopped or clock()
 return self.started and t and math.max(0,t-self.started)/1000 or 0
end
function P:Save(reason)
 if self.saved or not self.started then return end
 local reports=history()
 local record={version=KS.VERSION,duration=self:Duration(),reason=reason,stats=copyCounts(self.stats),counters=copyCounts(self.counters)}
 if type(time)=='function' then local ok,v=pcall(time);if ok then record.at=number(v) end end
 local V,R=KSVault,KSProfessions
 record.pools={}
 for _,entry in ipairs({{'BigBag',V and V.BigBag},{'BigBook',R and R.BigBook}}) do
  local b=entry[2];if b then record.pools[entry[1]]={tiles=#(b.tiles or {}),headers=#(b.headers or {})} end
 end
 if not KS:IsInCombat() then record.native=self:Native(true) end
 table.insert(reports,1,record);while #reports>5 do table.remove(reports) end
 self.saved=true
end
function P:Start()
 if self.active then return false,'Already measuring.' end
 if KS:IsInCombat() then return false,'Start outside combat.' end
 if not clock() then return false,'debugprofilestop unavailable; try /ksperf native.' end
 self:Reset()
 local V=KSVault;local R=KSProfessions
 local groups={{KS,'UI',{'ShowPage','Open'}},{V,'Vault',{'Scan','ScanMail','ScanProgress'}},{V,'Sync',{'Request','Receive','Serialize','Deserialize','Merge','MakeDelta','ApplyDelta','SyncTick','PrivateHello'}},{R,'Professions',{'ScanRanks','ScanRecipes','Search'}},{V and V.BigBag,'BigBag',{'Refresh','Render'}},{R and R.BigBook,'BigBook',{'Refresh','Render','Details'}},{KSAfflictions,'Afflictions',{'RefreshAll'}},{KSStealth,'Stealth',{'UpdateTargetNameplate'}},{KSThreat,'Threat',{'RefreshAll','PaintPlate'}},{KSCombatText,'CombatText',{'Queue','Receive'}}}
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
 self.hooks={};if type(KS.GetDatabase)=='function' then self:Save('stopped') end
 return true,'Stopped; use /ksperf report or /ksperf last.'
end
function P:Report(record)
 local duration=record and record.duration or self:Duration()
 local stats=record and record.stats or self.stats
 local counters=record and record.counters or self.counters
 print(('KoolSupport %s | %s | %.1fs | inclusive timings; do not sum'):format(record and record.version or KS.VERSION,record and ('saved '..record.reason) or (self.active and 'recording' or 'stopped'),duration))
 local keys={};for k in pairs(stats) do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do local s=stats[k];print(('%s: n=%d total=%.2fms mean=%.3fms peak=%.3fms >=5ms=%d'):format(k,s.calls,s.total,s.total/s.calls,s.peak,s.over5)) end
 keys={};for k in pairs(counters) do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do print(k,counters[k]) end
 if record then
  for name,pool in pairs(record.pools or {}) do print(name..' pool: tiles='..pool.tiles..' headers='..pool.headers) end
  for _,key in ipairs({'RecentAverageTime','SessionAverageTime','PeakTime','CountTimeOver5Ms','memory MB'}) do
   if record.native then print('KoolSupport '..key,record.native[key] or 'unavailable') end
  end
  return
 end
 local V,R=KSVault,KSProfessions
 for _,entry in ipairs({{'BigBag',V and V.BigBag},{'BigBook',R and R.BigBook}}) do local b=entry[2];if b then print(entry[1]..' pool: tiles='..#(b.tiles or {})..' headers='..#(b.headers or {})) end end
end
function P:Native(quiet)
 if KS:IsInCombat() then if not quiet then print('KoolSupport: native snapshot outside combat only.') end;return end
 local result={}
 local M=Enum and Enum.AddOnProfilerMetric;local api=C_AddOnProfiler
 for _,key in ipairs({'RecentAverageTime','SessionAverageTime','PeakTime','CountTimeOver5Ms'}) do
  local n;if M and M[key]~=nil and api and type(api.GetAddOnMetric)=='function' then local ok,v=pcall(api.GetAddOnMetric,'KoolSupport',M[key]);if ok then n=number(v) end end
  result[key]=n
  if not quiet then print('KoolSupport '..key,n or 'unavailable') end
 end
 local update=UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
 local get=GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
 local n;if type(update)=='function' and type(get)=='function' and pcall(update) then local ok,v=pcall(get,'KoolSupport');if ok then n=number(v) end end
 result['memory MB']=n and n/1024 or nil
 if not quiet then print('KoolSupport memory MB',result['memory MB'] or 'unavailable') end
 return result
end
SLASH_KSPERF1='/ksperf';SlashCmdList=SlashCmdList or {}
SlashCmdList.KSPERF=function(raw)
 local cmd=(raw or ''):lower():match('^%s*(.-)%s*$')
 if cmd=='start' then local _,msg=P:Start();print('KoolSupport: '..msg)
 elseif cmd=='stop' then local _,msg=P:Stop();print('KoolSupport: '..msg)
 elseif cmd=='report' then P:Report()
 elseif cmd=='native' then P:Native()
 elseif cmd=='last' or cmd:match('^last %d+$') then
  local index=tonumber(cmd:match('%d+')) or 1
  local rec=history()[index];if rec then P:Report(rec) else print('KoolSupport: no saved report at '..index) end
 elseif cmd=='history' then
  for i,rec in ipairs(history()) do print(('%d: %s | %.1fs | %s'):format(i,rec.version,rec.duration,rec.reason)) end
  if #history()==0 then print('KoolSupport: no saved reports.') end
 elseif cmd=='reset' and not P.active then P:Reset();print('KoolSupport: counters cleared.')
 else print('/ksperf start | stop | report | native | last [1-5] | history | reset (while stopped)') end
end

-- No extra polling or timer. WoW commits SavedVariables on normal logout/reload.
-- A crash or forced kill can still lose the active session.
if type(CreateFrame)=='function' then
 local logout=CreateFrame('Frame');logout:RegisterEvent('PLAYER_LOGOUT')
 logout:SetScript('OnEvent',function()
  if P.active then P:Save('logout/reload') end
 end)
end
