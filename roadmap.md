# Relit --- Roadmap di sviluppo

> **Documento:** `ROADMAP.md`\
> **Aggiornamento:** 13 dicembre 2026\
> **Stato generale:** sviluppo iniziale\
> **Stack:** Flutter, Dart, Firebase\
> **Piattaforme previste:** Android e Web
>
> Questa roadmap organizza lo sviluppo di Relit in milestone
> progressive. Le attività completate vanno contrassegnate con `[x]`;
> quelle ancora da svolgere restano `[ ]`.

## Obiettivi e principi

Relit è un'applicazione per la gestione personale di informazioni e
documenti medici. Ogni utente gestisce esclusivamente i propri dati.

### Principi architetturali

-   **Privacy by design:** la protezione dei dati deve essere prevista
    fin dall'architettura, non aggiunta a posteriori.
-   **Cifratura lato client:** i dati devono essere cifrati sul
    dispositivo prima di essere inviati a Firebase. Firebase conserva i
    dati cifrati e non deve essere considerato il componente che esegue
    la cifratura applicativa.
-   **Separazione delle responsabilità:** autenticazione, crittografia,
    persistenza, gestione dei file e interfaccia devono essere
    organizzate in componenti distinti.
-   **Isolamento degli utenti:** ogni account può accedere
    esclusivamente ai propri dati.
-   **Sviluppo incrementale:** completare e verificare una milestone
    prima di costruire funzionalità che dipendono da essa.

### Piattaforme

-   [x] Android previsto.
-   [x] Web previsto.
-   [x] Windows escluso dalla configurazione del progetto.
-   [x] iOS/App Store escluso.
-   [x] Linux desktop escluso.

La configurazione FlutterFire deve includere soltanto le piattaforme
effettivamente supportate, attualmente Android e Web.

------------------------------------------------------------------------

## Milestone 1 --- Autenticazione e account

**Obiettivo:** completare il ciclo di vita dell'account e rendere
affidabile l'accesso all'applicazione.

### Attività

-   [x] Completare il flusso di registrazione e login.
-   [ ] Implementare il recupero della password.
-   [ ] Implementare il logout.
-   [x] Gestire gli errori Firebase con messaggi comprensibili.
-   [x] Gestire gli stati di caricamento durante le operazioni.
-   [x] Gestire la persistenza della sessione.
-   [x] Centralizzare l'accesso all'autenticazione in un `AuthService`.
-   [x] Collegare GoRouter allo stato di autenticazione.
-   [x] Impedire l'accesso alle pagine private agli utenti non
    autenticati.
-   [x] Impedire agli utenti autenticati di tornare alle pagine di
    accesso e registrazione tramite la navigazione.
-   [ ] Gestire correttamente la scadenza o la perdita della sessione.

### Criteri di completamento

-   Un utente può registrarsi, verificare l'email, accedere e uscire.
-   L'app ripristina correttamente la sessione.
-   Le rotte private sono protette.
-   Gli errori di rete e autenticazione non causano schermate bloccate o
    comportamenti incoerenti.

------------------------------------------------------------------------

## Milestone 2 --- Struttura dell'app e navigazione

**Obiettivo:** creare lo scheletro dell'applicazione e una navigazione
coerente su Android e Web.

### Attività

-   [ ] Definire la struttura delle cartelle e dei moduli.
-   [ ] Definire il sistema di navigazione con GoRouter.
-   [ ] Realizzare la Home principale.
-   [ ] Realizzare la navigazione principale.
-   [ ] Creare la pagina delle visite.
-   [ ] Creare la pagina dei referti.
-   [ ] Creare la pagina degli esami.
-   [ ] Creare la sezione documenti.
-   [ ] Creare la pagina delle impostazioni.
-   [ ] Creare la pagina del profilo utente.
-   [ ] Definire componenti UI riutilizzabili.
-   [ ] Gestire gli stati vuoti, di caricamento e di errore.
-   [ ] Adattare layout e navigazione alle dimensioni di Android e Web.
-   [ ] Verificare accessibilità, leggibilità e coerenza grafica.

### Criteri di completamento

-   Tutte le sezioni principali sono raggiungibili.
-   La navigazione funziona correttamente su entrambe le piattaforme.
-   Le schermate possono essere sviluppate indipendentemente dalla
    logica Firebase.
-   Non sono presenti collegamenti o pulsanti principali privi di
    comportamento definito.

