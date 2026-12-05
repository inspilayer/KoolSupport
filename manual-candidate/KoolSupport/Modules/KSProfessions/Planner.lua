local KS,V,P=KoolSupport,KSVault,KSProfessions
function P:BuildPlanner(parent)
 local U=KS.UIKit;local batch,page,ownerPage,selected=1,1,1,nil;local redraw
 U:Text(parent,'KS PROFESSIONS / REAGENT PLANNER',20,-18,710,'page')
 U:Button(parent,'Recipe finder',755,-14,170,function()KS:Open('professions')end)
 local heading=U:Text(parent,'',20,-55,905,'body')
 local qty=U:Text(parent,'',20,-106,340,'section')
 U:Button(parent,'-10',260,-98,65,function()batch=math.max(1,batch-10);redraw()end)
 U:Button(parent,'-1',330,-98,65,function()batch=math.max(1,batch-1);redraw()end)
 U:Button(parent,'+1',400,-98,65,function()batch=math.min(1000,batch+1);redraw()end)
 U:Button(parent,'+10',470,-98,65,function()batch=math.min(1000,batch+10);redraw()end)
 local coverage=U:Text(parent,'',20,-140,905,'caption')
 local left=U:Panel(parent,20,-177,500,420);local right=U:Panel(parent,530,-177,395,420)
 U:Text(left,'REAGENTS / CACHED BAG + BANK',12,-12,478,'section')
 local buttons={};for i=1,7 do local ix=i;buttons[i]=U:Button(left,'',10,-42-(i-1)*46,480,function()selected=buttons[ix].id;ownerPage=1;redraw()end,nil,43)end
 local pg=U:Text(left,'',215,-383,100,'caption');U:Button(left,'<',10,-377,100,function()page=math.max(1,page-1);redraw()end);U:Button(left,'>',390,-377,100,function()page=page+1;redraw()end)
 local ownerTitle=U:Text(right,'',12,-12,370,'section');local rows={};for i=1,6 do rows[i]=U:Text(right,'',12,-51-(i-1)*52,370,'body') end
 local op=U:Text(right,'',160,-383,100,'caption');U:Button(right,'<',10,-377,100,function()ownerPage=math.max(1,ownerPage-1);redraw()end);U:Button(right,'>',285,-377,100,function()ownerPage=ownerPage+1;redraw()end)
 U:Text(parent,'Cached quantities can be stale. Mail, gear and shared banks excluded; transferability, tools, cooldowns and recipe requirements are not verified.',20,-615,905,'caption')
 redraw=function()
  local id=P.planRecipe;local recipe; if id then for _,m in ipairs(P:Search(tostring(id))) do if m.id==id then recipe=m;break end end end
  local plan=recipe and P:MaterialPlan(id,batch)
  heading:SetText(recipe and (recipe.name..'  |  '..#recipe.owners..' cached crafter(s)\n'..(plan and ('Schematic: '..plan.source..' / '..V:Age({at=plan.at})) or 'No supported reagent schematic cached. Open the recipe profession and rescan.')) or 'Choose a recipe in KS Professions, then press Plan reagents.')
  qty:SetText('Craft attempts: '..batch)
  coverage:SetText(plan and ('Cached stock supports up to '..plan.crafts..' attempts (materials only).  '..plan.unknown..' unscanned bag/bank records. Shortfalls are estimates.') or 'Only fixed required item reagents are supported; alternative or incomplete schematics are not estimated.')
  local list=plan and plan.rows or {};local chosen;for _,r in ipairs(list)do if r.id==selected then chosen=r end end;if not chosen then chosen=list[1];selected=chosen and chosen.id end
  local pages=math.max(1,math.ceil(#list/7));page=math.min(page,pages);pg:SetText(page..' / '..pages)
  for i,b in ipairs(buttons)do local r=list[(page-1)*7+i];b.id=r and r.id;if r then b:SetText((r.id==selected and '> ' or '')..r.name..'\nNeed '..r.need..' | Cached '..r.total..' | '..(r.missing>0 and ('Short '..r.missing) or 'Covered in cache'));b:Show()else b:Hide()end end
  ownerTitle:SetText(chosen and (chosen.name..' / OWNERS') or 'REAGENT OWNERS')
  local owners=chosen and chosen.owners or {};pages=math.max(1,math.ceil(#owners/6));ownerPage=math.min(ownerPage,pages);op:SetText(ownerPage..' / '..pages)
  for i,l in ipairs(rows) do local o=owners[(ownerPage-1)*6+i];if o then l:SetText(o.character.data.name..' ['..o.character.source..']\nBags '..(o.bags or '?')..' ('..V:Age(o.bagAt and {at=o.bagAt})..') / Bank '..(o.bank or '?')..' ('..V:Age(o.bankAt and {at=o.bankAt})..')')else l:SetText(i==1 and #owners==0 and 'No cached owners for this reagent.' or '')end end
 end
 local tick,rev=0,nil;parent:SetScript('OnShow',function()batch=1;page=1;ownerPage=1;selected=nil;redraw()end);parent:SetScript('OnUpdate',function(_,dt)tick=tick+dt;if tick>=1 then tick=0;if rev~=V.revision then rev=V.revision;redraw()end end end);redraw()
end
KS:RegisterPage({id='craft_planner',title='Reagent Planner',moduleId='ks_professions',build=function(p)P:BuildPlanner(p)end})
SLASH_KSCRAFT1='/kscraft';SlashCmdList.KSCRAFT=function(raw)local id=tonumber(raw);if V.integer(id,100000000) and id>0 then P.planRecipe=id end;KS:Open('craft_planner')end
