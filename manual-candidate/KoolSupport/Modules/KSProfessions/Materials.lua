-- Read-only crafting estimates. Only fixed, single-item required slots are supported.
local P,V=KSProfessions,KSVault
function P:ReadMaterials(s)
 if not V.readable(s) or type(s)~='table' or not V.readable(s.reagentSlotSchematics) or type(s.reagentSlotSchematics)~='table' then return nil end
 local slots=s.reagentSlotSchematics; if #slots==0 or #slots>40 then return nil end
 local items={}; local count=0
 for _,slot in ipairs(slots) do
  if not V.readable(slot) or type(slot)~='table' or not V.readable(slot.required) or not V.readable(slot.reagentType) then return nil end
  if slot.required~=false then
   -- Old API: only basic slots without an explicit required flag are safe.
   if slot.required~=true and slot.reagentType~=1 then return nil end
   if not V.readable(slot.variableQuantities) or (slot.variableQuantities~=nil and (type(slot.variableQuantities)~='table' or next(slot.variableQuantities)~=nil)) then return nil end
   local q,rs=slot.quantityRequired,slot.reagents
   if not V.integer(q,100000) or q==0 or not V.readable(rs) or type(rs)~='table' or #rs~=1 then return nil end
   local r=rs[1];if not V.readable(r) or type(r)~='table' or not V.integer(r.itemID,100000000) or r.itemID==0 or not V.readable(r.currencyID) or r.currencyID~=nil then return nil end
   items[r.itemID]=(items[r.itemID] or 0)+q; if items[r.itemID]>100000 then return nil end;count=count+1
  end
 end
 if count==0 then return nil end
 return {at=V.now(),items=items}
end
function P:RecipeMaterials(id)
 local best,who
 for _,r in ipairs(V:Characters()) do
  for _,p in pairs(r.data.professions and r.data.professions.skills or {}) do
   local recipe=p.recipes[id];local m=recipe and recipe.materials
   if m and (not best or m.at>best.at) then best=m;who=r.data.name end
  end
 end
 return best,who
end
function P:MaterialPlan(id,batch)
 local m,who=self:RecipeMaterials(id);if not m then return nil end
 batch=V.integer(batch,1000) and math.max(1,batch) or 1
 local rows,unknown,maxCraft={},0,math.huge;local chars=V:Characters()
 for _,r in ipairs(chars) do for _,k in ipairs({'bags','bank'}) do if not r.data.stores[k] then unknown=unknown+1 end end end
 for item,q in pairs(m.items) do
  local row={id=item,name=V:ItemName(item),need=q*batch,per=q,total=0,owners={}}
  for _,r in ipairs(chars) do
   local b,k=r.data.stores.bags,r.data.stores.bank
   local bn=b and (b.items[item] or 0);local kn=k and (k.items[item] or 0)
   local n=(bn or 0)+(kn or 0);row.total=row.total+n
   if n>0 then row.owners[#row.owners+1]={character=r,bags=bn,bank=kn,bagAt=b and b.at,bankAt=k and k.at} end
  end
  row.missing=math.max(0,row.need-row.total);maxCraft=math.min(maxCraft,math.floor(row.total/q));rows[#rows+1]=row
 end
 table.sort(rows,function(a,b) return a.name==b.name and a.id<b.id or a.name<b.name end)
 return {rows=rows,unknown=unknown,crafts=maxCraft==math.huge and 0 or maxCraft,at=m.at,source=who,batch=batch}
end
