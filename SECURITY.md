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
- Un link non può collegare da solo il telefono a un Mac: l'app chiede sempre conferma.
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

**How it works.** The pairing code holds a random 32-byte key, different for each phone, kept in the keychain of both devices. iPhone and Mac talk over TLS 1.2 with that key; from version 1.1 each connection also uses throwaway keys, so a key stolen tomorrow can't open what went through yesterday. Without the key the Mac doesn't answer. The connection from outside is off until you turn it on, and goes through a [bridge](Ponte/ponte.js) that forwards packets already encrypted and doesn't hold the key. A link can't pair your phone with a Mac by itself: the app always asks. No third-party libraries in the apps.

**The pairing code is a house key.** Whoever sees it can control your Mac: don't photograph it or send it to anyone.
