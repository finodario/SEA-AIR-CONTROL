local dir,last,rotation,tick,ships,nextAIS,planes
local lat,lon=37.50,15.08
local radius=200
local scale=270/radius
local detail_size=540*30/radius  -- 60 km of the overview.
local strait_lat,strait_lon=38.22,15.62
local map_name,source_name='NONE',''
local zoom_left,zoom_top
local view_changed=false
local scan_label=''
local function set(m,k,v) SKIN:Bang('!SetOption',m,k,tostring(v)) end
local function overviewXY(la,lo)
 local delta=(lo-lon+180)%360-180
 return 320+delta*111.2*math.cos(math.rad(lat))*scale,345-(la-lat)*111.2*scale
end
local function xy(la,lo)
 local x,y=overviewXY(la,lo)
 if not zoom_left then return x,y end
 local factor=540/detail_size
 return 50+(x-50-zoom_left)*factor,75+(y-75-zoom_top)*factor
end
local function straitCrop()
 local x,y=overviewXY(strait_lat,strait_lon)
 local left=math.floor(x-50-detail_size/2+0.5)
 local top=math.floor(y-75-detail_size/2+0.5)
 -- The overview is circular. Require all four crop corners inside it.
 local far_x=math.max(math.abs(left-270),math.abs(left+detail_size-270))
 local far_y=math.max(math.abs(top-270),math.abs(top+detail_size-270))
 if map_name=='NONE' or far_x^2+far_y^2>269^2 then return end
 return left,top,x,y
end
local function applyMapView()
 local left,top,x,y=straitCrop()
 if zoom_left and left then
  zoom_left,zoom_top=left,top
  set('DetailSatellite','ImageName',dir..map_name)
  set('DetailSatellite','ImageCrop',string.format('%d,%d,%d,%d,1',left,top,detail_size,detail_size))
  set('Subtitle','Text','STRETTO DI MESSINA / 30 KM')
  SKIN:Bang('!HideMeter','Satellite')
  SKIN:Bang('!HideMeter','StraitZoom')
  SKIN:Bang('!ShowMeter','DetailSatellite')
  SKIN:Bang('!ShowMeter','ZoomBack')
 else
  zoom_left,zoom_top=nil,nil
  set('Subtitle','Text',string.format('%.2f, %.2f / %d KM / %s',lat,lon,radius,source_name))
  SKIN:Bang('!HideMeter','DetailSatellite')
  SKIN:Bang('!HideMeter','ZoomBack')
  if map_name~='NONE' then
   set('Satellite','ImageName',dir..map_name)
   SKIN:Bang('!ShowMeter','Satellite')
  else SKIN:Bang('!HideMeter','Satellite') end
  if left then
   set('StraitZoom','X',math.floor(x-11))
   set('StraitZoom','Y',math.floor(y-11))
   SKIN:Bang('!ShowMeter','StraitZoom')
  else SKIN:Bang('!HideMeter','StraitZoom') end
 end
end
function ZoomStrait()
 local left,top=straitCrop()
 if not left then return end
 zoom_left,zoom_top=left,top
 view_changed=true
 applyMapView()
end
function ResetZoom()
 zoom_left,zoom_top=nil,nil
 view_changed=true
 applyMapView()
end

function ChangeZone(mode)
 local f=io.open(dir..'change-zone.request','w')
 if not f then return end
 f:write(mode or 'change'); f:close()
 SKIN:Bang('!CommandMeasure','InteractiveSettings','Run')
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
 local la,lo,source,map,rad=data:match('CENTER|([%d%.%-]+)|([%d%.%-]+)|([^|\r\n]+)|([^|\r\n]+)|(%d+)')
 if not la then return end
 last=data
 local newRadius=tonumber(rad)
 if newRadius~=50 and newRadius~=100 and newRadius~=200 and newRadius~=250 and newRadius~=400 then return end
 if lat~=tonumber(la) or lon~=tonumber(lo) or radius~=newRadius then
  zoom_left,zoom_top=nil,nil
  nextAIS=nil
 end
 lat,lon,radius=tonumber(la),tonumber(lo),newRadius
 scale=270/radius
 detail_size=math.floor(540*30/radius+0.5)
 map_name,source_name=map,source
 applyMapView()
