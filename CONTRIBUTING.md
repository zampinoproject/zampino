# Metterci le mani

Servono Xcode 26 o successivo e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cp Config/Locale.esempio.xcconfig Config/Locale.xcconfig   # e scrivici il tuo team
xcodegen generate
open Zampino.xcodeproj
```

`Mac/` è l'app della barra dei menu, `iPhone/` quella per iPhone, che non distribuiamo più, `Comune/` quello che si dicono, `Ponte/` il collegamento da fuori casa, `Web/` la versione per il browser. Per guardarla con un Mac inventato basta un server qualsiasi in quella cartella e `?finto=plancia` nell'indirizzo.

Il codice è pubblico perché tutti possano controllarlo, ma non è libero: leggi la [licenza](LICENSE). Se proponi una modifica, accetti che entri in Zampino e che Zampino la distribuisca con la sua licenza.

Tre regole:

- I testi per chi usa l'app stanno in italiano e in inglese, nei cataloghi `*.xcstrings`. Frasi corte.
- Comandando dal telefono, sul Mac non deve mai comparire una richiesta di permesso.
- Nel codice, nelle foto e nei video non entrano nomi, email, percorsi o schermi veri di qualcuno.

Hai un'idea o qualcosa non va? [Raccontalo](https://github.com/zampinoproject/zampino/issues). I problemi di sicurezza invece [in privato](SECURITY.md).
