# Installare Zampino: istruzioni per assistenti

*For any assistant (Claude, ChatGPT, Codex, Gemini…). Always answer in the user's language: menu names are given in Italian and in English.*

Una persona ti ha chiesto di aiutarla a installare Zampino. Qui c'è tutto quello che ti serve. Se invece ti ha chiesto di cambiare il codice, leggi `CONTRIBUTING.md`.

**Zampino** è gratuito, con il codice visibile a tutti, e fa comandare il Mac dal telefono. Sul Mac c'è un'app nella barra dei menu. Sul telefono non si installa niente: si inquadra un codice e Zampino si apre nel browser.

## Come comportarti

- Un passo alla volta, con frasi corte. Aspetta che la persona dica "fatto" prima di passare al successivo.
- Chi ti scrive spesso non è un tecnico: di' dove cliccare, non perché funziona.
- Prima di cominciare di' in due righe cosa succederà, e che Zampino non è controllato da Apple. Va avanti solo se dice di sì.
- Se puoi usare il suo Mac (terminale), fai tu i passi segnati con **[puoi farlo tu]**, dicendo prima cosa fai. Gli altri sono suoi.
- Se non puoi, guida e basta: ogni passo si fa anche a mano.

## Cosa non fare mai

- Non chiedere password o codici di verifica, e non chiedere l'Apple ID: non serve. Se macOS vuole la password del Mac, la scrive la persona nella finestra di macOS.
- Non spegnere le protezioni del Mac e non aggirarle: niente `spctl --master-disable`, niente `xattr -d com.apple.quarantine`, niente modifiche a SIP o ai permessi da terminale.
- Non cliccare al posto suo **Apri comunque** e i permessi: deve deciderlo lei.
- Usa solo i link di questa pagina. Niente copie da altri siti.
- Non farti mandare in chat una foto del codice di collegamento: è come una chiave di casa.

## Prima di cominciare

Serve un Mac con **macOS 14 o successivo**, un telefono e internet. È provato su iPhone con iOS 27; con Android non ancora: dillo, se ne ha uno.

**[puoi farlo tu]** `sw_vers -productVersion` dice la versione di macOS. Se è più vecchia, fermati e dillo.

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

   Se macOS chiede di riaprire Zampino, si riapre.
6. Lascia il codice sullo schermo. Per rivederlo: zampa nella barra dei menu › **Collega un iPhone…** *(Pair an iPhone…)*.

## 2. Il telefono

1. Apre la **Fotocamera** del telefono, inquadra il codice sul Mac e tocca il link. L'indirizzo deve cominciare con `getzampino.com/app/`. Poi preme **Collega** *(Connect)*.
2. Su iPhone: **Condividi › Aggiungi alla schermata Home** *(Share › Add to Home Screen)*, poi lo apre da quell'icona. Se resta in Safari e non lo apre per una settimana, l'iPhone si dimentica del Mac e il codice va inquadrato di nuovo.

Se sopra il codice c'è la scelta **Senza app, dal browser** *(No app, in the browser)*, sul Mac c'è uno Zampino vecchio: la prema, oppure rifai il passo 1.

Fatto. Fai provare un dito sullo schermo del telefono: la freccia sul Mac si muove.

## Da dire alla fine

- **Da fuori casa** funziona già, anche con i dati del telefono. Il Mac dev'essere sveglio e su internet.
- Zampino non riaccende un Mac spento e non sveglia un Mac in stop. Se serve da lontano, prima di uscire lo si tiene sveglio con il timer, dal telefono o dal menu della zampa.

## Se ha ancora l'app per iPhone

C'era un'app da installare con il cavo, da rifare ogni sette giorni. Non la proponiamo più. Se scade, non reinstallarla: falle collegare il telefono come nel passo 2, poi si elimina l'app.

## Se qualcosa non va

| Cosa succede | Cosa fare |
|---|---|
| **Apri comunque** non c'è | Riapri Zampino, chiudi l'avviso e torna subito in Privacy e sicurezza. |
| Il permesso è acceso ma Zampino dice che manca | In Privacy e sicurezza spegni e riaccendi l'interruttore di Zampino, poi riaprilo. |
| Il telefono non trova il Mac | Il Mac è sveglio e su internet? Nel menu della zampa **Raggiungibile da fuori casa** *(Reachable away from home)* dev'essere acceso: il telefono passa da lì anche in casa. Prova senza VPN. |
| Dopo un aggiornamento Zampino scrive **Mi serve un sì** *(I need a yes)* | È normale. La persona preme **Continua**, scrive la password del suo Mac nella finestra di macOS e preme **Consenti sempre** *(Always Allow)*. La password la scrive lei: non chiederla. |
| È lento anche in casa | Telefono e Mac sullo stesso Wi-Fi, con il Wi-Fi del telefono acceso. Nella pagina Mac: nome dell'app in alto, nome del Mac, **Come va il collegamento** *(Connection check)*, **Riprova la strada di casa**. |
| "Il Mac non risponde" | Zampino è aperto sul Mac? Si vede la zampa nella barra dei menu? |

Se non basta: https://github.com/zampinoproject/zampino/issues, senza dati personali, perché è pubblico.

## Toglierlo

- **Dal telefono:** dentro Zampino **Scollega questo Mac** *(Disconnect this Mac)*, poi si toglie l'icona dalla schermata Home.
- **Dal Mac:** zampa › **Esci da Zampino**, poi l'app nel Cestino.
