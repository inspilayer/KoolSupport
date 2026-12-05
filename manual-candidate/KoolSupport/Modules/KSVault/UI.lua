local KS=KoolSupport;local V=KSVault
local function gold(c) if type(c)~='number' then return '?' end;return ('%dg %02ds'):format(math.floor(c/10000),math.floor(c/100)%100) end
local function edit(parent,x,y,w,initial)
 local b=CreateFrame('EditBox',nil,parent,'InputBoxTemplate');b:SetSize(w,28);b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);b:SetAutoFocus(false);b:SetMaxLetters(100);b:SetText(initial or '');b:SetScript('OnEscapePressed',function(self)self:ClearFocus()end);return b
end
function V:Build(parent)
 local U=KS.UIKit;local owner,selected,cp,ip,dp=nil,nil,1,1,1;local redraw;local showGuide=false;local showPrivate=false
 U:Text(parent,'KS VAULT / ACCOUNT INVENTORY',20,-18,900,'page')
 local summary=U:Text(parent,'',20,-53,900,'body')
 U:Button(parent,'Big Bag',470,-14,120,function()V:OpenBigBag()end,'primary')
 U:Button(parent,'Professions',600,-14,140,function()KS:Open('professions')end)
 U:Button(parent,'Alt attunements',750,-14,175,function()KS:Open('attunements')end)
 local left=U:Panel(parent,20,-85,295,438);local right=U:Panel(parent,325,-85,600,438)
 U:Text(left,'CHARACTERS',12,-11,270,'section');local all=U:Button(left,'All characters',10,-40,275,function()owner=nil;ip=1;redraw()end,'primary')
 local rows={};for i=1,7 do local idx=i;rows[i]=U:Button(left,'',10,-77-(i-1)*45,275,function()owner=rows[idx].cid;ip=1;redraw()end,nil,43) end
 local cptext=U:Text(left,'',116,-406,75,'caption');U:Button(left,'<',10,-398,85,function()cp=math.max(1,cp-1);redraw()end);U:Button(left,'>',200,-398,85,function()cp=cp+1;redraw()end)
 U:Text(right,'ITEM SEARCH',12,-11,400,'section');local search=edit(right,16,-42,410,'');U:Button(right,'Search',440,-41,145,function()ip=1;dp=1;redraw()end,'primary')
 local results=U:Text(right,'',12,-78,575,'caption');local items={}
 for i=1,6 do local idx=i;items[i]=U:Button(right,'',10,-99-(i-1)*30,580,function()selected=items[idx].itemID;dp=1;redraw()end,nil,28) end
 local iptext=U:Text(right,'',250,-286,160,'caption');U:Button(right,'<',10,-278,85,function()ip=math.max(1,ip-1);redraw()end);U:Button(right,'>',505,-278,85,function()ip=ip+1;redraw()end)
 local details=U:Text(right,'',12,-315,575,'body');local lines={};for i=1,3 do lines[i]=U:Text(right,'',12,-339-(i-1)*18,575,'caption') end
 local dptext=U:Text(right,'',245,-407,180,'caption');U:Button(right,'< Owners',10,-398,110,function()dp=math.max(1,dp-1);redraw()end);U:Button(right,'Owners >',480,-398,110,function()dp=dp+1;redraw()end)
 local sync=U:Panel(parent,20,-535,905,140)
 U:Text(sync,'KS SYNC / PRIVATE OR BNET PAIRING (BETA)',12,-9,870,'section')
 U:Text(sync,'Appear Offline? Use Private sync. Game IDs require Battle.net presence.',12,-27,695,'caption')
 local peer=edit(sync,16,-52,143,tostring(V:DB().prefs.pendingGamePeer or V:DB().prefs.gamePeer or V:DB().prefs.peer or ''))
 U:Button(sync,'Pair game ID',166,-51,108,function()local _,msg=V:PairGameID(peer:GetText());if msg then V.status=msg end;redraw()end,'primary')
 U:Button(sync,'Pair name / ID',280,-51,106,function()local _,msg=V:Pair('whisper',peer:GetText());if msg then V.status=msg end;redraw()end)
 U:Button(sync,'Private sync',392,-51,117,function()showPrivate=not showPrivate;showGuide=false;redraw()end,'primary')
 U:Button(sync,'Sync now',515,-51,105,function()V:Request();redraw()end,'primary')
 U:Button(sync,'Unlink',626,-51,90,function()V:Unlink();redraw()end,'danger')
 local tt=U:Button(sync,'Tooltips',723,-51,169,function()local p=V:DB().prefs;p.tooltips=p.tooltips==false;redraw()end)
 local auto=U:Button(sync,'Auto sync',723,-84,169,function()local p=V:DB().prefs;p.autoSync=not p.autoSync;V.nextAuto=V.now()+5;redraw()end,nil,23)
 local guide=U:Button(sync,'Guide: show',723,-111,169,function()showGuide=not showGuide;showPrivate=false;redraw()end,nil,23)
 local idtext=U:Text(sync,'',12,-86,700,'caption')
 local status=U:Text(sync,'',12,-106,700,'caption')
 local note=U:Text(sync,'',12,-119,695,'caption')
 local guidePanel=U:Panel(parent,20,-85,905,438,'soft');guidePanel:SetFrameLevel(math.max(left:GetFrameLevel(),right:GetFrameLevel())+3);guidePanel:EnableMouse(true)
 local guideText=U:Text(guidePanel,'',16,-18,870,'body')
 local privatePanel=U:Panel(parent,20,-85,905,438,'soft');privatePanel:SetFrameLevel(math.max(left:GetFrameLevel(),right:GetFrameLevel())+4);privatePanel:EnableMouse(true)
 U:Text(privatePanel,'PRIVATE LICENSE SYNC',18,-18,700,'page')
 U:Button(privatePanel,'Close',776,-15,110,function()showPrivate=false;redraw()end)
 U:Text(privatePanel,'No Battle.net presence required. Set this up once on each WoW license. Both clients should use rc.19.',18,-55,865,'body')
 U:Text(privatePanel,'1. Use a password manager to generate a random 24-64 character pairing code (letters, numbers, hyphen or underscore). Enter exactly the same code on both clients. Do not reuse a password.',18,-88,865,'body')
 U:Text(privatePanel,'Pairing code (masked; never printed in chat)',18,-148,865,'section')
 local code=edit(privatePanel,22,-177,510,'');code:SetMaxLetters(64);if code.SetPassword then code:SetPassword(true) end
 U:Text(privatePanel,'2. On the main license, click Set as main. On the secondary license, enter your main character\'s exact working whisper name below and click Set as secondary.',18,-220,865,'body')
 local p=V:DB().prefs;local anchor=edit(privatePanel,22,-270,510,(p.privateSync and p.privateSync.anchor) or p.peer or '')
 local privateFeedback=U:Text(privatePanel,'',18,-370,865,'body')
 local function configure(role)
  local ok,msg=V:ConfigurePrivate(role,anchor:GetText(),code:GetText());code:SetText('');code:ClearFocus();anchor:ClearFocus()
  privateFeedback:SetText(ok and V.status or (msg or 'Setup failed.'));redraw()
 end
 U:Button(privatePanel,'Set as main',22,-310,245,function()configure('main')end,'primary')
 U:Button(privatePanel,'Set as secondary',283,-310,249,function()configure('alt')end,'primary')
 U:Text(privatePanel,'Keep main online; switch secondary alts freely. Same-faction whisper delivery is required. Code is stored locally; addon messages are authenticated at pairing, not encrypted.',18,-400,865,'caption')
 local function highlight(b,active) if b.SetBackdropColor then local p=U.palette[active and 'accent' or 'soft'];b:SetBackdropColor(p[1],p[2],p[3],p[4]) end end
 local guideCopy=table.concat({
  'SYNC GUIDE — SAME LICENSE OR TWO LICENSES',
  '1) Same WoW license: no pairing. Log into each alt with Vault enabled. Visit banks and mailboxes and open professions to cache them.',
  '2) Two licenses while appearing offline: click Private sync. Use the same random pairing code on both clients. Set your always-online character\'s license as main; on the other license enter the main\'s working full whisper name and set as secondary.',
  '3) Keep the main online. Switch secondary characters freely; a new alt automatically introduces itself and sends update hints. Allow scans to sync. Main waits for alt activity; offline retries slow to 10 minutes. Secondary refreshes every 5 minutes.',
  '4) Check Linked characters and Last received. No need to pair each alt. If the main character changes, configure the secondary with its new name. Whisper delivery must be permitted between characters.',
  '5) Battle.net game ID pairing remains optional; it requires visible, verified presence. Character-only pairing is also available, but does not follow new alts.',
  '6) Unscanned storage is unknown. Open the bank, mailbox or crafting window on that character. Recovery: /ksvault cancel, then /ksvault full. Both clients should use rc.19.'
 },'\n')
 redraw=function()
  local chars=V:Characters();local copper,free,linked,bank=0,0,0,0;local found=false
  for _,r in ipairs(chars) do local c=r.data;if r.id==owner then found=true end;if r.source=='Linked' then linked=linked+1 end;copper=copper+(c.gold or 0);if c.stores.bags then free=free+c.stores.bags.free end;if c.stores.bank then bank=bank+1 end end
  if owner and not found then owner=nil end
  summary:SetText(#chars..' characters  |  '..linked..' linked  |  '..gold(copper)..' cached gold  |  '..free..' free bag slots  |  '..bank..' banks scanned')
  local pages=math.max(1,math.ceil(#chars/7));cp=math.min(cp,pages);cptext:SetText(cp..' / '..pages);highlight(all,owner==nil)
  for i,b in ipairs(rows) do local r=chars[(cp-1)*7+i];b.cid=r and r.id;if r then local c=r.data;b:SetText(c.name..' ['..r.source..']\nB '..V:Age(c.stores.bags)..' / Bank '..V:Age(c.stores.bank)..' / Mail '..V:Age(c.stores.mail));highlight(b,owner==r.id);b:Show()else b:Hide() end end
  local matches=V:Search(search:GetText(),owner);local pages=math.max(1,math.ceil(#matches/6));ip=math.min(ip,pages);iptext:SetText(ip..' / '..pages);results:SetText(#matches..' matching items  |  Cached owned counts + separate pending mail; click for owners')
  for i,b in ipairs(items) do local m=matches[(ip-1)*6+i];b.itemID=m and m.id;if m then b:SetText(m.name..'  (#'..m.id..')   x'..m.total..(m.mail>0 and (' + '..m.mail..' mail') or ''));highlight(b,selected==m.id);b:Show()else b:Hide()end end
  local owners,total,pending={},0,0
  if selected then for _,r in ipairs(chars) do local c,n=V:Counts(r.data,selected);if n>0 or (c.mail or 0)>0 then total=total+n;pending=pending+(c.mail or 0);owners[#owners+1]=r.data.name..' ['..r.source..']  |  Bags '..(c.bags or '?')..'  Bank '..(c.bank or '?')..'  Keys '..(c.keys or '?')..'  Gear '..(c.gear or '?')..'  Mail '..(c.mail or '?') end end end
  details:SetText(selected and (V:ItemName(selected)..'  /  '..total..' cached owned + '..pending..' cached mail') or 'Select an item to see its owners and storage locations.')
  local opages=math.max(1,math.ceil(#owners/3));dp=math.min(dp,opages);dptext:SetText('Owners '..dp..' / '..opages);for i,l in ipairs(lines) do l:SetText(owners[(dp-1)*3+i] or '') end
  tt:SetText(V:DB().prefs.tooltips==false and 'Tooltips: off' or 'Tooltips: on')
  auto:SetText(V:DB().prefs.autoSync and 'Auto sync: on' or 'Auto sync: off')
  guide:SetText(showGuide and 'Guide: hide' or 'Guide: show')
  local pc=V:DB().prefs.privateSync;local id=not pc and V:OwnID();idtext:SetText(pc and ('Private whisper mode  |  Peer: '..V:PeerLabel()) or ('Verified local game ID: '..tostring(id or 'Unavailable')..'  |  Peer: '..V:PeerLabel()))
  status:SetText((V.status or 'Not synced yet. Same-license alts appear automatically after login; second-client data requires pairing.')..(V.incoming and V.incoming.n and ('  '..V.incoming.got..'/'..V.incoming.n..' chunks') or '')..(V.outgoing and ('  Sending '..math.min(V.outgoing.i-1,V.outgoing.n)..'/'..V.outgoing.n..' chunks') or ''))
  local last=V:DB().prefs.lastSyncAt;note:SetText(V:DB().prefs.pendingGamePeer and ('Probe: '..(V.probeState or 'Waiting')..' | /ksvault status') or ('Last received: '..(last and V:Age({at=last}) or 'Never')..'  |  Recovery: /ksvault cancel then /ksvault full.'))
  guideText:SetText(guideCopy)
  if showGuide then guidePanel:Show() else guidePanel:Hide() end
  if showPrivate then privatePanel:Show() else code:SetText('');privatePanel:Hide() end
 end
 search:SetScript('OnEnterPressed',function(self)self:ClearFocus();ip=1;dp=1;redraw()end)
 local t,rev,lastStatus,lastCount,lastProbe=0,nil,nil,nil,nil
 parent:SetScript('OnShow',function()V:Scan(V.bankOpen);redraw()end)
 parent:SetScript('OnUpdate',function(_,dt)t=t+dt;if t<1 then return end;t=0;local count=V.incoming and V.incoming.got or (V.outgoing and -V.outgoing.i);if rev~=V.revision or lastStatus~=V.status or lastCount~=count or lastProbe~=V.probeState then rev=V.revision;lastStatus=V.status;lastCount=count;lastProbe=V.probeState;redraw()end end)
 redraw()
end
KS:RegisterModule({id='ks_vault',title='KS Vault',apiVersion=1,defaultEnabled=true,requires={},onEnable=function()V:Scan(V.bankOpen)end,onDisable=function()V:CloseBigBag();V.incoming=nil;V.outgoing=nil;V.ack=nil;V.completed=nil end})
KS:RegisterPage({id='vault',title='KS Vault',moduleId='ks_vault',build=function(p)V:Build(p)end})
SLASH_KSVAULT1='/ksvault';SlashCmdList.KSVAULT=function(raw)
 local verb,arg=(raw or ''):match('^%s*(%S+)%s*(.-)%s*$')
 if verb=='bigbag' then V:OpenBigBag()
 elseif verb=='sync' then V:Request();print('KS Vault: '..(V.status or 'Requested'))
 elseif verb=='full' then V:Request(true);print('KS Vault: '..(V.status or 'Requested full snapshot'))
 elseif verb=='who' then print('KS Vault: verified local game ID '..tostring(V:OwnID() or 'unavailable')..'; pair the other locally verified game ID.')
 elseif verb=='target' then local _,msg=V:PairTarget();print('KS Vault: '..(msg or V.status))
 elseif verb=='probe' then local p=V:DB().prefs;local id=p.pendingGamePeer or p.gamePeer;if id then V:Probe(id);local _,why=V:PairReason(id);print('KS Vault ID '..id..': '..why..' | Probe: '..(V.probeState or 'waiting')) else print('KS Vault: Pair game ID first.') end
 elseif verb=='cancel' then V:CancelSync();print('KS Vault: '..V.status)
 elseif verb=='game' then local _,msg=V:PairGameID(arg);print('KS Vault: '..(msg or V.status))
 elseif verb=='pair' or verb=='bnet' then local ok,msg=V:Pair(verb=='bnet' and 'bn' or 'whisper',arg);print('KS Vault: '..(msg or V.status))
 elseif verb=='status' then local mode,target=V:ResolvePeer();local p=V:DB().prefs;local id=p.pendingGamePeer or p.gamePeer;if id then local _,why=V:PairReason(id);print('KS Vault ID '..id..': '..why..' | Probe: '..(V.probeState or 'not sent')) end;print('KS Vault: '..V:PeerLabel()..' | '..(V.status or 'No recent sync'));print('KS Vault route: '..(mode or 'unavailable')..' | Last send: '..(V.lastTransport or 'none')..' | Last receive: '..(V.lastReceiveRoute or 'none'))
 elseif verb=='unlink' then V:Unlink();print('KS Vault: '..V.status)
 else KS:Open('vault') end
end
