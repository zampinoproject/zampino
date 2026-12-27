# Metterci le mani

Servono Xcode 26 o successivo e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cp Config/Locale.esempio.xcconfig Config/Locale.xcconfig   # e scrivici il tuo team
xcodegen generate
open Zampino.xcodeproj
```

`Mac/` è l'app della barra dei menu, `iPhone/` quella del telefono, `Comune/` quello che si dicono, `Ponte/` il collegamento da fuori casa.

Hai un'idea o qualcosa non va? [Raccontalo](https://github.com/zampinoproject/zampino/issues). I problemi di sicurezza invece [in privato](SECURITY.md).
