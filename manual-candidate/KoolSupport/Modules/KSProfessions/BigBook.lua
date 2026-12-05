-- Standalone, read-only account recipe browser. Uses only existing Vault snapshots.
local KS,V,P=KoolSupport,KSVault,KSProfessions
local B={};P.BigBook=B
local MINW,MINH,WIDTH,HEIGHT=1040,620,1450,900
local TILEW,TILEH,GAP=184,48,6
local function text(parent,font)
 local t=parent:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlight');t:SetJustifyH('LEFT');return t
end
local function icon(parent,layer,path)
 local t=parent:CreateTexture(nil,layer or 'ARTWORK');if path then t:SetTexture(path) end;return t
end
local function colorName(c)
 local v=RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
 return v and ('|cff%02x%02x%02x'):format(math.floor(v.r*255),math.floor(v.g*255),math.floor(v.b*255))..c.name..'|r' or c.name
end
local function hideTip(b) if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end end
local function recipeIcon(r)
 local i=r.output>0 and (V.call(C_Item and C_Item.GetItemIconByID,r.output) or V.call(GetItemIcon,r.output))
 return i or V.call(C_Spell and C_Spell.GetSpellTexture,r.id) or V.call(GetSpellTexture,r.id) or 'Interface\\Icons\\INV_Misc_QuestionMark'
