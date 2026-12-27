#!/bin/zsh
# Costruisce quello che si scarica dal sito: Zampino.dmg per il Mac e Zampino.ipa per l'iPhone.
# Finiscono in docs/scarica, che è la parte del sito da cui si scaricano; la versione in docs/versione.json.
# Con “iphone” rifà solo l'IPA: il DMG resta quello di prima, e chi ha il Mac a posto non deve aggiornarlo.
# Con “mac” rifà solo il DMG: l'IPA resta quella di prima, e chi ha l'iPhone a posto non deve reinstallarla.
# La firma del Mac sta fuori dal repository, in .privato/firma. È sempre la stessa: così, aggiornando,
# macOS riconosce Zampino e non richiede i permessi. Senza, si firma al volo (va bene per provare).
set -e; solo=$1
cd "${0:A:h}/.."; dove=$PWD/docs/scarica; mkdir -p $dove
t=$(mktemp -d); trap 'rm -rf $t' EXIT
xcodegen generate --quiet
uno=
if [[ $solo != iphone ]]; then
xcodebuild -project Zampino.xcodeproj -scheme ZampinoMac -configuration Release -destination 'generic/platform=macOS' ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES -derivedDataPath build/mac build -quiet & uno=$!
fi
due=
if [[ $solo != mac ]]; then
xcodebuild -project Zampino.xcodeproj -scheme Zampino -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES -derivedDataPath build/iphone build -quiet & due=$!
fi
[[ -z $uno ]] || wait $uno; [[ -z $due ]] || wait $due
fatti=(); [[ $solo == mac ]] || fatti+=(build/iphone/Build/Products/Release-iphoneos/Zampino.app); [[ $solo == iphone ]] || fatti+=(build/mac/Build/Products/Release/Zampino.app)

# Le tabelle di debug portano i percorsi di chi costruisce: qui non devono arrivare. Si guarda ogni byte,
# perché "strings" quelle tabelle le salta.
for a in $fatti; do
  if LC_ALL=C grep -rlaiE "/Users/|$(id -un)|ZAMPINO_[A-Z]" $a; then echo "Dentro $a c'è roba di questo computer: mi fermo."; exit 1; fi
done

# Mac
if [[ $solo != iphone ]]; then
ditto build/mac/Build/Products/Release/Zampino.app $t/Zampino.app; xattr -cr $t/Zampino.app
f=.privato/firma; chi=(--sign -)
if [[ -f $f/zampino.keychain-db ]]; then
  security unlock-keychain -p "$(<$f/parola)" $PWD/$f/zampino.keychain-db
  chi=(--keychain $PWD/$f/zampino.keychain-db --sign $(openssl x509 -in $f/c.pem -noout -fingerprint -sha1 | sed 's/.*=//; s/://g'))
fi
codesign --force --options runtime --timestamp=none --entitlements Mac/Zampino.entitlements $chi $t/Zampino.app
codesign --verify --strict $t/Zampino.app
mkdir $t/s; uv run -q --with pillow python3 Strumenti/sfondo.py $t/s
rm -f $dove/Zampino.dmg; uv run -q --with dmgbuild dmgbuild -s Strumenti/dmg.py -D app=$t/Zampino.app -D sfondo=$t/s/sfondo.png Zampino $dove/Zampino.dmg >/dev/null
fi

# iPhone: senza firma, la mette chi la installa con il suo Apple ID
if [[ $solo != mac ]]; then
mkdir $t/Payload; ditto build/iphone/Build/Products/Release-iphoneos/Zampino.app $t/Payload/Zampino.app
rm -f $dove/Zampino.ipa; (cd $t && zip -qry -X $dove/Zampino.ipa Payload)
# Lo stesso, con un'etichetta: è quello di AGENTS.md. Così il promemoria della scadenza dice di chiedere all'assistente.
mkdir -p $dove/assistente; rm -f $dove/assistente/Zampino.ipa
/usr/libexec/PlistBuddy -c 'Add :ZampinoDa string assistente' $t/Payload/Zampino.app/Info.plist
(cd $t && zip -qry -X $dove/assistente/Zampino.ipa Payload)
fi

numero() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' $1 }
prima() { sed -E "s/.*\"$1\": \"([^\"]+)\".*/\1/" docs/versione.json }
if [[ $solo == mac ]]; then i=$(prima iphone); else i=$(numero $t/Payload/Zampino.app/Info.plist); fi
if [[ $solo == iphone ]]; then m=$(prima mac); else m=$(numero $t/Zampino.app/Contents/Info.plist); fi
print -r -- "{ \"mac\": \"$m\", \"iphone\": \"$i\" }" > docs/versione.json
# Le impronte dei file: chi scarica può controllare che siano proprio questi.
(cd $dove && shasum -a 256 Zampino.dmg Zampino.ipa assistente/Zampino.ipa | tee SHA256SUMS); ls -lh $dove
print "Ora copia docs/versione.json anche nel sito (public/versione.json): è quello che legge l'app del Mac."