------------------------------------------------------------------------

## Milestone 3 --- Architettura crittografica

**Obiettivo:** implementare e verificare il sistema di cifratura
end-to-end prima di archiviare dati medici reali.

> **Milestone bloccante:** non iniziare a salvare dati medici reali
> prima di aver verificato questa milestone.

### Gestione delle chiavi

-   [ ] Definire formalmente il modello delle chiavi.
-   [ ] Generare una Master Key casuale da 256 bit.
-   [ ] Definire il meccanismo di protezione e recupero della Master
    Key.
-   [ ] Implementare il flusso di recupero della chiave dopo
    l'autenticazione.
-   [ ] Implementare il flusso di recupero tramite il meccanismo scelto
    per l'account.
-   [ ] Definire e implementare la chiave di recupero, se prevista dal
    modello definitivo.
-   [ ] Gestire il caso in cui la chiave non sia disponibile sul
    dispositivo.
-   [ ] Gestire il cambio di password senza perdere la possibilità di
    decifrare i dati.
-   [ ] Definire la procedura di cambio o rotazione delle chiavi.
-   [ ] Definire cosa accade in caso di perdita della password e della
    chiave di recupero.

### Cifratura e decifratura

-   [ ] Scegliere algoritmi e librerie crittografiche adeguati.
-   [ ] Definire il formato dei dati cifrati e dei relativi metadati.
-   [ ] Implementare la cifratura dei dati strutturati.
-   [ ] Implementare la decifratura dei dati strutturati.
-   [ ] Implementare la cifratura dei file.
-   [ ] Implementare la decifratura dei file.
-   [ ] Gestire nonce/IV, autenticazione e versionamento del formato.
-   [ ] Evitare di registrare chiavi o dati in chiaro nei log.
-   [ ] Definire la gestione sicura dei segreti in memoria.
-   [ ] Valutare le differenze tra Android e Web nella conservazione
    locale delle chiavi.

### Test crittografici

-   [ ] Verificare il ciclo cifratura/decifratura.
-   [ ] Verificare che dati alterati non vengano accettati come validi.
-   [ ] Verificare il recupero della chiave su un secondo dispositivo.
-   [ ] Verificare il comportamento dopo logout e nuovo login.
-   [ ] Verificare i casi di password errata e chiave non disponibile.
-   [ ] Verificare la compatibilità tra versioni del formato cifrato.

### Criteri di completamento

-   I dati vengono cifrati sul client prima dell'invio.
-   Il server non riceve la Master Key in chiaro.
-   Il recupero delle chiavi funziona secondo il modello approvato.
-   I test dimostrano che soltanto un client in possesso della chiave
    corretta può decifrare i dati.

------------------------------------------------------------------------

## Milestone 4 --- Firebase e infrastruttura cloud

**Obiettivo:** configurare i servizi Firebase e le regole di accesso in
modo coerente con il modello di sicurezza.

### Firebase Authentication

-   [ ] Verificare la configurazione definitiva di Firebase
    Authentication.
-   [ ] Verificare i provider e i metodi di autenticazione utilizzati.
-   [ ] Verificare la gestione degli UID.

### Cloud Firestore

-   [ ] Definire la struttura delle raccolte e dei documenti.
-   [ ] Definire il percorso dei dati per ciascun utente.
-   [ ] Implementare le operazioni di lettura e scrittura.
-   [ ] Definire le regole di sicurezza di Firestore.
-   [ ] Limitare l'accesso ai dati al proprietario autenticato.
-   [ ] Verificare che un utente non possa leggere o modificare dati
    altrui.
-   [ ] Definire indici e query necessarie.
-   [ ] Valutare i costi delle letture, scritture e query.

### Firebase Storage

-   [ ] Configurare il bucket in modalità Produzione.
-   [ ] Mantenere il bucket privato.
-   [ ] Definire i percorsi dei file, ad esempio `users/{uid}/`.
-   [ ] Implementare regole che consentano l'accesso soltanto al
    proprietario autenticato.
-   [ ] Definire limiti di dimensione e tipi MIME ammessi.
-   [ ] Verificare le operazioni consentite: lettura, creazione,
    aggiornamento ed eliminazione.
-   [ ] Verificare che i file caricati siano già cifrati lato client.

### Configurazione e monitoraggio

-   [ ] Separare configurazioni di sviluppo e produzione.
-   [ ] Verificare che i file di configurazione non contengano segreti
    che non devono essere pubblici.
