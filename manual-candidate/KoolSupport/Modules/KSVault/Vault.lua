-- KS Account Data / Vault: only scan the logged-in character, never enemy data.
local KS=KoolSupport
KSVault={}; local V=KSVault
local function readable(v)
 if type(issecretvalue)~='function' then return true end
 local ok,hidden=pcall(issecretvalue,v); return ok and not hidden
end
local function call(fn,...)
 if type(fn)~='function' then return nil,false end
 local ok,a,b=pcall(fn,...); if not ok or not readable(a) then return nil,false end
 return a,true,readable(b) and b or nil
end
local function integer(v,max) return readable(v) and type(v)=='number' and v>=0 and v<=max and v%1==0 end
local function clean(s) return type(s)=='string' and s:gsub('[%c|]',''):sub(1,100) or '' end
local function now() local n=call(GetServerTime); return integer(n,9999999999) and n or time() end
V.call=call; V.integer=integer; V.now=now; V.clean=clean; V.readable=readable
function V:DB()
 KSVaultDB=KSVaultDB or {schema=1}
 local d=KSVaultDB; d.localChars=d.localChars or {}; d.remote=d.remote or {}; d.names=d.names or {}; d.prefs=d.prefs or {}; return d
end
function V:Enabled() return KS:IsModuleEnabled('ks_vault') end
function V:Current()
 local guid=call(UnitGUID,'player'); if type(guid)~='string' or guid=='' then return end
 local name,ok,surname=call(UnitName,'player'); if not ok or type(name)~='string' or name=='' then return end
 if type(surname)=='string' and surname~='' and not name:find(' ',1,true) then name=name..' '..surname end
 local realm=clean(call(GetRealmName)); local c=self:DB().localChars[guid] or {stores={}}
 c.name=clean(name); c.realm=realm; c.level=call(UnitLevel,'player') or c.level or 0
 local _,_,class=call(UnitClass,'player'); c.class=clean(class); c.stores=c.stores or {}; self:DB().localChars[guid]=c
 return c,guid
end
function V:ItemName(id)
 local db=self:DB(); if db.names[id] then return db.names[id] end; local n=call(C_Item and C_Item.GetItemNameByID,id)
 if type(n)~='string' then n=call(C_Item and C_Item.GetItemInfo or GetItemInfo,id) end
 if type(n)=='string' and n~='' then db.names[id]=clean(n); return db.names[id] end
 -- Request missing names at a bounded rate so imported IDs can become searchable.
 local tick=now(); if self.nameRequestTime~=tick then self.nameRequestTime=tick;self.nameRequestCount=0 end
 self.nameRequested=self.nameRequested or {}
 if (self.nameRequestCount or 0)<15 and (not self.nameRequested[id] or tick-self.nameRequested[id]>60) and C_Item and type(C_Item.RequestLoadItemDataByID)=='function' then
  self.nameRequested[id]=tick;self.nameRequestCount=(self.nameRequestCount or 0)+1;pcall(C_Item.RequestLoadItemDataByID,id)
 end
 return db.names[id] or ('Item #'..id)
end
local function bagSnapshot(ids,required)
 local C=C_Container or {}; local counts,free,slots={},0,0
 for _,bag in ipairs(ids) do
  local n,ok=call(C.GetContainerNumSlots,bag)
  if not ok or not integer(n,500) or (required and n==0) then return nil end
  slots=slots+n
  for slot=1,n do
   local info,ok=call(C.GetContainerItemInfo,bag,slot); if not ok then return nil end
   if info==nil then
    -- Confirm empty rather than silently erase a populated slot when item info is unavailable.
    local id,idok=call(C.GetContainerItemID,bag,slot); if not idok or id~=nil then return nil end
    free=free+1
   elseif type(info)=='table' then
    local id,count=info.itemID,info.stackCount
    if not integer(id,100000000) or id==0 or not integer(count,1000000) or count==0 then return nil end
    counts[id]=(counts[id] or 0)+count
   else return nil end
  end
 end
 return {items=counts,at=now(),free=free,slots=slots}
