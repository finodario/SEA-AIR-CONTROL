param([string]$dir,[switch]$SettingsOnly)
$ErrorActionPreference='Stop'
$c=[Globalization.CultureInfo]::InvariantCulture
$lat=37.50; $lon=15.08; $source='CATANIA FALLBACK'; $radius=200
$locationPath=Join-Path $env:LOCALAPPDATA 'SEA-AIR-CONTROL\map-location.json'
$request=Join-Path $dir 'change-zone.request'
$postalEndpoint=$env:SEA_AIR_POSTAL_ENDPOINT
$allowed=@(50,100,200,250,400)
$selection=@{latitude=$lat;longitude=$lon;label=$source;radius=$radius}
try {
 $old=Get-Content -LiteralPath $locationPath -Raw -Encoding UTF8 | ConvertFrom-Json
 if($null -ne $old.latitude -and $null -ne $old.longitude -and [math]::Abs($old.latitude) -le 85 -and [math]::Abs($old.longitude) -le 180){
  $selection=@{latitude=[double]$old.latitude;longitude=[double]$old.longitude;label=[string]$old.label;radius=200}
  if($allowed -contains $old.radius){$selection.radius=[int]$old.radius}
 }
} catch {}
if($SettingsOnly -and (Test-Path -LiteralPath $request)){
 $beforeSelection = $selection | ConvertTo-Json -Compress
 $requestMode=(Get-Content -LiteralPath $request -Raw).Trim()
 Remove-Item -LiteralPath $request -ErrorAction SilentlyContinue
 Add-Type -AssemblyName Microsoft.VisualBasic
 Add-Type -AssemblyName PresentationFramework
 if($requestMode -eq 'radius'){
  $range=[Microsoft.VisualBasic.Interaction]::InputBox('Raggio in km: 50, 100, 200, 250 o 400.','SEA & AIR CONTROL - RAGGIO',[string]$selection.radius).Trim()
  $r=0
  if([int]::TryParse($range,[ref]$r) -and $allowed -contains $r){$selection.radius=$r}
  elseif($range){[void][System.Windows.MessageBox]::Show('Raggio non valido.','SEA & AIR CONTROL')}
 } else {
 $placePrompt="CAP italiano (es. 20121), CAP estero con codice Paese (es. 75001 FR), oppure citta. Annulla per conservare la zona attuale."
 while($true){
  $query=[Microsoft.VisualBasic.Interaction]::InputBox($placePrompt,'SEA & AIR CONTROL - ZONA').Trim()
  if(!$query){break}
  try {
   $country=''
   if($query -match '^(.+?)\s+([A-Za-z]{2})$'){
    $query=$Matches[1].Trim(); $country=$Matches[2].ToUpperInvariant()
   } elseif($query -match '^\d{5}$'){$country='IT'}
   $url='https://geocoding-api.open-meteo.com/v1/search?count=5&language=it&format=json&name='+[uri]::EscapeDataString($query)
   if($country){$url+='&countryCode='+$country}
   if($postalEndpoint -and $country -eq 'IT' -and $query -cmatch '^[0-9]{5}$'){
    $postalUrl=$postalEndpoint.TrimEnd('?')+'?postalcode='+$query+'&countrycodes=it&format=jsonv2&addressdetails=1&limit=5'
    $results=@((Invoke-RestMethod -Uri $postalUrl -UserAgent 'SEA-AIR-CONTROL/1.0 (github.com/finodario/SEA-AIR-CONTROL)' -TimeoutSec 10) | Where-Object {
     $_.address.country_code -eq 'it' -and $_.address.postcode -eq $query -and $_.lat -and $_.lon
    } | ForEach-Object {
     [pscustomobject]@{name=$_.display_name;latitude=[double]::Parse($_.lat,$c);longitude=[double]::Parse($_.lon,$c)}
    })
   } else {
   $results=@((Invoke-RestMethod -Uri $url -TimeoutSec 10).results | Where-Object {
    $null -ne $_.latitude -and $null -ne $_.longitude -and [math]::Abs($_.latitude) -le 85 -and [math]::Abs($_.longitude) -le 180
   })
   }
   if(!$results.Count){$placePrompt='Localita non trovata. Riprova con CAP e codice Paese o citta; annulla per conservare la zona.';continue}
   $labels=@($results | ForEach-Object { ($_.name,$_.admin1,$_.country | Where-Object {$_} | Select-Object -Unique) -join ', ' })
   $choices=for($i=0;$i -lt $results.Count;$i++){ '{0}. {1} ({2:F2}, {3:F2})' -f ($i+1),$labels[$i],$results[$i].latitude,$results[$i].longitude }
   $choice=[Microsoft.VisualBasic.Interaction]::InputBox(("Scegli il numero della localita:" + [Environment]::NewLine + ($choices -join [Environment]::NewLine)),'SEA & AIR CONTROL - LOCALITA','1').Trim()
   if(!$choice){break}
   $number=0
   if(![int]::TryParse($choice,[ref]$number) -or $number -lt 1 -or $number -gt $results.Count){$placePrompt='Scelta non valida. Inserisci nuovamente CAP o citta.';continue}
   $result=$results[$number-1]; $label=$labels[$number-1]
   while($true){
    $range=[Microsoft.VisualBasic.Interaction]::InputBox('Raggio in km: 50, 100, 200, 250 oppure 400. Annulla per non cambiare zona.','SEA & AIR CONTROL - RAGGIO',[string]$selection.radius).Trim()
    if(!$range){break}
    $r=0
    if([int]::TryParse($range,[ref]$r) -and $allowed -contains $r){
     $selection=@{latitude=[math]::Round($result.latitude,2);longitude=[math]::Round($result.longitude,2);label=$label;radius=$r}
     break
    }
   }
   break
  } catch {
   $placePrompt='Il servizio di ricerca non risponde. Riprova oppure annulla per mantenere la zona attuale.'
  }
 }
 }
 if(($selection | ConvertTo-Json -Compress) -ne $beforeSelection){
  [IO.Directory]::CreateDirectory((Split-Path -Parent $locationPath)) | Out-Null
  $selection | ConvertTo-Json -Compress | Set-Content -LiteralPath $locationPath -Encoding UTF8
 }
}
if($SettingsOnly){return}
$lat=[double]$selection.latitude; $lon=[double]$selection.longitude
$radius=[int]$selection.radius
$source=([string]$selection.label) -replace '[\r\n|#\[\]]',''
if(!$source){$source='RADAR'}
$latS=$lat.ToString('F2',$c); $lonS=$lon.ToString('F2',$c)
$map='satellite-v2-'+$radius+'-'+$latS+'-'+$lonS+'.png'
$mapPath=Join-Path $dir $map
if(!(Test-Path -LiteralPath $mapPath)){
 try {
  $dx=$radius/(111.2*[math]::Cos($lat*[math]::PI/180)); $dy=$radius/111.2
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
$meta='CENTER|'+$latS+'|'+$lonS+'|'+$source+'|'+$map+'|'+$radius
$meta | Set-Content (Join-Path $dir 'center.tmp') -Encoding UTF8
Move-Item -Force (Join-Path $dir 'center.tmp') (Join-Path $dir 'center.tsv')

# Keep aircraft output separate so an ADS-B failure never blocks the map or AIS.
$header='AIR|'+$latS+'|'+$lonS+'|'+$radius+'|'
$distanceNM=[int][math]::Ceiling($radius/1.852)
try {
 $aircraft=Invoke-RestMethod -Uri ('https://opendata.adsb.fi/api/v3/lat/'+$latS+'/lon/'+$lonS+'/dist/'+$distanceNM) -TimeoutSec 10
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
