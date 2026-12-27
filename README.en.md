<p align="center"><img src="Materiali/icona.png" width="128" alt="Zampino's icon: a cat's paw on orange"></p>
<h1 align="center">Zampino</h1>
<p align="center"><b>Your Mac, in your hand.</b><br>Your iPhone becomes the remote for your Mac. Free, no account, no ads.</p>
<p align="center">
  <a href="docs/scarica/Zampino.dmg?raw=true"><b>Download for Mac</b></a> ·
  <a href="docs/scarica/Zampino.ipa?raw=true"><b>Download for iPhone</b></a> ·
  <a href="#installation">How to install</a> ·
  <a href="README.md">Italiano</a>
</p>

<p align="center">
  <img src="Materiali/foto/plancia-en.webp" width="24%" alt="The Dash">
  <img src="Materiali/foto/schermo-en.webp" width="24%" alt="The Mac's screen above the trackpad">
  <img src="Materiali/foto/app-en.webp" width="24%" alt="The Mac's apps">
  <img src="Materiali/foto/file-en.webp" width="24%" alt="The Mac's files">
</p>

## What it does

Zampino (Italian for "little paw") is two apps that talk to each other: one lives in the Mac's menu bar, the other on your iPhone. Scan a code once, then they find each other on their own.

- **Trackpad.** The whole iPhone screen is a trackpad: tap to click, two fingers scroll, three switch desktops. Slide along the edges for volume and brightness.
- **Keyboard.** Tap a text field on the Mac and the iPhone keyboard comes up by itself, with the text that's already there.
- **Live screen.** See the Mac's screen, tap it, zoom in. Turn the phone sideways and it gets bigger.
- **Dash.** Battery, heat, memory, storage, music, volume, brightness and the actions you use most, in the order you like.
- **Apps.** Open them and, with a long press, hide them, quit them or arrange their windows.
- **Files.** Browse the Mac, download to the iPhone, send from the phone, move things, make folders. Screenshots land on your phone.
- **How the Mac is doing.** What slows it down and what can go. You decide.
- **Awake or off.** Keep it awake with a timer, put it to sleep, shut it down. It can turn itself off if left closed and unplugged.

One iPhone can control several Macs, and one Mac can have several iPhones. Available in English and Italian.

<p align="center">
  <img src="Materiali/foto/mac-en.webp" width="24%" alt="The trackpad">
  <img src="Materiali/foto/comesta-en.webp" width="24%" alt="How the Mac is doing">
  <img src="Materiali/foto/spento-en.webp" width="24%" alt="Awake or off">
</p>

## What you need

| | |
|---|---|
| **Mac** | macOS 14 or later, Apple chip or Intel |
| **iPhone** | iOS 26 or later |
| **Network** | the same Wi-Fi for both |
| **To install on the iPhone** | a cable, an Apple ID (a free one is enough) and [iloader](https://github.com/nab138/iloader) |

Tested with macOS 27 on an Apple chip and with iOS 27. It hasn't been tested yet on macOS 14 and 15 or on Intel Macs: if you try it, [tell us how it went](../../issues).

## Installation

### 1. On the Mac

1. Download [**Zampino.dmg**](docs/scarica/Zampino.dmg?raw=true), open it and drag Zampino to **Applications**.
2. Open Zampino. The first time macOS blocks it, because it doesn't come from the App Store and isn't notarized by Apple. Close the warning, go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**.
3. A window opens with a code and the permissions. Click **Turn On** next to:
   - **Move the mouse and type** (Accessibility)
   - **See the screen from iPhone** (Screen Recording)
   - **Open files from iPhone** (Full Disk Access), optional
4. Leave the code on screen. If you closed it: paw in the menu bar › **Pair an iPhone…**

### 2. On the iPhone

Zampino isn't on the App Store: you install it from the Mac with iloader, a free, open source tool. It takes a few minutes the first time, a few seconds after that.

1. Download [**Zampino.ipa**](docs/scarica/Zampino.ipa?raw=true) and [**iloader**](https://github.com/nab138/iloader/releases/latest).
2. Connect the iPhone to the Mac with the cable and unlock it. If it asks to trust the computer, accept.
3. Open iloader, sign in with your Apple ID and choose your iPhone.
4. Click **Import IPA** and pick `Zampino.ipa`.
5. Open Zampino on the iPhone. If it doesn't start, sort out these two things, just once:
   - **Settings › General › VPN & Device Management**: tap your Apple ID and trust it.
   - **Settings › Privacy & Security › Developer Mode**: turn it on and restart. Apple requires it for any app installed this way. If it isn't listed, it shows up after the app is installed.
6. Tap **Scan the code** and point the phone at the Mac's screen. Allow the camera and the local network: they're needed to read the code and find the Mac.

If iloader asks to **revoke a certificate** and you have other apps installed with Xcode, stop: they might no longer open.

### Every 7 days

With a free Apple ID, Apple makes these apps expire after 7 days, and allows three at most at the same time. Zampino tells you when it's almost time: plug the cable back in and repeat steps 3 and 4, without deleting the app.

## Privacy

The iPhone only talks to your Mac, on your network, over an encrypted connection. Each phone has its own key, and you can unpair it from the Mac whenever you like. No servers, accounts or analytics. The only thing that goes out is a daily check on getzampino.com for a new version: turn it off in the menu, under **Check for Updates**.

The code you scan is like a house key: don't send it to anyone.

## What it doesn't do

It doesn't work away from home, and it can't turn on a Mac that is fully off: it can only wake one that's asleep.

## Build it yourself

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cp Config/Locale.esempio.xcconfig Config/Locale.xcconfig   # then write your team in it
xcodegen generate
open Zampino.xcodeproj
```

`Mac/` is the menu bar app, `iPhone/` the phone app, `Comune/` what they say to each other. `Strumenti/distribuisci.sh` makes the DMG and the IPA. Code and comments are in Italian.

## License

[MIT](LICENSE): use it, change it, give it away.
