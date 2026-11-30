param([string]$dir)
$ErrorActionPreference='Stop'
Set-Content (Join-Path $dir 'ais-heartbeat.txt') (Get-Date -Format o)
$secret=Join-Path $env:LOCALAPPDATA 'Nautilus-AIS\key.dpapi'
if(!(Test-Path $secret)){ 'AIS KEY REQUIRED' | Set-Content (Join-Path $dir 'ships.tsv') -Encoding ASCII; return }
$secure=Get-Content $secret | ConvertTo-SecureString
$ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
 $env:AISSTREAM_API_KEY=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
 $python=(Get-Command py.exe).Source
 $scriptPath=Join-Path $dir 'ais_receiver.py'
 Start-Process -FilePath $python -ArgumentList ('"'+$scriptPath+'"') -WindowStyle Hidden
} finally {
 Remove-Item Env:AISSTREAM_API_KEY -ErrorAction SilentlyContinue
 [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
}
