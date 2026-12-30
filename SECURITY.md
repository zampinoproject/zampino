# Sicurezza

*English below.*

Hai trovato un punto debole? **Non aprire una segnalazione pubblica.** Raccontacelo in privato:

- da GitHub, con [**Report a vulnerability**](https://github.com/zampinoproject/zampino/security/advisories/new)
- oppure scrivi a [app.zampino@gmail.com](mailto:app.zampino@gmail.com)

Di' cosa succede, come rifarlo e con quale versione. Non mandare password, chiavi o foto del tuo codice di collegamento. Zampino è un progetto personale: rispondiamo appena possiamo, e diciamo chi ha trovato il problema, se lo desidera. Chi cerca in buona fede, sui propri dispositivi, non ha niente da temere da noi.

Si corregge solo l'ultima versione.

## Com'è fatto

- Il codice che inquadri contiene una chiave casuale di 32 byte, diversa per ogni telefono. Resta nel portachiavi dei due dispositivi.
- iPhone e Mac parlano in TLS 1.2 con quella chiave. Con le versioni dalla 1.1 ogni collegamento usa anche chiavi usa e getta: chi rubasse la chiave domani non potrebbe leggere quello che è passato ieri.
- Senza la chiave il Mac non risponde. Dal menu si scollega un telefono e la sua chiave non vale più.
- Il collegamento da fuori casa è spento finché non lo accendi. Passa da un ponte ([`Ponte/`](Ponte/ponte.js)) che inoltra pacchetti già cifrati e non ha la chiave.
- Dal browser il telefono e il Mac si trovano sempre passando dal ponte, con chiavi nuove a ogni collegamento. In casa poi si parlano direttamente, e la pagina accetta solo il certificato del tuo Mac. La chiave resta nel browser, che la usa ma non la lascia copiare. Il codice inquadrato vale una volta.
- Con l'app gira il codice che hai installato. Dal browser gira la pagina che manda getzampino.com, quindi ti fidi anche di chi gestisce il sito. Il codice della pagina è in [`Web/`](Web), e quello che arriva si può confrontare.
- Un link non può collegare da solo il telefono a un Mac: l'app chiede sempre conferma.
- Le finestre con cui macOS chiede un permesso arrivano ai telefoni collegati. Zampino preme solo il tasto che scegli, e solo se la finestra è ancora quella che hai davanti. Non risponde mai da solo.
- Dalla 1.4 **Aggiorna** scarica il file dalle Release e lo installa solo se ha la stessa firma della copia che hai già. Parte solo se lo premi tu, sul Mac.
- Le app non usano librerie di altri.

**Il codice di collegamento è una chiave di casa.** Chi lo vede può comandare il tuo Mac: non fotografarlo e non mandarlo a nessuno.

## Controllare i file

Le impronte dei file da scaricare stanno in [`docs/scarica/SHA256SUMS`](docs/scarica/SHA256SUMS):

```bash
shasum -a 256 ~/Downloads/Zampino.dmg
```

---

# Security

Found a weak spot? **Please don't open a public issue.** Tell us privately, through [**Report a vulnerability**](https://github.com/zampinoproject/zampino/security/advisories/new) or at [app.zampino@gmail.com](mailto:app.zampino@gmail.com). Say what happens, how to reproduce it and which version you used. Never send passwords, keys or pictures of your pairing code. This is a personal project: we answer as soon as we can and credit whoever found the problem, if they wish. Good-faith research on your own devices is welcome. Only the latest version gets fixes.

**How it works.** The pairing code holds a random 32-byte key, different for each phone, kept in the keychain of both devices. iPhone and Mac talk over TLS 1.2 with that key; from version 1.1 each connection also uses throwaway keys, so a key stolen tomorrow can't open what went through yesterday. Without the key the Mac doesn't answer. The connection from outside is off until you turn it on, and goes through a [bridge](Ponte/ponte.js) that forwards packets already encrypted and doesn't hold the key. In the browser, phone and Mac always find each other through the bridge, with new keys for each connection; at home they then talk directly, and the page only accepts your Mac's certificate. The key stays in the browser, which can use it but won't let it be copied. The scanned code works once. With the app you run the code you installed; in the browser you run the page getzampino.com sends, so you also trust whoever runs the site. Its code is in [`Web/`](Web). A link can't pair your phone with a Mac by itself: the app always asks. No third-party libraries in the apps.

**From version 1.4.** The windows macOS uses to ask for a permission reach the connected phones. Zampino presses only the button you pick, and only if that window is still the one you're looking at. It never answers by itself. **Update** downloads the file from Releases and installs it only if it carries the same signature as the copy you already have. It starts only when you press it, on the Mac.

**The pairing code is a house key.** Whoever sees it can control your Mac: don't photograph it or send it to anyone.
