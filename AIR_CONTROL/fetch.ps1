param([string]$dir)
$ErrorActionPreference='Stop'
$c=[Globalization.CultureInfo]::InvariantCulture
$lat=37.50; $lon=15.08; $source='CATANIA FALLBACK'
try {
 Add-Type -AssemblyName System.Device
 $w=New-Object System.Device.Location.GeoCoordinateWatcher ([System.Device.Location.GeoPositionAccuracy]::Default)
 try {
  $null=$w.TryStart($false,[TimeSpan]::FromSeconds(4))
  $pos=$w.Position.Location
  if(!$pos.IsUnknown -and $pos.Latitude -ge 35 -and $pos.Latitude -le 40 -and $pos.Longitude -ge 10 -and $pos.Longitude -le 18){
   $lat=[math]::Round($pos.Latitude,2); $lon=[math]::Round($pos.Longitude,2); $source='WINDOWS LOCATION'
  }
 } finally {$w.Stop(); $w.Dispose()}
} catch {}
$latS=$lat.ToString('F2',$c); $lonS=$lon.ToString('F2',$c)
$map='satellite-200-'+$latS+'-'+$lonS+'.png'
$mapPath=Join-Path $dir $map
if(!(Test-Path -LiteralPath $mapPath)){
 try {
  $dx=200/(111.2*[math]::Cos($lat*[math]::PI/180)); $dy=200/111.2
  $bbox=(@(($lon-$dx),($lat-$dy),($lon+$dx),($lat+$dy)) | ForEach-Object {$_.ToString('F6',$c)}) -join ','
  $url='https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/export?bbox='+$bbox+'&bboxSR=4326&imageSR=4326&size=540,540&format=png32&f=image'
  $tmp=Join-Path $dir 'map-download.tmp'
  Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp -TimeoutSec 10
  Add-Type -AssemblyName System.Drawing
  $im=[Drawing.Image]::FromFile($tmp)
  $bmp=New-Object Drawing.Bitmap 540,540
  $g=[Drawing.Graphics]::FromImage($bmp)
  $clip=New-Object Drawing.Drawing2D.GraphicsPath
  try {
   $g.Clear([Drawing.Color]::Transparent)
   $clip.AddEllipse(0,0,540,540); $g.SetClip($clip)
   $g.DrawImage($im,0,0,540,540)
   $bmp.Save($mapPath,[Drawing.Imaging.ImageFormat]::Png)
  } finally {$g.Dispose();$clip.Dispose();$bmp.Dispose();$im.Dispose();Remove-Item $tmp -ErrorAction SilentlyContinue}
 } catch { $_.Exception.Message | Set-Content (Join-Path $dir 'map-error.txt'); $map='NONE' }
}
$meta='CENTER|'+$latS+'|'+$lonS+'|'+$source+'|'+$map
try {
 $r=Invoke-RestMethod ('https://opendata.adsb.fi/api/v3/lat/'+$latS+'/lon/'+$lonS+'/dist/109') -TimeoutSec 10
 $rows=@(('ADS-B '+(Get-Date -Format 'HH:mm:ss')),$meta)
 foreach($a in $r.ac){
  if($null -eq $a.lat -or $null -eq $a.lon -or $a.seen_pos -gt 90){continue}
  $id=([string]$a.flight).Trim()
  if(!$id){$id=[string]$a.hex}
  $id=$id -replace '[^A-Za-z0-9-]',''
  $t=if($null -ne $a.track){[double]$a.track}else{0}
  $alt=if($a.alt_baro -eq 'ground'){'GND'}elseif($null -ne $a.alt_baro){'FL'+[math]::Round([double]$a.alt_baro/100)}else{'---'}
  $rows+=($id+'|'+([double]$a.lat).ToString($c)+'|'+([double]$a.lon).ToString($c)+'|'+$t.ToString($c)+'|'+$alt)
 }
} catch { $rows=@(('ADS-B OFFLINE: '+(Get-Date -Format HH:mm:ss)),$meta); $_.Exception.Message | Set-Content (Join-Path $dir 'error.txt') }
$rows | Set-Content (Join-Path $dir 'traffic.tmp') -Encoding ASCII
Move-Item -Force (Join-Path $dir 'traffic.tmp') (Join-Path $dir 'traffic.tsv')
