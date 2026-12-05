local KS=KoolSupport
local A=KSAttunements
local function safe(fn,...)
 if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,...); if not ok then return nil end
 if type(issecretvalue)=='function' then local good,hidden=pcall(issecretvalue,v); if not good or hidden then return nil end end
 return v
end
function A:Store()
 local db=KS:GetDatabase(); db.modules=db.modules or {}; db.modules.ks_attunements=db.modules.ks_attunements or {}; return db.modules.ks_attunements
end
function A:Faction() return safe(UnitFactionGroup,'player') end
function A:HasItem(id)
 local fn=C_Item and C_Item.GetItemCount or GetItemCount
 local count=safe(fn,id,false)
 if type(count)=='number' and count>0 then return true end
 -- Include the keyring on clients exposing it as a separate bag.
 local ring=KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or -2
 local slots=safe(C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots,ring)
 if type(slots)=='number' then
  for i=1,math.min(slots,100) do
   if safe(C_Container and C_Container.GetContainerItemID or GetContainerItemID,ring,i)==id then return true end
  end
 end
 if type(count)=='number' then return false end
end
function A:QuestStatus(id)
 local log=C_QuestLog or {}
 local done=safe(log.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted,id)
 if done==true then return 'Done' end
 local active=safe(log.IsOnQuest,id)
 if active==nil then local index=safe(log.GetLogIndexForQuestID,id); active=type(index)=='number' and index>0 end
 if active then
  if safe(log.ReadyForTurnIn,id)==true then return 'Turn in' end
  return 'In log'
 end
 return done==false and 'Not done' or 'Unknown'
end
function A:Status(step)
 if step.kind=='quest' then return self:QuestStatus(step.id) end
 local held=self:HasItem(step.id); if held==true then return 'Done' elseif held==false then return 'Not found' else return 'Unknown' end
end
function A:Progress(route,cached)
 local done,nextIndex,statuses=0,nil,{}
 for i,s in ipairs(route.steps) do
  local status
  if cached then status=KSVault:ProgressStatus(cached,s.kind,s.id) else status=self:Status(s) end
  statuses[i]=status
  if status=='Done' then done=done+1 elseif not nextIndex then nextIndex=i end
 end
 local key
 if route.key then
  if cached then local state=KSVault:ProgressStatus(cached,'item',route.key); if state=='Done' then key=true elseif state=='Not found' then key=false end
  else key=self:HasItem(route.key) end
 end
 return done,nextIndex,statuses,key
