param([string]$dir)
$ErrorActionPreference='Stop'
$c=[Globalization.CultureInfo]::InvariantCulture
$lat=37.50; $lon=15.08; $source='CATANIA FALLBACK'
$choicePath=Join-Path $env:LOCALAPPDATA 'SEA-AIR-CONTROL\location-choice.txt'
$choice='deny'
try {
 if(Test-Path -LiteralPath $choicePath){
  $choice=[IO.File]::ReadAllText($choicePath).Trim()
 } else {
  Add-Type -AssemblyName PresentationFramework
  $message='Vuoi usare la posizione di Windows per centrare la mappa del radar?' + [Environment]::NewLine + [Environment]::NewLine +
   'Con Si, le coordinate arrotondate saranno usate per richiedere la mappa e i dati di traffico locali. Con No, vedrai la mappa di Catania.'
  $answer=[System.Windows.MessageBox]::Show($message,'SEA & AIR CONTROL','YesNo','Question','No')
  $choice=if($answer -eq 'Yes'){'allow'}else{'deny'}
  [IO.Directory]::CreateDirectory((Split-Path -Parent $choicePath)) | Out-Null
  [IO.File]::WriteAllText($choicePath,$choice)
 }
} catch { $choice='deny' }

if($choice -eq 'allow'){
 try {
  Add-Type -AssemblyName System.Device
  $w=New-Object System.Device.Location.GeoCoordinateWatcher ([System.Device.Location.GeoPositionAccuracy]::Default)
  try {
   $null=$w.TryStart($true,[TimeSpan]::FromSeconds(4))
   $pos=$w.Position.Location
   if(!$pos.IsUnknown -and [math]::Abs($pos.Latitude) -le 85 -and [math]::Abs($pos.Longitude) -le 180){
    $lat=[math]::Round($pos.Latitude,2); $lon=[math]::Round($pos.Longitude,2); $source='WINDOWS LOCATION'
   }
  } finally {$w.Stop(); $w.Dispose()}
 } catch {}
}
$latS=$lat.ToString('F2',$c); $lonS=$lon.ToString('F2',$c)
$map='satellite-v2-200-'+$latS+'-'+$lonS+'.png'
$mapPath=Join-Path $dir $map
if(!(Test-Path -LiteralPath $mapPath)){
 try {
  $dx=200/(111.2*[math]::Cos($lat*[math]::PI/180)); $dy=200/111.2
  $west=$lon-$dx; $east=$lon+$dx
  $edges=if($west -lt -180){ @($west,-180,$east) }
         elseif($east -gt 180){ @($west,180,$east) }
         else { @($west,$east) }
  Add-Type -AssemblyName System.Drawing
  $bmp=New-Object Drawing.Bitmap 540,540
  $g=[Drawing.Graphics]::FromImage($bmp)
  $clip=New-Object Drawing.Drawing2D.GraphicsPath
  $tmp=Join-Path $dir 'map-download.tmp'
  $pending=Join-Path $dir 'map-render.tmp'
  try {
   $g.Clear([Drawing.Color]::Transparent)
   $clip.AddEllipse(0,0,540,540); $g.SetClip($clip)
   for($i=0; $i -lt $edges.Count-1; $i++){
    $left=$edges[$i]; $right=$edges[$i+1]
    $x1=[int][math]::Round(540*($left-$west)/($east-$west))
    $x2=[int][math]::Round(540*($right-$west)/($east-$west))
    if($x2 -eq $x1){continue}
    $shift=if($left -lt -180){360}elseif($right -gt 180){-360}else{0}
    $bbox=(@(($left+$shift),($lat-$dy),($right+$shift),($lat+$dy)) | ForEach-Object {$_.ToString('F6',$c)}) -join ','
    # Match the geographic extent before scaling it to the radar canvas.
    $width=[math]::Max(1,[int][math]::Round(540*($right-$left)/(2*$dy)))
    $url='https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/export?bbox='+$bbox+'&bboxSR=4326&imageSR=4326&size='+$width+',540&format=png32&f=image'
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp -TimeoutSec 10
    $im=[Drawing.Image]::FromFile($tmp)
    try { $g.DrawImage($im,$x1,0,($x2-$x1),540) } finally { $im.Dispose() }
   }
   $bmp.Save($pending,[Drawing.Imaging.ImageFormat]::Png)
   Move-Item -LiteralPath $pending -Destination $mapPath -Force
  } finally {
   $g.Dispose();$clip.Dispose();$bmp.Dispose()
   Remove-Item -LiteralPath $tmp,$pending -ErrorAction SilentlyContinue
  }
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
