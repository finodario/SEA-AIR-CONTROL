# SEA CONTROL

Skin Rainmeter per Windows con radar navale animato, traffico AIS e mappa satellitare.

![Anteprima dimostrativa del radar navale su Catania](docs/radar-navale-demo.jpg)

*Anteprima del radar con posizioni di navi simulate e mappa Natural Earth.*

## Installazione

1. Installa Rainmeter con il plugin RunCommand incluso e usa Windows PowerShell 5.1.
2. Scarica o clona il repository. Copia la cartella `AIR_CONTROL` nella cartella Skins indicata da Rainmeter (di norma `Documents\Rainmeter\Skins`).
3. In Gestisci Rainmeter, aggiorna l’elenco, seleziona `AIR_CONTROL.ini` e caricalo.
4. Per il traffico navale, installa Python per Windows con il launcher `py.exe`, poi esegui `py -m pip install -r requirements.txt` dalla radice del repository. Usa come interprete predefinito del launcher quello in cui hai installato la dipendenza.

## Chiave AIS locale

Ottieni una chiave da [AISstream](https://aisstream.io/) e, in Windows PowerShell, esegui:

```powershell
$directory = Join-Path $env:LOCALAPPDATA 'Nautilus-AIS'
New-Item -ItemType Directory -Path $directory -Force | Out-Null
Read-Host 'Chiave AISstream' -AsSecureString |
    ConvertFrom-SecureString |
    Set-Content -LiteralPath (Join-Path $directory 'key.dpapi')
```

Aggiorna la skin dopo aver salvato la chiave. Windows DPAPI lega il file all’utente e al PC che lo hanno creato. La chiave è necessaria per visualizzare le navi in tempo reale.

## Località e dati

All’avvio, scrivi una città ed eventualmente la regione o il Paese, per esempio **Genova, Italia**. La skin cerca il nome con [Open-Meteo](https://open-meteo.com/en/docs/geocoding-api) e chiede di confermare la località trovata. Se annulli, mostra Catania. La scelta resta nel profilo Windows in %LOCALAPPDATA%\SEA-AIR-CONTROL\map-location.json. Per scegliere una nuova zona, elimina quel file e aggiorna la skin.

La mappa satellitare di Esri World Imagery e il traffico di [AISstream](https://aisstream.io/) sono centrati sulla stessa località, con un raggio di 200 km. Le immagini restano nella cache locale.
