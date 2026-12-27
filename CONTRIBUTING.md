# Metterci le mani

Servono Xcode 26 o successivo e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cp Config/Locale.esempio.xcconfig Config/Locale.xcconfig   # e scrivici il tuo team
xcodegen generate
open Zampino.xcodeproj
```

`Mac/` è l'app della barra dei menu, `iPhone/` quella del telefono, `Comune/` quello che si dicono, `Ponte/` il collegamento da fuori casa.

Tre regole:

- I testi per chi usa l'app stanno in italiano e in inglese, nei cataloghi `*.xcstrings`. Frasi corte.
- Comandando dal telefono, sul Mac non deve mai comparire una richiesta di permesso.
- Nel codice, nelle foto e nei video non entrano nomi, email, percorsi o schermi veri di qualcuno.

Hai un'idea o qualcosa non va? [Raccontalo](https://github.com/zampinoproject/zampino/issues). I problemi di sicurezza invece [in privato](SECURITY.md).
