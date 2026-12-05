-- Uses only the public client CVar. No hooks or camera automation.
local KS=KoolSupport
local C={}; KS.Camera=C
local key='cameraDistanceMaxZoomFactor'
function C:Store()
 local db=KS:GetDatabase(); db.camera=db.camera or {}; return db.camera
end
local function read()
 local fn=GetCVar or (C_CVar and C_CVar.GetCVar)
 if type(fn)~='function' then return nil end
 local ok,v=pcall(fn,key); if ok then return tonumber(v) end
end
local function write(value)
 local fn=SetCVar or (C_CVar and C_CVar.SetCVar)
 if type(fn)~='function' or KS:IsInCombat() then return false,'Camera setting unavailable or in combat.' end
 local ok=pcall(fn,key,tostring(value)); local actual=read()
 if not ok or not actual then return false,'Client did not expose a readable camera setting.' end
 return true,actual
end
function C:Current() return read() end
function C:Requested() return tonumber(self:Store().factor) or 4 end
function C:Apply(value)
 if not KS:IsModuleEnabled('ks_camera') then return false,'Enable KS Camera first.' end
 value=tonumber(value) or self:Requested()
 if value<1 or value>4 then return false,'Choose a factor between 1 and 4.' end
 local d=self:Store(); local before=read()
 if not before then return false,'Camera CVar is unavailable.' end
 local ok,actual=write(value)
 if ok then
  if d.original==nil or (d.applied~=nil and math.abs(before-d.applied)>.001) then d.original=before end
  d.factor=value; d.applied=actual; d.restored=nil
 end
 return ok,actual
end
function C:Restore()
 local d=self:Store(); local current=read()
 if d.original==nil then return false,'No previous setting saved.' end
 if not current then return false,'Camera CVar unavailable.' end
 if d.applied and math.abs(current-d.applied)>.001 then
  d.original=nil; d.applied=nil; d.restored=true
  return true,'External camera setting left unchanged.'
 end
 local ok,result=write(d.original)
 if ok then d.original=nil; d.applied=nil; d.restored=true end
 return ok,result
end
function C:Startup()
 if KS:IsModuleEnabled('ks_camera') and not self:Store().restored then self:Apply() end
end
local driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function() C:Startup() end)
