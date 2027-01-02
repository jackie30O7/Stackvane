# Aiuto di Stackvane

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
- **{{Can't update}}** elenca gli elementi che Stackvane non può aggiornare, con il motivo nella colonna **{{Status}}**.
- Fai clic sul titolo di una colonna (**{{Name}}**, **{{Source}}**, **{{Version}}** o **{{Status}}**) per ordinare. Fai di nuovo clic per invertire l’ordine.
- **{{Export List…}}** nel menu **{{Sort and filter}}** salva l’elenco visualizzato come file CSV per Numbers o Excel.

## Aggiornare
- Gli aggiornamenti avvengono in Stackvane con una barra di avanzamento.
- Se un aggiornamento richiede la password, Stackvane la chiede in una sua finestra. Viene salvata solo se scegli **{{Save in Keychain}}**.
- Alcune app vanno chiuse prima di essere aggiornate. Stackvane te lo chiede prima.
- Fai clic destro su un elemento e scegli **{{Skip Version %@}}** per non ricevere più avvisi su quella versione.
- Scegli **{{Never Show Updates}}** per nascondere tutti gli aggiornamenti di un elemento. Per annullare: {{Settings}} › **{{Skipped Versions}}**.
- Fai clic destro su un aggiornamento e scegli **{{What's New}}** per vedere cosa cambia prima di aggiornare. La voce appare solo se Stackvane conosce la pagina.

## Installare e rimuovere
- Fai clic su **+** in alto nella finestra principale (o premi **⌘N**) per aprire **{{Install Software}}**, poi scrivi un nome o incolla un indirizzo GitHub per installare con Homebrew.
- Se Homebrew non lo offre, usa **{{Look for the author's own tap}}**. La provenienza viene mostrata prima dell’installazione e viene autorizzato solo quell’elemento.
- Attiva **{{Also search the App Store}}** per includere i risultati dell’App Store. Il testo cercato viene allora inviato ad Apple. Le app gratuite si installano qui; quelle a pagamento si aprono nell’App Store. Serve lo strumento gratuito mas.
- **{{More from the author of Stackvane}}** nella barra laterale elenca le altre app dell’autore. Se sul Mac manca Homebrew, Stackvane propone di scaricare il programma di installazione ufficiale.
- Per usare il Terminale, attiva **{{Use the “stackvane” command in Terminal}}** in {{Settings}} › {{General}}, poi digita `stackvane help`.
- Fai clic sull’icona del cestino a fine riga (o clic destro, **{{Uninstall…}}**) per disinstallare. L’app viene mostrata con i file che lascia; quelli selezionati vanno nel Cestino. Ciò che altre app potrebbero usare non è preselezionato. I dati di iCloud e i tuoi documenti non vengono toccati. Gli elementi Homebrew ancora usati da altri pacchetti non si possono rimuovere.
- Per ogni file è indicato perché è stato associato all’app. I dati che potrebbero esistere solo su questo Mac, come messaggi, segnalibri o macchine virtuali, sono elencati ma non selezionati. Dopo la disinstallazione, fai clic su **{{Put Back}}** nella stessa finestra o in **{{Update History}}** per ripristinare i file finché non svuoti il Cestino. Un’app rimossa da Homebrew va installata di nuovo.

## Da dove arrivano gli aggiornamenti
- **Gestori di pacchetti**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts ed estensioni di VS Code. Le app di Setapp, pip, Nix e conda sono solo elencate e lasciate ai loro strumenti.
- **App scaricate dal web**: il feed di aggiornamento dell’app (Sparkle o Electron), il server del produttore, le ricette della community di OpenUpdater (sincronizzate una volta al giorno), le regole di Installomator e i dati di Homebrew Cask.
- **App fatte da te** nella cartella scelta in {{Settings}} › {{Sources}} › {{Self-made apps folder}}: confrontate con la cartella del codice sorgente e con le release su GitHub, Gitee, Codeberg, GitLab e siti simili, poi ricompilate dal sorgente.
- Un’origine senza nulla di installato resta spenta e si accende da sola quando compare qualcosa.

## Impostazioni
- **{{Style}}**: nove aspetti per le finestre di Stackvane. **{{Native}}** (predefinito) segue la modalità chiara o scura e il colore di accento del Mac, come il Finder.
- **{{General}}**: lingua, avvio al login e assistente dei permessi.
- **{{Update Checks}}**: frequenza dei controlli, controllo all’avvio, notifiche, installazione automatica degli aggiornamenti minori degli strumenti di sviluppo (disattivata di default), dipendenze di Homebrew e sincronizzazione delle ricette della community.
- **{{Sources}}**: disattiva un’origine per toglierla dall’elenco, dal numero di aggiornamenti e dalla luce.
- **{{Update History}}**: cosa è stato aggiornato e quando.

## Permessi
- L’assistente dei permessi si apre al primo avvio. In seguito aprilo da **{{Settings}} › {{General}} › {{Permissions…}}**.
- **{{App Management}}** permette a Stackvane di sostituire le app durante l’aggiornamento. **{{Automation}}** gli permette di chiudere le app prima di aggiornarle. Le **{{Notifications}}** ti avvisano dei nuovi aggiornamenti.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- Ogni pulsante apre la pagina giusta di Impostazioni di Sistema. Quando un permesso è attivo compare un **{{Enabled}}** verde.

## Suggerimenti
- Se hai effettuato l’accesso alla CLI di GitHub (`gh`), Stackvane usa quell’accesso per i controlli su GitHub, consentendo molti più controlli all’ora.
- Hai trovato un problema? Usa **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**.
