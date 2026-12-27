<p align="center"><img src="Materiali/icona.png" width="128" alt="L'icona di Zampino: una zampa di gatto su fondo arancione"></p>
<h1 align="center">Zampino</h1>
<p align="center"><b>Il tuo Mac, in mano.</b><br>L'iPhone diventa il telecomando del Mac. Gratis, senza account, senza pubblicità.</p>
<p align="center">
  <a href="docs/scarica/Zampino.dmg?raw=true"><b>Scarica per Mac</b></a> ·
  <a href="docs/scarica/Zampino.ipa?raw=true"><b>Scarica per iPhone</b></a> ·
  <a href="#installazione">Come si installa</a> ·
  <a href="README.en.md">English</a>
</p>

<p align="center">
  <img src="Materiali/foto/plancia-it.webp" width="24%" alt="La Plancia">
  <img src="Materiali/foto/schermo-it.webp" width="24%" alt="Lo schermo del Mac sopra al trackpad">
  <img src="Materiali/foto/app-it.webp" width="24%" alt="Le app del Mac">
  <img src="Materiali/foto/file-it.webp" width="24%" alt="I file del Mac">
</p>

## Cosa fa

Zampino sono due app che si parlano: una sta nella barra dei menu del Mac, l'altra sull'iPhone. Inquadri un codice una volta sola, poi si trovano da sole.

- **Trackpad.** Tutto lo schermo dell'iPhone è un trackpad: un tocco è un clic, due dita scorrono, tre cambiano scrivania. Scorrendo sui bordi regoli volume e luminosità.
- **Tastiera.** Tocchi un campo di testo sul Mac e la tastiera dell'iPhone esce da sola, con quello che c'è già scritto.
- **Schermo dal vivo.** Vedi lo schermo del Mac, lo tocchi, lo ingrandisci. Girando il telefono si allarga.
- **Plancia.** Batteria, calore, memoria, spazio, musica, volume, luminosità e i comandi che usi di più, da mettere in ordine come vuoi.
- **App.** Aprile e, tenendo premuto, nascondile, chiudile o disponi le finestre.
- **File.** Sfoglia il Mac, scarica sull'iPhone, manda dal telefono, sposta, crea cartelle. Le foto dello schermo arrivano sul telefono.
- **Come sta il Mac.** Cosa lo rallenta e cosa si può buttare. Decidi tu.
- **Sveglio o spento.** Tienilo sveglio con un timer, mettilo in stop, spegnilo. Può spegnersi da solo se resta chiuso senza corrente.

Un iPhone può comandare più Mac, e un Mac può avere più iPhone. È in italiano e in inglese.

<p align="center">
  <img src="Materiali/foto/mac-it.webp" width="24%" alt="Il trackpad">
  <img src="Materiali/foto/comesta-it.webp" width="24%" alt="Come sta il Mac">
  <img src="Materiali/foto/spento-it.webp" width="24%" alt="Sveglio o spento">
</p>

## Cosa serve

| | |
|---|---|
| **Mac** | macOS 14 o successivo, chip Apple o Intel |
| **iPhone** | iOS 26 o successivo |
| **Rete** | la stessa rete Wi-Fi per tutti e due |
| **Per installare sull'iPhone** | un cavo, un Apple ID (basta quello gratuito) e [iloader](https://github.com/nab138/iloader) |

Provato con macOS 27 su chip Apple e con iOS 27. Su macOS 14 e 15 e sui Mac Intel non è ancora stato provato: se lo fai tu, [racconta com'è andata](../../issues).

## Installazione

### 1. Sul Mac

1. Scarica [**Zampino.dmg**](docs/scarica/Zampino.dmg?raw=true), aprilo e trascina Zampino in **Applicazioni**.
2. Apri Zampino. La prima volta macOS lo blocca, perché non passa dall'App Store e non è autenticato da Apple. Chiudi l'avviso, vai in **Impostazioni di Sistema › Privacy e sicurezza**, scorri in basso e premi **Apri comunque**.
3. Si apre una finestra con un codice e i permessi. Premi **Attiva** accanto a:
   - **Muovere mouse e tasti** (Accessibilità)
   - **Vedere lo schermo dall'iPhone** (Registrazione schermo)
   - **Aprire i file dall'iPhone** (Accesso completo al disco), facoltativo
4. Lascia il codice sullo schermo. Se l'hai chiuso: zampa nella barra dei menu › **Collega un iPhone…**

### 2. Sull'iPhone

Zampino non è sull'App Store: si installa dal Mac con iloader, un programma gratuito e a codice aperto. Ci vuole qualche minuto la prima volta, pochi secondi le altre.

1. Scarica [**Zampino.ipa**](docs/scarica/Zampino.ipa?raw=true) e [**iloader**](https://github.com/nab138/iloader/releases/latest).
2. Collega l'iPhone al Mac con il cavo e sbloccalo. Se chiede di autorizzare il computer, accetta.
3. Apri iloader, entra con il tuo Apple ID e scegli il tuo iPhone.
4. Premi **Importa IPA** e scegli `Zampino.ipa`.
5. Apri Zampino sull'iPhone. Se non parte, sistema queste due cose, una volta sola:
   - **Impostazioni › Generali › VPN e gestione dispositivi**: tocca il tuo Apple ID e autorizzalo.
   - **Impostazioni › Privacy e sicurezza › Modalità sviluppatore**: attivala e riavvia. Apple la chiede per qualsiasi app installata così. Se la voce non c'è, compare dopo aver installato l'app.
6. Premi **Inquadra il codice** e punta il telefono sullo schermo del Mac. Consenti la fotocamera e la rete locale: servono a leggere il codice e a trovare il Mac.

Se iloader chiede di **revocare un certificato** e hai altre app installate con Xcode, fermati: potrebbero smettere di aprirsi.

### Ogni 7 giorni

Con un Apple ID gratuito, Apple fa scadere queste app dopo 7 giorni, e ne permette al massimo tre insieme. Zampino ti avvisa quando manca poco: ricolleghi il cavo e rifai i passi 3 e 4, senza cancellare l'app.

## Privacy

L'iPhone parla solo con il tuo Mac, sulla tua rete, con una connessione cifrata. Ogni telefono ha la sua chiave, e dal Mac lo scolleghi quando vuoi. Niente server, account o statistiche. L'unica cosa che esce è un controllo al giorno su getzampino.com per sapere se c'è una versione nuova: si spegne dal menu, con **Cerca aggiornamenti**.

Il codice che inquadri è come una chiave di casa: non mandarlo a nessuno.

## Cosa non fa

Non funziona da fuori casa e non riaccende un Mac spento del tutto: può svegliarlo solo se è in stop.

## Costruirlo da sé

Servono Xcode 26 o successivo e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cp Config/Locale.esempio.xcconfig Config/Locale.xcconfig   # e scrivici il tuo team
xcodegen generate
open Zampino.xcodeproj
```

`Mac/` è l'app della barra dei menu, `iPhone/` quella del telefono, `Comune/` quello che si dicono. `Strumenti/distribuisci.sh` prepara DMG e IPA.

## Licenza

[MIT](LICENSE): usalo, cambialo, regalalo.
