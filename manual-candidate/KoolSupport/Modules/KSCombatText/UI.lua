-- KS Combat Text Studio settings: compact dark UI; all operations explicit.
local S=KSCombatText
local KS=KoolSupport
local KIT=KS.UIKit
local GOLD="|cffffd87a"
local DIM="|cff9fb4ad"
local FONT=STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local laneNames={incoming="Incoming damage",heal="Healing",notification="Notices",target="Target hits",periodic="DoTs / bleeds"}
local laneDescriptions={incoming="Damage taken by you",heal="Healing received by you",notification="Dodges, misses and combat notices",target="All observed target hits (opt-in); personal mode uses Blizzard damage",periodic="Observed periodic hits (opt-in); source not known"}
local orderPatterns={"float","rise","drop","fountain","arc","wave","pop","burst",
 "cascade","slide","pulse","static"}
local orderFonts={"blizzard","friz","arial","morpheus","skurri"}
local orderPalettes={"classic","muted","arcade","class"}
local orderPresets={"classic","minimal","arcade","fountain","cascade","zen"}
local selectedLane="incoming"
local function text(parent,str,x,y,w,size)
 local f=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
 f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
 f:SetWidth(w);f:SetJustifyH("LEFT");f:SetText(str)
 if type(f.SetFont)=="function" then
  pcall(f.SetFont,f,FONT,size or 14,"")
 end
 return f
end
local function box(parent,x,y,w,h)
 if KIT then return KIT:Panel(parent,x,y,w,h) end
 local f=CreateFrame("Frame",nil,parent)
 f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);f:SetSize(w,h)
 return f
end
local function button(parent,label,x,y,w,click,active)
 if KIT then return KIT:Button(parent,label,x,y,w,click,active and "primary" or "secondary",29) end
 local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
 b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);b:SetSize(w,29)
 b:SetText(label);b:SetScript("OnClick",click)
 return b
end
local function laneSelector(parent,page)
 text(parent,GOLD.."SELECT TEXT AREA TO EDIT|r  "..DIM.."Changes below apply only to the selected area.|r",13,-7,865,13)
 for i,key in ipairs(S.LANES) do
  local active=key==selectedLane
  button(parent,(active and "> " or "")..laneNames[key],12+(i-1)*175,-30,166,function()
   selectedLane=key
   KS:ShowPage(page)
  end,active)
 end
end
local function editingTitle(parent,subtitle)
 return text(parent,GOLD.."EDITING: "..laneNames[selectedLane]:upper().."|r  /  "..subtitle,14,-9,700,17)
end
local function selectedPreview(status)
 local ok,why=S:Preview(selectedLane)
 status:SetText(ok and GOLD.."Preview: "..laneNames[selectedLane].." only.|r" or (why or "Preview unavailable"))
end
local function labelNum(value)
 if type(value)=="number" then return string.format("%.2f",value):gsub("0+$",""):gsub("%.$","") end
 return tostring(value)
