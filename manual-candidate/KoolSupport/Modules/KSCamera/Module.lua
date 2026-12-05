local KS=KoolSupport
local C=KS.Camera
KS:RegisterModule({id='ks_camera',title='KS Camera',apiVersion=1,defaultEnabled=true,requires={},
 onEnable=function() C:Apply() end,
 onDisable=function() C:Restore() end})
KS:RegisterPage({id='camera',title='Camera Distance',moduleId='ks_camera',build=function(parent)
 local U=KS.UIKit
 U:Text(parent,'CAMERA / MAXIMUM DISTANCE',20,-20,880,'page')
 U:Text(parent,'Extend the mouse-wheel zoom range using the supported client camera setting.',20,-55,880,'body')
 local p=U:Panel(parent,20,-100,880,300)
 local current=U:Text(p,'',20,-20,830,'section')
 local status=U:Text(p,'',20,-210,830,'body')
 local function refresh() current:SetText('Requested: '..C:Requested()..'x   |   Client reports: '..tostring(C:Current() or 'unavailable')) end
 local function apply(v)
  local ok,result=C:Apply(v); refresh()
  if ok then status:SetText('Applied. Scroll out normally; the client may cap the actual distance.') else status:SetText(tostring(result)) end
 end
 U:Text(p,'MAXIMUM ZOOM FACTOR',20,-65,830,'caption')
 for i,v in ipairs({1,1.5,2,2.6,3,3.5,4}) do
  local factor=v
  U:Button(p,tostring(v)..'x',20+(i-1)*118,-90,110,function() apply(factor) end,v==4 and 'primary' or nil)
 end
 U:Button(p,'Restore previous setting',20,-150,250,function()
  local ok,result=C:Restore(); refresh(); status:SetText(ok and 'Restored or left external setting unchanged. Auto-apply paused until you select a factor.' or tostring(result))
 end)
 U:Button(p,'Apply maximum (4x)',285,-150,250,function() apply(4) end,'primary')
 U:Text(parent,'Applied once at login, not continuously. Disable KS Camera under Modules to restore the previous setting. Other camera addons can override this setting. The actual maximum is enforced by WoW.',20,-430,880,'body')
 refresh()
end})
