local KS,V,P=KoolSupport,KSVault,KSProfessions
function P:Build(parent)
 local U=KS.UIKit;local owner,profession,selected=nil,nil,nil;local cp,sp,rp,op=1,1,1,1;local redraw
 local function paint(b,active) if b.SetBackdropColor then local p=U.palette[active and 'accent' or 'soft'];b:SetBackdropColor(p[1],p[2],p[3],p[4]) end end
 U:Text(parent,'KS PROFESSIONS / ACCOUNT RECIPE FINDER',20,-18,600,'page')
 U:Button(parent,'Big Book',645,-14,112,function()P:OpenBigBook()end,'primary')
 U:Button(parent,'Plan reagents',765,-14,160,function()if selected then P.planRecipe=selected;KS:Open('craft_planner')else print('KS Professions: select a recipe first.')end end)
 local summary=U:Text(parent,'',20,-52,905,'body')
 local left=U:Panel(parent,20,-85,300,510);local right=U:Panel(parent,330,-85,595,510)
 U:Text(left,'CHARACTERS',12,-12,270,'section')
 local all=U:Button(left,'All characters',10,-38,280,function()owner=nil;profession=nil;selected=nil;sp=1;rp=1;op=1;redraw()end)
 local chars={};for i=1,4 do local index=i;chars[i]=U:Button(left,'',10,-74-(i-1)*36,280,function()owner=chars[index].id;profession=nil;selected=nil;sp=1;rp=1;op=1;redraw()end,nil,34) end
 local ct=U:Text(left,'',122,-226,100,'caption');U:Button(left,'<',10,-218,85,function()cp=math.max(1,cp-1);redraw()end);U:Button(left,'>',205,-218,85,function()cp=cp+1;redraw()end)
 U:Text(left,'PROFESSIONS',12,-259,275,'section')
 local any=U:Button(left,'All professions',10,-285,280,function()profession=nil;selected=nil;rp=1;op=1;redraw()end)
 local skills={};for i=1,4 do local index=i;skills[i]=U:Button(left,'',10,-321-(i-1)*36,280,function()profession=skills[index].key;selected=nil;rp=1;op=1;redraw()end,nil,34) end
 local st=U:Text(left,'',122,-477,100,'caption');U:Button(left,'<',10,-470,85,function()sp=math.max(1,sp-1);redraw()end);U:Button(left,'>',205,-470,85,function()sp=sp+1;redraw()end)
 U:Text(right,'KNOWN RECIPES',12,-12,560,'section')
 local search=CreateFrame('EditBox',nil,right,'InputBoxTemplate');search:SetSize(400,28);search:SetPoint('TOPLEFT',right,'TOPLEFT',16,-42);search:SetAutoFocus(false);search:SetMaxLetters(100);search:SetText('')
 local function submit()search:ClearFocus();selected=nil;rp=1;op=1;redraw()end
 search:SetScript('OnEnterPressed',submit);search:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 U:Button(right,'Search',435,-41,150,submit,'primary')
 local result=U:Text(right,'',12,-78,570,'caption')
 local recipes={};for i=1,7 do local index=i;recipes[i]=U:Button(right,'',10,-102-(i-1)*32,575,function()selected=recipes[index].id;op=1;redraw()end,nil,30) end
 local rt=U:Text(right,'',250,-338,180,'caption');U:Button(right,'<',10,-330,85,function()rp=math.max(1,rp-1);redraw()end);U:Button(right,'>',500,-330,85,function()rp=rp+1;redraw()end)
 local detail=U:Text(right,'',12,-372,570,'body');local owners={};for i=1,3 do owners[i]=U:Text(right,'',12,-403-(i-1)*21,570,'caption') end
 local ot=U:Text(right,'',240,-477,180,'caption');U:Button(right,'< Owners',10,-470,110,function()op=math.max(1,op-1);redraw()end);U:Button(right,'Owners >',475,-470,110,function()op=op+1;redraw()end)
 local foot=U:Panel(parent,20,-606,905,70)
 U:Button(foot,'Refresh open profession',10,-10,205,function()P:ScanRanks();local _,msg=P:ScanRecipes();P.status=msg;redraw()end,'primary')
 local status=U:Text(foot,'',230,-10,660,'body');U:Text(foot,'Open each profession on each alt to cache learned recipes. Filtered lists add evidence; missing recipes are not proof.',12,-46,880,'caption')
 redraw=function()
  local roster=V:Characters();local names,byName={},{};local scanned,rankCount=0,0;local ownerValid=not owner
  for _,r in ipairs(roster) do if r.id==owner then ownerValid=true end end
  if not ownerValid then owner=nil;profession=nil;selected=nil end
  for _,r in ipairs(roster) do
   local profile=r.data.professions;if profile then scanned=scanned+1 end
   if not owner or r.id==owner then for name,p in pairs(profile and profile.skills or {}) do
    rankCount=rankCount+1;local entry=byName[name];if not entry then entry={name=name,count=0,p=p};byName[name]=entry;names[#names+1]=entry end;entry.count=entry.count+1
   end end
  end
  table.sort(names,function(a,b)return a.name<b.name end);if profession and not byName[profession] then profession=nil;selected=nil end
  summary:SetText(scanned..' / '..#roster..' characters with profession data  |  '..rankCount..' profession records in scope  |  Cached, not live availability')
  local pages=math.max(1,math.ceil(#roster/4));cp=math.min(cp,pages);ct:SetText(cp..' / '..pages);paint(all,not owner)
  for i,b in ipairs(chars) do local r=roster[(cp-1)*4+i];b.id=r and r.id;if r then b:SetText(r.data.name..' ['..r.source..']\n'..V:Age(r.data.professions));paint(b,r.id==owner);b:Show()else b:Hide()end end
  pages=math.max(1,math.ceil(#names/4));sp=math.min(sp,pages);st:SetText(sp..' / '..pages);paint(any,not profession)
  for i,b in ipairs(skills) do local r=names[(sp-1)*4+i];b.key=r and r.name;if r then local p=r.p;b:SetText(r.name..(owner and ('  '..p.rank..'/'..p.max..'\nRecipes: '..(p.recipeAt>0 and V:Age({at=p.recipeAt}) or 'Not scanned')) or ('  ('..r.count..' characters)')));paint(b,r.name==profession);b:Show()else b:Hide()end end
  local matches=P:Search(search:GetText(),owner,profession);local chosen
  for _,m in ipairs(matches) do if m.id==selected then chosen=m;break end end
  if not chosen then selected=nil end
  result:SetText(#matches..' matching recipes  |  Search recipe name, result item name or ID')
  pages=math.max(1,math.ceil(#matches/7));rp=math.min(rp,pages);rt:SetText(rp..' / '..pages)
  for i,b in ipairs(recipes) do local m=matches[(rp-1)*7+i];b.id=m and m.id;if m then b:SetText(m.name..'  [#'..m.id..']  /  '..#m.owners..' crafter(s)');paint(b,m.id==selected);b:Show()else b:Hide()end end
  -- Show all cached owners of the selected recipe even when filtering one character.
  local list={};if chosen then for _,m in ipairs(P:Search(tostring(chosen.id))) do if m.id==chosen.id then list=m.owners;break end end end
  detail:SetText(chosen and (chosen.name..'  |  '..#list..' cached owner(s)'..(chosen.output>0 and ('  |  Item #'..chosen.output) or '')) or 'Select a recipe to see who knows it.')
  pages=math.max(1,math.ceil(#list/3));op=math.min(op,pages);ot:SetText('Owners '..op..' / '..pages)
  for i,l in ipairs(owners) do local o=list[(op-1)*3+i];if o then local p=o.skill;local r=o.character;l:SetText(r.data.name..' ['..r.source..']  |  '..o.profession..' '..p.rank..'/'..p.max..'  |  '..V:Age({at=o.recipe.at}))else l:SetText('')end end
  status:SetText(P.status or 'Open your profession window to begin. Linked recipes arrive through Vault sync.')
 end
 local elapsed,rev,last=0,nil,nil
 parent:SetScript('OnShow',function()P:ScanRanks();redraw()end)
 parent:SetScript('OnUpdate',function(_,dt)elapsed=elapsed+dt;if elapsed<1 then return end;elapsed=0;if rev~=V.revision or last~=P.status then rev=V.revision;last=P.status;redraw()end end)
 redraw()
end
KS:RegisterModule({id='ks_professions',title='KS Professions',apiVersion=1,defaultEnabled=true,requires={'ks_vault'},onEnable=function()P:ScanRanks()end})
KS:RegisterPage({id='professions',title='KS Professions',moduleId='ks_professions',build=function(p)P:Build(p)end})
SLASH_KSPROFESSIONS1='/ksprof';SLASH_KSPROFESSIONS2='/ksprofessions';SlashCmdList.KSPROFESSIONS=function(raw)
 if (raw or ''):match('^%s*big%s*$') then P:OpenBigBook()
 elseif (raw or ''):match('^%s*scan%s*$') then P:ScanRanks();local _,msg=P:ScanRecipes();P.status=msg;print('KS Professions: '..msg)else KS:Open('professions')end
end