end
function S.BuildPage(parent)
 local state=S:Store()
 if not S.LANES[1] then return end
 local banner=text(parent,GOLD.."KS COMBAT TEXT  /  STUDIO|r",22,-17,900,22)
 text(parent,DIM.."STUDIO applies fonts, animations and colors. NATIVE keeps Blizzard's own appearance.|r",
  22,-49,900,13)
 local mode=box(parent,21,-79,895,82)
 text(mode,GOLD.."RENDER MODE|r",13,-12,335,16)
 text(mode,DIM.."Blizzard frame: "..((CombatText or CombatTextFrame) and "detected" or "unavailable").."|r",491,-11,380,12)
 local status=text(parent,"",22,-650,860,13)
 local lane=state.lanes[selectedLane]
 local laneHeader,details
 local fields={}
 local function refresh()
  state=S:Store()
  lane=state.lanes[selectedLane]
  if laneHeader then
   laneHeader:SetText(GOLD.."EDITING: "..laneNames[selectedLane]:upper().."|r  /  "..(lane.enabled and "ACTIVE" or "DISABLED"))
  end
  if details then details:SetText(
   "Size "..labelNum(lane.size).."   /   Life "..labelNum(lane.lifetime)..
   "s   /   Speed "..labelNum(lane.speed).."   /   Spread "..labelNum(lane.spread)..
   "   /   Crit "..labelNum(lane.critScale).."×   /   Max "..labelNum(lane.limit))
  end
  for key,entry in pairs(fields) do
   if entry and type(entry.SetText)=="function" then
    entry:SetText(key..": "..labelNum(lane[key]))
   end
  end
 end
 local function apply(fn,...)
  local ok,why=fn(S,...)
  status:SetText(ok and (GOLD.."Saved. Use PREVIEW to see the result.|r") or
    ("|cffffa58d"..(why or "Setting unavailable").."|r"))
  refresh()
 end
 local native=button(mode,state.mode=="native" and "[ SELECTED ] BLIZZARD" or "BLIZZARD ORIGINAL",13,-38,269,function()apply(S.SetMode,"native")end)
 local studio=button(mode,state.mode=="studio" and "[ SELECTED ] STUDIO" or "ANIMATED STUDIO",296,-38,269,function()apply(S.SetMode,"studio")end)
 button(mode,state.unlocked and "LOCK ZONES" or "UNLOCK & DRAG",582,-38,292,function()
  apply(S.SetUnlocked,not S:Store().unlocked)
  KS:ShowPage("combat_text")
 end)
 local left=box(parent,21,-172,895,88)
 text(left,GOLD.."PRESET LIBRARY|r",13,-12,400,16)
 for i,name in ipairs(orderPresets) do
  button(left,name:upper(),12+(i-1)*146,-45,137,function()
   apply(S.Preset,name)
   KS:ShowPage("combat_text")
  end)
 end
 local nav=box(parent,21,-270,895,72)
 laneSelector(nav,"combat_text")
 local panel=box(parent,21,-352,895,277)
 laneHeader=editingTitle(panel,"STYLE")
 button(panel,lane.enabled and "DISABLE LANE" or "ENABLE LANE",722,-8,161,function()
  apply(S.SetLaneOption,selectedLane,"enabled",not S:Store().lanes[selectedLane].enabled)
  KS:ShowPage("combat_text")
 end)
 -- A compact effect selector, not giant red option buttons.
 text(panel,DIM..laneDescriptions[selectedLane].."  /  ANIMATION|r",13,-42,850,12)
 for i,pattern in ipairs(orderPatterns) do
  local x=12+((i-1)%6)*145
  local y=-64-math.floor((i-1)/6)*35
  button(panel,pattern:upper(),x,y,137,function()
   apply(S.SetLaneOption,selectedLane,"pattern",pattern)
   KS:ShowPage("combat_text")
  end)
 end
 text(panel,DIM.."FONT|r",13,-149,200,12)
 for i,font in ipairs(orderFonts) do
  button(panel,font:upper(),12+(i-1)*174,-172,167,function()
   apply(S.SetLaneOption,selectedLane,"font",font)
   KS:ShowPage("combat_text")
  end)
 end
 text(panel,DIM.."PALETTE|r",13,-213,205,12)
 for i,palette in ipairs(orderPalettes) do
  button(panel,palette:upper(),12+(i-1)*218,-236,206,function()
   apply(S.SetLaneOption,selectedLane,"palette",palette)
   KS:ShowPage("combat_text")
  end
  )
 end
  -- Floating area constraints use the lower portion of the page.
 -- Keep the size controls inside a subpage accessible via a single button.
 button(parent,"TYPE, SPEED & EFFECTS",21,-650,267,function()KS:ShowPage("combat_text_tuning")end)
 button(parent,"PREVIEW AREA",305,-650,165,function()selectedPreview(status)end)
 button(parent,"BLIZZARD TEXT SETTINGS",486,-650,217,function()KS:ShowPage("combat_text_native")end)
 button(parent,"RESET ALL",717,-650,199,function()
  apply(S.Reset)
  KS:ShowPage("combat_text")
 end)
 -- Status footer is over buttons in this page; place at top of options card.
 status:ClearAllPoints()
 status:SetPoint("TOPLEFT",parent,"TOPLEFT",24,-338)
 refresh()
