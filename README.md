# SEA & AIR CONTROL

Skin Rainmeter per Windows con radar aeronavale animato, traffico ADS-B, traffico AIS opzionale e mappa satellitare scaricata durante l’uso.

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

Aggiorna la skin dopo aver salvato la chiave. Windows DPAPI lega il file all’utente e al PC che lo hanno creato. Senza la chiave resta disponibile il radar aereo.

## Posizione e dati

Al primo avvio, SEA & AIR CONTROL chiede se può usare la posizione di Windows. Con **Sì**, il radar prova a caricare la mappa della zona. Con **No**, carica la mappa di Catania. La scelta è salvata per l’utente Windows in %LOCALAPPDATA%\SEA-AIR-CONTROL\location-choice.txt. Per far comparire di nuovo la domanda, elimina quel file e aggiorna la skin.

Il centro predefinito è Catania (37.50 N, 15.08 E). Quando Windows fornisce la posizione del PC, la skin centra la mappa e il traffico sulle coordinate arrotondate a due decimali, anche fuori dalla Sicilia. Il raggio è di 200 km, con latitudini supportate da 85° S a 85° N. Quando Windows non fornisce una posizione valida, la skin mostra CATANIA FALLBACK.

La skin invia il centro del radar ad ADS-B e al servizio cartografico per richiedere i dati della zona. Con AIS attivo, invia ad AISstream il rettangolo geografico della sottoscrizione. Le fonti sono [adsb.fi](https://adsb.fi/), [AISstream](https://aisstream.io/) ed Esri World Imagery. Le immagini restano nella cache locale e sono soggette alle condizioni dei rispettivi fornitori.
