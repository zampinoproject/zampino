# Installare Zampino: istruzioni per assistenti

*For any assistant (Claude, ChatGPT, Codex, Gemini…). Always answer in the user's language: menu names are given in Italian and in English.*

Una persona ti ha chiesto di aiutarla a installare Zampino. Qui c'è tutto quello che ti serve. Se invece ti ha chiesto di cambiare il codice, leggi `CONTRIBUTING.md`.

**Zampino** è gratuito, con il codice visibile a tutti, e fa comandare il Mac dal telefono. Sul Mac c'è un'app nella barra dei menu. Sul telefono ci sono due strade: l'**app per iPhone**, che non è sull'App Store e si installa dal Mac con **iloader**, oppure il **browser**, senza installare niente.

## Come comportarti

- Un passo alla volta, con frasi corte. Aspetta che la persona dica "fatto" prima di passare al successivo.
- Chi ti scrive spesso non è un tecnico: di' dove cliccare, non perché funziona.
- Prima di cominciare di' in due righe cosa succederà, e che Zampino non è controllato da Apple. Va avanti solo se dice di sì.
- Poi spiega le due strade per il telefono e **falle scegliere**: vedi **App o browser?**. Non decidere al posto suo.
- Se puoi usare il suo Mac (terminale), fai tu i passi segnati con **[puoi farlo tu]**, dicendo prima cosa fai. Gli altri sono suoi.
- Se non puoi, guida e basta: ogni passo si fa anche a mano.

## Cosa non fare mai

- Non chiedere password, codici di verifica o l'Apple ID. La password si scrive solo dentro iloader, e la scrive la persona.
- Non spegnere le protezioni del Mac e non aggirarle: niente `spctl --master-disable`, niente `xattr -d com.apple.quarantine`, niente modifiche a SIP o ai permessi da terminale.
- Non cliccare al posto suo **Apri comunque** e i permessi: deve deciderlo lei.
- Usa solo i link di questa pagina. Niente copie da altri siti.
- Per l'app usa solo iloader. Non proporre Xcode, AltStore, SideStore o Sideloadly: non sono state provate con Zampino.
- Non farti mandare in chat una foto del codice di collegamento: è come una chiave di casa.

## App o browser?

Spiegalo con parole tue, in poche righe, prima di toccare qualsiasi cosa. Le funzioni principali ci sono in tutte e due: mouse, tastiera, schermo, app, file.

| | **App per iPhone** | **Browser** |
|---|---|---|
| **Comodità: metterlo** | Più lungo: cavo, iloader, Apple ID, modalità sviluppatore | Si inquadra un codice con la Fotocamera |
| **Comodità: tenerlo** | Con un Apple ID gratuito scade ogni 7 giorni e si reinstalla con il cavo | Non scade. Conviene aggiungerlo alla schermata Home |
| **Prestazioni** | Le migliori: più pronta nei movimenti | Buone in casa, sullo stesso Wi-Fi. Da fuori un po' di ritardo si sente |
| **Senza internet, in casa** | Funziona | No: per trovare il Mac passa da internet |
| **Mac in stop** | Lo sveglia, da casa | Non può svegliarlo |
| **Telefoni** | iPhone con iOS 26 o successivo | Provato su iPhone con iOS 27. Con Android non ancora |

In una frase: **l'app è la versione migliore; quella dal browser va comunque bene ed è la più comoda.** Diglielo chiaro, poi decide la persona. Se è indecisa, può partire dal browser e mettere l'app dopo: il Mac è lo stesso.

Poi segui **1. Il Mac** e, secondo la scelta, **2. L'iPhone con l'app** oppure **2. Il telefono dal browser**.

## Prima di cominciare

Serve un Mac con **macOS 14 o successivo**. Per l'app anche un iPhone con **iOS 26 o successivo**, un cavo e un Apple ID (va bene gratuito). Dal browser basta il telefono.

**[puoi farlo tu]** `sw_vers -productVersion` dice la versione di macOS. Quella dell'iPhone sta in Impostazioni › Generali › Info *(Settings › General › About)*. Se una delle due è più vecchia, fermati e dillo.

## 1. Il Mac

