# Workaround per il memory leak DWM dopo ChatGPT Desktop / Codex

**Ripristina la fluidità di Windows 11 senza riavviare il PC.**

[English](README.md) · [Diagnosi](docs/DIAGNOSIS.md) · [Come funziona](docs/HOW-IT-WORKS.md) · [Risoluzione problemi](docs/TROUBLESHOOTING.md)

Dopo sessioni prolungate di ChatGPT Desktop o Codex, Windows 11 può iniziare a scattare in modo generale: trascinare una finestra di Explorer diventa poco fluido, la selezione del testo è rallentata, la digitazione sembra in ritardo e anche il menu Start scatta. Chiudere ChatGPT non sempre risolve, mentre il riavvio di Windows sì.

Questo progetto offre un workaround protetto: ricrea il processo Desktop Window Manager (`dwm.exe`), rilancia alcuni componenti display di Windows e verifica che le impostazioni importanti siano rimaste coerenti. Non modifica ChatGPT, Codex, Windows o il driver video e non pretende di correggere il difetto alla radice.

> [!IMPORTANT]
> È un progetto indipendente e non ufficiale, non affiliato né supportato da OpenAI o Microsoft. Prima dell'uso leggi attentamente i [limiti di compatibilità](#compatibilità-e-limiti-attuali).

## Sintomi osservati

- Explorer e le altre finestre scattano durante il trascinamento;
- selezionare testo o digitare produce aggiornamenti visivi in ritardo;
- menu Start e animazioni di Windows sono poco fluidi;
- Task Manager può non mostrare carichi elevati e costanti;
- chiudere ChatGPT/Codex non ripristina la fluidità;
- `Win`+`Ctrl`+`Maiusc`+`B` non cambia la situazione;
- riavviare Windows risolve temporaneamente.

Nel sistema usato per lo sviluppo è stato misurato questo risultato:

| Misura | Prima | Dopo |
|---|---:|---:|
| Memoria privata DWM | 962,8 MB | 106,8 MB |
| Handle DWM | 3.561 | 2.345 |
| PID DWM | 2.852 | 33.832 |

Dopo il reset l'interfaccia è tornata fluida senza riavviare Windows. È un caso realmente misurato, non una soglia universale e neppure la dimostrazione che ChatGPT sia l'unica causa.

## Cosa fa lo script principale

1. verifica di essere nella sessione locale attiva della console fisica;
2. richiede un solo display attivo e un solo dispositivo WMI per la luminosità;
3. acquisisce metriche DWM e stato del display;
4. verifica percorso, sessione, PID e orario di avvio del vero `dwm.exe`;
5. termina esclusivamente il DWM della sessione corrente;
6. attende che Windows crei un nuovo DWM stabile;
7. riavvia Display Policy e Display Enhancement;
8. esegue il `Calibration Loader` già presente in Windows;
9. ripristina HDR e luminosità se risultano cambiati;
10. verifica lo stato finale e crea log e report JSON sul Desktop.

Non modifica il Registro di sistema, non installa programmi, non sostituisce file di Windows, non cambia le associazioni ICC e non usa `SetDeviceGammaRamp`.

## Utilizzo rapido

### 1. Esegui la diagnostica

Apri PowerShell nella cartella estratta:

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\tools\Get-DwmDiagnostics.ps1
```

Annota memoria privata e numero di handle di DWM. Da soli non dimostrano un leak, ma permettono un confronto prima/dopo.

### 2. Prova il controllo senza modifiche

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass `
  -File .\scripts\Reset-DWM-Protected-v2.ps1 -DryRun
```

La modalità `-DryRun` acquisisce lo stato ma non termina DWM e non riavvia servizi.

### 3. Salva il lavoro ed esegui localmente

Fai doppio clic sul launcher nella cartella principale:

```text
Run-Protected-DWM-Reset.cmd
```

Conferma la richiesta UAC. Lo schermo può oscurarsi o lampeggiare per alcuni secondi. Le applicazioni dovrebbero rimanere aperte, ma è comunque consigliato salvare prima il lavoro.

Per verificare la compatibilità senza modifiche usa `Check-Compatibility-Only.cmd`. Per acquisire soltanto le metriche usa `Run-Diagnostics.cmd`.

### 4. Verifica

Ripeti la diagnostica e prova a:

- trascinare una finestra di Explorer;
- aprire e scorrere il menu Start;
- selezionare del testo;
- digitare nell'applicazione che prima scattava.

Sul Desktop troverai `DWM-Protected-Reset-*.log` e `.json`. Prima di pubblicarli leggi la [guida alla privacy](docs/PRIVACY.md).

## Compatibilità e limiti attuali

Lo script v2 usa controlli intenzionalmente severi. Attualmente richiede:

- Windows 11 e Windows PowerShell 5.1;
- privilegi amministrativi per il reset;
- sessione locale della console fisica, non RDP;
- un solo percorso display attivo;
- un solo display interno con luminosità controllabile tramite WMI;
- HDR/Advanced Color e livello bianco SDR interrogabili;
- servizi `DispBrokerDesktopSvc` e `DisplayEnhancementService` presenti, attivi e riavviabili;
- attività pianificata `Calibration Loader` disponibile e abilitata.

Normalmente rifiuterà configurazioni multi-monitor, display solo SDR, molti desktop con monitor esterni, sessioni remote o sistemi in cui questi componenti Windows sono diversi. È una scelta di sicurezza: una configurazione non riconosciuta deve fermarsi prima di toccare DWM.

Il percorso principale è stato sviluppato su un portatile Windows 11 con pannello interno HDR singolo e grafica ibrida AMD/NVIDIA.

## Sessioni RDP

Lo script principale blocca deliberatamente RDP. Una sessione remota ha un DWM separato e non deve riavviare i servizi del display fisico.

È disponibile uno strumento separato:

```text
scripts\remote\Reset-DWM-Remote-Session.ps1
```

Agisce soltanto sul DWM della sessione remota corrente e non modifica HDR, luminosità o servizi del display fisico. È meno collaudato: leggi [Sessioni remote](docs/REMOTE-SESSIONS.md).

## È davvero un memory leak di ChatGPT?

Il nome descrive lo scenario riproducibile, non una catena causale dimostrata internamente. Nel caso osservato:

- il problema compariva dopo uso prolungato di ChatGPT Desktop/Codex;
- coinvolgeva tutta l'interfaccia Windows;
- chiudere l'applicazione non bastava;
- DWM nella sessione interessata era cresciuto sensibilmente;
- ricreare DWM ripristinava la fluidità senza reboot.

Le risorse potrebbero essere trattenute dall'applicazione, dal rendering Chromium/Electron, dal compositor Windows, dal driver grafico, da overlay o da una loro interazione. Per questo il progetto si definisce **workaround**, non correzione della causa primaria.

## Licenza e marchi

Codice e documentazione sono distribuiti con [licenza MIT](LICENSE).

ChatGPT, Codex, Windows, PowerShell, AMD e NVIDIA sono marchi dei rispettivi proprietari e vengono citati esclusivamente per descrivere compatibilità e sintomi. Il progetto non è approvato da tali aziende.

Per pubblicare il repository e configurarne nome, descrizione, argomenti e prima release, consulta [Publishing](docs/PUBLISHING.md).