-   [ ] Configurare avvisi di budget e monitoraggio dei consumi.
-   [ ] Documentare i servizi Firebase utilizzati.
-   [ ] Verificare le regioni e la localizzazione dei servizi.

### Criteri di completamento

-   Firestore e Storage sono accessibili soltanto secondo le regole
    previste.
-   I test di sicurezza dimostrano l'isolamento tra utenti.
-   I dati archiviati sono cifrati lato client.
-   I costi e i consumi dei servizi sono monitorabili.

------------------------------------------------------------------------

## Milestone 5 --- Modello dei dati medici

**Obiettivo:** definire un modello dati stabile prima di sviluppare
tutte le operazioni CRUD.

### Attività

-   [ ] Definire il modello di una visita medica.
-   [ ] Definire il modello di un esame.
-   [ ] Definire il modello di un referto.
-   [ ] Definire il modello di un documento.
-   [ ] Definire le relazioni tra visite, esami, referti e documenti.
-   [ ] Definire identificatori univoci.
-   [ ] Definire date, orari e fusi orari.
-   [ ] Definire i campi obbligatori e facoltativi.
-   [ ] Definire la serializzazione e deserializzazione.
-   [ ] Definire il versionamento degli schemi.
-   [ ] Definire quali metadati devono rimanere consultabili dal server
    e quali devono essere cifrati.
-   [ ] Definire la strategia di migrazione dei dati.

### Criteri di completamento

-   I modelli sono documentati e testati.
-   I dati possono essere serializzati, cifrati, salvati, recuperati e
    decifrati.
-   Le modifiche future agli schemi possono essere gestite senza perdere
    dati.

------------------------------------------------------------------------

## Milestone 6 --- Gestione di visite, esami e referti

**Obiettivo:** realizzare le funzionalità centrali di gestione delle
informazioni mediche.

### Visite mediche

-   [ ] Creare una visita.
-   [ ] Visualizzare i dettagli di una visita.
-   [ ] Modificare una visita.
-   [ ] Eliminare una visita.
-   [ ] Gestire data, struttura sanitaria e professionista.
-   [ ] Collegare documenti e referti alla visita.

### Esami

-   [ ] Creare un esame.
-   [ ] Visualizzare i dettagli di un esame.
-   [ ] Modificare un esame.
-   [ ] Eliminare un esame.
-   [ ] Gestire data, tipologia e informazioni descrittive.
-   [ ] Collegare eventuali referti e documenti.

### Referti

-   [ ] Creare una voce di referto.
-   [ ] Visualizzare i dettagli.
-   [ ] Modificare i metadati.
-   [ ] Eliminare una voce.
-   [ ] Collegare il referto a una visita o a un esame.
-   [ ] Gestire la data e la tipologia del referto.

### Criteri di completamento

-   Le operazioni CRUD funzionano.
-   I dati sono cifrati prima della persistenza.
-   Le relazioni tra le entità sono coerenti.
-   Gli errori di rete e le operazioni fallite sono gestiti
    correttamente.

------------------------------------------------------------------------

## Milestone 7 --- Gestione dei documenti e Firebase Storage

**Obiettivo:** consentire agli utenti di archiviare e consultare
documenti in modo sicuro.

### Attività

-   [ ] Implementare la selezione dei file.
-   [ ] Validare formato e dimensione.
-   [ ] Cifrare il file prima dell'upload.
-   [ ] Caricare il ciphertext su Firebase Storage.
-   [ ] Salvare in Firestore i metadati necessari.
-   [ ] Implementare il download.
-   [ ] Verificare l'integrità e decifrare il file sul dispositivo.
-   [ ] Implementare l'anteprima dei formati supportati.
-   [ ] Implementare l'eliminazione dei file.
-   [ ] Gestire upload e download interrotti.
-   [ ] Gestire eventuali duplicati.
-   [ ] Mostrare lo stato di avanzamento delle operazioni.
-   [ ] Gestire correttamente i file non più associati a record
    esistenti.

### Criteri di completamento

-   I file non vengono caricati in chiaro.
-   Soltanto il proprietario può accedere ai propri file.
-   Download, verifica e decifratura funzionano.
-   Le operazioni interrotte non lasciano dati incoerenti.

------------------------------------------------------------------------

## Milestone 8 --- Ricerca, filtri e organizzazione