end
local function readAircraft()
 local f=io.open(dir..'air.tsv','r')
 local data=''
 if f then data=f:read('*a'); f:close() end
 local la,lo,rad,checked,head=data:match('^AIR|([%d%.%-]+)|([%d%.%-]+)|(%d+)|(%d+)[\r\n]+([^\r\n]+)')
 local now=os.time()
 local current=la and tonumber(la)==lat and tonumber(lo)==lon and tonumber(rad)==radius
 local fresh=current and now-tonumber(checked)<=120
 planes={}
 if fresh then
  for id,a,b,tr,alt,seen in data:gmatch('([%w-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%w-]+)|(%d+)') do
   local x,y=xy(tonumber(a),tonumber(b))
   if now-tonumber(seen)<=120 and (x-320)^2+(y-345)^2<=270^2 and #planes<40 then
    local n=#planes+1
    local p='Plane'..n
    local l='Flight'..n
    planes[n]={p=p,l=l,tr=tr,x=x,y=y,label=id..' '..alt,scan='ADS-B '..id,a=math.atan2(x-320,345-y)/(2*math.pi)%1,level=-1}
    set(p,'X',math.floor(x-10));set(p,'Y',math.floor(y-10))
    set(p,'ToolTipText',id..' '..alt)
    SKIN:Bang('!ShowMeter',p)
   end
  end
 end
 for i=#planes+1,40 do SKIN:Bang('!HideMeter','Plane'..i);SKIN:Bang('!HideMeter','Flight'..i) end
 local status=fresh and head or (current and 'ADS-B STALE' or 'ADS-B WAITING')
 set('AirStatus','Text',status..' | '..#planes..' AIRCRAFT')
end
local function readShips()
 ships={}
 local f=io.open(dir..'ships.tsv','r')
 local count=0
 local now=os.time()
 local head='AIS WAITING'
 if f then
  local data=f:read('*a'); f:close()
  head=data:match('^[^\r\n]+') or head
  local a,b,r=data:match('[\r\n]ZONE|([%d%.%-]+)|([%d%.%-]+)|(%d+)')
  local same=a and tonumber(a)==lat and tonumber(b)==lon and tonumber(r)==radius
  if not same and head~='AIS KEY REQUIRED' then head='AIS WAITING / ZONE' end
  if same then
  for id,name,la,lo,h,seen in data:gmatch('(%d+)|([^|\r\n]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]*)|(%d+)') do
   local x,y=xy(tonumber(la),tonumber(lo))
   if (x-320)^2+(y-345)^2<=270^2 and count<80 and now-tonumber(seen)<120 then
    count=count+1
    local s='Ship'..count;local n='ShipName'..count
    ships[count]={s=s,n=n,h=h,seen=tonumber(seen),x=x,y=y,label=name,scan='AIS '..name..' / '..id,a=math.atan2(x-320,345-y)/(2*math.pi)%1,level=-1}
    set(s,'X',math.floor(x-7));set(s,'Y',math.floor(y-7))

    set(n,'FontColor','100,215,255')
    set(s,'ToolTipText',name..' / MMSI '..id)
    SKIN:Bang('!ShowMeter',s)
   end
  end
  end
 end
 for i=count+1,80 do SKIN:Bang('!HideMeter','Ship'..i);SKIN:Bang('!HideMeter','ShipName'..i) end
 set('ShipStatus','Text',head..' | '..count..' SHIPS')
end

local label_height, label_gap, marker_radius = 17, 3, 13
local label_offsets = {0, -20, 20, -40, 40}
local ship_label_offsets = {0, -20, 20}

local function labelFits(x,y,width,occupied)
 if x<22 or y<75 or x+width>618 or y+label_height>616 then return false end
 for _,box in ipairs(occupied) do
  if x<box.right+label_gap and x+width+label_gap>box.left
   and y<box.bottom+label_gap and y+label_height+label_gap>box.top then
   return false
  end
 end
 return true
end

local function layoutLabels()
 local occupied,targets={},{}
 -- Both traffic sources share one set of occupied rectangles.
 for _,group in ipairs({planes,ships}) do
  for _,target in ipairs(group) do
   targets[#targets+1]=target
   occupied[#occupied+1]={left=target.x-marker_radius,right=target.x+marker_radius,
    top=target.y-marker_radius,bottom=target.y+marker_radius}
  end
 end
 table.sort(targets,function(a,b)
  if (a.l~=nil)~=(b.l~=nil) then return a.l~=nil end
  if a.seen and b.seen and a.seen~=b.seen then return a.seen>b.seen end
  if a.y~=b.y then return a.y<b.y end
  if a.x~=b.x then return a.x<b.x end
  return (a.l or a.n)<(b.l or b.n)
 end)
 for _,target in ipairs(targets) do
  local meter=target.l or target.n
  local width=math.min(180,#target.label*8+4)
  local left=math.floor(target.x-marker_radius-label_gap-width)
  local right=math.ceil(target.x+marker_radius+label_gap)
  local center=math.floor(target.y-label_height/2)
  local found_x,found_y
  for _,offset in ipairs(target.n and ship_label_offsets or label_offsets) do
   local y=center+offset
   if labelFits(right,y,width,occupied) then
    found_x,found_y=right,y
    break
   elseif labelFits(left,y,width,occupied) then
    found_x,found_y=left,y
    break
   end
  end
  if found_x then
   set(meter,'Text',target.label);set(meter,'W',width)
   if target.n then set(meter,'H',label_height);set(meter,'ClipString',1) end
   set(meter,'X',found_x);set(meter,'Y',found_y)
   SKIN:Bang('!ShowMeter',meter)
   occupied[#occupied+1]={left=found_x,right=found_x+width,
    top=found_y,bottom=found_y+label_height}
  else
   SKIN:Bang('!HideMeter',meter)
  end
 end
end

function Update()
 tick=tick+1
 if view_changed or tick==1 or tick%10==0 then
  view_changed=false
  readCenter()
  if last~='' and (not nextAIS or tick>=nextAIS) then
   SKIN:Bang('!CommandMeasure','AISFetch','Run')
   nextAIS=tick+600
  end
  readAircraft()
  readShips()
  layoutLabels()
 end
 local phase=rotation:GetValue()
 local selected, nearest
 for _,group in ipairs({planes,ships}) do
  for _,target in ipairs(group) do
   local age=(phase-target.a)%1*8
   if age<1.5 and (not nearest or age<nearest) then
    selected,nearest=target.scan,age
   end
  end
 end
 local label=selected or ''
 if label~=scan_label then
  scan_label=label
  set('ScanTarget','Text',label)
 end
 for _,v in ipairs(planes) do
  local age=(phase-v.a)%1*8
  local q=math.max(0,1-age/1.5)
  local level=math.floor(q*8+0.5)
  if level~=v.level then
   v.level=level
   q=level/8
   local r=math.floor(132+123*q)
   local b=math.floor(180+75*q)
   set(v.p,'Shape','Path PlanePath | Fill Color '..r..',255,'..b..' | StrokeWidth 0 | Rotate '..v.tr..',10,10')
   set(v.p,'Shape2','Ellipse 10,10,12 | Fill Color 120,255,160,'..math.floor(40*q)..' | Stroke Color 185,255,205,'..math.floor(200*q)..' | StrokeWidth 1.5')
   set(v.l,'FontColor',math.floor(180+75*q)..',255,'..math.floor(211+44*q))
   set(v.l,'SolidColor','3,'..math.floor(15+70*q)..','..math.floor(11+25*q)..',190')
  end
 end
 for _,v in ipairs(ships) do
  local age=(phase-v.a)%1*8
  local level=math.floor(math.max(0,1-age/1.5)*8+0.5)
  if level~=v.level then
   v.level=level
   local q=level/8
   local baseR,baseG,baseB=80,200,255
   local peakR,peakG,peakB=235,255,255
   local r=math.floor(baseR+(peakR-baseR)*q)
   local g=math.floor(baseG+(peakG-baseG)*q)
   local b=math.floor(baseB+(peakB-baseB)*q)
   local alpha=math.floor(235*q)
   local fill=' | Fill Color '..r..','..g..','..b..' | Stroke Color 15,70,100 | StrokeWidth 1'
   local shape=v.h=='' and ('Ellipse 7,7,5'..fill) or ('Path Hull'..fill..' | Rotate '..v.h..',7,7')
   set(v.s,'Shape',shape)
   set(v.s,'Shape2','Ellipse 7,7,11 | Fill Color 80,200,255,'..math.floor(alpha/5)..' | Stroke Color 120,225,255,'..alpha..' | StrokeWidth 1.5')
   set(v.n,'FontColor',r..','..g..','..b)
   set(v.n,'SolidColor','3,'..math.floor(15+35*q)..','..math.floor(11+60*q)..',190')
  end
 end

 return #ships+#planes
end
