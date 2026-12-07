-- KS Stealth: visual-only combo pips for visible nameplate units.
-- Forever combo points can be secret values: never branch, compare, format, log,
-- or calculate with the returned value. Only pass it into supported StatusBars.
KSStealth=KSStealth or {}
local S=KSStealth
S.plates=S.plates or {}
S.comboHealth={ticks=0,events=0,autoUpdates=0,failures=0,lastEvent='none',lastAuto='none'}
local CAP=5
local TEX="Interface\\TARGETINGFRAME\\UI-StatusBar"

function S:Store()
  local d=KoolSupport:GetDatabase()
  d.modules=d.modules or {}
  d.modules.ks_stealth=d.modules.ks_stealth or {}
  local s=d.modules.ks_stealth
  if s.nameplates==nil then s.nameplates=true end
  if s.hudEnabled==nil then s.hudEnabled=true end
  if s.energyEnabled==nil then s.energyEnabled=true end
  if type(s.energyHeight)~="number" then s.energyHeight=8 end
  if s.energyColor~="lime" and s.energyColor~="amber" and s.energyColor~="cyan" then s.energyColor="gold" end
  if s.hudPlacement~="above" then s.hudPlacement="below" end
  if s.talentImpactOverlay==nil then s.talentImpactOverlay=false end
  if s.talentAnnotate==nil then s.talentAnnotate=false end
  if s.talentCritEstimate==nil then s.talentCritEstimate=false end
  if type(s.scale)~="number" then s.scale=1 end
  if type(s.offsetY)~="number" then s.offsetY=12 end
  return s
end
function S:IsSupportedClass()
  if type(UnitClass)~="function" then return false end
  local _,class=UnitClass("player")
  return class=="ROGUE" or class=="DRUID"
end
-- Forever combo points are target-bound. We only display the selected
-- target on its actual overhead nameplate health bar, never on a floating HUD.
function S:CanDisplay()
  return KoolSupport:IsModuleEnabled("ks_stealth") and self:IsSupportedClass()
   and self:Store().hudEnabled~=false
end

local function readable(value)
 if type(issecretvalue)=="function" then
  local ok,secret=pcall(issecretvalue,value)
  if not ok or secret then return false end
 end
 return true
end
local function targetPlate()
 if not C_NamePlate then return nil,"Nameplate API unavailable" end
 local plate
 if type(C_NamePlate.GetNamePlateForUnit)=="function" then
  local ok,result=pcall(C_NamePlate.GetNamePlateForUnit,"target")
  if ok and readable(result) then plate=result end
 end
 if plate then return plate,"target lookup" end
 -- Some Forever layouts only expose a nameplate1..N unit token.
 if type(C_NamePlate.GetNamePlates)~="function" or type(UnitIsUnit)~="function" then
  return nil,"Target lookup returned nil; fallback unavailable"
 end
 local ok,plates=pcall(C_NamePlate.GetNamePlates)
 if not ok or type(plates)~="table" then return nil,"Cannot enumerate visible nameplates" end
 for _,candidate in ipairs(plates) do
  local unit=candidate.namePlateUnitToken or candidate.unitToken
  if type(unit)=="string" then
   local works,same=pcall(UnitIsUnit,unit,"target")
   if works and readable(same) and same==true then return candidate,"nameplate unit match" end
  end
 end
 return nil,"No visible nameplate matched target"
end
local function healthBar(plate)
 local unit=plate and (plate.UnitFrame or plate.unitFrame)
 if not unit then return plate end
 local bars=unit.healthBar or unit.HealthBar or
  (unit.HealthBarsContainer and (unit.HealthBarsContainer.healthBar or unit.HealthBarsContainer.HealthBar))
 return bars or plate
end