**Obiettivo:** rendere l'archivio facile da consultare anche quando
contiene molti elementi.

### Attività

-   [ ] Implementare la ricerca.
-   [ ] Implementare filtri per tipologia.
-   [ ] Implementare filtri per intervallo temporale.
-   [ ] Implementare ordinamento cronologico.
-   [ ] Implementare raggruppamenti per categoria.
-   [ ] Implementare paginazione o caricamento progressivo.
-   [ ] Definire come effettuare la ricerca sui dati cifrati senza
    esporre informazioni sensibili non necessarie.
-   [ ] Ottimizzare le query e il numero di letture Firebase.

### Criteri di completamento

-   L'utente trova rapidamente i propri elementi.
-   I filtri funzionano correttamente.
-   La ricerca rispetta il modello di cifratura e non introduce fughe di
    informazioni evitabili.

------------------------------------------------------------------------

## Milestone 9 --- Sicurezza, privacy e GDPR

**Obiettivo:** verificare che il trattamento dei dati personali e medici
sia progettato e documentato correttamente.

### Sicurezza tecnica

-   [ ] Revisionare le Firebase Security Rules.
-   [ ] Verificare l'isolamento tra account.
-   [ ] Verificare la gestione delle chiavi.
-   [ ] Verificare la cifratura dei dati e dei file.
-   [ ] Evitare dati sensibili nei log e nei messaggi di errore.
-   [ ] Verificare la gestione delle sessioni.
-   [ ] Verificare la sicurezza dei dati temporanei e delle cache.
-   [ ] Definire la procedura di eliminazione dell'account e dei
    relativi dati.
-   [ ] Definire il comportamento in caso di perdita delle credenziali.

### Privacy e conformità

-   [ ] Mappare i dati personali trattati.
-   [ ] Documentare finalità e basi giuridiche del trattamento.
-   [ ] Chiarire i ruoli privacy delle parti coinvolte.
-   [ ] Valutare gli obblighi applicabili ai dati relativi alla salute.
-   [ ] Preparare l'informativa privacy.
-   [ ] Definire tempi e modalità di conservazione.
-   [ ] Definire le procedure per esercitare i diritti degli
    interessati.
-   [ ] Valutare la necessità di una DPIA.
-   [ ] Documentare i fornitori e i trasferimenti di dati.
-   [ ] Verificare le condizioni contrattuali e le impostazioni privacy
    dei servizi Firebase.

### Criteri di completamento

-   Le misure di sicurezza sono documentate e testate.
-   Le informazioni privacy sono coerenti con il funzionamento reale
    dell'app.
-   Gli obblighi applicabili sono stati valutati con il supporto di un
    professionista competente, ove necessario.

------------------------------------------------------------------------

## Milestone 10 --- Test e qualità

**Obiettivo:** verificare stabilità, correttezza e sicurezza
dell'applicazione.

### Test automatici

-   [ ] Test unitari dei modelli.
-   [ ] Test unitari dei servizi.
-   [ ] Test del sistema crittografico.
-   [ ] Test di autenticazione.
-   [ ] Test delle operazioni Firestore.
-   [ ] Test delle operazioni Storage.
-   [ ] Test dei flussi di recupero delle chiavi.
-   [ ] Test dei casi di errore.

### Test di integrazione e interfaccia

-   [ ] Test dei flussi principali.
-   [ ] Test di registrazione, login e logout.
-   [ ] Test di creazione, modifica ed eliminazione dei dati.
-   [ ] Test di upload e download dei documenti.
-   [ ] Test su Android.
-   [ ] Test su Web.
-   [ ] Test su connessioni lente o interrotte.
-   [ ] Test di ripristino dopo la chiusura dell'app.
-   [ ] Test di accessibilità e responsive design.

### Criteri di completamento

-   I flussi principali sono coperti da test.
-   I bug bloccanti sono risolti.
-   I dati rimangono coerenti anche in presenza di errori e
    interruzioni.

------------------------------------------------------------------------

## Milestone 11 --- Preparazione al rilascio

**Obiettivo:** preparare una versione stabile e distribuibile di Relit.

### Attività

