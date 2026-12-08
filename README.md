# SEA & AIR CONTROL

Skin Rainmeter per Windows con radar animato, aerei via ADS-B, navi via AIS e mappa satellitare.

![Screenshot del radar Rainmeter con pannello trasparente e mappa satellitare della Sicilia](docs/radar-aeronavale-screenshot.png)

*Radar in funzione: pannello trasparente, mappa satellitare al 75% di opacità e traffico ADS-B/AIS al momento della cattura.*

[Anteprima dimostrativa con dati simulati e mappa Natural Earth](docs/radar-aeronavale-demo.jpg)

## Installazione e primo avvio

1. Installa [Rainmeter](https://www.rainmeter.net/) su Windows. La skin usa il plugin RunCommand incluso e Windows PowerShell 5.1.
2. Scarica il progetto con **Code → Download ZIP** da GitHub e decomprimi l’archivio. Copia la cartella **AIR_CONTROL** nella cartella Skins di Rainmeter, di norma **Documenti\Rainmeter\Skins**.
3. Apri **Gestisci Rainmeter**, fai clic su **Aggiorna tutto**, seleziona **AIR_CONTROL.ini** e premi **Carica**. Se stai aggiornando una versione precedente, sostituisci i file e fai clic su **Aggiorna skin**.
4. Premi **CAP / ZONA** e scrivi un **CAP** (es. **20121**), un CAP estero con codice Paese (es. **75001 FR**) oppure una città (es. **Genova, Italia**). Scegli il risultato e il raggio. Senza una zona salvata, il radar parte da Catania a 200 km. La zona salvata viene riutilizzata agli avvii successivi.
5. Gli aerei compaiono in verde con identificativo e, se disponibile, livello di volo. Arrivano da [adsb.fi](https://adsb.fi/) e vengono richiesti circa ogni minuto, senza chiave. Le navi compaiono in azzurro dopo aver configurato AISstream.

Le due righe in basso mostrano lo stato dei servizi e il numero di mezzi visibili. **ADS-B OFFLINE** indica una richiesta fallita, **ADS-B STALE** indica che l’ultimo aggiornamento è scaduto. **AIS KEY REQUIRED** indica che manca la chiave. La copertura e i tempi dei dati dipendono dai ricevitori disponibili nella zona.

## Telemetria CPU: Core Temp

Per visualizzare **temperatura e frequenza della CPU** nella dashboard Rainmeter **Nautilus**, installa [Core Temp](https://www.alcpu.com/CoreTemp/) e lascialo in esecuzione in background. Apri Core Temp prima di caricare la dashboard, oppure aggiorna la skin dopo averlo avviato. È un requisito della dashboard CPU separata, non del radar SEA & AIR CONTROL.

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

Premi **CAP / ZONA** per cercare un nuovo CAP o una città. Premi **RAGGIO** per cambiare solo il raggio. I due comandi aprono la propria finestra senza interrompere gli aggiornamenti di aerei e navi. Annullando si conservano le impostazioni precedenti.

- CAP a cinque cifre senza Paese: ricerca in Italia (es. 95128, 20121).
- CAP esteri: aggiungi il codice ISO del Paese (es. 75001 FR, 10115 DE).
- Città: sono supportate anche ricerche come Genova, Italia.
- Raggi selezionabili: **50, 100, 200, 250, 400 km** (200 km predefiniti). Il limite di 400 km è compatibile con il massimo ADS-B di 250 miglia nautiche.

La ricerca usa [Open-Meteo](https://open-meteo.com/en/docs/geocoding-api). Se un CAP non viene trovato, prova con il nome del comune. I risultati indicano un centro approssimativo, non un indirizzo preciso. Per i CAP italiani è possibile configurare un proprio servizio compatibile con risposte JSON v2 tramite la variabile d’ambiente `SEA_AIR_POSTAL_ENDPOINT` e riavviare Rainmeter. Le impostazioni rimangono in `%LOCALAPPDATA%\SEA-AIR-CONTROL\map-location.json`.

La mappa satellitare Esri World Imagery, gli aerei di [adsb.fi](https://adsb.fi/) e le navi di [AISstream](https://aisstream.io/) vengono aggiornati con le stesse coordinate e lo stesso raggio. La cache delle immagini è separata per zona e raggio. I dati del traffico della zona precedente vengono esclusi mentre si carica quella nuova. Il servizio ADS-B è per uso personale non commerciale; la copertura AIS/ADS-B varia per zona.

Con il pulsante **+** sullo Stretto di Messina si apre il dettaglio da 30 km quando interamente contenuto nella mappa. **Torna alla panoramica** ripristina la vista generale.

**Aggiornamento da una versione precedente:** scarica tutti i file aggiornati insieme. Chiudi Rainmeter e attendi che il vecchio ricevitore AIS si arresti (il suo heartbeat scade dopo circa 180 secondi), poi sostituisci i file e riapri Rainmeter. Non cancellare la chiave AIS locale.

[Portfolio di Dario Finocchiaro · Informatica, software e robotica](https://dariofinocchiaro.it/)