-- Nameplate frame pools can replace their UnitFrame/healthBar while keeping
-- the outer nameplate reference. Track the *actual* healthBar anchor, and
-- re-anchor only when it really changes. Repeated ClearAllPoints during
-- combat caused inconsistent offsets on some Forever nameplate layouts.
function S:Layout(record)
 local db=self:Store()
 local w,h,g,offset=self:PipDimensions()
 local appearance=self:PipStyle()
 local holder=record.holder
 local width=CAP*w+(CAP-1)*g
 holder:SetSize(width,h)
 local anchor=healthBar(record.plate)
 local placement=db.hudPlacement=="above" and "above" or "below"
 local anchorChanged=record.anchorFrame~=anchor or record.anchorPlacement~=placement
  or record.anchorOffset~=offset
 if anchorChanged then
  holder:ClearAllPoints()
  if placement=="above" then
   holder:SetPoint("BOTTOM",anchor,"TOP",0,offset)
  else
   holder:SetPoint("TOP",anchor,"BOTTOM",0,-offset)
  end
  record.anchorFrame=anchor
  record.anchorPlacement=placement
  record.anchorOffset=offset
 end
 for i,bar in ipairs(record.bars) do
  bar:ClearAllPoints()
  if appearance.growth=="left" then
   bar:SetPoint("RIGHT",holder,"RIGHT",-(i-1)*(w+g),0)
  else
   bar:SetPoint("LEFT",holder,"LEFT",(i-1)*(w+g),0)
  end
  bar:SetSize(w,h)
  if self.StyleComboBar then self:StyleComboBar(bar,i) end
  if bar.borderArt then
   bar.borderArt:ClearAllPoints()
   bar.borderArt:SetPoint("TOPLEFT",bar,"TOPLEFT",-1,1)
   bar.borderArt:SetPoint("BOTTOMRIGHT",bar,"BOTTOMRIGHT",1,-1)
  end
 end
 -- Separate, continuous player-energy progress bar below the five segments.
 -- It is part of the nameplate frame, never a detached draggable HUD.
 if record.energyBar then
  local energy=record.energyBar
  energy:ClearAllPoints()
  -- The Energy bar always sits on the outside of the stack, never
  -- between the combo points and the monster's health bar.
  if placement=="above" then
   energy:SetPoint("BOTTOM",holder,"TOP",0,3)
  else
   energy:SetPoint("TOP",holder,"BOTTOM",0,-3)
  end
  local height=db.energyHeight*self:HUDSettings().hudScale
  energy:SetSize(width,height)
  if self.StyleEnergyBar then self:StyleEnergyBar(energy) end
  if record.energySegmentFrame then
   local segmentFrame=record.energySegmentFrame
   segmentFrame:ClearAllPoints()
   -- Match the legacy Energy bar so both above/below placements align.
   segmentFrame:SetPoint("CENTER",energy,"CENTER",0,0)
   segmentFrame:SetSize(width,height)
   self:LayoutEnergySegments(record.energySegments,width,height)
  end
 end
end

function S:MakePlate(plate,unit)
 local old=self.plates[plate]
 if old then
  old.unit=unit
  -- Nameplate pools can swap UnitFrame.healthBar behind the same plate.
  if old.anchorFrame~=healthBar(plate) then self:Layout(old) end
  return old
 end
 local holder=CreateFrame("Frame",nil,plate)
 holder:SetFrameLevel((plate.GetFrameLevel and plate:GetFrameLevel() or 1)+20)
 local record={plate=plate,holder=holder,unit=unit,bars={}}
 for i=1,CAP do
  local bar=CreateFrame("StatusBar",nil,holder)
  bar:SetStatusBarTexture(TEX)
  bar:SetStatusBarColor(1,.72,.20,1)
  bar:SetMinMaxValues(i-1,i)
  bar:SetValue(0)
  if type(bar.CreateTexture)=="function" then
   local backing=bar:CreateTexture(nil,"BACKGROUND")
   backing:SetAllPoints(bar)
   bar.backing=backing
   if backing.SetColorTexture then backing:SetColorTexture(.10,.11,.13,.88)
   elseif backing.SetTexture and backing.SetVertexColor then
    backing:SetTexture("Interface\\Buttons\\WHITE8X8")
    backing:SetVertexColor(.10,.11,.13,.88)
   end
  end
  if type(bar.CreateTexture)=="function" then
   local border=bar:CreateTexture(nil,"BACKGROUND",nil,-1)
   bar.borderArt=border
   if border.SetColorTexture then border:SetColorTexture(1,.72,.20,.5) end
  end
  record.bars[i]=bar
 end
 -- The player-energy resource has its own native StatusBar. No secret
 -- value is read during creation, and it is styled independently of pips.
 record.energyBar=CreateFrame("StatusBar",nil,holder)
 record.energyBar:SetStatusBarTexture(TEX)
 record.energyBar:SetStatusBarColor(1,.79,.16,.98)
 record.energyBar:SetMinMaxValues(0,100)
 record.energyBar:SetValue(0)
 if type(record.energyBar.CreateTexture)=="function" then
  local backing=record.energyBar:CreateTexture(nil,"BACKGROUND")
  backing:SetAllPoints(record.energyBar)
  if backing.SetColorTexture then backing:SetColorTexture(.07,.09,.12,.85)
  elseif backing.SetTexture and backing.SetVertexColor then
   backing:SetTexture("Interface\\Buttons\\WHITE8X8")
   backing:SetVertexColor(.07,.09,.12,.85)
  end
 end
 if type(self.CreateEnergySegments)=="function" then
  record.energySegmentFrame,record.energySegments=self:CreateEnergySegments(holder)
 end
 self.plates[plate]=record
 self:Layout(record)
 return record
