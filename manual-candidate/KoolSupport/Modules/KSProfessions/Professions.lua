-- KS Professions: read-only, character-owned profession snapshots in Vault.
local KS,V=KoolSupport,KSVault
KSProfessions={}; local P=KSProfessions
local function validID(n) return V.integer(n,100000000) and n>0 end
local function str(s) return V.readable(s) and type(s)=='string' and V.clean(s) or '' end
local function enabled() return KS:IsModuleEnabled('ks_professions') and not KS:IsInCombat() end
function P:Profile(c)
 c.professions=c.professions or {at=0,skills={}}
 return c.professions
end
local function updateSkill(profile,name,rank,maxRank,now)
 if name=='' or not V.integer(rank,10000) or not V.integer(maxRank,10000) or rank>maxRank or maxRank==0 then return nil end
 local p=profile.skills[name] or {recipes={},recipeAt=0,coverage='none'}
 p.rank,p.max,p.at=rank,maxRank,now;profile.skills[name]=p;profile.at=now
 return p
end
function P:ScanRanks()
 if not enabled() or type(GetProfessions)~='function' or type(GetProfessionInfo)~='function' then return false end
 local ok,a,b,c,d,e,f,g=pcall(GetProfessions);if not ok then return false end
 local indexes={a,b,c,d,e,f,g};local rows,seen={},{}
 for i=1,7 do
  local index=indexes[i];if not V.readable(index) then return false end
  if index~=nil and index~=0 then
   if not validID(index) then return false end
   local good,name,_,rank,maxRank=pcall(GetProfessionInfo,index)
   name=str(name)
   if not good or name=='' or not V.integer(rank,10000) or not V.integer(maxRank,10000) or maxRank==0 or rank>maxRank or seen[name] then return false end
   seen[name]=true;rows[#rows+1]={name,rank,maxRank}
  end
 end
 -- An all-nil roster can be a transient login result: never erase on it.
 if #rows==0 then return false end
 local character=V:Current();if not character then return false end
 local profile=self:Profile(character);local now=V.now()
 for _,r in ipairs(rows) do updateSkill(profile,r[1],r[2],r[3],now) end
 -- Some client builds omit secondary skills. Missing rows are not proof of unlearning.
 -- Preserve previous observations and their individual timestamps. end
 V.revision=(V.revision or 0)+1;if V.LocalChanged then V:LocalChanged() end;return true
end
local function ownSource(T)
 -- Require the personal-vs-linked and guild checks, and reject any affirmative
 -- alternative-source flag. Optional flags can be absent/nil on Forever.
 for _,key in ipairs({'IsTradeSkillLinked','IsTradeSkillGuild','IsTradeSkillGuildMember','IsNPCCrafting','IsDataSourceChanging'}) do
  local required=key=='IsTradeSkillLinked' or key=='IsTradeSkillGuild'
  if type(T[key])~='function' then if required then return false,key..' unavailable' end
  else
   local result,ok=V.call(T[key]);if not ok or (result~=false and (required or result~=nil)) then return false,key..'='..(ok and tostring(result) or 'unreadable') end
  end
 end
 return true
end
local function rankValid(p)
 return type(p)=='table' and V.integer(p.skillLevel,10000) and V.integer(p.maxSkillLevel,10000) and p.maxSkillLevel>0 and p.skillLevel<=p.maxSkillLevel
end
local function belongs(T,id,base,child)
 local bid=base.professionID;local cid=type(child)=='table' and child.professionID
 if not validID(bid) then return false end
 local function matches(line,parent) return line==bid or (validID(cid) and line==cid) or parent==bid end
 -- Forever's native recipe-to-skill-line API returns three values.
 if type(T.GetTradeSkillLineForRecipe)=='function' then
  local ok,line,_,parent=pcall(T.GetTradeSkillLineForRecipe,id)
  if ok and validID(line) then return matches(line,V.readable(parent) and parent or nil) end
 end
 local rp=V.call(T.GetProfessionInfoByRecipeID,id)
 if type(rp)=='table' and validID(rp.professionID) then return matches(rp.professionID,V.readable(rp.parentProfessionID) and rp.parentProfessionID or nil) end
 -- A current-source list is evidence when the optional mapping has no data.
 return true
end
function P:ScanRecipes()
 if not enabled() or not self.open then return false,'Open your own profession outside combat.' end
 local T=C_TradeSkillUI
 if not T then return false,'Profession API unavailable.' end
 local own,reason=ownSource(T);if not own then return false,'Source not personal/ready: '..reason end
 local base=V.call(T.GetBaseProfessionInfo);local child=V.call(T.GetChildProfessionInfo)
 if type(base)~='table' or not validID(base.professionID) then return false,'Profession data not ready.' end
 local name=str(base.professionName);local rankSource=base
 if rankValid(child) and (str(child.professionName)==name or (V.readable(child.parentProfessionID) and child.parentProfessionID==base.professionID) or child.professionID==base.professionID) then rankSource=child end
 if name=='' or not rankValid(rankSource) then return false,'Profession rank not ready.' end
 local rank,maxRank=rankSource.skillLevel,rankSource.maxSkillLevel
 local character=V:Current();if not character then return false,'Character data unavailable.' end
 local ids,ok=V.call(T.GetAllRecipeIDs);local coverage='all'
 if not ok or type(ids)~='table' or #ids==0 then ids,ok=V.call(T.GetFilteredRecipeIDs);coverage='partial' end
 if not ok or type(ids)~='table' or #ids==0 or #ids>5000 then return false,'Recipe list not loaded; cache retained.' end
 local observed,seen={},{};local skipped,foreign,known,unlearned=0,0,0,0
 for _,id in ipairs(ids) do
  if not validID(id) or seen[id] then skipped=skipped+1
  else
   seen[id]=true
   local info,ready=V.call(T.GetRecipeInfo,id)
   if not ready or type(info)~='table' or not V.readable(info.learned) or type(info.learned)~='boolean' then skipped=skipped+1
   elseif not belongs(T,id,base,child) then foreign=foreign+1
   elseif info.learned then
    local recipeName=str(info.name)
    if recipeName=='' then skipped=skipped+1
    else
     local output=0;local schematic=V.call(T.GetRecipeSchematic,id,false)
     if type(schematic)=='table' and validID(schematic.outputItemID) then output=schematic.outputItemID end
     observed[id]={name=recipeName,output=output,materials=self:ReadMaterials(schematic)};known=known+1
    end
   else observed[id]=false;unlearned=unlearned+1 end
  end
 end
 -- Don't commit a snapshot across profession or source changes.
 local after=V.call(T.GetBaseProfessionInfo);local afterChild=V.call(T.GetChildProfessionInfo)
 if not self.open or not ownSource(T) or type(after)~='table' or str(after.professionName)~=name or not V.readable(after.professionID) or after.professionID~=base.professionID or (V.integer(base.sourceCounter,1000000000) and (not V.readable(after.sourceCounter) or after.sourceCounter~=base.sourceCounter)) or (type(child)=='table' and validID(child.professionID) and (type(afterChild)~='table' or not V.readable(afterChild.professionID) or afterChild.professionID~=child.professionID)) then return false,'Profession changed; cache retained.' end
 if known+unlearned==0 then return false,name..': no readable recipes ('..skipped..' pending, '..foreign..' other skill line); cache retained.' end
 if skipped>0 or foreign>0 then coverage='partial' end
 local profile=self:Profile(character);local now=V.now();local p=updateSkill(profile,name,rank,maxRank,now)
 if not p then return false,'Rank unavailable.' end
 for id,r in pairs(observed) do
  if r then
   local old=p.recipes[id];if old then if r.output==0 then r.output=old.output or 0 end;if not r.materials then r.materials=old.materials end end
   r.at=now;p.recipes[id]=r
  elseif coverage=='all' then p.recipes[id]=nil end
 end
 p.recipeAt=now;p.coverage=coverage;V.revision=(V.revision or 0)+1;if V.LocalChanged then V:LocalChanged() end
 local count=0;for _ in pairs(p.recipes) do count=count+1 end
 return true,name..': '..count..' cached, '..known..' learned read, '..skipped..' pending, '..foreign..' other skill line.',skipped>0 or known==0
end
function P:Search(query,owner,profession)
 local q=(query or ''):lower():match('^%s*(.-)%s*$');local matches,byID={},{}
 for _,r in ipairs(V:Characters()) do if not owner or r.id==owner then
  for name,p in pairs(r.data.professions and r.data.professions.skills or {}) do if not profession or name==profession then
   for id,recipe in pairs(p.recipes) do
    local product=recipe.output>0 and V:ItemName(recipe.output) or ''
    if q=='' or q==tostring(id) or (recipe.output>0 and q==tostring(recipe.output)) or recipe.name:lower():find(q,1,true) or product:lower():find(q,1,true) then
     local m=byID[id];if not m then m={id=id,name=recipe.name,output=recipe.output,profession=name,owners={}};byID[id]=m;matches[#matches+1]=m end
     if m.output==0 and recipe.output>0 then m.output=recipe.output end
     m.owners[#m.owners+1]={character=r,skill=p,profession=name,recipe=recipe}
    end
   end
  end end
 end end
 table.sort(matches,function(a,b) if a.name==b.name then return a.id<b.id end return a.name<b.name end);return matches
end
local f=CreateFrame('Frame');P.events=f
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','SKILL_LINES_CHANGED','TRADE_SKILL_SHOW','TRADE_SKILL_CLOSE','TRADE_SKILL_LIST_UPDATE','TRADE_SKILL_DATA_SOURCE_CHANGED','NEW_RECIPE_LEARNED','PLAYER_REGEN_ENABLED'}) do pcall(f.RegisterEvent,f,e) end
local function queue()
 if P.pending then return end;P.pending=true
 local function scan()
  P.pending=false;if not enabled() then return end;P:ScanRanks()
  if P.open then
   local ok,msg,incomplete=P:ScanRecipes();P.status=msg
   if (not ok or incomplete) and (P.retries or 0)<3 and C_Timer and C_Timer.After then
    P.retries=(P.retries or 0)+1;local generation=P.generation
    C_Timer.After(2*P.retries,function()if P.open and P.generation==generation then queue()end end)
   end
  end
 end
 if C_Timer and C_Timer.After then C_Timer.After(.75,scan) else scan() end
end
f:SetScript('OnEvent',function(_,e)
 if e=='TRADE_SKILL_CLOSE' then P.open=false;return end
 if e=='TRADE_SKILL_SHOW' then P.open=true;P.retries=0;P.generation=(P.generation or 0)+1 end
 if enabled() then queue() end
end)
