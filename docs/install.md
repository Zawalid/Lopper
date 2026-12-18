# Installing Lopper

Lopper needs **macOS 14 (Sonoma) or later** and **git** on your path. Git comes with the Xcode command line tools:
`xcode-select --install`. The GitHub CLI (`gh`) is optional; with it Lopper can tell when a branch was merged through
a pull request.

## Download (recommended)

1. Open the [latest release](https://github.com/Zawalid/Lopper/releases/latest) and download `Lopper-<version>.dmg`.
2. Open the DMG and drag **Lopper** onto **Applications**.
3. Open Lopper from Applications. macOS checks it and opens it, as with any app you download.

You can check the download against the `Lopper-<version>.dmg.sha256` file on the same page:

```bash
shasum -a 256 -c Lopper-0.1.0.dmg.sha256
```

## The first launch

Since version 0.6.4 Lopper is signed with a Developer ID and notarized by Apple, so macOS opens it without extra steps.
You may see the usual "downloaded from the Internet" question the first time; choose **Open**.

Versions 0.6.2 and earlier were not signed that way. If you still have one of those, macOS blocks the first launch
("Apple could not verify Lopper is free of malware"). Update to a newer version, or confirm it once:

1. Open Lopper from Applications. When the warning appears, click **Done**. Do not choose Move to Trash.
2. Open **System Settings**, then **Privacy & Security**, and scroll down to the Security section. Click **Open Anyway**,
   confirm with your password or Touch ID, then **Open**.

Lopper is open source, so you can also read exactly what it does or build it yourself.

## Homebrew

```bash
brew install --cask zawalid/lopper/lopper
```

The cask installs the same notarized app as the download. Upgrade with `brew upgrade --cask lopper`.

## Build from source

You need Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
git clone https://github.com/Zawalid/Lopper.git
cd Lopper
scripts/build-app.sh      # build/Lopper.app
scripts/make-dmg.sh       # build/Lopper.dmg (optional)
```

Drag `build/Lopper.app` to Applications. A build from source is ad hoc signed on your own machine, so it opens without
any confirmation.

## Updating

Lopper can update itself. In Settings, General, turn on "Check for updates automatically", or choose Lopper, Check for
Updates… at any time. It shows you what is new and installs nothing until you press Install Update. An update installed
this way does not normally ask you to confirm the app again. See [updates.md](updates.md) for exactly what is checked.

You can also download the new DMG and replace the app, or run `brew upgrade --cask lopper`. Your settings and your undo
history are kept between versions.

## Uninstalling

Quit Lopper and move it to the Trash. To remove its data as well:

```bash
rm -r ~/Library/Application\ Support/Lopper
defaults delete com.zawalid.lopper
```

Folders Lopper moved to the Trash are still in the Trash until you empty it. Branches it removed stay restorable from
History for 30 days, so restore anything you want back before you uninstall.

## Where Lopper keeps things

| What | Where |
|---|---|
| Settings | `~/Library/Application Support/Lopper/settings.json` |
| Undo history | `~/Library/Application Support/Lopper/undo-log.jsonl` |
| Preferences (appearance, menu bar, digest) | `~/Library/Preferences/com.zawalid.lopper.plist` |

Lopper never sends any of this anywhere.
