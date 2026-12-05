local KS,V=KoolSupport,KSVault
KSRoster={};local R=KSRoster
local function money(c) if not c.goldAt or c.goldAt==0 then return 'Unknown' end;return ('%dg %ds %dc'):format(math.floor(c.gold/10000),math.floor(c.gold/100)%100,c.gold%100) end
function R:Summary()
 local out={characters=0,gold=0,goldKnown=0,free=0,bagsKnown=0,bankKnown=0,profKnown=0,progressKnown=0,linked=0}
 for _,r in ipairs(V:Characters()) do local c=r.data;out.characters=out.characters+1
  if r.source=='Linked' then out.linked=out.linked+1 end
  if c.goldAt and c.goldAt>0 then out.gold=out.gold+c.gold;out.goldKnown=out.goldKnown+1 end
  if c.stores.bags then out.free=out.free+c.stores.bags.free;out.bagsKnown=out.bagsKnown+1 end
  if c.stores.bank then out.bankKnown=out.bankKnown+1 end
  if c.professions then out.profKnown=out.profKnown+1 end
  if c.progress then out.progressKnown=out.progressKnown+1 end
 end;return out
end
function R:Build(parent)
 local U=KS.UIKit;local selected,page,skillPage=nil,1,1;local redraw
 U:Text(parent,'KS ROSTER / ACCOUNT OVERVIEW',20,-18,700,'page')
 U:Button(parent,'Refresh current',745,-14,180,function()V:Scan(V.bankOpen);if KSProfessions then KSProfessions:ScanRanks() end;redraw()end)
 local summary=U:Text(parent,'',20,-55,905,'body')
 local left=U:Panel(parent,20,-100,340,495);local right=U:Panel(parent,370,-100,555,495)
 U:Text(left,'CHARACTERS / LOCAL + LINKED',12,-12,310,'section')
 local buttons={};for i=1,8 do local ix=i;buttons[i]=U:Button(left,'',10,-43-(i-1)*50,320,function()selected=buttons[ix].id;skillPage=1;redraw()end,nil,46) end
 local lp=U:Text(left,'',143,-454,85,'caption');U:Button(left,'<',10,-450,95,function()page=math.max(1,page-1);redraw()end);U:Button(left,'>',235,-450,95,function()page=page+1;redraw()end)
 local header=U:Text(right,'',12,-14,530,'section');local info=U:Text(right,'',12,-48,530,'body')
 U:Text(right,'CACHED PROFESSIONS',12,-213,530,'section');local skills={};for i=1,6 do skills[i]=U:Text(right,'',12,-242-(i-1)*26,530,'body')end
 local sp=U:Text(right,'',230,-408,130,'caption');U:Button(right,'<',12,-401,90,function()skillPage=math.max(1,skillPage-1);redraw()end);U:Button(right,'>',452,-401,90,function()skillPage=skillPage+1;redraw()end)
 U:Button(right,'Vault',12,-450,165,function()KS:Open('vault')end);U:Button(right,'Professions',190,-450,165,function()KS:Open('professions')end);U:Button(right,'Attunements',368,-450,174,function()KS:Open('attunements')end)
 U:Text(parent,'All values are last-observed snapshots, not live offline data. Unknown storage is not empty.',20,-613,905,'caption')
 redraw=function()
  local all=V:Characters();local s=R:Summary();summary:SetText(('%d characters (%d linked)  |  %dg cached (%d scanned)  |  %d free bag slots (%d scanned)\nBanks %d/%d  |  Professions %d/%d  |  Attunements %d/%d'):format(s.characters,s.linked,math.floor(s.gold/10000),s.goldKnown,s.free,s.bagsKnown,s.bankKnown,s.characters,s.profKnown,s.characters,s.progressKnown,s.characters))
  local chosen;for _,r in ipairs(all) do if r.id==selected then chosen=r end end;if not chosen then chosen=all[1];selected=chosen and chosen.id end
  local pages=math.max(1,math.ceil(#all/8));page=math.min(page,pages);lp:SetText(page..' / '..pages)
  for i,b in ipairs(buttons) do local r=all[(page-1)*8+i];b.id=r and r.id;if r then local c=r.data;b:SetText((r.id==selected and '> ' or '')..c.name..' ['..r.source..']\nLv '..c.level..' '..c.class..' / '..c.realm);b:Show()else b:Hide()end end
  local rows={};if chosen then local c=chosen.data;local b=c.stores.bags;header:SetText(c.name..' / '..chosen.source)
   info:SetText(('Level %s %s | %s | %s\nGold: %s (%s)\nBags: %s | %s\nBank: %s\nMail: %s\nAttunements: %s'):format(c.level,c.class,c.realm,c.progress and c.progress.faction or 'Faction unknown',money(c),V:Age(c.goldAt and c.goldAt>0 and {at=c.goldAt} or nil),b and (b.free..'/'..b.slots..' free') or 'Not scanned',V:Age(b),V:Age(c.stores.bank),V:Age(c.stores.mail),V:Age(c.progress)))
   for name,p in pairs(c.professions and c.professions.skills or {}) do local n=0;for _ in pairs(p.recipes) do n=n+1 end;rows[#rows+1]={name=name,text=('%s %d/%d | %d recipes | rank %s'):format(name,p.rank,p.max,n,V:Age({at=p.at}))} end
  else header:SetText('No characters cached');info:SetText('Log in and enable KS Vault to begin.') end
  table.sort(rows,function(a,b)return a.name<b.name end);local n=math.max(1,math.ceil(#rows/6));skillPage=math.min(skillPage,n);sp:SetText(skillPage..' / '..n)
  for i,l in ipairs(skills) do local r=rows[(skillPage-1)*6+i];l:SetText(r and r.text or (i==1 and #rows==0 and 'No profession data scanned' or '')) end
 end
 local tick,rev=0,nil;parent:SetScript('OnShow',redraw);parent:SetScript('OnUpdate',function(_,dt)tick=tick+dt;if tick>=1 then tick=0;if rev~=V.revision then rev=V.revision;redraw()end end end);redraw()
end
KS:RegisterModule({id='ks_roster',title='KS Roster',apiVersion=1,defaultEnabled=true,requires={'ks_vault'}})
KS:RegisterPage({id='roster',title='KS Roster',moduleId='ks_roster',build=function(p)R:Build(p)end})
SLASH_KSROSTER1='/ksroster';SlashCmdList.KSROSTER=function()KS:Open('roster')end
