-- Private pairing authentication: HMAC-SHA256 over fresh challenges, not a wire password.
-- No external libraries, no game presence lookups. Shared code stays in SavedVariables.
local V=KSVault
local M=4294967296
local bits=bit or bit32
local band,bxor,bnot,rshift,lshift
if bits and bits.band and bits.bxor and bits.bnot and bits.rshift and bits.lshift then
 band,bxor,bnot,rshift,lshift=bits.band,bits.bxor,bits.bnot,bits.rshift,bits.lshift
else
 -- Portable unsigned fallback for clients without the usual WoW bit library.
 local function op(a,b,xor)
  a,b=a%M,b%M;local n,p=0,1
  for i=1,32 do local x,y=a%2,b%2;if (xor and x~=y) or (not xor and x==1 and y==1) then n=n+p end;a=math.floor(a/2);b=math.floor(b/2);p=p*2 end
  return n
 end
 band=function(a,b)return op(a,b,false)end
 bxor=function(a,b,c)local n=op(a,b,true);return c and op(n,c,true) or n end
 bnot=function(a)return M-1-a%M end
 rshift=function(a,n)return math.floor(a%M/2^n)end
 lshift=function(a,n)return (a%2^(32-n))*2^n end
end
local function rotr(a,n)return (rshift(a,n)+lshift(a,32-n))%M end
local function word(n)n=n%M;return string.char(math.floor(n/16777216)%256,math.floor(n/65536)%256,math.floor(n/256)%256,n%256)end
local K={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
local function sha(s)
 local len=#s;s=s..'\128'..string.rep('\0',(55-len)%64)..word(math.floor(len*8/M))..word(len*8)
 local h={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
 for start=1,#s,64 do
  local w={};for i=1,16 do local a,b,c,d=s:byte(start+(i-1)*4,start+(i-1)*4+3);w[i]=a*16777216+b*65536+c*256+d end
  for i=17,64 do local x,y=w[i-15],w[i-2];w[i]=(w[i-16]+bxor(rotr(x,7),rotr(x,18),rshift(x,3))+w[i-7]+bxor(rotr(y,17),rotr(y,19),rshift(y,10)))%M end
  local a,b,c,d,e,f,g,j=(unpack or table.unpack)(h)
  for i=1,64 do
   local t1=(j+bxor(rotr(e,6),rotr(e,11),rotr(e,25))+bxor(band(e,f),band(bnot(e),g))+K[i]+w[i])%M
   local t2=(bxor(rotr(a,2),rotr(a,13),rotr(a,22))+bxor(band(a,b),band(a,c),band(b,c)))%M
   j,g,f,e,d,c,b,a=g,f,e,(d+t1)%M,c,b,a,(t1+t2)%M
  end
  local v={a,b,c,d,e,f,g,j};for i=1,8 do h[i]=(h[i]+v[i])%M end
 end
 local out={};for i=1,8 do out[i]=word(h[i])end;return table.concat(out)
end
function V.PrivateMAC(key,msg)
 if #key>64 then key=sha(key) end;key=key..string.rep('\0',64-#key)
 local i,o={},{};for n=1,64 do local b=key:byte(n);i[n]=string.char(bxor(b,0x36));o[n]=string.char(bxor(b,0x5c))end
 return (sha(table.concat(o)..sha(table.concat(i)..msg)):gsub('.',function(c)return ('%02x'):format(c:byte())end))
end
