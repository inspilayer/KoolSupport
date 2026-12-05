-- Explicit, reciprocal trust. No discovery broadcast, no executable serialization.
local V=KSVault
local PREFIX='KSVault9'; local MAX=10000; local CHUNK=180; local WINDOW=48
local function ordered(t) local keys={};for k in pairs(t) do keys[#keys+1]=k end;table.sort(keys);local i=0;return function() i=i+1;local k=keys[i];if k~=nil then return k,t[k] end end end
local function norm(s) return type(s)=='string' and s:lower():gsub('%s+',' '):match('^%s*(.-)%s*$') or '' end
local function numericName(s) return type(s)=='string' and s:match('^%s*%d+%s*$')~=nil end
local function escape(s) return (tostring(s or ''):gsub('[^%w_.%- ]',function(c)return ('%%%02X'):format(c:byte())end)) end
local function unescape(s) return V.clean((s:gsub('%%(%x%x)',function(c)return string.char(tonumber(c,16))end))) end
local function split(s,sep) local t={};for part in (s..sep):gmatch('(.-)'..sep) do t[#t+1]=part end;return t end
local function num(s,max) local n=tonumber(s or "");return V.integer(n,max) and n or nil end
function V:Serialize()
 local rows={};for guid,c in ordered(self:DB().localChars) do
  rows[#rows+1]=table.concat({'C',escape(guid),escape(c.name),escape(c.realm),escape(c.class),c.level or 0,c.gold or 0,c.goldAt or 0},'|')
  if c.progress then
   local pr=c.progress
   rows[#rows+1]=table.concat({'P',pr.at,escape(pr.faction)},'|')
   for key,status in ordered(pr.states) do rows[#rows+1]='A|'..key..'|'..status end
  end
  if c.professions then
   rows[#rows+1]='F|'..c.professions.at
   for name,p in ordered(c.professions.skills) do
    rows[#rows+1]=table.concat({'J',escape(name),p.rank,p.max,p.at,p.recipeAt,p.coverage},'|')
    for id,r in ordered(p.recipes) do
     local m=r.materials;local parts={};if m then for item,q in ordered(m.items) do parts[#parts+1]=item..':'..q end;table.sort(parts) end
     rows[#rows+1]=table.concat({'R',id,escape(r.name),r.output,r.at,m and m.at or 0,table.concat(parts,',')},'|')
    end
   end
  end
  for _,k in ipairs(self.locations) do local s=c.stores[k];if s then
   rows[#rows+1]=table.concat({'S',k,s.at,s.free,s.slots},'|')
   for id,n in ordered(s.items) do rows[#rows+1]=id..':'..n end
  end end
 end
 local raw=table.concat(rows,';')
 if KoolSupport.Perf and KoolSupport.Perf.active then KoolSupport.Perf:Count('Sync.snapshotBytes',#raw) end
 return raw
end
function V:Deserialize(raw)
 if #raw>MAX*CHUNK then return end
 local result,c,s,count={},nil,nil,0;local profession,skillCount,recipeCount=nil,0,0
 if raw=='' then return result end
 for _,row in ipairs(split(raw,';')) do
  if row:sub(1,2)=='C|' then
   local f=split(row,'|');local id=unescape(f[2] or '');local level,gold,at=num(f[6],1000),num(f[7],1e13),num(f[8],9999999999)
   if #f~=8 or not id:match('^Player[%w%-]+$') or result[id] or not level or not gold or not at or count>=100 then return end
   local name=unescape(f[3]);if name=='' then return end
   c={name=name,realm=unescape(f[4]),class=unescape(f[5]),level=level,gold=gold,goldAt=at,stores={}};result[id]=c;s=nil;profession=nil;skillCount=0;recipeCount=0;count=count+1
  elseif row:sub(1,2)=='P|' then
   local f=split(row,'|');local at=num(f[2],9999999999);local faction=f[3]
   if not c or c.progress or #f~=3 or not at or (faction~='Horde' and faction~='Alliance' and faction~='Unknown') then return end
   c.progress={at=at,faction=faction,states={}};s=nil;profession=nil
  elseif row:sub(1,2)=='A|' then
   local f=split(row,'|');local key,status=f[2],f[3]
   if not c or not c.progress or s or #f~=3 or not V.ValidProgressKey(key) or not V.statusNames[status] or c.progress.states[key] then return end
   c.progress.states[key]=status
  elseif row:sub(1,2)=='F|' then
   local f=split(row,'|');local at=num(f[2],9999999999)
   if not c or c.professions or #f~=2 or not at then return end
   c.professions={at=at,skills={}};s=nil;profession=nil
  elseif row:sub(1,2)=='J|' then
   local f=split(row,'|');local name=unescape(f[2] or '');local rank,maxRank,at,recipeAt=num(f[3],10000),num(f[4],10000),num(f[5],9999999999),num(f[6],9999999999);local coverage=f[7]
   if not c or not c.professions or s or #f~=7 or name=='' or c.professions.skills[name] or skillCount>=32 or not rank or not maxRank or maxRank==0 or rank>maxRank or not at or not recipeAt or (coverage~='none' and coverage~='partial' and coverage~='all') then return end
   if (coverage=='none')~=(recipeAt==0) then return end
   profession={rank=rank,max=maxRank,at=at,recipeAt=recipeAt,coverage=coverage,recipes={}};c.professions.skills[name]=profession;skillCount=skillCount+1
  elseif row:sub(1,2)=='R|' then
   local f=split(row,'|');local id,output,at=num(f[2],100000000),num(f[4],100000000),num(f[5],9999999999);local name=unescape(f[3] or '')
   if not profession or profession.coverage=='none' or #f~=7 or not id or id==0 or not output or not at or name=='' or profession.recipes[id] or recipeCount>=10000 then return end
   local matAt=num(f[6],9999999999);if not matAt or matAt>at then return end
   local materials
   if matAt>0 then
    local items,parts={},split(f[7],',');if #parts<1 or #parts>40 then return end
    for _,part in ipairs(parts) do local a,b=part:match('^(%d+):(%d+)$');local item,q=num(a,100000000),num(b,100000)
     if not item or item==0 or not q or q==0 or items[item] then return end;items[item]=q
    end
    materials={at=matAt,items=items}
   elseif f[7]~='' then return end
   profession.recipes[id]={name=name,output=output,at=at,materials=materials};recipeCount=recipeCount+1
  elseif row:sub(1,2)=='S|' then
   local f=split(row,'|');local k=f[2];local at,free,slots=num(f[3],9999999999),num(f[4],5000),num(f[5],5000)
   if not c or #f~=5 or not (k=='bags' or k=='bank' or k=='keys' or k=='gear' or k=='mail') or c.stores[k] or not at or not free or not slots or free>slots then return end
   s={at=at,free=free,slots=slots,items={}};c.stores[k]=s;profession=nil
  else
   local a,b=row:match('^(%d+):(%d+)$');local id,n=num(a,100000000),num(b,10000000)
   if not s or not id or id==0 or not n or n==0 or s.items[id] then return end;s.items[id]=n
  end
 end
 return result
end
function V:Merge(records)
 local db=self:DB();for id,c in pairs(records) do if not db.localChars[id] then
  local old=db.remote[id];if old then for k,s in pairs(old.stores) do if not c.stores[k] or c.stores[k].at<s.at then c.stores[k]=s end end;if old.progress and (not c.progress or old.progress.at>c.progress.at) then c.progress=old.progress end;if old.professions and (not c.professions or old.professions.at>c.professions.at) then c.professions=old.professions end;if old.professions and c.professions then for name,p in pairs(c.professions.skills) do local prior=old.professions.skills[name];if prior then for rid,r in pairs(p.recipes) do local prev=prior.recipes[rid];if prev and prev.at>r.at then p.recipes[rid]=prev end end end end end;if (old.goldAt or 0)>(c.goldAt or 0) then c.gold=old.gold;c.goldAt=old.goldAt end end
  db.remote[id]=c
 end end
 self.revision=(self.revision or 0)+1
end

-- Game IDs are saved as routing hints, never sufficient on their own for trust.
-- Unknown characters on an explicitly paired game ID require live same-BNet ownership.
local function guidOK(g) return type(g)=='string' and #g<=100 and g:match('^Player[%w%-]+$')~=nil end
local function gameInfo(id)
 local info,ok=V.call(C_BattleNet and C_BattleNet.GetGameAccountInfoByID,id)
 if not ok then return nil,'game lookup unavailable' end
 if type(info)~='table' then return nil,'no game record for this ID' end
 if not V.readable(info.isOnline) or not V.readable(info.playerGuid) then return nil,'presence fields protected' end
 if info.isOnline==false then return nil,'Battle.net reports offline' end
 if not guidOK(info.playerGuid) then return nil,'online presence has no readable character GUID' end
 return info
end
local function peerSet() local p=V:DB().prefs; if type(p.peerGUIDs)~='table' then p.peerGUIDs={} end;return p.peerGUIDs end
-- A BNGetInfo account/presence ID is not a verified game-account route.
local function routeForGUID(guid)
 if not V.readable(guid) or not guidOK(guid) then return nil end
 local info,ok=V.call(C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID,guid)
 if not ok or type(info)~='table' or not V.readable(info.playerGuid) or info.playerGuid~=guid or not V.integer(info.gameAccountID,1e12) or info.gameAccountID==0 then return nil end
 local checked=gameInfo(info.gameAccountID)
 if checked and checked.playerGuid==guid then return info.gameAccountID end
end
function V:OwnID()
 return routeForGUID(V.call(UnitGUID,'player'))
end
-- Returns true, false (explicit mismatch), or nil (identity unavailable).
local function sameBattleNet(guid)
 local api=C_BattleNet or {};local own=V.call(UnitGUID,'player')
 if not guidOK(own) or not guidOK(guid) or own==guid then return false,'invalid peer GUID' end
 local a=V.call(api.GetAccountInfoByGUID,own);local b=V.call(api.GetAccountInfoByGUID,guid)
 if type(b)~='table' then return nil,'peer account record missing' end
 local function field(t,k) if type(t)=='table' and V.readable(t[k]) then return t[k] end end
 local ownTag=field(a,'battleTag');local peerTag=field(b,'battleTag')
 if type(ownTag)~='string' or ownTag=='' then local _,ok,tag=V.call(BNGetInfo);if ok then ownTag=tag end end
 local x,y=field(a,'bnetAccountID'),field(b,'bnetAccountID')
 local tags=type(ownTag)=='string' and ownTag~='' and type(peerTag)=='string' and peerTag~=''
 local ids=V.integer(x,1e12) and V.integer(y,1e12) and x>0 and y>0
 if tags and ownTag==peerTag then return true,'BattleTag matched' end
 if ids and x==y then return true,'account ID matched' end
 if tags or ids then return false,'Battle.net ownership mismatch' end
 return nil,'account identity fields missing'
end
local function peerGame(id)
 if not V.integer(id,1e12) or id==0 then return nil,'invalid numeric ID' end
 if id==V:OwnID() then return nil,'this is your own local game ID' end
 local info,why=gameInfo(id);if not info then return nil,why end
 if info.playerGuid==V.call(UnitGUID,'player') or V:DB().localChars[info.playerGuid] then return nil,'this character belongs to the local cache' end
 if not V.readable(info.gameAccountID) or (info.gameAccountID~=nil and info.gameAccountID~=id) then return nil,'game ID mismatch or protected' end
 if not V.readable(info.clientProgram) or (info.clientProgram~=nil and info.clientProgram~='WoW') then return nil,'not a readable WoW presence' end
 return info
end
-- Pending IDs are routing hints only. Never authorize an inventory request from one.
function V:PairReason(id)
 local info,why=peerGame(id);if not info then return false,why end
 local owns,reason=sameBattleNet(info.playerGuid);return owns==true,reason
end
local function probeSend(id,msg)
 local fn=C_BattleNet and C_BattleNet.SendGameData or BNSendGameData
 if type(fn)~='function' then return false,'BNet send API unavailable' end
 local ok,result=pcall(fn,id,PREFIX,msg)
 local accepted=ok and V.readable(result) and result~=false and (type(result)~='number' or result==0)
 return accepted,accepted and 'API accepted (not delivery)' or ('API rejected'..(ok and V.readable(result) and type(result)=='number' and (' code '..result) or ''))
end
function V:Probe(id)
 if not self:Enabled() or KoolSupport:IsInCombat() then return end
 local p=self:DB().prefs
 if id~=p.pendingGamePeer and id~=p.gamePeer then return end
 if not V.integer(id,1e12) or id==0 or id==self:OwnID() then return end
 if self.lastProbeAt and self.now()-self.lastProbeAt<5 then return end
 self.lastProbeAt=self.now();self.probeNonce=('%d%06d'):format(self.now(),math.random(0,999999))
 local ok,why=probeSend(id,'P|'..self.probeNonce);self.probeState=why;self.probeID=id
end
function V:PairGameID(target)
 if self:DB().prefs.privateSync then return false,'Private sync configured. Unlink before switching transports.' end
 local id=num(target,1e12)
 if not id or id==0 or id==self:OwnID() then return false,'Enter the other verified game ID (not your own).' end
 local ok,why=self:PairReason(id)
 if ok then return self:Pair('bn',tostring(id),true) end
 local p=self:DB().prefs
 -- Stop any old transport while a new ID is being verified; keep imported records.
 p.pendingGamePeer=id;p.gamePeer=nil;p.peer=nil;p.peerGUIDs={};p.autoSync=false
 self.bnPeer=nil;self.temporaryBN=nil;self.invalidNumericPeer=nil;self.incoming=nil;self.outgoing=nil;self.ack=nil;self.completed=nil
 self.probeState=nil;self.lastProbeAt=nil;self.lastProbeReceived=nil;self.lastProbeReply=nil;self.nextPairCheck=self.now()+5
 self.status='Pair pending: '..why..'. No inventory shared.'
 self:Probe(id);return false,self.status
end
function V:PairTarget()
 local guid=V.call(UnitGUID,'target');local own=V.call(UnitGUID,'player')
 if not guidOK(guid) or guid==own or self:DB().localChars[guid] then return false,'Select your OTHER online player character first.' end
 local id=routeForGUID(guid)
 if not id then return false,'Target has no verified BNet route. Try Pair name on both clients (same faction/realm).' end
 if sameBattleNet(guid)==true then return self:PairGameID(tostring(id)) end
 return self:Pair('bn',tostring(id))
end
local function knownBN(id)
 if not V.integer(id,1e12) or id==0 or id==V:OwnID() then return false end
 local info=peerGame(id);if not info then return false end
 local p=V:DB().prefs
 if p.gamePeer then
  if id~=p.gamePeer then return false end
  -- Fail closed on a different account, even if its GUID was once trusted.
  local ownership=sameBattleNet(info.playerGuid)
  return ownership==true
 end
 return peerSet()[info.playerGuid]==true
end
local function privateConfig()
 local p=V:DB().prefs;local c=p.privateSync
 if type(c)=='table' and (c.role=='main' or c.role=='alt') and type(c.key)=='string' and #c.key>=24 then return c end
end
local function validName(name)
 return V.readable(name) and type(name)=='string' and #name>0 and #name<=100 and not numericName(name) and not name:find('[%c|]')
end
local function privateRoute()
 local r=V.privateRoute
 return r and V.now()<=r.expires and r.name or nil
end
local function allowed(mode,sender)
 if not V:Enabled() or not V.readable(sender) then return false end
 if privateConfig() then return mode=='whisper' and validName(sender) and norm(privateRoute())==norm(sender) end
 if mode=='bn' then
  -- Temporary fallback is deliberately session-local, never restored from disk.
  return knownBN(sender) or (V.temporaryBN~=nil and sender==V.temporaryBN)
 end
 local p=V:DB().prefs;return not p.gamePeer and type(p.peer)=='string' and p.peer~='' and not numericName(p.peer) and not numericName(sender) and norm(p.peer)==norm(sender)
end
function V:ResolvePeer()
 local p=self:DB().prefs
 if privateConfig() then local name=privateRoute();if name then return 'whisper',name end;return nil end
 if p.pendingGamePeer then return nil end
 if numericName(p.peer) then
  p.peer=nil
  if not p.gamePeer then p.autoSync=false;self.invalidNumericPeer=true;self.incoming=nil;self.outgoing=nil;self.ack=nil;self.completed=nil end
 end
 if p.gamePeer then
  if knownBN(p.gamePeer) then self.bnPeer=p.gamePeer;return 'bn',p.gamePeer end
  self.bnPeer=nil;return nil
 end
 if self.invalidNumericPeer then return nil end
 if p.peer and p.peer~='' then return 'whisper',p.peer end
 if self.bnPeer and allowed('bn',self.bnPeer) then return 'bn',self.bnPeer end
 self.bnPeer=nil
 local api=C_BattleNet or {}
 for guid in ordered(peerSet()) do
  local info,ok=V.call(api.GetGameAccountInfoByGUID,guid)
  if ok and type(info)=='table' and V.readable(info.gameAccountID) and V.readable(info.playerGuid) and info.playerGuid==guid and knownBN(info.gameAccountID) then
   self.bnPeer=info.gameAccountID;return 'bn',self.bnPeer
  end
 end
 -- Some clients expose peers only through the friends list. Match the GUID, not a name or a reused numeric ID.
 local n=V.call(BNGetNumFriends);if V.integer(n,1000) then
  for i=1,n do
   local count=V.call(api.GetFriendNumGameAccounts,i)
   if V.integer(count,100) then for j=1,count do
    local info,ok=V.call(api.GetFriendGameAccountInfo,i,j)
    if ok and type(info)=='table' and V.readable(info.gameAccountID) and V.readable(info.playerGuid) and guidOK(info.playerGuid) and peerSet()[info.playerGuid] and knownBN(info.gameAccountID) then self.bnPeer=info.gameAccountID;return 'bn',self.bnPeer end
   end end
  end
 end
end
-- Private auto sync is driven by the secondary's authenticated activity.
local IDLE_REFRESH=300
local HELLO_REFRESH=90
local RETRY_DELAYS={30,60,120,300,600}
local function backoff(self,reason)
 local c=privateConfig();if not c then return end
 self.incoming=nil;self.outgoing=nil;self.ack=nil;self.completed=nil
 self.privateRoute=nil;self.privateHello=nil;self.privateChallenge=nil
 self.noticePending=true;self.nextAuto=math.huge
 if c.role=='alt' then
  self.privateFailures=math.min((self.privateFailures or 0)+1,#RETRY_DELAYS)
  self.nextPrivateHello=self.now()+RETRY_DELAYS[self.privateFailures]
  self.status=reason..'; retry in '..RETRY_DELAYS[self.privateFailures]..'s. Cache retained.'
 else
  self.status=reason..'; waiting for an alt to reconnect. Cache retained.'
 end
end
local function trackWhisper(target)
 if privateConfig() then V.lastWhisperTarget=target;V.lastWhisperAt=V.now() end
end
local function send(mode,target,msg)
 if mode=='whisper' and numericName(target) then return false end
 if not allowed(mode,target) or #msg>255 then return false end
 local fn=C_ChatInfo and C_ChatInfo.SendAddonMessage;local ok,result
 if mode=='bn' then fn=C_BattleNet and C_BattleNet.SendGameData or BNSendGameData;if type(fn)~='function' then return false end;ok,result=pcall(fn,target,PREFIX,msg)
 else if type(fn)~='function' then return false end;trackWhisper(target);ok,result=pcall(fn,PREFIX,msg,'WHISPER',target) end
 local accepted=ok and V.readable(result) and result~=false and (type(result)~='number' or result==0)
 V.lastTransport=(mode=='bn' and 'BNet game data' or 'Character whisper')..' / '..(accepted and 'API accepted' or 'API rejected')
 if ok and V.readable(result) and type(result)=='number' then V.lastTransport=V.lastTransport..' (code '..result..')' end
 if KoolSupport.Perf and KoolSupport.Perf.active then KoolSupport.Perf:Count(accepted and 'Sync.acceptedMessages' or 'Sync.rejectedMessages');if accepted then KoolSupport.Perf:Count('Sync.acceptedBytes',#msg) end end
 return accepted
end
local function routeGUID(mode,target) local info=mode=='bn' and gameInfo(target);return info and info.playerGuid or nil end
local function same(r,mode,sender) return r and r.mode==mode and (mode=='bn' and r.target==sender and (not r.guid or r.guid==routeGUID(mode,sender)) or mode=='whisper' and norm(r.target)==norm(sender)) end
local function resetTransfers(self) self.incoming=nil;self.outgoing=nil;self.ack=nil;self.completed=nil end
local function clearPrivate(self)
 self:DB().prefs.privateSync=nil;self.privateRoute=nil;self.privateHello=nil;self.privateChallenge=nil;self.nextPrivateHello=nil;self.privateFailures=nil;self.lastWhisperTarget=nil;self.lastWhisperAt=nil
end
-- Only handshake frames may use this raw route; never an inventory message.
local function handshakeSend(target,msg)
 if not validName(target) or #msg>255 or not msg:match('^Z[1234]|') then return false end
 local fn=C_ChatInfo and C_ChatInfo.SendAddonMessage
 if type(fn)~='function' then return false end
 trackWhisper(target)
 local ok,result=pcall(fn,PREFIX,msg,'WHISPER',target)
 local accepted=ok and V.readable(result) and result~=false and (type(result)~='number' or result==0)
 V.lastTransport='Private handshake / '..(accepted and 'API accepted' or 'API rejected')
 return accepted
end
local function fresh(self)
 self.privateCounter=(self.privateCounter or 0)+1
 return ('%d-%d-%06d-%06d'):format(self.now(),self.privateCounter,math.random(0,999999),math.random(0,999999))
end
local function mac(c,stage,a,b) return V.PrivateMAC(c.key,'KSVault9|'..stage..'|'..a..'|'..(b or '')) end
function V:ConfigurePrivate(role,anchor,key)
 if not self:Enabled() or KoolSupport:IsInCombat() then return false,'Configure private sync outside combat.' end
 if role~='main' and role~='alt' then return false,'Choose main or secondary account.' end
 if type(key)~='string' or #key<24 or #key>64 or not key:match('^[%w_%-]+$') then return false,'Use the same random 24-64 character code on both licenses (letters, digits, hyphen, underscore).' end
 anchor=type(anchor)=='string' and anchor:match('^%s*(.-)%s*$') or ''
 if role=='alt' and not validName(anchor) then return false,'Enter the main character full name (the working whisper target).' end
 local p=self:DB().prefs;clearPrivate(self);resetTransfers(self)
 p.privateSync={role=role,anchor=role=='alt' and anchor or nil,key=key};p.peer=nil;p.gamePeer=nil;p.pendingGamePeer=nil;p.peerGUIDs={};p.autoSync=true;p.rxBase=nil;p.txBase=nil;p.lastDigest=nil;p.replaceRemoteOnSync=true;p.lastSyncAt=nil
 self.bnPeer=nil;self.temporaryBN=nil;self.invalidNumericPeer=nil;self.probeState=nil;self.lastReply=nil;self.nextAuto=self.now()+2;self.nextPrivateHello=self.now();self.noticePending=true;self.nextNotice=self.now()+2
 self.status=role=='main' and 'Private main ready; waiting for secondary license.' or 'Private secondary ready; connecting to main.';self.revision=(self.revision or 0)+1
 return true
end
function V:PrivateHello(manual)
 local c=privateConfig();if not c or c.role~='alt' or not self:Enabled() or KoolSupport:IsInCombat() then return end
 local now=self.now();if not manual and now<(self.nextPrivateHello or 0) then return end
 local h=self.privateHello
 if not h or h.expires<now then h={a=fresh(self),expires=now+60};self.privateHello=h end
 -- A missing reply is also a failed attempt, even if the send API returns success.
 self.privateFailures=math.min((self.privateFailures or 0)+1,#RETRY_DELAYS)
 self.nextPrivateHello=now+RETRY_DELAYS[self.privateFailures]
 if not handshakeSend(c.anchor,'Z1|'..h.a..'|'..mac(c,'hello',h.a)) then
  self.privateFailures=math.max(0,self.privateFailures-1);backoff(self,'Private handshake unavailable')
 end
end
local function activate(self,name)
 local old=privateRoute();local changed=norm(old)~=norm(name)
 if changed then resetTransfers(self);self.lastReply=nil;self.nextAuto=self.now()+1;self.noticePending=true;self.nextNotice=self.now()+2 end
 self.privateRoute={name=name,expires=self.now()+240};self.privateFailures=0
 if changed then self.status='Private sync authenticated: '..name;self.revision=(self.revision or 0)+1 end
end
function V:PrivateReceive(sender,msg)
 local c=privateConfig();if not c or not self:Enabled() or KoolSupport:IsInCombat() or not validName(sender) then return end
 local now=self.now();local stage,a,b,tag=msg:match('^Z([234])|([%d%-]+)|([%d%-]+)|([0-9a-f]+)$')
 if not stage then stage,a,tag=msg:match('^Z(1)|([%d%-]+)|([0-9a-f]+)$') end
 if not stage or #a>48 or (b and #b>48) or #tag~=64 then return end
 if stage=='1' and c.role=='main' then
  -- Bound CPU and pending state. No reply to an invalid proof.
  if self.privateVerifyAt and now-self.privateVerifyAt<1 then return end;self.privateVerifyAt=now
  if tag~=mac(c,'hello',a) then return end
  local h=self.privateChallenge
  if not h or h.expires<now or norm(h.sender)~=norm(sender) or h.a~=a then h={sender=sender,a=a,b=fresh(self),expires=now+60};self.privateChallenge=h end
  handshakeSend(sender,'Z2|'..a..'|'..h.b..'|'..mac(c,'challenge',a,h.b))
 elseif stage=='2' and c.role=='alt' and norm(sender)==norm(c.anchor) then
  local h=self.privateHello;if not h or h.expires<now or h.a~=a or tag~=mac(c,'challenge',a,b) then return end
  h.b=b;handshakeSend(sender,'Z3|'..a..'|'..b..'|'..mac(c,'proof',a,b))
 elseif stage=='3' and c.role=='main' then
  local h=self.privateChallenge;if not h or h.expires<now or norm(h.sender)~=norm(sender) or h.a~=a or h.b~=b or tag~=mac(c,'proof',a,b) then return end
  activate(self,sender);if not handshakeSend(sender,'Z4|'..a..'|'..b..'|'..mac(c,'ready',a,b)) then backoff(self,'Private peer unavailable') end
 elseif stage=='4' and c.role=='alt' and norm(sender)==norm(c.anchor) then
  local h=self.privateHello;if not h or h.expires<now or h.a~=a or h.b~=b or tag~=mac(c,'ready',a,b) then return end
  activate(self,sender);self.privateHello=nil;self.nextPrivateHello=now+HELLO_REFRESH
 end
end
function V:Pair(mode,target,accountMode)
 if privateConfig() then return false,'Private sync configured. Unlink before switching transports.' end
 if mode=='whisper' and numericName(target) then return self:PairGameID(target) end
 local p=self:DB().prefs;local id,name,info
 if mode=='bn' then
  id=num(target,1e12);if not id or id==0 then return false,'Enter a locally resolved peer game ID, or use Pair target.' end;info=gameInfo(id)
  if not info or info.playerGuid==V.call(UnitGUID,'player') or self:DB().localChars[info.playerGuid] then return false,'No verified remote character for this ID. Use Pair target or Pair name.' end
 else
  name=(target or ''):match('^%s*(.-)%s*$');if not name or name=='' or #name>100 or name:find('[%c|]') then return false,'Enter the full character name.' end
 end
 if accountMode and (not info or sameBattleNet(info.playerGuid)~=true) then return false,'Same Battle.net ownership could not be verified.' end
 resetTransfers(self);p.pendingGamePeer=nil;self.invalidNumericPeer=nil;self.lastTransport=nil;p.replaceRemoteOnSync=true;p.peer=name;p.gamePeer=accountMode and id or nil;p.peerGUIDs={};p.lastSyncAt=nil;p.lastDigest=nil;p.rxBase=nil;p.txBase=nil;self.bnPeer=id;self.temporaryBN=nil
 if info then p.peerGUIDs[info.playerGuid]=true elseif id then self.temporaryBN=id end
 p.autoSync=accountMode==true;self.nextAuto=self.now()+5;self.nextNotice=self.now()+5;self.noticePending=accountMode==true
 self.status=accountMode and 'Game ID paired; auto sync enabled. Pair the other client once.' or info and 'Character-only BNet peer saved. Pair both clients, then Sync now.' or (id and 'Session-only peer: client did not expose a GUID. Pair both clients.' or 'Persistent name saved. Pair both clients, then Sync now.')
 return true
end
function V:CancelSync()
 resetTransfers(self);self.nextAuto=self.now()+60;self.nextPrivateHello=math.max(self.nextPrivateHello or 0,self.now()+60);self.nextNotice=math.max(self.nextNotice or 0,self.now()+60);self.status='Transfer cancelled locally; cached data and pairing retained.'
end
function V:Unlink()
 clearPrivate(self)
 local p=self:DB().prefs;p.pendingGamePeer=nil;self.probeState=nil;self.probeNonce=nil;self.invalidNumericPeer=nil;self.lastTransport=nil;self.bnPeer=nil;self.temporaryBN=nil;p.peer=nil;p.gamePeer=nil;p.lastSyncAt=nil;p.peerGUIDs={};p.lastDigest=nil;p.rxBase=nil;p.txBase=nil;p.autoSync=false;p.replaceRemoteOnSync=nil;self:DB().remote={};resetTransfers(self);self.status='Unlinked; imported cache cleared.';self.revision=(self.revision or 0)+1
end
function V:PeerLabel()
 local p=self:DB().prefs;local c=privateConfig();if c then return 'Private '..c.role..' / '..(privateRoute() or 'waiting for handshake') end;if p.pendingGamePeer then return 'Pending ID '..p.pendingGamePeer end;if p.gamePeer then return 'Game ID '..p.gamePeer..' (license)' end;if numericName(p.peer) or self.invalidNumericPeer then return 'Invalid numeric name; pair game ID again' end;if p.peer then return p.peer end
 local n=0;for _ in pairs(peerSet()) do n=n+1 end
 if n>0 then return ('BNet: %d trusted character(s)'):format(n) end
 return self.temporaryBN and 'BNet: session only' or 'None'
end
-- Integrity checksum, not authentication. The Blizzard sender and explicit peer list enforce trust.
local function digest(s)
 local a,b=1,0;for i=1,#s do a=(a+s:byte(i))%65521;b=(b+a)%65521 end
 return ('%d-%d-%d'):format(#s,a,b)
end
local function validDigest(s) return type(s)=='string' and #s<=32 and s:match('^%d+%-%d+%-%d+$')~=nil end
-- Row-level delta: copy contiguous runs of unchanged serialized records from an
-- acknowledged baseline; send literal rows for additions/changes. Omitted rows
-- are deletions. Reconstruct the exact original snapshot before deserialization.
local LIMIT=MAX*CHUNK
local function rowsOf(raw) return raw=='' and {} or split(raw,';') end
local function baseline(b)
 if type(b)~='table' or type(b.raw)~='string' or #b.raw>LIMIT or not validDigest(b.digest) then return end
 if digest(b.raw)==b.digest then return b end
end
function V:MakeDelta(base,raw)
 local a,b=rowsOf(base),rowsOf(raw);local first={}
 for i,row in ipairs(a) do if not first[row] then first[row]=i end end
 local ops={'X|'..digest(base)..'|'..digest(raw)};local i=1
 while i<=#b do
  local start=first[b[i]]
  if start then
   local n=1;while i+n<=#b and a[start+n]==b[i+n] do n=n+1 end
   ops[#ops+1]='K|'..start..'|'..n;i=i+n
  else ops[#ops+1]='L|'..b[i];i=i+1 end
 end
 local delta=table.concat(ops,';');if #delta<#raw and #delta<=LIMIT then return delta end
end
function V:ApplyDelta(base,payload)
 if type(base)~='string' or #base>LIMIT or type(payload)~='string' or #payload>LIMIT then return end
 local ops=split(payload,';');local old,want=ops[1]:match('^X|([%d%-]+)|([%d%-]+)$')
 if old~=digest(base) or not validDigest(want) then return end
 local a,out=rowsOf(base),{};local bytes=0
 local function add(row)
  if not row or row=='' then return false end
  bytes=bytes+#row+(#out>0 and 1 or 0);if bytes>LIMIT then return false end
  out[#out+1]=row;return true
 end
 for i=2,#ops do
  local op=ops[i];local start,n=op:match('^K|(%d+)|(%d+)$')
  if start then
   start,n=num(start,#a),num(n,#a)
   if not start or start<1 or not n or n<1 or start+n-1>#a then return end
   for j=start,start+n-1 do if not add(a[j]) then return end end
  elseif op:sub(1,2)=='L|' then if not add(op:sub(3)) then return end
  else return end
 end
 local raw=table.concat(out,';');if digest(raw)==want then return raw end
end
local function windowEnd(i,n) return math.min(n,math.ceil(i/WINDOW)*WINDOW) end
function V:Request(forceFull,automatic)
 if not self:Enabled() then return end
 if KoolSupport:IsInCombat() then self.status='Sync available outside combat.';return end
 local c=privateConfig()
 self.nextAuto=c and (c.role=='main' and math.huge or self.now()+IDLE_REFRESH) or self.now()+(self:DB().prefs.gamePeer and 30 or 900)
 if self.incoming then self.status='Transfer already pending.';return end
 local mode,target=self:ResolvePeer()
 if not target and c then self.status='Private sync waiting for authenticated peer.';if c.role=='alt' and not automatic then self:PrivateHello(true) end;return end
 if not target and self:DB().prefs.pendingGamePeer then local id=self:DB().prefs.pendingGamePeer;local _,why=self:PairReason(id);self.status='Pair pending: '..why..'. No inventory shared.';self:Probe(id);return end
 if not target then self.status=self.invalidNumericPeer and 'Old numeric name removed; pair game ID again. Cache retained.' or (self:DB().prefs.gamePeer and ('Peer unavailable: '..select(2,self:PairReason(self:DB().prefs.gamePeer))..'; cache retained.') or 'No verified pairing; cache retained.');self.nextAuto=self.now()+(self:DB().prefs.gamePeer and 10 or 60);return end
 local p=self:DB().prefs;local base=not forceFull and baseline(p.rxBase);local d=base and base.digest or '-';if not base and not forceFull then p.rxBase=nil end
 local nonce=('%d%06d'):format(self.now(),math.random(0,999999));local r={mode=mode,target=target,nonce=nonce,guid=routeGUID(mode,target),parts={},got=0,deadline=self.now()+120,requested=self.now(),tries=1,prior=d,base=base and base.raw,upto=0}
 self.incoming=r
 if send(mode,target,'Q|'..nonce..'|'..d) then self.status=(forceFull and 'Requested full snapshot via ' or 'Requested update via ')..(mode=='bn' and 'BNet game data.' or 'character whisper.') else self.incoming=nil;if c then backoff(self,'Private request failed') else self.status='Send failed: '..(self.lastTransport or 'route unavailable');self.nextAuto=self.now()+60 end end
end
local function queueAck(self,r,last)
 self.ack={mode=r.mode,target=r.target,guid=r.guid,nonce=r.nonce,last=last,deadline=self.now()+120}
end
function V:Receive(mode,sender,msg)
 if mode=='whisper' and V.readable(msg) and type(msg)=='string' and #msg<=255 and msg:match('^Z[1234]|') then self:PrivateReceive(sender,msg);return end
 if mode=='bn' and self:Enabled() and V.integer(sender,1e12) and sender>0 and V.readable(msg) and type(msg)=='string' and #msg<=64 and not KoolSupport:IsInCombat() then
  local p=self:DB().prefs
  if sender==p.pendingGamePeer or sender==p.gamePeer then
   local ping=msg:match('^P|(%d+)$');local pong=msg:match('^E|(%d+)$')
   if ping and #ping<=20 then
    if not self.lastProbeReply or self.now()-self.lastProbeReply>=3 then self.lastProbeReply=self.now();probeSend(sender,'E|'..ping) end
    return
   elseif pong and #pong<=20 then
    if sender==self.probeID and pong==self.probeNonce then self.probeState='Round trip confirmed; ownership still required';self.lastProbeReceived=self.now();self.revision=(self.revision or 0)+1 end
    return
   end
  end
 end
 if not allowed(mode,sender) or not V.readable(msg) or type(msg)~='string' or #msg>255 then return end
 self.lastReceiveRoute=(mode=='bn' and 'BNet game data' or 'Character whisper')
 if msg=='N' then
  if (privateConfig() or (mode=='bn' and self:DB().prefs.gamePeer)) and self:DB().prefs.autoSync then self.nextAuto=math.min(self.nextAuto or self.now(),self.now()+2) end
  return
 end
 local nonce,prior=msg:match('^Q|(%d+)|([%d%-]+)$')
 if nonce and #nonce<=20 and (prior=='-' or validDigest(prior)) then
  if self.outgoing and not same(self.outgoing,mode,sender) and self.outgoing.mode=='bn' and self.outgoing.guid~=routeGUID(self.outgoing.mode,self.outgoing.target) then self.outgoing=nil end
  if self.outgoing or KoolSupport:IsInCombat() then return end
  if self.lastReply and self.now()-self.lastReply<3 then return end
  self.lastReply=self.now();local raw=self:Serialize();if #raw>LIMIT then self.status='Snapshot exceeds 1.8 MB limit; cache retained.';return end
  local d=digest(raw);local base=baseline(self:DB().prefs.txBase);local delta
  if prior~=d and base and prior==base.digest then delta=self:MakeDelta(base.raw,raw) end
  local payload=delta or raw;local n=math.max(1,math.ceil(#payload/CHUNK))
  self.outgoing={mode=mode,target=sender,nonce=nonce,guid=routeGUID(mode,sender),raw=payload,digest=digest(payload),snapshot=raw,snapshotDigest=d,delta=delta~=nil,n=n,i=1,start=1,finish=windowEnd(1,n),attempt=1,header=true,unchanged=prior==d,fail=0}
  self.status=delta and ('Sending incremental update: %d / %d bytes.'):format(#payload,#raw) or 'Sending full snapshot.';return
 end
 local token,last=msg:match('^A|(%d+)|(%d+)$');local out=self.outgoing
 if token then
  last=num(last,MAX)
  if same(out,mode,sender) and token==out.nonce and last==out.finish and out.i>out.finish then
   if last==out.n then self:DB().prefs.txBase={raw=out.snapshot,digest=out.snapshotDigest};self.outgoing=nil;self.status=out.delta and 'Peer acknowledged incremental update.' or 'Peer acknowledged full snapshot.'
   else out.start=last+1;out.i=out.start;out.finish=windowEnd(out.start,out.n);out.wait=nil;out.attempt=1;out.fail=0 end
  end;return
 end
 local r=self.incoming
 local token,d=msg:match('^U|(%d+)|([%d%-]+)$')
 if token then if same(r,mode,sender) and token==r.nonce and d==r.prior and validDigest(d) then self.incoming=nil;self:DB().prefs.lastSyncAt=self.now();self.status='Already up to date; no data transferred.' end;return end
 local token,n,size,d=msg:match('^H|(%d+)|(%d+)|(%d+)|([%d%-]+)$')
 if token then
  if not same(r,mode,sender) or token~=r.nonce then return end
  n,size=num(n,MAX),num(size,MAX*CHUNK)
  if not n or n<1 or not size or n~=math.max(1,math.ceil(size/CHUNK)) or not validDigest(d) or not d:match('^'..size..'%-') or (r.n and (r.n~=n or r.digest~=d or r.size~=size)) then return end
  r.n=n;r.size=size;r.digest=d;r.deadline=self.now()+120;return
 end
 local token,i,payload=msg:match('^D|(%d+)|(%d+)|(.*)$');i=num(i,MAX)
 if not token or not i or i<1 then return end
 local done=self.completed
 if same(done,mode,sender) and token==done.nonce and i<=done.last and self.now()<=done.deadline then if i==done.start or i==done.last then queueAck(self,done,done.last) end;return end
 if not same(r,mode,sender) or token~=r.nonce or not r.n or i>r.n then return end
 local expected=i==r.n and r.size-(r.n-1)*CHUNK or CHUNK
 if #payload~=expected then return end
 if i<=r.upto then if i==r.upto or i==r.upto-WINDOW+1 then queueAck(self,r,r.upto) end;return end
 local finish=windowEnd(r.upto+1,r.n);if i>finish then return end
 if not r.parts[i] then r.parts[i]=payload;r.got=r.got+1;r.deadline=self.now()+120 elseif r.parts[i]~=payload then self.incoming=nil;self.status='Conflicting chunks rejected; cache retained.';return end
 for k=r.upto+1,finish do if r.parts[k]==nil then return end end
 if finish==r.n then
  local payload=table.concat(r.parts);local raw
  local isDelta=payload:sub(1,2)=='X|'
  if #payload==r.size and digest(payload)==r.digest then
   if isDelta then raw=self:ApplyDelta(r.base,payload) else raw=payload end
  end
  local data=raw and self:Deserialize(raw)
  self.incoming=nil
  if not data then self:DB().prefs.rxBase=nil;self.nextAuto=self.now()+5;self.status='Invalid update rejected; cache kept. Next sync uses full recovery.';return end
  -- Learn the roster only from an already trusted BNet route whose actual character is in the snapshot.
  if mode=='bn' then local info=gameInfo(sender);if info and data[info.playerGuid] then for guid in pairs(data) do if guidOK(guid) and not self:DB().localChars[guid] then peerSet()[guid]=true end end;self.temporaryBN=nil end end
  local db=self:DB();local previous=db.prefs.rxBase
  -- A new pairing must not mix the previous peer's remote data with this one.
  if not previous and db.prefs.replaceRemoteOnSync then db.remote={} end
  for id in pairs(db.remote) do if not data[id] then db.remote[id]=nil end end
  self:Merge(data);db.prefs.rxBase={raw=raw,digest=digest(raw)};db.prefs.lastDigest=nil;db.prefs.replaceRemoteOnSync=nil
  db.prefs.lastSyncAt=self.now();self.completed={mode=mode,target=sender,guid=routeGUID(mode,sender),nonce=token,last=finish,start=r.upto+1,deadline=self.now()+180};self.status=isDelta and ('Sync complete: incremental %d / %d bytes.'):format(#payload,#raw) or 'Sync complete: verified full snapshot.'
 else r.upto=finish;self.status=('Receiving peer snapshot: %d/%d chunks'):format(r.got,r.n) end
 queueAck(self,r,finish)
end
function V:SyncTick()
 local now=self.now()
 if not self:Enabled() then resetTransfers(self);return end
 if KoolSupport:IsInCombat() then
  self.combatPause=self.combatPause or now;return
 end
 if self.combatPause then
  local delay=math.max(0,now-self.combatPause);self.combatPause=nil
  if self.incoming then self.incoming.deadline=self.incoming.deadline+delay;self.incoming.requested=self.incoming.requested+delay end
  if self.outgoing and self.outgoing.wait then self.outgoing.wait=self.outgoing.wait+delay end
  if self.ack then self.ack.deadline=self.ack.deadline+delay end
  if self.completed then self.completed.deadline=self.completed.deadline+delay end
 end
 local c=privateConfig()
 if c and self.syncReady and self:DB().prefs.autoSync and c.role=='alt' and now>=(self.nextPrivateHello or 0) then self:PrivateHello();return end
 local pending=self:DB().prefs.pendingGamePeer
 if self.syncReady and pending and now>=(self.nextPairCheck or 0) then
  self.nextPairCheck=now+10
  local verified,why=self:PairReason(pending)
  if verified then self:Pair('bn',tostring(pending),true);self.probeState='Ownership verified';return end
  self.status='Pair pending: '..why..'. No inventory shared.'
  if not self.lastProbeReceived or now-self.lastProbeReceived>60 then self:Probe(pending) end
 end
 local r=self.incoming
 if r and (not allowed(r.mode,r.target) or (r.guid and r.guid~=routeGUID(r.mode,r.target)) or now>r.deadline) then if c then backoff(self,'Private sync timed out');return end;self.incoming=nil;self.status='Sync interrupted; cached data retained.';self.nextAuto=now+(self:DB().prefs.gamePeer and 2 or 60);r=nil end
 if r and not r.n and now-r.requested>=20 and r.tries<4 then
  if c and r.tries>=2 then backoff(self,'No private sync reply');return end
  r.tries=r.tries+1;r.requested=now;if not send(r.mode,r.target,'Q|'..r.nonce..'|'..r.prior) and c then backoff(self,'Private request retry failed') end;return
 end
 if self.completed and now>self.completed.deadline then self.completed=nil end
 if self.ack then local a=self.ack;if now>a.deadline or not allowed(a.mode,a.target) or (a.guid and a.guid~=routeGUID(a.mode,a.target)) then self.ack=nil elseif send(a.mode,a.target,('A|%s|%d'):format(a.nonce,a.last)) then self.ack=nil;return elseif c then backoff(self,'Private acknowledgement failed');return end end
 -- A dirty hint has no inventory data; the paired peer pulls a validated snapshot.
 if self.syncReady and (self:DB().prefs.gamePeer or (c and c.role=='alt')) and self:DB().prefs.autoSync and self.noticePending and now>=(self.nextNotice or 0) then
  local mode,target=self:ResolvePeer();self.nextNotice=now+(c and 30 or 10)
  if target then if send(mode,target,'N') then self.noticePending=false;return elseif c then backoff(self,'Private notice failed');return end end
 end
 if self.syncReady and self:DB().prefs.autoSync==true and (not privateConfig() or privateRoute()) and not self.incoming and not self.outgoing and now>=(self.nextAuto or 0) then self:Request(nil,true);return end
 r=self.outgoing;if not r then return end
 if not allowed(r.mode,r.target) or (r.guid and r.guid~=routeGUID(r.mode,r.target)) then self.outgoing=nil;self.status='Peer disconnected; transfer stopped.';return end
 if r.wait and now<r.wait then return end
 if r.wait then
  if r.attempt>=(c and 2 or 4) then if c then backoff(self,'Private acknowledgement timed out') else self.outgoing=nil;self.status='Peer acknowledgement timed out; cache retained.' end;return end
  r.attempt=r.attempt+1;r.i=r.start;r.header=r.start==1;r.wait=nil;r.fail=0
 end
 local msg
 if r.unchanged then msg='U|'..r.nonce..'|'..r.digest
 elseif r.header then msg=('H|%s|%d|%d|%s'):format(r.nonce,r.n,#r.raw,r.digest)
 else local part=r.raw:sub((r.i-1)*CHUNK+1,r.i*CHUNK);msg=('D|%s|%d|%s'):format(r.nonce,r.i,part) end
 if not send(r.mode,r.target,msg) then if c then backoff(self,'Private transfer send failed');return end;r.fail=r.fail+1;if r.fail>=20 then self.outgoing=nil;self.status='Send repeatedly failed; peer cache retained.' end;return end
 r.fail=0
 if r.unchanged then self:DB().prefs.txBase={raw=r.snapshot,digest=r.snapshotDigest};self.outgoing=nil;self.status='Peer already has this snapshot.';return end
 if r.header then r.header=false;return end
 r.i=r.i+1;if r.i>r.finish then r.wait=now+12 end
end
function V:LocalChanged()
 if not self:DB().prefs.gamePeer and not privateConfig() then return end
 if not self.noticePending then self.nextNotice=math.max(self.nextNotice or 0,self.now()+(privateConfig() and 5 or 2)) end
 self.noticePending=true
end
function V:PrivateSystemMessage(msg)
 if not privateConfig() or not self.lastWhisperTarget or self.now()-(self.lastWhisperAt or 0)>5 or not self.readable(msg) or type(msg)~='string' then return end
 local fmt=ERR_CHAT_PLAYER_NOT_FOUND_S
 if type(fmt)~='string' then return end
 local target=self.lastWhisperTarget
 local ok,expected=pcall(string.format,fmt,target)
 local short=target:match('^(.-)%-[^%-]+$')
 local ok2,expected2=false,nil;if short then ok2,expected2=pcall(string.format,fmt,short) end
 if (ok and msg==expected) or (ok2 and msg==expected2) then
  self.lastWhisperTarget=nil;self.lastWhisperAt=nil;backoff(self,'Private peer not online')
 end
end
local f=CreateFrame('Frame');local elapsed=0
for _,e in ipairs({'PLAYER_LOGIN','CHAT_MSG_ADDON','BN_CHAT_MSG_ADDON','CHAT_MSG_SYSTEM'}) do pcall(f.RegisterEvent,f,e) end
f:SetScript('OnEvent',function(_,e,prefix,msg,channel,sender)
 if e=='PLAYER_LOGIN' then V.syncReady=true;local p=V:DB().prefs;if numericName(p.peer) then p.peer=nil;if not p.gamePeer then p.autoSync=false;V.invalidNumericPeer=true;V.status='Old numeric name removed; pair game ID again. Cache retained.' end end;V.nextAuto=V.now()+((V:DB().prefs.gamePeer or privateConfig()) and 5 or 30);V.noticePending=true;V.nextNotice=V.now()+5;V.nextPrivateHello=V.now()+2;local fn=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix;if fn then pcall(fn,PREFIX) end;return end
 if e=='CHAT_MSG_SYSTEM' then pcall(V.PrivateSystemMessage,V,prefix);return end
 pcall(function()
  if not V.readable(prefix) or prefix~=PREFIX or (e=='CHAT_MSG_ADDON' and channel~='WHISPER') then return end
  V:Receive(e=='BN_CHAT_MSG_ADDON' and 'bn' or 'whisper',sender,msg)
 end)
end)
f:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt;if elapsed<.3 then return end;elapsed=0;V:SyncTick() end)
