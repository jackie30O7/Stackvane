# Guida all’uso di Stackvane

*[All languages · 所有語言](README.md)*

## Installazione

1. Scarica `Stackvane.dmg` dalle [Release](https://github.com/jackie30O7/Stackvane/releases/latest), aprilo e trascina **Stackvane** sul collegamento Applicazioni.
2. Stackvane non è autenticato da Apple (certificato autofirmato), quindi macOS lo blocca la prima volta. Aprilo una volta, poi in **Impostazioni di Sistema → Privacy e sicurezza** fai clic su **Apri comunque**.
3. Al centro dello schermo si apre l’assistente dei permessi. Seguilo dall’alto verso il basso.

Stackvane vive nella barra dei menu. Elenca tutte le app e i pacchetti del tuo Mac con origine, versione e produttore, controlla gli aggiornamenti e li installa per te.

## La luce nella barra dei menu
- **Verde**: tutto è aggiornato. **Rossa**: ci sono aggiornamenti. **Ciano**: aggiornamento in corso. **Vuota**: controllo in corso o non ancora controllato.
- Fai clic sulla luce per aprire il pannello.

## Il pannello della barra dei menu
- Elenca tutto ciò che ha un aggiornamento. Digita per cercare.
- **↑ ↓** selezionano un elemento, **A capo** o un **doppio clic** lo aggiornano, il **clic destro** mostra altre azioni, **⌘F** va al campo di ricerca.
- **Esc** annulla la selezione; premilo di nuovo per chiudere il pannello.
- Gli aggiornamenti avviati qui mostrano l’avanzamento nel pannello, senza aprire la finestra principale.

## La finestra principale
- La barra laterale filtra per gruppo o origine. Le schede in alto (aggiornamenti, aggiornamenti importanti e così via) si possono fare clic per mostrarne gli elementi.
- **⌘F**, **↑ ↓**, **A capo**, **doppio clic** e **clic destro** funzionano come nel pannello. **Esc** annulla la selezione, poi la ricerca.
- **⌘-clic** o **⇧-clic** seleziona più elementi; **Invio** o il pulsante in alto a destra aggiorna solo quelli.
- **Non aggiornabile** elenca gli elementi che Stackvane non può aggiornare, con il motivo nella colonna **Stato**.
- Fai clic sul titolo di una colonna (**Nome**, **Fonte**, **Versione** o **Stato**) per ordinare. Fai di nuovo clic per invertire l’ordine.
- **Esporta elenco…** nel menu **Ordina e filtra** salva l’elenco visualizzato come file CSV per Numbers o Excel.

## Aggiornare
- Gli aggiornamenti avvengono in Stackvane con una barra di avanzamento.
- Se un aggiornamento richiede la password, Stackvane la chiede in una sua finestra. Viene salvata solo se scegli **Salva nel portachiavi**.
- Alcune app vanno chiuse prima di essere aggiornate. Stackvane te lo chiede prima.
- Fai clic destro su un elemento e scegli **Salta versione …** per non ricevere più avvisi su quella versione.
- Scegli **Non mostrare mai gli aggiornamenti** per nascondere tutti gli aggiornamenti di un elemento. Per annullare: Impostazioni › **Versioni saltate**.
- Fai clic destro su un aggiornamento e scegli **Novità** per vedere cosa cambia prima di aggiornare. La voce appare solo se Stackvane conosce la pagina.

## Installare e rimuovere
- Fai clic su **+** in alto nella finestra principale (o premi **⌘N**) per aprire **Installa software**, poi scrivi un nome o incolla un indirizzo GitHub per installare con Homebrew.
- Se Homebrew non lo offre, usa **Cerca il tap dell’autore**. La provenienza viene mostrata prima dell’installazione e viene autorizzato solo quell’elemento.
- Attiva **Cerca anche nell’App Store** per includere i risultati dell’App Store. Il testo cercato viene allora inviato ad Apple. Le app gratuite si installano qui; quelle a pagamento si aprono nell’App Store. Serve lo strumento gratuito mas.
- **Altro dall’autore di Stackvane** nella barra laterale elenca le altre app dell’autore. Se sul Mac manca Homebrew, Stackvane propone di scaricare il programma di installazione ufficiale.
- Per usare il Terminale, attiva **Usa il comando “stackvane” nel Terminale** in Impostazioni › Generali, poi digita `stackvane help`.
- Fai clic sull’icona del cestino a fine riga (o clic destro, **Disinstalla…**) per disinstallare. L’app viene mostrata con i file che lascia; quelli selezionati vanno nel Cestino. Ciò che altre app potrebbero usare non è preselezionato. I dati di iCloud e i tuoi documenti non vengono toccati. Gli elementi Homebrew ancora usati da altri pacchetti non si possono rimuovere.
- Per ogni file è indicato perché è stato associato all’app. I dati che potrebbero esistere solo su questo Mac, come messaggi, segnalibri o macchine virtuali, sono elencati ma non selezionati. Dopo la disinstallazione, fai clic su **Ripristina** nella stessa finestra o in **Cronologia aggiornamenti** per ripristinare i file finché non svuoti il Cestino. Un’app rimossa da Homebrew va installata di nuovo.

## Da dove arrivano gli aggiornamenti
- **Gestori di pacchetti**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts ed estensioni di VS Code. Le app di Setapp, pip, Nix e conda sono solo elencate e lasciate ai loro strumenti.
- **App scaricate dal web**: il feed di aggiornamento dell’app (Sparkle o Electron), il server del produttore, le ricette della community di OpenUpdater (sincronizzate una volta al giorno), le regole di Installomator e i dati di Homebrew Cask.
- **App fatte da te** nella cartella scelta in Impostazioni › Fonti › Cartella delle app fatte da te: confrontate con la cartella del codice sorgente e con le release su GitHub, Gitee, Codeberg, GitLab e siti simili, poi ricompilate dal sorgente.
- Un’origine senza nulla di installato resta spenta e si accende da sola quando compare qualcosa.

## Impostazioni
- **Stile**: nove aspetti per le finestre di Stackvane. **Nativo** (predefinito) segue la modalità chiara o scura e il colore di accento del Mac, come il Finder.
- **Generali**: lingua, avvio al login e assistente dei permessi.
- **Controllo aggiornamenti**: frequenza dei controlli, controllo all’avvio, notifiche, installazione automatica degli aggiornamenti minori degli strumenti di sviluppo (disattivata di default), dipendenze di Homebrew e sincronizzazione delle ricette della community.
- **Fonti**: disattiva un’origine per toglierla dall’elenco, dal numero di aggiornamenti e dalla luce.
- **Cronologia aggiornamenti**: cosa è stato aggiornato e quando.

## Permessi
- L’assistente dei permessi si apre al primo avvio. In seguito aprilo da **Impostazioni › Generali › Permessi…**.
- **Gestione app** permette a Stackvane di sostituire le app durante l’aggiornamento. **Automazione** gli permette di chiudere le app prima di aggiornarle. Le **Notifiche** ti avvisano dei nuovi aggiornamenti.
- **Accesso completo al disco**: Serve per rimuovere tutto ciò che un’app lascia. Senza, macOS non permette di toccare i dati delle altre app.
- Ogni pulsante apre la pagina giusta di Impostazioni di Sistema. Quando un permesso è attivo compare un **Attivato** verde.

## Suggerimenti
- Se hai effettuato l’accesso alla CLI di GitHub (`gh`), Stackvane usa quell’accesso per i controlli su GitHub, consentendo molti più controlli all’ora.
- Hai trovato un problema? Usa **Impostazioni › Aiuto e supporto › Segnala un problema…**.
