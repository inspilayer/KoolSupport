-- KS Big Bag: read-only browser over Vault snapshots. No secure item actions.
local KS,V=KoolSupport,KSVault
local B={}; V.BigBag=B
local LOCS={
 {key='bags',label='Bags',mark='B',icon='Interface\\Icons\\INV_Misc_Bag_08',color={.84,.70,.42}},
 {key='bank',label='Bank',mark='K',icon='Interface\\Icons\\INV_Misc_Coin_01',color={.48,.76,1}},
 {key='mail',label='Mail',mark='M',icon='Interface\\Icons\\INV_Letter_15',color={1,.78,.30}},
 {key='keys',label='Keys',mark='K',icon='Interface\\Icons\\INV_Misc_Key_03',color={.65,.92,.63}},
 {key='gear',label='Gear',mark='G',icon='Interface\\Icons\\INV_Chest_Plate01',color={.86,.69,1}},
}
local STEP,SLOT=50,45
local WIDTH,HEIGHT=1450,960
local MIN_WIDTH,MIN_HEIGHT=1060,500
local function clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
local function dimension(n,fallback)
 return type(n)=='number' and n==n and n>0 and n<math.huge and n or fallback
end
function B:Columns(width)
 return math.max(1,math.floor((width-8)/STEP))
end
function B:FitWindow()
 local f=self.frame;if not f then return end
 local w,h=UIParent:GetWidth(),UIParent:GetHeight()
 if not w or not h or w<=0 or h<=0 then return end
 local scale=math.min(1,w/(MIN_WIDTH+40),h/(MIN_HEIGHT+40))
 local maxW,maxH=math.max(MIN_WIDTH,w/scale-40),math.max(MIN_HEIGHT,h/scale-40)
 f:SetScale(scale)
 if f.SetResizeBounds then f:SetResizeBounds(MIN_WIDTH,MIN_HEIGHT,maxW,maxH)
 else
  if f.SetMinResize then f:SetMinResize(MIN_WIDTH,MIN_HEIGHT) end
  if f.SetMaxResize then f:SetMaxResize(maxW,maxH) end
 end
 local p=V:DB().prefs
 f:SetSize(clamp(dimension(p.bigBagWidth,WIDTH),MIN_WIDTH,maxW),clamp(dimension(p.bigBagHeight,HEIGHT),MIN_HEIGHT,maxH))
end
function B:SaveSize()
 local p=V:DB().prefs;p.bigBagWidth=self.frame:GetWidth();p.bigBagHeight=self.frame:GetHeight()
