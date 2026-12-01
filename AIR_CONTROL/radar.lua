local dir,last,rotation,tick,ships,nextAIS
local lat,lon=37.50,15.08
local scale=270/200
local function set(m,k,v) SKIN:Bang('!SetOption',m,k,tostring(v)) end
local function xy(la,lo)
 local delta=(lo-lon+180)%360-180
 return 320+delta*111.2*math.cos(math.rad(lat))*scale,345-(la-lat)*111.2*scale
end
function Initialize()
 dir=SKIN:GetVariable('CURRENTPATH')
 last=''
 rotation=SKIN:GetMeasure('Rotation')
 tick=0
end
local function readCenter()
 local f=io.open(dir..'center.tsv','r')
 if not f then return end
 local data=f:read('*a'); f:close()
 if data==last then return end
 last=data
 local la,lo,source,map=data:match('CENTER|([%d%.%-]+)|([%d%.%-]+)|([^|\r\n]+)|([^\r\n]+)')
 if not la then return end
 lat=tonumber(la);lon=tonumber(lo)
 set('Subtitle','Text',string.format('%.2f, %.2f / 200 KM / %s',lat,lon,source))
 if map~='NONE' then
  set('Satellite','ImageName',dir..map);SKIN:Bang('!ShowMeter','Satellite')
 else SKIN:Bang('!HideMeter','Satellite') end
end
local function readShips()
 ships={}
 local f=io.open(dir..'ships.tsv','r')
 local count=0; local stale=0
 local head='AIS WAITING'
 if f then
  local data=f:read('*a'); f:close()
  head=data:match('^[^\r\n]+') or head
  for id,name,la,lo,h,seen in data:gmatch('(%d+)|([^|\r\n]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|(%d+)') do
   local x,y=xy(tonumber(la),tonumber(lo))
   if (x-320)^2+(y-345)^2<=270^2 and count<80 and os.time()-tonumber(seen)<1800 then
    count=count+1
    local s='Ship'..count;local n='ShipName'..count
    local old=os.time()-tonumber(seen)>300
    if old then stale=stale+1 end
    ships[count]={s=s,n=n,h=h,old=old,a=math.atan2(x-320,345-y)/(2*math.pi)%1,level=-1}
    set(s,'X',math.floor(x-7));set(s,'Y',math.floor(y-7))
    set(s,'Shape','Path Hull | Fill Color '..(old and '90,125,145' or '80,200,255')..' | Stroke Color 15,70,100 | StrokeWidth 1 | Rotate '..h..',7,7')
    set(n,'X',math.min(530,math.floor(x+8)));set(n,'Y',math.floor(y+2))
    set(n,'Text',name..(old and ' [OLD]' or ''))
    set(n,'FontColor',old and '125,155,170' or '100,215,255')
    SKIN:Bang('!ShowMeter',s);SKIN:Bang('!ShowMeter',n)
   end
  end
 end
 for i=count+1,80 do SKIN:Bang('!HideMeter','Ship'..i);SKIN:Bang('!HideMeter','ShipName'..i) end
 set('ShipStatus','Text',head..' | '..count..' SHIPS ('..stale..' OLD)')
end

function Update()
 tick=tick+1
 if tick==1 or tick%10==0 then
  readCenter()
  if last~='' and (not nextAIS or tick>=nextAIS) then
   SKIN:Bang('!CommandMeasure','AISFetch','Run')
   nextAIS=tick+600
  end
  readShips()
 end
 local phase=rotation:GetValue()
 for _,v in ipairs(ships) do
  local age=(phase-v.a)%1*8
  local level=math.floor(math.max(0,1-age/1.5)*8+0.5)
  if level~=v.level then
   v.level=level
   local q=level/8
   local baseR,baseG,baseB=80,200,255
   local peakR,peakG,peakB=235,255,255
   if v.old then baseR,baseG,baseB=90,125,145;peakR,peakG,peakB=155,190,210 end
   local r=math.floor(baseR+(peakR-baseR)*q)
   local g=math.floor(baseG+(peakG-baseG)*q)
   local b=math.floor(baseB+(peakB-baseB)*q)
   local alpha=math.floor((v.old and 100 or 235)*q)
   set(v.s,'Shape','Path Hull | Fill Color '..r..','..g..','..b..' | Stroke Color 15,70,100 | StrokeWidth 1 | Rotate '..v.h..',7,7')
   set(v.s,'Shape2','Ellipse 7,7,11 | Fill Color 80,200,255,'..math.floor(alpha/5)..' | Stroke Color 120,225,255,'..alpha..' | StrokeWidth 1.5')
   set(v.n,'FontColor',r..','..g..','..b)
   set(v.n,'SolidColor','3,'..math.floor(15+35*q)..','..math.floor(11+60*q)..',190')
  end
 end

 return #ships
end
