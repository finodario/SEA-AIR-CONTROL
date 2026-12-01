# SEA & AIR CONTROL

Skin Rainmeter per Windows con radar animato, aerei via ADS-B, navi via AIS e mappa satellitare.

![Anteprima dimostrativa del radar aeronavale su Catania](docs/radar-aeronavale-demo.jpg)

*Anteprima del radar con posizioni di aerei e navi simulate e mappa Natural Earth.*

## Installazione e primo avvio

1. Installa [Rainmeter](https://www.rainmeter.net/) su Windows. La skin usa il plugin RunCommand incluso e Windows PowerShell 5.1.
2. Scarica il progetto con **Code → Download ZIP** da GitHub e decomprimi l’archivio. Copia la cartella **AIR_CONTROL** nella cartella Skins di Rainmeter, di norma **Documenti\Rainmeter\Skins**.
3. Apri **Gestisci Rainmeter**, fai clic su **Aggiorna tutto**, seleziona **AIR_CONTROL.ini** e premi **Carica**. Se stai aggiornando una versione precedente, sostituisci i file e fai clic su **Aggiorna skin**.
4. Scrivi la città, ad esempio **Genova, Italia**, e conferma il risultato. La skin centra la mappa sulla città scelta, in un raggio di 200 km. Se annulli, mostra Catania. La città già salvata viene riutilizzata agli avvii successivi.
5. Gli aerei compaiono in verde con identificativo e, se disponibile, livello di volo. Arrivano da [adsb.fi](https://adsb.fi/) e vengono richiesti circa ogni minuto, senza chiave. Le navi compaiono in azzurro dopo aver configurato AISstream.

Le due righe in basso mostrano lo stato dei servizi e il numero di mezzi visibili. **ADS-B OFFLINE** indica una richiesta fallita, **ADS-B STALE** indica che l’ultimo aggiornamento è scaduto. **AIS KEY REQUIRED** indica che manca la chiave. La copertura e i tempi dei dati dipendono dai ricevitori disponibili nella zona.

## Chiave AIS locale

Installa Python per Windows con il launcher py.exe. Apri PowerShell nella cartella del progetto ed esegui py -m pip install -r requirements.txt. Ottieni poi una chiave da [AISstream](https://aisstream.io/) e, in Windows PowerShell, esegui:

```powershell
$directory = Join-Path $env:LOCALAPPDATA 'Nautilus-AIS'
New-Item -ItemType Directory -Path $directory -Force | Out-Null
Read-Host 'Chiave AISstream' -AsSecureString |
    ConvertFrom-SecureString |
    Set-Content -LiteralPath (Join-Path $directory 'key.dpapi')
```

Aggiorna la skin dopo aver salvato la chiave. Windows DPAPI lega il file all’utente e al PC che lo hanno creato. La chiave abilita il traffico navale. Il traffico aereo è disponibile anche senza chiave.

## Località e dati

All’avvio, scrivi una città ed eventualmente la regione o il Paese, per esempio **Genova, Italia**. La skin cerca il nome con [Open-Meteo](https://open-meteo.com/en/docs/geocoding-api) e chiede di confermare la località trovata. Se annulli, mostra Catania. La scelta resta nel profilo Windows in %LOCALAPPDATA%\SEA-AIR-CONTROL\map-location.json. Per scegliere una nuova zona, elimina quel file e aggiorna la skin.

La mappa satellitare di Esri World Imagery, gli aerei di [adsb.fi](https://adsb.fi/) e le navi di [AISstream](https://aisstream.io/) sono centrati sulla stessa località, con un raggio di 200 km. Le immagini restano nella cache locale.

Con il pulsante **+** sullo Stretto di Messina si apre il dettaglio da 30 km. **Torna a 200 km** ripristina la vista generale. Il pulsante compare quando la mappa caricata contiene il dettaglio dello Stretto.