end

function S:HideAll()
 self.displayedPlate=nil
 for _,record in pairs(self.plates) do record.holder:Hide() end
end

-- Secret-safe player energy: resource value and max are passed unchanged
-- to native StatusBar APIs; never format, compare or divide either value.
function S:UpdateEnergy(record)
 local bar=record and record.energyBar
 if not bar then return end
 local segments=record.energySegments
 local group=record.energySegmentFrame
 local function hideResource()
  bar:Hide()
  if group then group:Hide() end
 end
 local db=self:Store()
 if not db.energyEnabled or type(UnitPower)~="function" or
   type(UnitPowerMax)~="function" or type(UnitPowerType)~="function" then
  hideResource()
  return
 end
 local okType,powerType=pcall(UnitPowerType,"player")
 if not okType or not readable(powerType) or powerType~=3 then
  hideResource()
  return
 end
 local okCurrent,current=pcall(UnitPower,"player",3)
 local okMax,maxPower=pcall(UnitPowerMax,"player",3)
 if not okCurrent or not okMax then hideResource();return end
 local segmented=group and segments and #self:EnergyBreakpoints()>0
 if segmented then
  -- Every segment consumes the SAME possibly secret current energy value.
  -- Each SetMinMaxValues range is fixed from user configuration, not power.
  local allOk=true
  for i=1,#self:EnergyBreakpoints()+1 do
   if not pcall(segments[i].SetValue,segments[i],current) then
    allOk=false
    break
   end
  end
  if allOk then
   bar:Hide()
   group:Show()
  else
   hideResource()
  end
 else
  if group then group:Hide() end
  -- Preserve the original native bar when no breakpoints are configured.
  local okRange=pcall(bar.SetMinMaxValues,bar,0,maxPower)
  local okValue=okRange and pcall(bar.SetValue,bar,current)
  if okValue then bar:Show() else bar:Hide() end
 end
end
function S:ComboDiagnosticText()
 local info=self.comboDiagnostic or {}
 return "Combo diagnostics: "..tostring(info.phase or "not initialized")..
  " | Source: "..tostring(info.source or "not read")