end
local function money(c) return ('%dg %02ds %02dc'):format(math.floor(c/10000),math.floor(c/100)%100,c%100) end
local function queryText(s) return (s or ''):lower():match('^%s*(.-)%s*$') end
-- Each group retains scan coverage even if it has no matching items.
function B:Groups(query,filter)
 local q=queryText(query);local groups={};local totalGold,owned,mail=0,0,0
 for _,r in ipairs(V:Characters()) do
  local c=r.data;local g={id=r.id,name=c.name,realm=c.realm,class=c.class,source=r.source,stores=c.stores or {},entries={},gold=c.gold,goldAt=c.goldAt}
  if c.goldAt and type(c.gold)=='number' then totalGold=totalGold+c.gold end
  for _,loc in ipairs(LOCS) do
   local store=g.stores[loc.key]
   if (filter=='all' or filter==loc.key) and store then
    local entries={}
    for id,n in pairs(store.items or {}) do
     if V.integer(id,100000000) and id>0 and V.integer(n,10000000) and n>0 then
      local name=V:ItemName(id)
      if q=='' or tostring(id)==q or name:lower():find(q,1,true) then
       entries[#entries+1]={id=id,name=name,count=n,loc=loc,owner=c.name,source=r.source,at=store.at}
       if loc.key=='mail' then mail=mail+n else owned=owned+n end
      end
     end
    end
    table.sort(entries,function(a,b) if a.name==b.name then return a.id<b.id end return a.name<b.name end)
    for _,e in ipairs(entries) do g.entries[#g.entries+1]=e end
   end
  end
  groups[#groups+1]=g
 end
 return groups,totalGold,owned,mail
end
-- Pure layout: only visible entries are materialized into reusable buttons.
function B:Layout(groups,collapsed,cols)
 local rows,y={},0
 for _,g in ipairs(groups) do
  rows[#rows+1]={kind='header',y=y,h=52,group=g};y=y+56
  if not collapsed[g.id] then
   if #g.entries==0 then rows[#rows+1]={kind='empty',y=y,h=30,group=g};y=y+34
   else
    for i=1,#g.entries,cols do
     rows[#rows+1]={kind='items',y=y,h=STEP,entries=g.entries,first=i,last=math.min(i+cols-1,#g.entries)};y=y+STEP
    end
   end
  end
  y=y+12
 end
 return rows,math.max(1,y)
end
local function text(parent,font)
 local t=parent:CreateFontString(nil,'OVERLAY',font or 'GameFontNormal');t:SetJustifyH('LEFT');return t
end
local function image(parent,layer,path)
 local t=parent:CreateTexture(nil,layer);if path then t:SetTexture(path) end;return t
end
local function iconFor(id)
 local icon=V.call(C_Item and C_Item.GetItemIconByID,id)
 if not icon then icon=V.call(GetItemIcon,id) end
 return icon or 'Interface\\Icons\\INV_Misc_QuestionMark'
end
local function showTip(button)
 local e=button.entry;if not e or not GameTooltip then return end
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 local ok=pcall(GameTooltip.SetHyperlink,GameTooltip,'item:'..e.id)
 if not ok then GameTooltip:SetText(e.name) end
 GameTooltip:AddLine(' ')
 GameTooltip:AddLine('Big Bag: '..e.owner..' ['..e.source..']',1,.82,.3)
 GameTooltip:AddDoubleLine(e.loc.label..' (cached)',tostring(e.count),.85,.85,.85,1,1,1)
 GameTooltip:AddLine('Scanned: '..V:Age({at=e.at}),.7,.7,.7)
 if e.loc.key=='mail' then GameTooltip:AddLine('Pending mail; not included in owned inventory.',1,.8,.35,true) end
 GameTooltip:Show()
end
local function hideTip(button)
 if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
function B:Create()
 if self.frame then return self.frame end
 local f=CreateFrame('Frame','KoolSupportBigBag',UIParent,'BackdropTemplate');self.frame=f
 f:SetSize(WIDTH,HEIGHT);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:SetResizable(true);f:Hide();self:FitWindow()
 f:SetBackdrop({bgFile='Interface\\DialogFrame\\UI-DialogBox-Background',edgeFile='Interface\\DialogFrame\\UI-DialogBox-Border',edgeSize=26,insets={left=8,right=8,top=8,bottom=8}})
 f:SetBackdropColor(.17,.12,.085,.98)
 local titlebg=image(f,'ARTWORK','Interface\\DialogFrame\\UI-DialogBox-Header');titlebg:SetSize(420,62);titlebg:SetPoint('TOP',0,13)
 local title=text(f,'GameFontNormalLarge');title:SetPoint('TOP',0,-12);title:SetText('Big Bag - Account Inventory')
 local emblem=image(f,'ARTWORK','Interface\\Icons\\INV_Misc_Bag_08');emblem:SetSize(38,38);emblem:SetPoint('TOPLEFT',17,-12)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-7,-6);close:SetScript('OnClick',function()f:Hide()end)
 local drag=CreateFrame('Frame',nil,f);drag:SetPoint('TOPLEFT',60,-4);drag:SetPoint('TOPRIGHT',-48,-4);drag:SetHeight(32);drag:EnableMouse(true);drag:RegisterForDrag('LeftButton');drag:SetScript('OnDragStart',function()f:StartMoving()end);drag:SetScript('OnDragStop',function()f:StopMovingOrSizing()end)
 local U=KS.UIKit
 local search=CreateFrame('EditBox',nil,f,'InputBoxTemplate');self.search=search;search:SetSize(390,30);search:SetPoint('TOPLEFT',29,-49);search:SetAutoFocus(false);search:SetMaxLetters(100)
 local placeholder=text(search,'GameFontDisable');placeholder:SetPoint('LEFT',3,0);placeholder:SetText('Search items by name or ID')
 search:SetScript('OnTextChanged',function(s)placeholder:SetShown(s:GetText()=='');B.dirty=true;B.resetScroll=true end)
 search:SetScript('OnEnterPressed',function(s)s:ClearFocus()end);search:SetScript('OnEscapePressed',function(s)s:ClearFocus()end)
 U:Button(f,'Clear',429,-48,76,function()search:SetText('');search:ClearFocus()end,nil,29)
 local back=U:Button(f,'Back to Vault',866,-48,158,function()f:Hide();KS:Open('vault')end,nil,29);back:ClearAllPoints();back:SetPoint('TOPRIGHT',-24,-48)
 self.filter='all';self.collapsed={};self.filters={}
 local choices={{key='all',label='All storage'}};for _,loc in ipairs(LOCS) do choices[#choices+1]=loc end
 for i,loc in ipairs(choices) do
  local k=loc.key;self.filters[k]=U:Button(f,loc.label,24+(i-1)*130,-88,124,function()B.filter=k;B:Refresh(true)end,nil,28)
 end
 local expand=U:Button(f,'Expand all',815,-88,102,function()B.collapsed={};B:Refresh(true)end,nil,28);expand:ClearAllPoints();expand:SetPoint('TOPRIGHT',-143,-88)
 local collapse=U:Button(f,'Collapse all',922,-88,115,function()for _,g in ipairs(B.groups or {}) do B.collapsed[g.id]=true end;B:Refresh(true)end,nil,28);collapse:ClearAllPoints();collapse:SetPoint('TOPRIGHT',-23,-88)
 local x=27;for _,loc in ipairs(LOCS) do local t=image(f,'ARTWORK',loc.icon);t:SetSize(15,15);t:SetPoint('TOPLEFT',x,-126);local l=text(f,'GameFontHighlightSmall');l:SetPoint('LEFT',t,'RIGHT',4,0);l:SetText(loc.label);x=x+95 end
 local notice=text(f,'GameFontHighlightSmall');notice:SetPoint('TOPRIGHT',-24,-128);notice:SetText('Cached items only - hover for details')
 local scroll=CreateFrame('ScrollFrame',nil,f,'UIPanelScrollFrameTemplate');self.scroll=scroll;scroll:SetPoint('TOPLEFT',23,-153);scroll:SetPoint('BOTTOMRIGHT',-35,49)
 local child=CreateFrame('Frame',nil,scroll);self.child=child;child:SetSize(self:Columns(self.scroll:GetWidth())*STEP+8,1);scroll:SetScrollChild(child)
 scroll:HookScript('OnVerticalScroll',function()B:Render()end)
 self.tiles={};self.headers={};self.empty={}
 self.summary=text(f,'GameFontHighlightSmall');self.summary:SetPoint('BOTTOMLEFT',25,19)
 self.gold=text(f,'GameFontNormal');self.gold:SetPoint('BOTTOMRIGHT',-45,18);self.gold:SetJustifyH('RIGHT')
 local grip=CreateFrame('Button',nil,f);grip:SetSize(23,23);grip:SetPoint('BOTTOMRIGHT',-8,8)
 grip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
 grip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
 grip:SetPushedTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down')
 grip:RegisterForDrag('LeftButton')
 local function stopResize()
  if B.resizing then f:StopMovingOrSizing();B.resizing=false;B:SaveSize();B.dirty=true end
 end
 grip:SetScript('OnDragStart',function()B.resizing=true;f:StartSizing('BOTTOMRIGHT')end)
 grip:SetScript('OnDragStop',stopResize)
 grip:SetScript('OnEnter',function(b)if GameTooltip then GameTooltip:SetOwner(b,'ANCHOR_TOPLEFT');GameTooltip:SetText('Drag to resize Big Bag');GameTooltip:AddLine('More room adds item columns automatically.',1,1,1);GameTooltip:Show()end end)
 grip:SetScript('OnLeave',hideTip)
 f:SetScript('OnSizeChanged',function()B.dirty=true end)
 f:SetScript('OnHide',function()stopResize();for _,b in ipairs(B.tiles) do hideTip(b) end;hideTip(grip);search:ClearFocus()end)
 local display=CreateFrame('Frame',nil,f);display:RegisterEvent('DISPLAY_SIZE_CHANGED');display:SetScript('OnEvent',function()if not B.resizing then B:FitWindow();B.dirty=true end end)
 local elapsed=0;f:SetScript('OnUpdate',function(_,dt)elapsed=elapsed+dt;if elapsed<.25 then return end;elapsed=0;if not V:Enabled() then f:Hide();return end;if B.dirty or B.lastRev~=V.revision then B:Refresh(B.resetScroll) end end)
 if UISpecialFrames then table.insert(UISpecialFrames,'KoolSupportBigBag') end
 return f
end
function B:Tile(i)
 local b=self.tiles[i];if b then return b end
 b=CreateFrame('Button',nil,self.child,'BackdropTemplate');b:SetSize(SLOT,SLOT)
 b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});b:SetBackdropColor(.12,.095,.065,1);b:SetBackdropBorderColor(.53,.43,.29,1)
 b.icon=image(b,'ARTWORK');b.icon:SetPoint('TOPLEFT',3,-3);b.icon:SetPoint('BOTTOMRIGHT',-3,3);b.icon:SetTexCoord(.07,.93,.07,.93)
 b:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square','ADD')
 b.badgeBG=image(b,'OVERLAY');b.badgeBG:SetColorTexture(0,0,0,.92);b.badgeBG:SetSize(18,18);b.badgeBG:SetPoint('BOTTOMLEFT',1,1)
 b.badge=image(b,'OVERLAY');b.badge:SetSize(15,15);b.badge:SetPoint('CENTER',b.badgeBG);b.badge:SetDrawLayer('OVERLAY',2)
 b.count=text(b,'NumberFontNormal');b.count:SetPoint('BOTTOMRIGHT',-3,3);b.count:SetJustifyH('RIGHT');b.count:SetDrawLayer('OVERLAY',3)
 b:SetScript('OnEnter',showTip);b:SetScript('OnLeave',hideTip)
 self.tiles[i]=b;return b
end
function B:Header(i)
 local h=self.headers[i];if h then return h end
 h=CreateFrame('Button',nil,self.child,'BackdropTemplate');h:SetSize(self.contentWidth or MIN_WIDTH-66,52)
 h:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});h:SetBackdropColor(.15,.105,.07,.96);h:SetBackdropBorderColor(.49,.37,.21,1)
 h.title=text(h,'GameFontNormalLarge');h.title:SetPoint('TOPLEFT',10,-7);h.title:SetWidth(math.max(100,(self.contentWidth or MIN_WIDTH-66)-200))
 h.info=text(h,'GameFontHighlightSmall');h.info:SetPoint('BOTTOMLEFT',10,8);h.info:SetWidth(math.max(100,(self.contentWidth or MIN_WIDTH-66)-20))
 h.n=text(h,'GameFontHighlightSmall');h.n:SetPoint('TOPRIGHT',-10,-10);h.n:SetJustifyH('RIGHT')
 h:SetScript('OnClick',function(s)if s.group then B.collapsed[s.group.id]=not B.collapsed[s.group.id];B:Refresh(false)end end)
 self.headers[i]=h;return h
end
function B:Render()
 if not self.rows or not self.frame then return end
 local top=self.scroll:GetVerticalScroll() or 0;local bottom=top+self.scroll:GetHeight();local ti,hi,ei=0,0,0
 for _,row in ipairs(self.rows) do
  if row.y+row.h>=top-STEP and row.y<=bottom+STEP then
   if row.kind=='header' then
    hi=hi+1;local h=self:Header(hi);local g=row.group;h.group=g;h:ClearAllPoints();h:SetPoint('TOPLEFT',self.child,'TOPLEFT',0,-row.y);h:SetWidth(self.contentWidth);h.title:SetWidth(math.max(100,self.contentWidth-200));h.info:SetWidth(math.max(100,self.contentWidth-20))
    h.title:SetText((self.collapsed[g.id] and '+  ' or '-  ')..g.name..'  |  '..(g.realm or '')..'  ['..g.source..']')
    local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class];if color then h.title:SetTextColor(color.r,color.g,color.b) else h.title:SetTextColor(1,.82,.25) end
    local s=g.stores;h.info:SetText('Bags: '..V:Age(s.bags)..'   Bank: '..V:Age(s.bank)..'   Mail: '..V:Age(s.mail)..'   |   '..(g.goldAt and money(g.gold or 0) or 'Gold not scanned'))
    h.n:SetText(#g.entries..' item/location entries');h:Show()
   elseif row.kind=='empty' then
    ei=ei+1;local l=self.empty[ei];if not l then l=text(self.child,'GameFontDisable');self.empty[ei]=l end
    l:ClearAllPoints();l:SetPoint('TOPLEFT',self.child,'TOPLEFT',9,-row.y-5);l:SetText('No matching cached items. Unscanned storage is unknown.');l:Show()
   else
    for j=row.first,row.last do ti=ti+1;local b=self:Tile(ti);local e=row.entries[j];if not b.entry or b.entry.id~=e.id or b.entry.owner~=e.owner or b.entry.loc.key~=e.loc.key or b.entry.count~=e.count then hideTip(b) end
     b.entry=e;b:ClearAllPoints();b:SetPoint('TOPLEFT',self.child,'TOPLEFT',(j-row.first)*STEP+2,-row.y);b.icon:SetTexture(iconFor(e.id));b.badge:SetTexture(e.loc.icon);b.count:SetText(e.count>1 and tostring(e.count) or '');local c=e.loc.color;b:SetBackdropBorderColor(c[1],c[2],c[3],1);b:Show()
    end
   end
  end
  if row.y>bottom+STEP then break end
 end
 for i=ti+1,#self.tiles do local b=self.tiles[i];hideTip(b);b.entry=nil;b:Hide() end
 for i=hi+1,#self.headers do self.headers[i]:Hide() end
 for i=ei+1,#self.empty do self.empty[i]:Hide() end
end
function B:Refresh(reset)
 if not self.frame then return end
 self.dirty=false;self.resetScroll=false;self.lastRev=V.revision
 local g,gold,owned,mail=self:Groups(self.search:GetText(),self.filter);self.groups=g
 self.contentWidth=math.max(1,self.scroll:GetWidth()-2)
 self.columns=self:Columns(self.contentWidth)
 self.rows,self.contentHeight=self:Layout(g,self.collapsed,self.columns)
 self.child:SetSize(self.contentWidth,math.max(self.contentHeight,self.scroll:GetHeight()))
 self.scroll:UpdateScrollChildRect();local max=math.max(0,self.contentHeight-self.scroll:GetHeight());self.scroll:SetVerticalScroll(reset and 0 or math.min(max,self.scroll:GetVerticalScroll() or 0))
 for k,b in pairs(self.filters) do local c=KS.UIKit.palette[k==self.filter and 'accent' or 'soft'];b:SetBackdropColor(c[1],c[2],c[3],c[4]) end
 self.summary:SetText(#g..' characters  |  '..owned..' matching owned items  |  '..mail..' pending mail (not owned)')
 self.gold:SetText('Cached gold: '..money(gold));self:Render()
end
function V:OpenBigBag()
 if not self:Enabled() then print('KS Vault: Enable the module first.');return end
 local f=B:Create();B:FitWindow()
 if KSProfessions and KSProfessions.CloseBigBook then KSProfessions:CloseBigBook() end
 if KoolSupportMainPanel then KoolSupportMainPanel:Hide() end
 self:Scan(self.bankOpen);f:Show();B:Refresh(true)
end
function V:CloseBigBag() if B.frame then B.frame:Hide() end end
SLASH_KSBIGBAG1='/ksbigbag';SlashCmdList.KSBIGBAG=function()if B.frame and B.frame:IsShown() then B.frame:Hide() else V:OpenBigBag() end end