end
local adjustments={
 {"size","TEXT SIZE",2},
 {"lifetime","DURATION",.2},
 {"speed","SCROLL SPEED",10},
 {"spread","SPREAD",5},
 {"critScale","CRIT SCALE",.1},
 {"opacity","OPACITY",.1},
 {"limit","ACTIVE LINES",1},
}
function S.BuildTuningPage(parent)
 local status=text(parent,"",23,-154,865,13)
 text(parent,GOLD.."COMBAT TEXT  /  FINE TUNING|r",22,-17,882,22)
 text(parent,DIM.."Tune individual lanes, text density, crit intensity and Blizzard integration.|r",
 22,-55,875,13)
 local bar=box(parent,21,-87,895,67)
 laneSelector(bar,"combat_text_tuning")
 local lane=S:Store().lanes[selectedLane]
 local p=box(parent,21,-169,895,365)
 local title=editingTitle(p,"TYPOGRAPHY + MOTION")
 text(p,DIM..laneDescriptions[selectedLane].."|r",15,-33,850,12)
 local function save(key,value)
  local ok,why=S:SetLaneOption(selectedLane,key,value)
  status:SetText(ok and GOLD.."Updated "..key.."|r" or "|cffffa58d"..(why or "Unable to save").."|r")
  KS:ShowPage("combat_text_tuning")
 end
 for i,entry in ipairs(adjustments) do
  local col=(i-1)%2
  local row=math.floor((i-1)/2)
  local x=15+col*441
  local y=-56-row*64
  local key,name,step=entry[1],entry[2],entry[3]
  local value=S:Store().lanes[selectedLane][key]
  text(p,name..": "..labelNum(value),x,y,197,14)
  button(p,"−",x+212,y+4,67,function()save(key,value-step)end)
  button(p,"+",x+293,y+4,67,function()save(key,value+step)end)
 end
 text(p,GOLD.."FONT OUTLINES|r",15,-323,230,14)
 for i,entry in ipairs({{"","NONE"},{"OUTLINE","OUTLINE"},{"THICKOUTLINE","THICK"}}) do
  button(p,entry[2],249+(i-1)*207,-321,195,function()
   save("outline",entry[1])
  end)
 end
 local tools=box(parent,21,-541,895,82)
 local db=S:Store()
 text(tools,GOLD.."BLIZZARD & TARGET SETTINGS|r",13,-10,700,15)
 button(tools,db.mode=="native" and "NATIVE MODE" or "STUDIO MODE",13,-43,175,function()
  S:SetMode(db.mode=="native" and "studio" or "native")
  KS:ShowPage("combat_text_tuning")
 end)
 button(tools,"BLIZZARD TEXT OPTIONS",201,-43,195,function()
  KS:ShowPage("combat_text_native")
 end)
 button(tools,db.matchedDamage and "SOURCE: MATCHED (BETA)" or db.showTarget and "SOURCE: ALL TARGET HITS" or "SOURCE: MY DAMAGE",408,-43,213,function()
  if not db.showTarget then S:SetOption("matchedDamage",true) elseif db.matchedDamage then S:SetOption("showTarget",true) else S:SetOption("showTarget",false) end
  KS:ShowPage("combat_text_tuning")
 end)
 button(tools,db.unlocked and "LOCK ANCHORS" or "UNLOCK ANCHORS",635,-43,246,function()
  S:SetUnlocked(not S:Store().unlocked)
  KS:ShowPage("combat_text_tuning")
 end)
 button(parent,"BACK TO STUDIO",24,-650,241,function()KS:ShowPage("combat_text")end)
 button(parent,"POSITION & LAYOUT",480,-650,435,function()KS:ShowPage("combat_text_position")end)
 button(parent,"PREVIEW AREA",279,-650,186,function()selectedPreview(status)end)
 text(parent,DIM.."MY DAMAGE = exact Blizzard. MATCHED (BETA) = timing estimates. ALL = observed hits.|r",
  22,-626,888,12)
end