end
function S:UpdateTargetNameplate(origin)
 if not self:CanDisplay() then
  self:HideAll()
  self.comboDiagnostic={phase="Display disabled or unsupported class"}
  return
 end
 local plate,method=targetPlate()
 if not plate then
  self:HideAll()
  self.comboDiagnostic={phase=method or "Target nameplate not found"}
  return
 end
 local record=self:MakePlate(plate,"target")
 if self.displayedPlate~=plate then
  for other,entry in pairs(self.plates) do
   if other~=plate then entry.holder:Hide() end
  end
  self.displayedPlate=plate
 end
 self.comboDiagnostic={phase="Nameplate found ("..method..")"}
 -- No branching on or formatting of the secret combo count.
 local ok,points=false,nil
 if type(GetComboPoints)=="function" then
  ok,points=pcall(GetComboPoints,"player","target")
 end
 -- The alternative resource API is useful only when the native target-bound
 -- getter is not available. Never inspect its value to decide a fallback.
 if not ok and type(UnitPower)=="function" then
  ok,points=pcall(UnitPower,"player",4)
  if ok then self.comboDiagnostic.source="UnitPower fallback" end
 elseif ok then self.comboDiagnostic.source="GetComboPoints" end
 if not ok then
  self.comboDiagnostic.phase="Nameplate found; combo API calls failed"
  return
 end
 for _,bar in ipairs(record.bars) do
  if not pcall(bar.SetValue,bar,points) then
   self.comboDiagnostic.phase="Nameplate found; StatusBar:SetValue rejected"
   record.holder:Hide()
   return
  end
 end
 self:UpdateEnergy(record)
 self.comboDiagnostic.phase="Five StatusBars updated"
 if origin=="auto" then self.comboHealth.autoUpdates=self.comboHealth.autoUpdates+1 end
 record.holder:Show()
end

function S:UpdateAll()
 if self.UpdateDriver then self:UpdateDriver() end
 self:UpdateTargetNameplate()
end
function S:UpdatePlate(unit)
 -- Nameplate events can occur when the target walks into nameplate range.
 -- Always resolve the currently selected target, not arbitrary units.
 self:UpdateTargetNameplate()
end
function S:RemoveUnit(unit)
 self:UpdateTargetNameplate()
end
function S:Relayout()
 for _,record in pairs(self.plates) do
  -- Explicit settings changes rebuild bar geometry, but retain the exact
  -- current nameplate healthBar reference and saved placement.
  self:Layout(record)
 end
 self:UpdateAll()
end
function S:SetNameplates(enabled)
  if KoolSupport:IsInCombat() then return false,"Change display settings outside combat" end
  self:Store().nameplates=not not enabled
  self:UpdateAll()
  return true
end
function S:SetTalentImpactOverlay(enabled)
  if KoolSupport:IsInCombat() then return false,"Change talent preview settings outside combat" end
  self:Store().talentImpactOverlay=not not enabled
  return true
end
function S:SetTalentImpactSetting(key,enabled)
  if KoolSupport:IsInCombat() then return false,"Change talent settings outside combat" end
  if key~="talentAnnotate" and key~="talentCritEstimate" then
    return false,"Unknown talent setting"
  end
  if type(enabled)~="boolean" then return false,"Expected toggle" end
  self:Store()[key]=enabled
  return true
end
function S:SetScale(value)
  if KoolSupport:IsInCombat() then return false,"Change display settings outside combat" end
  if type(value)~="number" then return false,"Invalid scale" end
  self:Store().scale=math.max(.6,math.min(2,value))
  self:Relayout()
  return true
end
function S:SetOffset(value)
  if KoolSupport:IsInCombat() then return false,"Change display settings outside combat" end
  if type(value)~="number" then return false,"Invalid offset" end
  self:Store().offsetY=math.max(-25,math.min(70,value))
  self:Relayout()
  return true
end
function S:OnModuleEnabled()
  self.active=true
  if self:Store().talentImpactOverlay and self.RefreshTalentInsights and not KoolSupport:IsInCombat() then
    self:RefreshTalentInsights()
  end
  if self:Store().talentAnnotate and self.InstallTalentTooltipHook then
    self:InstallTalentTooltipHook()
  end
  self:UpdateAll()
end
function S:OnModuleDisabled()
  self.active=false
  if self.UpdateDriver then self:UpdateDriver() end
  self:HideAll()
  if type(self.HideHUD)=="function" then self:HideHUD() end
end