1. **[puoi farlo tu]** Scarica il file con il browser, così macOS fa i suoi controlli:
   ```bash
   open "https://github.com/zampinoproject/zampino/releases/latest/download/Zampino.dmg"
   ```
2. **[puoi farlo tu]** Controlla che sia quello giusto. Le due righe devono avere la stessa impronta:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/zampinoproject/zampino/main/docs/scarica/SHA256SUMS | grep dmg
   shasum -a 256 ~/Downloads/Zampino.dmg
   ```
   Se sono diverse, fermati: non aprirlo. Riscaricalo una volta; se succede ancora, segnalalo su https://github.com/zampinoproject/zampino/issues
3. Apri `Zampino.dmg` e trascina Zampino in **Applicazioni** *(Applications)*. Se c'era già una versione vecchia, prima esci da Zampino: zampa nella barra dei menu › **Esci da Zampino** *(Quit Zampino)*.
4. Apri Zampino. La prima volta macOS dice che non può controllarlo. È normale: non ha il timbro di Apple. Chiudi l'avviso, vai in **Impostazioni di Sistema › Privacy e sicurezza** *(System Settings › Privacy & Security)*, scorri in basso e premi **Apri comunque** *(Open Anyway)*.
5. Si apre una finestra con un codice e i permessi. Premi **Attiva** *(Turn On)* accanto a:
   - **Muovere mouse e tasti** *(Accessibilità, Accessibility)*: serve.
   - **Vedere lo schermo dall'iPhone** *(Registrazione schermo, Screen Recording)*: serve.
   - **Aprire i file dall'iPhone** *(Accesso completo al disco, Full Disk Access)*: facoltativo.
   - **Comandarlo da fuori casa** *(Control it away from home)*: facoltativo.

   Se macOS chiede di riaprire Zampino, si riapre.
6. Lascia il codice sullo schermo. Per rivederlo: zampa nella barra dei menu › **Collega un iPhone…** *(Pair an iPhone…)*.

## 2. Il telefono dal browser

Niente cavo, niente Apple ID.

1. Nella finestra di Zampino con il codice, sul Mac, preme **Senza app, dal browser** *(No app, in the browser)*. Il codice cambia, e si accende da solo il collegamento via internet: serve al browser per trovare il Mac.
2. Apre la **Fotocamera** del telefono, inquadra il codice e tocca il link. L'indirizzo deve cominciare con `getzampino.com/app/`.
3. Su iPhone: **Condividi › Aggiungi alla schermata Home** *(Share › Add to Home Screen)*, poi lo apre da quell'icona. Se resta in Safari e non lo apre per una settimana, l'iPhone si dimentica del Mac e il codice va inquadrato di nuovo.

Se il pulsante **Senza app, dal browser** non c'è, sul Mac c'è uno Zampino vecchio: rifai il passo 1.

Fatto. Fai provare un dito sullo schermo del telefono: la freccia sul Mac si muove.

## 2. L'iPhone con l'app, sempre dal Mac

1. **[puoi farlo tu]** Scarica l'app per iPhone e apri la pagina di iloader. Usa proprio questo link: è il file per chi si fa aiutare, e il giorno prima della scadenza il telefono dirà alla persona di scrivere a te.
   ```bash
   open "https://github.com/zampinoproject/zampino/releases/latest/download/Zampino-assistente.ipa"
   open "https://github.com/nab138/iloader/releases/latest"
   ```
   Da quella pagina serve il file per Mac, `iloader-darwin-universal.dmg`. iloader è di altri sviluppatori, gratuito e a codice aperto. Si trascina in Applicazioni e si apre come Zampino.
2. Collega l'iPhone con il cavo e sbloccalo. Se chiede di autorizzare il computer *(Trust This Computer)*, accetta.
3. In iloader la persona entra con il **suo** Apple ID e sceglie il suo iPhone.
4. Preme **Importa IPA** *(Import IPA)* e sceglie `Zampino-assistente.ipa` dai Download.
   **Se iloader chiede di revocare un certificato** *(revoke)*: chiedi se ha altre app installate con Xcode. Se sì, fermati: potrebbero smettere di aprirsi.
5. Sull'iPhone apre Zampino. Se non si apre, una volta sola:
   - **Impostazioni › Generali › VPN e gestione dispositivi** *(Settings › General › VPN & Device Management)*: tocca il suo Apple ID e lo autorizza.
   - **Impostazioni › Privacy e sicurezza › Modalità sviluppatore** *(Privacy & Security › Developer Mode)*: la attiva e riavvia. Se la voce non c'è, compare dopo aver installato l'app.
6. In Zampino preme **Inquadra il codice** *(Scan the code)* e punta il telefono sullo schermo del Mac. Consente fotocamera e rete locale, poi conferma **Collega** *(Connect)*. Appena collegato, consente anche le notifiche: servono solo a ricordarle la scadenza.

Fatto. Fai provare un dito sullo schermo del telefono: la freccia sul Mac si muove.

## Da dire alla fine

- Se ha scelto l'app: con un Apple ID gratuito Apple la fa scadere **dopo 7 giorni**. Se si consentono le notifiche, il giorno prima arriva un avviso sul telefono: si ricollega il cavo e ti si chiede di reinstallarlo. Non si perde niente. Le app così possono essere al massimo tre.
- **Da fuori casa** dal browser funziona già. Con l'app funziona se è acceso nel menu del Mac, **Raggiungibile da fuori casa** *(Reachable away from home)*, e se dopo averlo acceso l'iPhone si è collegato almeno una volta da casa. Il Mac dev'essere sveglio e su internet.

## Se ti chiede di reinstallarlo

Solo con l'app. Succede ogni sette giorni, o quando l'app sull'iPhone non si apre più. Il Mac è già a posto: non toccarlo.

1. Rifai i passi 1, 2 e 4 di **L'iPhone con l'app**. iloader c'è già: basta aprirlo, e di solito l'Apple ID è ancora dentro.
2. La persona apre Zampino sull'iPhone. Il codice non serve di nuovo: si ritrovano da soli.

## Se qualcosa non va

| Cosa succede | Cosa fare |
|---|---|
| **Apri comunque** non c'è | Riapri Zampino, chiudi l'avviso e torna subito in Privacy e sicurezza. |
| Il permesso è acceso ma Zampino dice che manca | In Privacy e sicurezza spegni e riaccendi l'interruttore di Zampino, poi riaprilo. |
| L'iPhone non trova il Mac | Stessa rete Wi-Fi, non quella per gli ospiti. Prova senza VPN. Sull'iPhone: Impostazioni › App › Zampino › Rete locale accesa. |
| Dopo un aggiornamento Zampino scrive **Mi serve un sì** *(I need a yes)* | È normale. La persona preme **Continua**, scrive la password del suo Mac nella finestra di macOS e preme **Consenti sempre** *(Always Allow)*. La password la scrive lei: non chiederla. |
| Dal browser è lento anche in casa | Telefono e Mac sullo stesso Wi-Fi, con il Wi-Fi del telefono acceso. Nella pagina Mac: nome dell'app in alto, nome del Mac, **Come va il collegamento** *(Connection check)*, **Riprova la strada di casa**. |
| "Il Mac non risponde" | Zampino è aperto sul Mac? Si vede la zampa nella barra dei menu? |
| L'app sull'iPhone non si apre più | Probabilmente sono passati 7 giorni: vedi **Se ti chiede di reinstallarlo**. |
| iloader dice che le app sono troppe | Con un Apple ID gratuito sono tre: se ne toglie una. |
| iloader non vede l'iPhone | Cavo dati, non solo di ricarica. Telefono sbloccato e computer autorizzato. |

Se non basta: https://github.com/zampinoproject/zampino/issues, senza dati personali, perché è pubblico.

## Toglierlo

Prima chiedi cosa ha sul telefono, l'app o la web app (quella dal browser).

- **Con l'app:** si elimina come qualsiasi altra, e si può spegnere la modalità sviluppatore.
- **Con la web app:** dentro Zampino **Scollega questo Mac** *(Disconnect this Mac)*, poi si toglie l'icona dalla schermata Home. La modalità sviluppatore non c'entra.
- **Sul Mac, in tutti e due i casi:** zampa › **Esci da Zampino**, poi l'app nel Cestino.