function S.BuildPositionPage(parent)
 text(parent,GOLD.."COMBAT TEXT / POSITION & LAYOUT|r",22,-17,880,22)
 text(parent,DIM.."Compact streams share an origin. Grid preserves the bounded layout. Coordinates are UI units.|r",22,-55,875,13)
 local bar=box(parent,21,-87,895,67)
 laneSelector(bar,"combat_text_position")
 local lane=S:Store().lanes[selectedLane]
 local p=box(parent,21,-169,895,390)
 local status=text(parent,"",23,-570,870,13)
 local function save(key,value)
  local ok,why=S:SetLaneOption(selectedLane,key,value)
  if ok then KS:ShowPage("combat_text_position") else status:SetText(why or "Unable to save") end
 end
 editingTitle(p,"LAYOUT")
 text(p,DIM..laneDescriptions[selectedLane].."|r",15,-29,850,12)
 for i,k in ipairs({"stream","grid"}) do
  button(p,(lane.layout==k and "[X] " or "")..k:upper(),15+(i-1)*220,-46,205,function()save("layout",k)end)
 end
 text(p,"Stream direction: "..lane.direction:upper(),15,-88,850,14)
 for i,k in ipairs({"up","down","left","right"}) do
  button(p,(lane.direction==k and "[X] " or "")..k:upper(),15+(i-1)*215,-115,200,function()save("direction",k)end)
 end
 text(p,"Minimum spacing: "..labelNum(lane.spacing).." (stream only)",15,-161,460,14)
 button(p,"- 2",490,-155,100,function()save("spacing",lane.spacing-2)end)
 button(p,"+ 2",605,-155,100,function()save("spacing",lane.spacing+2)end)
 text(p,"Horizontal position: "..labelNum(lane.x),15,-210,350,14)
 text(p,"Vertical position: "..labelNum(lane.y),15,-265,350,14)
 for row,key in ipairs({"x","y"}) do
  for i,step in ipairs({-25,-5,-1,1,5,25}) do
   button(p,(step>0 and "+" or "")..step,355+(i-1)*87,-203-(row-1)*55,79,function()save(key,lane[key]+step)end)
  end
 end
 text(p,DIM.."Positive X = right; positive Y = up. Stream spacing may extend beyond the editor during bursts.|r",15,-320,865,12)
 button(p,"CENTER ORIGIN",15,-349,260,function()
  local ok,why=S:MoveLane(selectedLane,0,0)
  if ok then KS:ShowPage("combat_text_position") else status:SetText(why) end
 end)
 button(p,S:Store().unlocked and "LOCK ANCHORS" or "UNLOCK & DRAG",290,-349,300,function()
  local ok,why=S:SetUnlocked(not S:Store().unlocked)
  if ok then KS:ShowPage("combat_text_position") else status:SetText(why) end
 end)
 button(parent,"BACK TO FINE TUNING",24,-650,290,function()KS:ShowPage("combat_text_tuning")end)
 button(parent,"PREVIEW AREA",330,-650,260,function()selectedPreview(status)end)
end

