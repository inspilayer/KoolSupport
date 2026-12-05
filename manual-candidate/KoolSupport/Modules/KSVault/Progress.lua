-- Account progression and read-only mailbox snapshots. Never query offline characters.
local V=KSVault
local KS=KoolSupport
V.statusNames={D='Done',T='Turn in',L='In log',N='Not done',M='Not found',U='Unknown'}
local codes={};for code,name in pairs(V.statusNames) do codes[name]=code end
local function key(kind,id) return (kind=='quest' and 'q' or 'i')..id end
local valid={}
for _,route in ipairs(KSAttunements.routes) do
 for _,step in ipairs(route.steps) do valid[key(step.kind,step.id)]=true end
 if route.key then valid[key('item',route.key)]=true end
end
function V.ValidProgressKey(k) return type(k)=='string' and valid[k]==true end
function V:ScanProgress(c)
 if not KS:IsModuleEnabled('ks_attunements') then return end
 local A=KSAttunements;local faction=A:Faction()
 if faction~='Horde' and faction~='Alliance' then return end
 local states={}
 for _,route in ipairs(A.routes) do if not route.faction or route.faction==faction then
  for _,step in ipairs(route.steps) do local k=key(step.kind,step.id);if not states[k] then states[k]=codes[A:Status(step)] or 'U' end end
  if route.key then local k=key('item',route.key);if not states[k] then states[k]=codes[A:Status({kind='item',id=route.key})] or 'U' end end
 end end
 c.progress={at=self.now(),faction=faction,states=states}
end
function V:ProgressStatus(c,kind,id)
 local p=c and c.progress;return p and self.statusNames[p.states[key(kind,id)]] or 'Unknown'
end
-- Only commit a fully loaded inbox. Exclude COD (not owned), currency, text,
-- and gold. Never open/read messages, take attachments, or request more mail.
function V:ScanMail()
 if not self:Enabled() or not self.mailOpen or not self.mailReady or KS:IsInCombat() then return false end
 local count,ok,total=self.call(GetInboxNumItems)
 if not ok or not self.integer(count,500) or not self.integer(total,500) or total~=count then return false end
 local limit=ATTACHMENTS_MAX_RECEIVE or 12
 if not self.integer(limit,50) or limit==0 or type(GetInboxHeaderInfo)~='function' or type(GetInboxItem)~='function' then return false end
 local items={};local slots=0
 for i=1,count do
  local good,_,_,_,_,_,cod,_,has=pcall(GetInboxHeaderInfo,i)
  if not good or not self.integer(cod,1e13) or not self.readable(has) or (has~=nil and type(has)~='boolean' and not self.integer(has,limit)) then return false end
  if cod==0 and (has==true or (type(has)=='number' and has>0)) then
   local found=0
   for j=1,limit do
    local good,name,id,_,n=pcall(GetInboxItem,i,j)
    if not good or not self.readable(name) or not self.readable(id) or not self.readable(n) then return false end
    if name~=nil or id~=nil or n~=nil then
     if not self.integer(id,100000000) or id==0 or not self.integer(n,1000000) or n==0 then return false end
     items[id]=(items[id] or 0)+n;found=found+1;slots=slots+1
    end
   end
   if (type(has)=='number' and found~=has) or (has==true and found==0) then return false end
  end
 end
 local c=self:Current();if not c then return false end
 c.stores.mail={items=items,at=self.now(),free=0,slots=slots}
 for id in pairs(items) do self:ItemName(id) end
 self.revision=(self.revision or 0)+1;if self.LocalChanged then self:LocalChanged() end;return true
end
local f=CreateFrame('Frame');V.mailEvents=f
for _,e in ipairs({'MAIL_SHOW','MAIL_INBOX_UPDATE','MAIL_CLOSED','PLAYER_REGEN_ENABLED'}) do pcall(f.RegisterEvent,f,e) end
f:SetScript('OnEvent',function(_,e)
 if e=='MAIL_SHOW' then V.mailOpen=true;V.mailReady=false;return end
 if e=='MAIL_CLOSED' then V.mailOpen=false;V.mailReady=false;return end
 if e=='MAIL_INBOX_UPDATE' and V.mailOpen then V.mailReady=true end
 if not V.mailOpen or not V.mailReady or V.mailPending then return end
 V.mailPending=true
 local function scan() V.mailPending=false;V:ScanMail() end
 if C_Timer and C_Timer.After then C_Timer.After(.4,scan) else scan() end
end)
