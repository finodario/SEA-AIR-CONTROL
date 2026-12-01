param([string]$dir)
$ErrorActionPreference='Stop'
$c=[Globalization.CultureInfo]::InvariantCulture
$lat=37.50; $lon=15.08; $source='CATANIA FALLBACK'
$locationPath=Join-Path $env:LOCALAPPDATA 'SEA-AIR-CONTROL\map-location.json'
if(!(Test-Path -LiteralPath $locationPath)){
 Add-Type -AssemblyName Microsoft.VisualBasic
 Add-Type -AssemblyName PresentationFramework
 $placePrompt='Scrivi una citta, eventualmente seguita da regione o Paese (es. Genova, Italia). Il nome verra cercato con Open-Meteo. Annulla per usare Catania.'
 $selection=@{latitude=$lat;longitude=$lon;label=$source}
 while($true){
  $query=[Microsoft.VisualBasic.Interaction]::InputBox($placePrompt,'SEA & AIR CONTROL').Trim()
  if(!$query){break}
  try {
   $url='https://geocoding-api.open-meteo.com/v1/search?count=1&language=it&format=json&name='+[uri]::EscapeDataString($query)
   $result=(Invoke-RestMethod -Uri $url -TimeoutSec 10).results | Select-Object -First 1
   if($null -eq $result.latitude -or $null -eq $result.longitude -or [math]::Abs($result.latitude) -gt 85 -or [math]::Abs($result.longitude) -gt 180){
    $placePrompt='Localita non trovata o fuori copertura. Riprova con citta e regione o Paese, oppure annulla.'
    continue
   }
   $label=($result.name,$result.admin1,$result.country | Where-Object {$_} | Select-Object -Unique) -join ', '
   $answer=[System.Windows.MessageBox]::Show("Caricare la mappa di $label?",'SEA & AIR CONTROL','YesNo','Question','Yes')
   if($answer -ne 'Yes'){continue}
   $selection=@{latitude=[math]::Round($result.latitude,2);longitude=[math]::Round($result.longitude,2);label=$label}
   break
  } catch {
   $placePrompt='Il servizio di ricerca non risponde. Riprova oppure annulla per usare Catania.'
  }
 }
 [IO.Directory]::CreateDirectory((Split-Path -Parent $locationPath)) | Out-Null
 $selection | ConvertTo-Json -Compress | Set-Content -LiteralPath $locationPath -Encoding UTF8
}
try {
 $selection=Get-Content -LiteralPath $locationPath -Raw -Encoding UTF8 | ConvertFrom-Json
 if($null -ne $selection.latitude -and $null -ne $selection.longitude -and [math]::Abs($selection.latitude) -le 85 -and [math]::Abs($selection.longitude) -le 180){
  $lat=[double]$selection.latitude
  $lon=[double]$selection.longitude
  $source=([string]$selection.label) -replace '[\r\n|#\[\]]',''
 }
} catch {}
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
$meta | Set-Content (Join-Path $dir 'center.tmp') -Encoding UTF8
Move-Item -Force (Join-Path $dir 'center.tmp') (Join-Path $dir 'center.tsv')

# Keep aircraft output separate so an ADS-B failure never blocks the map or AIS.
$header='AIR|'+$latS+'|'+$lonS+'|'
try {
 $aircraft=Invoke-RestMethod -Uri ('https://opendata.adsb.fi/api/v3/lat/'+$latS+'/lon/'+$lonS+'/dist/109') -TimeoutSec 10
 $checked=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
 $rows=@(($header+$checked), ('ADS-B '+(Get-Date -Format 'HH:mm:ss')))
 foreach($aircraftPosition in $aircraft.ac){
  if($null -eq $aircraftPosition.lat -or $null -eq $aircraftPosition.lon -or $null -eq $aircraftPosition.seen_pos -or $aircraftPosition.seen_pos -gt 90){continue}
  $id=([string]$aircraftPosition.flight).Trim() -replace '[^A-Za-z0-9-]',''
  if(!$id){$id=([string]$aircraftPosition.hex) -replace '[^A-Za-z0-9-]',''}
  if(!$id){continue}
  $track=[double]$aircraftPosition.track
  $altitude=if($aircraftPosition.alt_baro -eq 'ground'){'GND'}
            elseif($null -ne $aircraftPosition.alt_baro){'FL'+[math]::Round([double]$aircraftPosition.alt_baro/100)}
            else {'---'}
  $seen=$checked-[long][math]::Ceiling([double]$aircraftPosition.seen_pos)
  $rows+=($id+'|'+([double]$aircraftPosition.lat).ToString($c)+'|'+([double]$aircraftPosition.lon).ToString($c)+'|'+$track.ToString($c)+'|'+$altitude+'|'+$seen)
 }
} catch {
 $rows=@(($header+[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()),('ADS-B OFFLINE '+(Get-Date -Format 'HH:mm:ss')))
}
$rows | Set-Content (Join-Path $dir 'air.tmp') -Encoding ASCII
Move-Item -Force (Join-Path $dir 'air.tmp') (Join-Path $dir 'air.tsv')