-   [ ] Definire la versione iniziale.
-   [ ] Aggiornare nome, icona e informazioni dell'app.
-   [ ] Configurare le build di produzione per Android e Web.
-   [ ] Verificare le configurazioni Firebase di produzione.
-   [ ] Verificare le regole di sicurezza in produzione.
-   [ ] Preparare la documentazione utente.
-   [ ] Pubblicare l'informativa privacy e i contatti necessari.
-   [ ] Verificare i requisiti di distribuzione Android.
-   [ ] Preparare il deployment Web e il dominio.
-   [ ] Configurare monitoraggio degli errori e dei consumi.
-   [ ] Eseguire un controllo finale della sicurezza.
-   [ ] Creare una checklist per ogni rilascio.

### Criteri di completamento

-   Le build di produzione funzionano su Android e Web.
-   Le configurazioni di produzione sono verificate.
-   La documentazione necessaria è disponibile.
-   Non sono presenti problemi bloccanti noti.

------------------------------------------------------------------------

## Ordine di sviluppo e dipendenze

La sequenza consigliata è:

1.  **Autenticazione:** completare i flussi account e la protezione
    delle rotte.
2.  **Struttura dell'app:** creare Home, navigazione e schermate
    principali.
3.  **Crittografia:** definire e testare il modello delle chiavi e la
    cifratura.
4.  **Firebase:** configurare database, Storage e regole.
5.  **Modelli dati:** definire le entità e la loro serializzazione.
6.  **Funzionalità mediche:** implementare visite, esami e referti.
7.  **Documenti:** implementare il flusso completo di cifratura e
    archiviazione.
8.  **Ricerca:** aggiungere filtri e strumenti di consultazione.
9.  **Sicurezza e privacy:** completare verifiche e documentazione.
10. **Test:** verificare l'intero sistema.
11. **Rilascio:** distribuire le versioni Android e Web.

> **Attenzione:** la milestone crittografica è un prerequisito per la
> gestione di dati medici reali. La UI e i flussi possono essere
> sviluppati con dati fittizi, ma non bisogna introdurre dati reali
> finché il sistema di protezione non è stato verificato.

------------------------------------------------------------------------

## Registro delle decisioni

Annotare qui le decisioni architetturali importanti, indicando data,
scelta e motivazione.

  -----------------------------------------------------------------------
  Data                    Area                    Decisione
  ----------------------- ----------------------- -----------------------
  13/12/2026              Piattaforme             Android e Web sono le
                                                  piattaforme previste;
                                                  Windows, Linux desktop
                                                  e iOS sono esclusi.

  13/12/2026              Crittografia            Cifratura applicativa
                                                  lato client: Firebase
                                                  conserva ciphertext.

  13/12/2026              Chiavi                  La Master Key è casuale
                                                  e di 256 bit. Il flusso
                                                  definitivo di
                                                  protezione e recupero
                                                  deve rispettare il
                                                  modello crittografico
                                                  approvato.

  13/12/2026              Storage                 Firebase Storage deve
                                                  essere privato, in
                                                  modalità Produzione,
                                                  con accesso limitato al
                                                  proprietario
                                                  autenticato sotto
                                                  `users/{uid}/`.

  13/12/2026              Dati                    Ogni utente gestisce
                                                  esclusivamente i propri
                                                  dati medici.
  -----------------------------------------------------------------------

------------------------------------------------------------------------

## Registro di avanzamento

Aggiornare questa sezione quando viene completata una milestone.

  ------------------------------------------------------------------------
  Milestone         Stato             Data di           Note
                                      completamento     
  ----------------- ----------------- ----------------- ------------------
  1 ---             In corso          ---               Login e
  Autenticazione e                                      reindirizzamento
  account                                               alla Home
                                                        realizzati.

  2 --- Struttura   Da iniziare       ---               ---
  dell'app                                              

  3 ---             Da iniziare       ---               ---
  Architettura                                          
  crittografica                                         

  4 --- Firebase e  Da iniziare       ---               ---
  infrastruttura                                        

  5 --- Modello dei Da iniziare       ---               ---
  dati medici                                           

  6 --- Visite,     Da iniziare       ---               ---
  esami e referti                                       

  7 --- Documenti e Da iniziare       ---               ---
  Storage                                               

  8 --- Ricerca e   Da iniziare       ---               ---
  organizzazione                                        

  9 --- Sicurezza,  Da iniziare       ---               ---
  privacy e GDPR                                        

  10 --- Test e     Da iniziare       ---               ---
  qualità                                               

  11 ---            Da iniziare       ---               ---
  Preparazione al                                       
  rilascio                                              
  ------------------------------------------------------------------------