function S.BuildNativePage(parent)
 text(parent,GOLD.."KS COMBAT TEXT  /  BLIZZARD INTEGRATION|r",23,-20,900,21)
 text(parent,DIM.."Native settings affect Blizzard text only. Studio controls apply only to KoolSupport's custom text.|r",
  23,-56,890,13)
 local settings=box(parent,21,-99,895,194)
 text(settings,GOLD.."TARGET DAMAGE POSITION|r",17,-17,815,17)
 text(settings,"Blizzard draws outgoing damage separately from the self-combat-text frame.",17,-52,825,13)
 text(settings,"Native target text supports vertical movement only; no native font/animation override.",17,-77,825,13)
 local count=text(settings,"",17,-108,650,14)
 local status=text(parent,"",23,-607,860,13)
 local function update()
  count:SetText("Target height: "..S:Store().native.targetSteps.." steps  |  "..S:NativeTextStatus())
 end
 local function move(delta)
  local db=S:Store()
  local value=math.max(-40,math.min(40,(db.native.targetSteps or 0)+delta))
  local ok,why=S:SetNativeTargetHeight(value)
  status:SetText(ok and GOLD.."Blizzard target text height saved.|r" or
    "|cffffa88b"..(why or "Native target control unavailable").."|r")
  update()
 end
 button(settings,"LOWER −5",17,-145,191,function()move(-5)end)
 button(settings,"RAISE +5",223,-145,191,function()move(5)end)
 button(settings,"RESET HEIGHT",429,-145,191,function()
  local ok,why=S:SetNativeTargetHeight(0)
  status:SetText(ok and "Restored default target height." or (why or "Reset unavailable"))
  update()
 end)
 button(settings,"UNLOCK SELF FRAME",635,-145,244,function()
  local ok,why=S:SetMode("native")
  if ok then S:SetUnlocked(true) end
  status:SetText(ok and "Drag BLIZZARD TEXT DOCK; outgoing target text uses height above." or why)
  update()
 end)
 update()
 local output=box(parent,21,-310,895,166)
 text(output,GOLD.."DUPLICATE TEXT / OUTGOING NUMBERS|r",17,-15,815,17)
 text(output,"MY DAMAGE keeps Blizzard outgoing numbers enabled. In ALL TARGET HITS mode, choose whether to hide",17,-47,851,13)
 text(output,"Blizzard outgoing numbers to reduce duplication. Studio incoming and healing remain custom.",17,-72,851,13)
 local function reflect()
  local db=S:Store()
  return not db.showTarget and "MY DAMAGE: BLIZZARD REQUIRED" or (db.hideNativeOutgoing and "SHOW BLIZZARD OUTGOING" or "HIDE BLIZZARD OUTGOING")
 end
 local toggle=button(output,reflect(),17,-110,420,function()end)
 toggle:SetScript("OnClick",function()
  if not S:Store().showTarget then status:SetText("Personal damage requires Blizzard outgoing text.");return end
  local ok,why=S:SetOption("hideNativeOutgoing",not S:Store().hideNativeOutgoing)
  status:SetText(ok and "Blizzard outgoing setting updated." or
    (why or "This client does not support outgoing CVar changes."))
  toggle:SetText(reflect())
  update()
 end)
 button(output,"NATIVE SOURCE STATUS",457,-110,420,function()
  status:SetText(S:NativeTextStatus())
 end)
 local info=box(parent,21,-492,895,100)
 text(info,GOLD.."CLIENT LIMITATIONS|r",17,-14,700,16)
 text(info,"Forever does not expose attacker identity for target hits. Personal mode never uses that feed.",17,-44,855,13)
 text(info,"If /kct status reports zero incoming and target events after fighting, your client isn't delivering them.",17,-72,855,13)
 button(parent,"BACK TO STUDIO",24,-652,256,function()KS:ShowPage("combat_text")end)
 button(parent,"STUDIO PREVIEW",294,-652,215,function()
  local ok,why=S:Preview()
  status:SetText(ok and "Switched to Studio and displayed the test numbers." or why)
 end)
 button(parent,"RECHECK EVENTS",528,-652,387,function()status:SetText(S:SourceStats())end)
end

SLASH_KSCOMBAT1="/kct"
SlashCmdList=SlashCmdList or {}
SlashCmdList.KSCOMBAT=function(raw)
 local command=(raw or ""):match("^%s*(%S+)") or ""
 if command=="test" then S:Preview()
 elseif command=="status" then
  if type(print)=="function" then
   print("KoolSupport  "..S:SourceStats())
  end
 elseif command=="matched" then
  local ok,why=S:SetOption("matchedDamage",true)
  print(ok and "KoolSupport: experimental matched damage; may miss or misattribute hits" or why)
 elseif command=="mine" or command=="all" then
  local ok,why=S:SetOption("showTarget",command=="all")
  print(ok and (command=="all" and "KoolSupport: all observed target hits" or "KoolSupport: personal Blizzard damage") or why)
 elseif command=="unlock" then S:SetUnlocked(true)
 elseif command=="lock" then S:SetUnlocked(false)
 else KS:Open("combat_text") end
end