end
function V:BankIDs()
 local bank=Enum and Enum.BankType and Enum.BankType.Character
 if bank==nil or not C_Bank then return end
 local ids,ok=call(C_Bank.FetchPurchasedBankTabIDs,bank)
 if not ok or type(ids)~='table' or #ids==0 then return end
 local valid={}; local enum=Enum and Enum.BagIndex or {}
 for key,id in pairs(enum) do if type(key)=='string' and key:match('^CharacterBankTab_%d+$') then valid[id]=true end end
 local result,seen={},{}
 for _,id in ipairs(ids) do if not integer(id,100) or not valid[id] then return end; if not seen[id] then result[#result+1]=id;seen[id]=true end end
 return result
end
function V:Scan(includeBank)
 if not self:Enabled() or KS:IsInCombat() then return false end
 local c=self:Current(); if not c then return false end
 local enum=Enum and Enum.BagIndex or {}; local ids={0,1,2,3,4}
 if type(enum.ReagentBag)=='number' and enum.ReagentBag>=5 then ids[#ids+1]=enum.ReagentBag end
 local bags=bagSnapshot(ids,false)
 -- Backpack must actually be loaded.
 local backpack=call(C_Container and C_Container.GetContainerNumSlots,0)
 if bags and integer(backpack,500) and backpack>0 then c.stores.bags=bags end
 local ring=enum.Keyring
 if type(ring)=='number' then local s=bagSnapshot({ring},false); if s then c.stores.keys=s end end
 if type(GetInventoryItemID)=='function' then
  local items,ok={},true
  for i=1,19 do local id,valid=call(GetInventoryItemID,'player',i); if not valid then ok=false;break end; if id then if not integer(id,100000000) or id==0 then ok=false;break end;items[id]=(items[id] or 0)+1 end end
  if ok then c.stores.gear={items=items,at=now(),free=0,slots=19} end
 end
 local gold=call(GetMoney); if integer(gold,1e13) then c.gold=gold;c.goldAt=now() end
 if includeBank and self.bankOpen then
  local bankIDs=self:BankIDs(); local b=bankIDs and bagSnapshot(bankIDs,true); if b then c.stores.bank=b end
 end
 for _,s in pairs(c.stores) do for id in pairs(s.items) do if not self:DB().names[id] then self:ItemName(id) end end end
 if self.ScanProgress then self:ScanProgress(c) end
 self.revision=(self.revision or 0)+1; if self.LocalChanged then self:LocalChanged() end; return bags~=nil
end
V.locations={'bags','bank','keys','gear','mail'}
function V:Characters()
 local d=self:DB(); local r={}; for id,c in pairs(d.localChars) do r[id]={id=id,data=c,source='Local'} end
 for id,c in pairs(d.remote) do if not r[id] then r[id]={id=id,data=c,source='Linked'} end end
 local a={}; for _,c in pairs(r) do a[#a+1]=c end
 table.sort(a,function(x,y) if x.data.name==y.data.name then return x.id<y.id end return x.data.name<y.data.name end);return a
end
function V:Counts(c,id)
 local counts,total={},0
 for _,k in ipairs(self.locations) do local s=c.stores[k]; if s then counts[k]=s.items[id] or 0;if k~='mail' then total=total+counts[k] end end end
 return counts,total
end
function V:Search(query,owner)
 local ids,mail={},{};local q=(query or ''):lower():match('^%s*(.-)%s*$')
 for _,r in ipairs(self:Characters()) do if not owner or r.id==owner then for k,s in pairs(r.data.stores) do for id,n in pairs(s.items) do ids[id]=ids[id] or 0;if k=='mail' then mail[id]=(mail[id] or 0)+n else ids[id]=ids[id]+n end end end end end
 local matches={};for id,n in pairs(ids) do local name=self:ItemName(id);if q=='' or tostring(id)==q or name:lower():find(q,1,true) then matches[#matches+1]={id=id,name=name,total=n,mail=mail[id] or 0} end end
 table.sort(matches,function(a,b) if a.name==b.name then return a.id<b.id end return a.name<b.name end);return matches
end
function V:Age(s)
 if not s or not s.at then return 'Not scanned' end
 local seconds=math.max(0,now()-s.at);if seconds<60 then return '<1m ago' elseif seconds<3600 then return math.floor(seconds/60)..'m ago' elseif seconds<86400 then return math.floor(seconds/3600)..'h ago' end;return math.floor(seconds/86400)..'d ago'
end
local frame=CreateFrame('Frame'); V.events=frame
local function queue()
 if V.pending then return end; V.pending=true
 if C_Timer and C_Timer.After then C_Timer.After(.35,function()V.pending=false;V:Scan(V.bankOpen)end) else V.pending=false;V:Scan(V.bankOpen) end
end
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','BAG_UPDATE_DELAYED','BANKFRAME_OPENED','BANKFRAME_CLOSED','PLAYERBANKSLOTS_CHANGED','PLAYER_EQUIPMENT_CHANGED','PLAYER_MONEY','PLAYER_LEVEL_UP','QUEST_LOG_UPDATE','QUEST_TURNED_IN','PLAYER_REGEN_ENABLED','GET_ITEM_INFO_RECEIVED','PLAYER_LOGOUT'}) do pcall(frame.RegisterEvent,frame,e) end
frame:SetScript('OnEvent',function(_,e)
 if e=='BANKFRAME_OPENED' then V.bankOpen=true elseif e=='BANKFRAME_CLOSED' then V.bankOpen=false;return elseif e=='GET_ITEM_INFO_RECEIVED' then V.revision=(V.revision or 0)+1;return elseif e=='PLAYER_LOGOUT' then V:Scan(false);return end
 if V:Enabled() then queue() end
end)
function V:Tooltip(tip,id)
 if not self:Enabled() or self:DB().prefs.tooltips==false or not integer(id,100000000) or id==0 then return end
 local total,pending,lines=0,0,{};for _,r in ipairs(self:Characters()) do local c,n=self:Counts(r.data,id);if n>0 or (c.mail or 0)>0 then total=total+n;pending=pending+(c.mail or 0);lines[#lines+1]={r.data.name..' ['..r.source..']',('B %s / Bank %s / K %s / Gear %s / Mail %s'):format(c.bags or '?',c.bank or '?',c.keys or '?',c.gear or '?',c.mail or '?')} end end
 if total==0 and pending==0 then return end
 tip:AddLine('KS Vault: '..total..' owned + '..pending..' mail (cached)',.92,.72,.40)
 for i=1,math.min(8,#lines) do tip:AddDoubleLine(lines[i][1],lines[i][2],.8,.85,.85,.8,.85,.85) end
 if #lines>8 then tip:AddLine('More in /ksvault',.6,.7,.7) end
end
local function installTooltip()
 if V.tooltipInstalled then return end
 if TooltipDataProcessor and Enum and Enum.TooltipDataType and type(TooltipDataProcessor.AddTooltipPostCall)=='function' then
  local ok=pcall(TooltipDataProcessor.AddTooltipPostCall,Enum.TooltipDataType.Item,function(tip,data)
   if tip==GameTooltip and type(data)=='table' then pcall(V.Tooltip,V,tip,data.id) end
  end);if ok then V.tooltipInstalled=true;return end
 end
 if GameTooltip and GameTooltip.HookScript then V.tooltipInstalled=pcall(GameTooltip.HookScript,GameTooltip,'OnTooltipSetItem',function(tip)
  local _,ok,link=call(tip.GetItem,tip);if ok and type(link)=='string' then pcall(V.Tooltip,V,tip,tonumber(link:match('item:(%d+)'))) end
 end) end
end
installTooltip()