end
local function validSize(n,d) return type(n)=='number' and n==n and n>0 and n<math.huge and n or d end
function B:Columns(w) return math.max(1,math.floor((w+GAP)/(TILEW+GAP))) end
-- Build character/profession groups and a shared recipe index without duplicating storage.
function B:Groups(query,owner,profession)
 local roster=V:Characters();local recipes=P:Search(query,owner,profession);local index,byOwner,groups={}, {},{}
 for _,m in ipairs(recipes) do
  index[m.id]=m
  for _,o in ipairs(m.owners) do
   local id=o.character.id;byOwner[id]=byOwner[id] or {};local skills=byOwner[id]
   skills[o.profession]=skills[o.profession] or {};local list=skills[o.profession];list[#list+1]={match=m,owner=o,output=o.recipe.output or 0,id=m.id,name=o.recipe.name}
  end
 end
 for _,r in ipairs(roster) do if not owner or r.id==owner then
  local profile=r.data.professions;local g={id=r.id,character=r,profile=profile,skills={},count=0}
  for name,p in pairs(profile and profile.skills or {}) do if not profession or name==profession then
   local entries=byOwner[r.id] and byOwner[r.id][name] or {}
   g.skills[#g.skills+1]={key=r.id..'\031'..name,name=name,skill=p,entries=entries};g.count=g.count+#entries
  end end
  table.sort(g.skills,function(a,b)return a.name<b.name end);groups[#groups+1]=g
 end end
 return groups,index,#recipes
end
function B:Layout(groups,collapsed,cols)
 local rows,y={},0
 local function add(kind,h,data) data.kind=kind;data.y=y;data.h=h;rows[#rows+1]=data;y=y+h+GAP end
 for _,g in ipairs(groups) do
  add('character',36,{group=g})
  if not collapsed[g.id] then
   if #g.skills==0 then add('empty',28,{message=g.profile and 'No matching profession in cache.' or 'No profession snapshot yet. Open a profession on this character.'}) end
   for _,s in ipairs(g.skills) do
    add('profession',32,{skill=s})
    if not collapsed[s.key] then
     if #s.entries==0 then add('empty',28,{message=(s.skill.recipeAt or 0)>0 and 'No matching cached recipes.' or 'Recipes not scanned. Open this profession to populate them.'}) end
     for i=1,#s.entries,cols do add('tiles',TILEH,{entries=s.entries,first=i,last=math.min(i+cols-1,#s.entries)}) end
    end
   end
  end
  y=y+8
 end
 return rows,math.max(1,y)
end
function B:Fit()
 local f=self.frame;local w,h=UIParent:GetWidth(),UIParent:GetHeight();if not w or not h or w<=0 or h<=0 then return end
 local scale=math.min(1,w/(MINW+40),h/(MINH+40));local maxw,maxh=math.max(MINW,w/scale-40),math.max(MINH,h/scale-40)
 f:SetScale(scale)
 if f.SetResizeBounds then f:SetResizeBounds(MINW,MINH,maxw,maxh) else if f.SetMinResize then f:SetMinResize(MINW,MINH) end;if f.SetMaxResize then f:SetMaxResize(maxw,maxh) end end
 local p=V:DB().prefs;f:SetSize(math.max(MINW,math.min(maxw,validSize(p.bigBookWidth,WIDTH))),math.max(MINH,math.min(maxh,validSize(p.bigBookHeight,HEIGHT))))
end
function B:FilterOptions()
 local owners={{label='All characters'}};local skills={{label='All professions'}};local seen={}
 for _,r in ipairs(V:Characters()) do
  owners[#owners+1]={key=r.id,label=r.data.name}
  if not self.owner or self.owner==r.id then for name in pairs(r.data.professions and r.data.professions.skills or {}) do if not seen[name] then seen[name]=true;skills[#skills+1]={key=name,label=name} end end end
 end
 table.sort(skills,function(a,b)if not a.key then return b.key~=nil elseif not b.key then return false end;return a.label<b.label end)
 return owners,skills
end
local function optionIndex(options,key) for i,o in ipairs(options) do if o.key==key then return i end end;return 1 end
function B:Cycle(which)
 local a,b=self:FilterOptions();local opts=which=='owner' and a or b
 self[which]=opts[optionIndex(opts,self[which])%#opts+1].key
 if which=='owner' then self.profession=nil end
 self:Refresh(true)
end
function B:Create()
 if self.frame then return self.frame end
 local U=KS.UIKit;local f=CreateFrame('Frame','KoolSupportBigBook',UIParent,'BackdropTemplate');self.frame=f
 f:SetSize(WIDTH,HEIGHT);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:SetResizable(true);f:Hide();self:Fit()
 f:SetBackdrop({bgFile='Interface\\DialogFrame\\UI-DialogBox-Background',edgeFile='Interface\\DialogFrame\\UI-DialogBox-Border',edgeSize=26,insets={left=8,right=8,top=8,bottom=8}});f:SetBackdropColor(.17,.12,.085,.98)
 local head=icon(f,'ARTWORK','Interface\\DialogFrame\\UI-DialogBox-Header');head:SetSize(420,62);head:SetPoint('TOP',0,13)
 local title=text(f,'GameFontNormalLarge');title:SetPoint('TOP',0,-12);title:SetText('Big Book - Account Professions')
 local emblem=icon(f,'ARTWORK','Interface\\Icons\\INV_Misc_Book_09');emblem:SetSize(38,38);emblem:SetPoint('TOPLEFT',17,-12)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-7,-6);close:SetScript('OnClick',function()f:Hide()end)
 local drag=CreateFrame('Frame',nil,f);drag:SetPoint('TOPLEFT',60,-4);drag:SetPoint('TOPRIGHT',-48,-4);drag:SetHeight(32);drag:EnableMouse(true);drag:RegisterForDrag('LeftButton');drag:SetScript('OnDragStart',function()f:StartMoving()end);drag:SetScript('OnDragStop',function()f:StopMovingOrSizing()end)
 local search=CreateFrame('EditBox',nil,f,'InputBoxTemplate');self.search=search;search:SetSize(340,30);search:SetPoint('TOPLEFT',29,-49);search:SetAutoFocus(false);search:SetMaxLetters(100)
 local placeholder=text(search,'GameFontDisable');placeholder:SetPoint('LEFT',3,0);placeholder:SetText('Search recipes, products or item IDs')
 search:SetScript('OnTextChanged',function(s)placeholder:SetShown(s:GetText()=='');B.dirty=true;B.resetScroll=true end)
 search:SetScript('OnEnterPressed',function(s)s:ClearFocus()end);search:SetScript('OnEscapePressed',function(s)s:ClearFocus()end)
 U:Button(f,'Clear',379,-49,72,function()search:SetText('');search:ClearFocus()end,nil,29)
 local back=U:Button(f,'Back to Professions',0,0,175,function()f:Hide();KS:Open('professions')end,nil,29);back:ClearAllPoints();back:SetPoint('TOPRIGHT',-23,-49)
 local bag=U:Button(f,'Big Bag',0,0,105,function()f:Hide();V:OpenBigBag()end,nil,29);bag:ClearAllPoints();bag:SetPoint('RIGHT',back,'LEFT',-6,0)
 self.ownerButton=U:Button(f,'Character: All',25,-89,245,function()B:Cycle('owner')end,nil,30)
 self.skillButton=U:Button(f,'Profession: All',277,-89,235,function()B:Cycle('profession')end,nil,30)
 U:Button(f,'Reset filters',520,-89,110,function()B.owner=nil;B.profession=nil;search:SetText('');B:Refresh(true)end,nil,30)
 local expand=U:Button(f,'Expand all',0,0,105,function()B.collapsed={};B:Refresh(false)end,nil,30);expand:ClearAllPoints();expand:SetPoint('TOPRIGHT',-142,-89)
 local collapse=U:Button(f,'Collapse all',0,0,112,function()for _,g in ipairs(B.groups or {}) do B.collapsed[g.id]=true;for _,s in ipairs(g.skills) do B.collapsed[s.key]=true end end;B:Refresh(false)end,nil,30);collapse:ClearAllPoints();collapse:SetPoint('TOPRIGHT',-23,-89)
 self.summary=text(f,'GameFontHighlightSmall');self.summary:SetPoint('TOPLEFT',26,-132)
 local scroll=CreateFrame('ScrollFrame',nil,f,'UIPanelScrollFrameTemplate');self.scroll=scroll;scroll:SetPoint('TOPLEFT',24,-155);scroll:SetPoint('BOTTOMRIGHT',-365,44)
 local child=CreateFrame('Frame',nil,scroll);self.child=child;child:SetSize(1,1);scroll:SetScrollChild(child);scroll:HookScript('OnVerticalScroll',function()B:Render()end)
 local detail=U:Panel(f,0,0,314,400);detail:ClearAllPoints();detail:SetPoint('TOPRIGHT',-24,-155);detail:SetPoint('BOTTOMRIGHT',-24,44)
 U:Text(detail,'SELECTED RECIPE',12,-10,290,'section')
 self.detailTitle=U:Text(detail,'Select a recipe',12,-37,290,'body')
 self.detailIcon=icon(detail,'ARTWORK');self.detailIcon:SetSize(36,36);self.detailIcon:SetPoint('TOPLEFT',12,-78);self.detailIcon:Hide()
 self.batchText=U:Text(detail,'Craft attempts: 1',58,-78,240,'body')
 U:Button(detail,'-1',58,-99,53,function()B.batch=math.max(1,B.batch-1);B:Details()end,nil,24)
 U:Button(detail,'+1',116,-99,53,function()B.batch=math.min(1000,B.batch+1);B:Details()end,nil,24)
 U:Button(detail,'+10',174,-99,60,function()B.batch=math.min(1000,B.batch+10);B:Details()end,nil,24)
 local ds=CreateFrame('ScrollFrame',nil,detail,'UIPanelScrollFrameTemplate');self.detailScroll=ds;ds:SetPoint('TOPLEFT',12,-137);ds:SetPoint('BOTTOMRIGHT',-30,49)
 local dc=CreateFrame('Frame',nil,ds);self.detailChild=dc;dc:SetSize(264,1);ds:SetScrollChild(dc)
 self.detailText=text(dc,'GameFontHighlight');self.detailText:SetPoint('TOPLEFT',0,0);self.detailText:SetWidth(264);self.detailText:SetJustifyV('TOP')
 local planner=U:Button(detail,'Open full reagent planner',0,0,290,function()if B.selected then P.planRecipe=B.selected;f:Hide();KS:Open('craft_planner')end end,'primary',29);planner:ClearAllPoints();planner:SetPoint('BOTTOMLEFT',12,11);self.planner=planner
 local foot=text(f,'GameFontHighlightSmall');self.foot=foot;foot:SetPoint('BOTTOMLEFT',25,19);foot:SetText('Open each native profession window to scan learned recipes.')
 local grip=CreateFrame('Button',nil,f);grip:SetSize(23,23);grip:SetPoint('BOTTOMRIGHT',-8,8);grip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up');grip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight');grip:SetPushedTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down');grip:RegisterForDrag('LeftButton')
 local function stop()if B.resizing then f:StopMovingOrSizing();B.resizing=false;local p=V:DB().prefs;p.bigBookWidth=f:GetWidth();p.bigBookHeight=f:GetHeight();B.dirty=true end end
 grip:SetScript('OnDragStart',function()B.resizing=true;f:StartSizing('BOTTOMRIGHT')end);grip:SetScript('OnDragStop',stop)
 f:SetScript('OnSizeChanged',function()B.dirty=true end)
 self.collapsed={};self.tiles={};self.headers={};self.empty={};self.batch=1
 f:SetScript('OnHide',function()stop();search:ClearFocus();for _,b in ipairs(B.tiles) do hideTip(b) end end)
 local display=CreateFrame('Frame',nil,f);display:RegisterEvent('DISPLAY_SIZE_CHANGED');display:SetScript('OnEvent',function()if not B.resizing then B:Fit();B.dirty=true end end)
 local elapsed=0;f:SetScript('OnUpdate',function(_,dt)elapsed=elapsed+dt;if elapsed<.25 then return end;elapsed=0;if not V:Enabled() or not KS:IsModuleEnabled('ks_professions') then f:Hide();return end;if B.dirty or B.rev~=V.revision or B.lastStatus~=P.status then B:Refresh(B.resetScroll) end end)
 if UISpecialFrames then table.insert(UISpecialFrames,'KoolSupportBigBook') end
 return f
end
function B:Tile(i)
 local b=self.tiles[i];if b then return b end
 b=CreateFrame('Button',nil,self.child,'BackdropTemplate');b:SetSize(TILEW,TILEH);b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});b:SetBackdropColor(.11,.085,.06,1)
 b.icon=icon(b,'ARTWORK');b.icon:SetSize(38,38);b.icon:SetPoint('LEFT',4,0);b.icon:SetTexCoord(.07,.93,.07,.93)
 b.label=text(b,'GameFontHighlightSmall');b.label:SetPoint('TOPLEFT',48,-7);b.label:SetWidth(TILEW-54);b.label:SetMaxLines(2);b.label:SetWordWrap(true)
 b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square','ADD')
 b:SetScript('OnClick',function(s)if s.entry then B.selected=s.entry.id;B.batch=1;B:Details(true);B:Render()end end)
 b:SetScript('OnEnter',function(s)local e=s.entry;if not e or not GameTooltip then return end;GameTooltip:SetOwner(s,'ANCHOR_RIGHT');local ok=false;if e.output>0 then ok=pcall(GameTooltip.SetHyperlink,GameTooltip,'item:'..e.output) end;if not ok then GameTooltip:SetText(e.name)end;GameTooltip:AddLine('Known by: '..e.owner.character.data.name,1,.82,.3);GameTooltip:AddLine(e.owner.profession..' '..e.owner.skill.rank..'/'..e.owner.skill.max,.9,.9,.9);GameTooltip:AddLine('Recipe verified: '..V:Age({at=e.owner.recipe.at}),.7,.7,.7);GameTooltip:Show()end)
 b:SetScript('OnLeave',hideTip);self.tiles[i]=b;return b
end
function B:Header(i)
 local h=self.headers[i];if h then return h end
 h=CreateFrame('Button',nil,self.child,'BackdropTemplate');h:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});h:SetBackdropBorderColor(.49,.37,.21,1)
 h.label=text(h,'GameFontNormal');h.label:SetPoint('LEFT',10,0);h.label:SetWordWrap(false)
 h:SetScript('OnClick',function(s)if s.key then B.collapsed[s.key]=not B.collapsed[s.key];B:Refresh(false)end end);self.headers[i]=h;return h
end
function B:Render()
 if not self.rows then return end
 local top=self.scroll:GetVerticalScroll() or 0;local bottom=top+self.scroll:GetHeight();local ti,hi,ei=0,0,0
 for _,row in ipairs(self.rows) do
  if row.y+row.h>=top-TILEH and row.y<=bottom+TILEH then
   if row.kind=='tiles' then
    for j=row.first,row.last do ti=ti+1;local b=self:Tile(ti);local e=row.entries[j];if b.entry~=e then hideTip(b)end;b.entry=e;b:ClearAllPoints();b:SetPoint('TOPLEFT',self.child,'TOPLEFT',(j-row.first)*(TILEW+GAP),-row.y);b.icon:SetTexture(recipeIcon(e));b.label:SetText(e.name);if self.selected==e.id then b:SetBackdropBorderColor(.35,.85,.65,1)else b:SetBackdropBorderColor(.53,.43,.29,1)end;b:Show() end
   elseif row.kind=='empty' then
    ei=ei+1;local l=self.empty[ei];if not l then l=text(self.child,'GameFontDisable');self.empty[ei]=l end;l:ClearAllPoints();l:SetPoint('TOPLEFT',8,-row.y-5);l:SetWidth(self.contentWidth-12);l:SetText(row.message);l:Show()
   else
    hi=hi+1;local h=self:Header(hi);h:ClearAllPoints();h:SetPoint('TOPLEFT',self.child,'TOPLEFT',0,-row.y);h:SetSize(self.contentWidth,row.h);h.label:SetWidth(self.contentWidth-18)
    local label
    if row.kind=='character' then local g=row.group;local c=g.character.data;h.key=g.id;h:SetBackdropColor(.22,.15,.08,1);label=colorName(c)..' ['..g.character.source..']  |  '..g.count..' matching recipes'
    else local s=row.skill;h.key=s.key;h:SetBackdropColor(.13,.10,.07,1);label=s.name..'  '..s.skill.rank..'/'..s.skill.max..'  |  '..#s.entries..' recipes  |  '..((s.skill.recipeAt or 0)>0 and V:Age({at=s.skill.recipeAt}) or 'Not scanned') end
    h.label:SetText((self.collapsed[h.key] and '+  ' or '-  ')..label);h:Show()
   end
  end
  if row.y>bottom+TILEH then break end
 end
 for i=ti+1,#self.tiles do local b=self.tiles[i];hideTip(b);b.entry=nil;b:Hide()end
 for i=hi+1,#self.headers do self.headers[i]:Hide()end;for i=ei+1,#self.empty do self.empty[i]:Hide()end
end
function B:Details(reset)
 local m=self.selected and self.index[self.selected];local lines={}
 self.batchText:SetText('Craft attempts: '..self.batch)
 self.planner:SetEnabled(m~=nil)
 if not m then self.detailTitle:SetText('Select a recipe');self.detailIcon:Hide();lines[1]='Choose a cached recipe to see all known crafters and reagent availability.'
 else
  self.detailTitle:SetText(m.name);self.detailIcon:SetTexture(recipeIcon(m));self.detailIcon:Show()
  lines[#lines+1]='|cffffd37aKNOWN CRAFTERS|r'
  for _,candidate in ipairs(P:Search(tostring(m.id))) do if candidate.id==m.id then for _,o in ipairs(candidate.owners) do lines[#lines+1]=colorName(o.character.data)..' ['..o.character.source..']\n'..o.profession..' '..o.skill.rank..'/'..o.skill.max..' - '..V:Age({at=o.recipe.at}) end;break end end
  lines[#lines+1]='\n|cffffd37aREAGENTS (BAGS + BANK)|r'
  local plan=P:MaterialPlan(m.id,self.batch)
  if plan then
   lines[#lines+1]='Cached stock supports '..plan.crafts..' attempts.\nUnscanned storage locations: '..plan.unknown
   for _,r in ipairs(plan.rows) do
    lines[#lines+1]='\n'..r.name..'\n'..(r.missing>0 and '|cffff8888' or '|cff8be6aa')..r.total..' / '..r.need..' cached'..(r.missing>0 and (' ('..r.missing..' short)') or '')..'|r'
    for _,o in ipairs(r.owners) do lines[#lines+1]=o.character.data.name..': B '..(o.bags or '?')..' / Bank '..(o.bank or '?')end
   end
   lines[#lines+1]='\nCached estimates only. Transfers, tools and cooldowns not checked.'
  else lines[#lines+1]='No supported reagent schematic cached. Open the recipe on its crafter and rescan.' end
 end
 local pos=self.detailScroll:GetVerticalScroll() or 0;self.detailText:SetText(table.concat(lines,'\n'));local height=math.max(self.detailScroll:GetHeight(),self.detailText:GetStringHeight()+10);self.detailChild:SetHeight(height);self.detailScroll:UpdateScrollChildRect();self.detailScroll:SetVerticalScroll(reset and 0 or math.min(pos,math.max(0,height-self.detailScroll:GetHeight())))
end
function B:Refresh(reset)
 self.dirty=false;self.resetScroll=false;self.rev=V.revision;self.lastStatus=P.status
 if self.foot then self.foot:SetWidth(math.max(100,self.frame:GetWidth()-65));self.foot:SetText(P.status or 'Open each native profession window to scan learned recipes. /ksprof scan forces a scan.') end
 local owners,skills=self:FilterOptions();local oi=optionIndex(owners,self.owner);self.owner=owners[oi].key;owners,skills=self:FilterOptions();local si=optionIndex(skills,self.profession);self.profession=skills[si].key
 self.ownerButton:SetText('Character: '..owners[oi].label..' >');self.skillButton:SetText('Profession: '..skills[si].label..' >')
 local groups,index,count=self:Groups(self.search:GetText(),self.owner,self.profession);self.groups=groups;self.index=index;if self.selected and not index[self.selected] then self.selected=nil end
 self.contentWidth=math.max(1,self.scroll:GetWidth()-2);self.rows,self.height=self:Layout(groups,self.collapsed,self:Columns(self.contentWidth))
 self.child:SetSize(self.contentWidth,math.max(self.height,self.scroll:GetHeight()));self.scroll:UpdateScrollChildRect();self.scroll:SetVerticalScroll(reset and 0 or math.min(self.scroll:GetVerticalScroll() or 0,math.max(0,self.height-self.scroll:GetHeight())))
 self.summary:SetText(#groups..' characters in scope  |  '..count..' distinct matching recipes  |  Click filters to cycle')
 self:Details(reset);self:Render()
end
function P:CloseBigBook() if B.frame then B.frame:Hide() end end
function P:OpenBigBook()
 if not V:Enabled() or not KS:IsModuleEnabled('ks_professions') then print('KS Professions: enable Vault and Professions first.');return end
 local f=B:Create();B:Fit();if KoolSupportMainPanel then KoolSupportMainPanel:Hide()end;if V.CloseBigBag then V:CloseBigBag()end
 f:Show();P:ScanRanks();B:Refresh(true)
end
SLASH_KSBIGBOOK1='/ksbigbook';SlashCmdList.KSBIGBOOK=function()if B.frame and B.frame:IsShown() then B.frame:Hide()else P:OpenBigBook()end end
