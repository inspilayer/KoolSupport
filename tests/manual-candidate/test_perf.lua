-- Session profiler regression, with no live WoW API dependencies.
local root=assert(arg[1],"candidate directory required")
local t=0;function debugprofilestop() t=t+2;return t end
local combat=false;KoolSupport={VERSION='test',IsInCombat=function()return combat end}
local calls=0;local f=function(self,x) calls=calls+1;return nil,x,nil,42 end
KSVault={Scan=f};local tick=function()return 'tick' end
local frame={script=tick,GetScript=function(s)return s.script end,SetScript=function(s,_,fn)s.script=fn end}
KoolSupport.PerfFrames={['CombatText.OnUpdate']=frame}
dofile(root..'/Perf.lua');local p=KoolSupport.Perf
assert(not p.active and KSVault.Scan==f and frame.script==tick)
combat=true;assert(not p:Start());combat=false;assert(p:Start());assert(not p:Start())
local a,b,c,d=KSVault:Scan('payload');assert(a==nil and b=='payload' and c==nil and d==42 and calls==1)
assert(p.stats['Vault.Scan'].calls==1 and p.stats['Vault.Scan'].total==2)
assert(frame.script()=='tick' and p.stats['CombatText.OnUpdate'].calls==1)
p:Count('a',5);assert(p.counters.a==5);combat=true;assert(not p:Stop());combat=false;assert(p:Stop());assert(KSVault.Scan==f and frame.script==tick)
p:Count('a');assert(p.counters.a==5);KSVault:Scan('b');assert(p.stats['Vault.Scan'].calls==1)
assert(p:Start());assert(not next(p.stats));assert(p:Stop());p:Native();print('Profiler regression PASS')