-- Event-driven updates; no secret-value comparisons and no polling for enemies.
function S:OnEvent(event,unit)
  self.comboHealth.events=self.comboHealth.events+1
  self.comboHealth.lastEvent=event
  if event=="PLAYER_LOGIN" then
    self.active=KoolSupport:IsModuleEnabled("ks_stealth")
    if self.active and self:Store().talentImpactOverlay and self.RefreshTalentInsights and not KoolSupport:IsInCombat() then
      self:RefreshTalentInsights()
    end
    if self.active and self:Store().talentAnnotate and self.InstallTalentTooltipHook then
      self:InstallTalentTooltipHook()
    end
    self:UpdateAll()
  elseif not KoolSupport:IsModuleEnabled("ks_stealth") then self:HideAll();return
  elseif event=="NAME_PLATE_UNIT_ADDED" or event=="NAME_PLATE_UNIT_REMOVED" then
    -- Resolve only once in the next batch; target changes themselves remain immediate.
    self.comboDirty=true
  elseif event=="UNIT_COMBO_POINTS" or event=="UNIT_POWER_UPDATE" or event=="UNIT_POWER_FREQUENT" then
    if not readable(unit) or (unit~="player" and unit~="target") then return end
    self.comboDirty=true
  elseif event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="UPDATE_SHAPESHIFT_FORM" or event=="PLAYER_REGEN_ENABLED" then self:UpdateAll()
  end
end
-- A single unsupported Forever event must not abort this file before OnUpdate.
local events=CreateFrame("Frame")
local eventNames={"PLAYER_ENTERING_WORLD","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UNIT_COMBO_POINTS","UNIT_POWER_UPDATE","UNIT_POWER_FREQUENT","PLAYER_TARGET_CHANGED","UPDATE_SHAPESHIFT_FORM","PLAYER_REGEN_ENABLED"}
S.comboRegistration={accepted={},rejected={}}
local elapsedSinceUpdate=0
local subscribed=false
function S:UpdateDriver()
 local want=self:CanDisplay()
 if want~=subscribed then
  subscribed=want
  if want then
   self.comboRegistration={accepted={},rejected={}}
   for _,event in ipairs(eventNames) do
    local ok=false
    if (event=="UNIT_POWER_UPDATE" or event=="UNIT_POWER_FREQUENT") and type(events.RegisterUnitEvent)=="function" then
      ok=pcall(events.RegisterUnitEvent,events,event,"player")
    end
    if not ok then ok=pcall(events.RegisterEvent,events,event) end
    local list=ok and self.comboRegistration.accepted or self.comboRegistration.rejected
    list[#list+1]=event
   end
   events:Show()
  else
   for _,event in ipairs(eventNames) do pcall(events.UnregisterEvent,events,event) end
   events:Hide();self.comboDirty=false;elapsedSinceUpdate=0
  end
 end
end
S.comboEventFrame=events
-- Login registration stays available even when this frame is hidden.
events:RegisterEvent("PLAYER_LOGIN")
events:Hide()
events:SetScript("OnEvent",function(_,event,unit) S:OnEvent(event,unit) end)
events:SetScript("OnUpdate",function(_,elapsed)
 if type(elapsed)~="number" or elapsed<=0 then return end
 elapsedSinceUpdate=elapsedSinceUpdate+elapsed
 if elapsedSinceUpdate<(S.comboDirty and .05 or .15) then return end
 elapsedSinceUpdate=0;S.comboDirty=false
 S.comboHealth.ticks=S.comboHealth.ticks+1
 if not S:CanDisplay() then S:UpdateDriver();S:HideAll();return end
 local ok=pcall(S.UpdateTargetNameplate,S,"auto")
 if not ok then
  S.comboHealth.failures=S.comboHealth.failures+1;S.comboHealth.lastAuto="callback error"
 elseif S.comboDiagnostic then S.comboHealth.lastAuto=S.comboDiagnostic.phase or "unknown" end
end)
function S:ComboHealthText()
 local h=self.comboHealth
 local frameState="unknown"
 if self.comboEventFrame and type(self.comboEventFrame.IsShown)=="function" then
  local ok,shown=pcall(self.comboEventFrame.IsShown,self.comboEventFrame)
  if ok then frameState=shown and "shown" or "hidden" end
 end
 return "Combo automation: frame="..frameState.." ticks="..h.ticks..
  " auto-updates="..h.autoUpdates.." failures="..h.failures..
  " events="..h.events.." last-event="..h.lastEvent..
  " last-auto="..h.lastAuto..
  " rejected-events="..(self.comboRegistration and
  (#self.comboRegistration.rejected>0 and table.concat(self.comboRegistration.rejected,",") or "none") or "unknown")
end