end
function A:Build(parent)
 local U=KS.UIKit; local store=self:Store(); local filter='All'; local selected=store.selected; local routePage=1; local stepPage=1; local PAGE=5; local LIST=11
 U:Text(parent,'KS ATTUNEMENTS / KEYMASTER',20,-18,880,'page')
 local who,choices=nil,{};local redraw
 local subtitle=U:Text(parent,'',20,-51,885,'body')
 local selector=U:Button(parent,'Current character',500,-82,290,function()
  local idx=1;for i,r in ipairs(choices) do if r.id==who then idx=i+1;break end end
  who=choices[idx] and choices[idx].id or nil;selected=nil;routePage=1;stepPage=1;redraw()
 end)
 local left=U:Panel(parent,20,-125,300,510); local right=U:Panel(parent,332,-125,590,510)
 local rows,stepRows={},{}; local firstDraw=true
 U:Segmented(parent,20,-82,{{'All','All'},{'Raid','Raids'},{'Dungeon','Dungeon keys'},{'Legacy','Legacy'}},filter,function(v)filter=v; selected=nil;routePage=1;stepPage=1;redraw()end,470)
 U:Button(parent,'Refresh',800,-82,122,function()redraw()end,'primary')
 local lhead=U:Text(left,'ACCESS ROUTES',12,-12,275,'section')
 for i=1,LIST do local idx=i; rows[i]=U:Button(left,'',10,-42-(i-1)*37,280,function() local r=rows[idx].route; if r then selected=r.id;store.selected=selected;stepPage=1;redraw() end end,nil,34) end
 local lpage=U:Text(left,'',112,-466,80,'caption')
 U:Button(left,'<',10,-458,85,function()routePage=math.max(1,routePage-1);selected=nil;stepPage=1;redraw()end)
 U:Button(left,'>',205,-458,85,function()routePage=routePage+1;selected=nil;stepPage=1;redraw()end)
 local title=U:Text(right,'',14,-12,562,'section'); local meta=U:Text(right,'',14,-40,562,'caption'); local note=U:Text(right,'',14,-61,562,'caption'); local nextText=U:Text(right,'',14,-105,562,'body')
 for i=1,PAGE do
  local y=-145-(i-1)*61; local panel=U:Panel(right,10,y,570,59,'soft')
  stepRows[i]={panel=panel,name=U:Text(panel,'',9,-4,430,'body'),state=U:Text(panel,'',440,-4,120,'caption'),where=U:Text(panel,'',9,-23,550,'caption'),task=U:Text(panel,'',9,-38,550,'caption')}
 end
 local sp=U:Text(right,'',234,-468,140,'caption')
 U:Button(right,'Previous steps',10,-458,160,function()stepPage=math.max(1,stepPage-1);redraw()end)
 U:Button(right,'Next steps',420,-458,160,function()stepPage=stepPage+1;redraw()end)
 redraw=function()
  choices={};local cached;local vault=KSVault
  if vault and vault:Enabled() then
   local current=vault.call(UnitGUID,'player')
   for _,r in ipairs(vault:Characters()) do if r.id~=current then choices[#choices+1]=r;if r.id==who then cached=r.data end end end
  end
  if who and not cached then who=nil;selected=nil end
  local faction=A:Faction()
  if cached then faction=cached.progress and cached.progress.faction or 'Unknown' end
  selector:SetText(cached and (cached.name..'  >') or 'Current character  >')
  subtitle:SetText(cached and ('CACHED: '..vault:Age(cached.progress)..'  |  Unknown = not scanned. Click character to cycle.') or 'LIVE: current character  |  Click character to cycle through cached alts.')
  local list={}; local active
  for _,r in ipairs(A.routes) do if (not r.faction or r.faction==faction) and (filter=='All' or filter==r.category) then list[#list+1]=r;if r.id==selected then active=r end end end
  local max=math.max(1,math.ceil(#list/LIST)); routePage=math.min(max,routePage)
  if firstDraw and active then for i,r in ipairs(list) do if r==active then routePage=math.ceil(i/LIST);break end end end;firstDraw=false
  if not active then active=list[(routePage-1)*LIST+1]; selected=active and active.id end
  lhead:SetText('ACCESS ROUTES  /  '..#list); lpage:SetText(routePage..' / '..max)
  for i,b in ipairs(rows) do local r=list[(routePage-1)*LIST+i]; b.route=r
   if r then local done,_,_,key=A:Progress(r,cached); b:SetText((r.id==selected and '> ' or '')..r.title..'  '..(key and '[KEY]' or (cached and not cached.progress and '?' or done)..'/'..#r.steps)); b:Show(); if b.SetBackdropColor then if r.id==selected then b:SetBackdropColor(.22,.48,.44,1) else b:SetBackdropColor(.11,.132,.153,.94) end end else b:Hide() end
  end
  if not active then title:SetText('No routes');meta:SetText('');note:SetText('');nextText:SetText('');sp:SetText('');for _,row in ipairs(stepRows) do row.panel:Hide() end;return end
  local done,n,statuses,key=A:Progress(active,cached); local count=#active.steps; local maxSteps=math.max(1,math.ceil(count/PAGE)); stepPage=math.min(stepPage,maxSteps)
  title:SetText(active.title..' / '..active.reward)
  meta:SetText(active.category..'  |  Start ~Lv '..active.level..'  |  '..(cached and not cached.progress and '?' or done)..'/'..count..' steps'..(active.key and (key==true and '  |  |cff65e09aKey found|r' or key==false and '  |  Key not detected' or '  |  Key status unknown') or ''))
  note:SetText(active.note)
  nextText:SetText(key and '|cff65e09aAccess item found.|r' or n and ((statuses[n]=='Unknown' and 'NEXT UNVERIFIED: ' or 'NEXT UNFINISHED: ')..active.steps[n].name) or (active.key and 'Quest chain complete; verify that you still have the key.' or '|cff65e09aQuest chain complete.|r'))
  sp:SetText('Steps '..stepPage..' / '..maxSteps)
  for i,row in ipairs(stepRows) do local index=(stepPage-1)*PAGE+i; local s=active.steps[index]
   if s then local status=statuses[index]; row.name:SetText(index..'. '..s.name..'  # '..s.id); row.state:SetText((status=='Done' and '|cff65e09a' or (status=='In log' or status=='Turn in') and '|cffffcf66' or '|cffb6bec6')..status..'|r'); row.where:SetText(s.where); row.task:SetText(s.task);row.panel:Show() else row.panel:Hide() end
  end
 end
 -- Events are registered only while this page is visible, avoiding hidden-page work.
 local events={'QUEST_LOG_UPDATE','QUEST_TURNED_IN','BAG_UPDATE_DELAYED','PLAYER_ENTERING_WORLD'}
 parent:SetScript('OnShow',function()for _,event in ipairs(events) do pcall(parent.RegisterEvent,parent,event) end;redraw()end)
 parent:SetScript('OnHide',function()parent:UnregisterAllEvents()end)
 parent:SetScript('OnEvent',function()if parent:IsVisible() then redraw() end end)
 local tick,rev=0,nil
 parent:SetScript('OnUpdate',function(_,dt)tick=tick+dt;if tick<1 then return end;tick=0;if KSVault and rev~=KSVault.revision then rev=KSVault.revision;redraw() end end)
 if parent:IsVisible() then for _,event in ipairs(events) do pcall(parent.RegisterEvent,parent,event) end end
 redraw()
end
KS:RegisterModule({id='ks_attunements',title='KS Attunements',apiVersion=1,defaultEnabled=true,requires={}})
KS:RegisterPage({id='attunements',title='Attunements & Keys',moduleId='ks_attunements',build=function(parent)A:Build(parent)end})
SLASH_KSATTUNEMENTS1='/ksattune'
SlashCmdList.KSATTUNEMENTS=function()KS:Open('attunements')end
