# ClipStack

A multi-item clipboard for macOS. Copy as many things as you like, press **⌘⇧V**, and pick what to paste.

**[⬇ Download the latest release](https://github.com/vishalmaniya/clipstack/releases/latest)** · macOS 14+ · Apple Silicon

![ClipStack showing clipboard history with a code snippet in the preview pane](docs/screenshots/01-history.png)

## Screenshots

| | |
|---|---|
| ![Image preview](docs/screenshots/02-image-preview.png) | ![Searching history](docs/screenshots/03-search.png) |
| **Images too.** Screenshots and copied images are saved with a preview. | **Search as you type.** Results narrow with every key. |
| ![Pinned items](docs/screenshots/04-pinned.png) | ![Light mode with a link preview](docs/screenshots/05-light.png) |
| **Pin what you reuse.** Addresses, queries and snippets stay forever. | **Light and dark.** Follows your system appearance. |

<p align="center">
  <img src="docs/screenshots/06-settings.png" width="420" alt="ClipStack settings window">
  <br>
  <b>Settings:</b> change the shortcut, choose how much history to keep, and block apps.
</p>

## Features

- **Everything you copy is kept**: text, links, images and files, with the app it came from.
- **Search as you type** across your whole history.
- **Preview pane**: see the full text, image or file list before you paste.
- **⌘1–9** to paste one of the top nine items instantly.
- **Pin** things you paste often (test accounts, commands, snippets). Pinned items are never deleted.
- **Paste Queue**: copy A, B and C, then each ⌘V pastes the next one in order. Great for filling in forms.
- **Plain-text paste** with ⇧↩ removes the formatting.
- **Private by default**: password manager copies are never saved, you can block more apps, old items are deleted after 30 days, and history never leaves your Mac.

It runs in the menu bar, with no Dock icon. Requires macOS 14 or later.

## Install

### From a zip someone shared

1. Unzip it and drag **ClipStack.app** into **Applications**.
2. The app isn't notarized by Apple, so macOS blocks the first open. Run this once in Terminal:
   ```bash
   xattr -dr com.apple.quarantine /Applications/ClipStack.app
   ```
   Or right-click the app, choose **Open**, then choose **Open** again.
3. Open ClipStack. The Settings window appears; click **Open Settings** and turn on ClipStack under **Privacy & Security › Accessibility**.

### From source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```bash
make install    # builds, copies to /Applications and opens it
```

Other targets: `make app` (build only, into `build/`), `make run`, `make zip` (creates `build/ClipStack.zip` to share), `make clean`.

## Using it

| Key | Action |
|---|---|
| **⌘⇧V** | Open or close the list (change it in Settings) |
| Type | Search |
| ↑ ↓ | Move the selection (⌘↑ / ⌘↓ jumps to the top or bottom) |
| ↩ | Paste the selected item |
| ⇧↩ | Paste as plain text (for files, pastes the paths) |
| ⌘↩ | Copy only, without pasting |
| ⌘1 – ⌘9 | Paste that item right away |
| ⌘P | Pin or unpin |
| ⌘⌫ | Delete from history |
| ⇥ / ⇧⇥ | Switch between All, Text, Links, Images, Files and Pinned |
| Esc | Clear the search, then close |

Double-click an item to paste it; right-click for more options. The menu bar icon also lists recent items and has **Paste Queue**, **Pause Saving Copies** and **Clear History**.

### Paste Queue

1. Click **Queue** in the list, or choose **Paste Queue** from the menu bar icon.
2. Copy items in the order you want to paste them. The menu bar shows how many are waiting.
3. Press ⌘V repeatedly: each press pastes the next item. The queue turns off when it's empty.

## Why it needs Accessibility access

macOS only lets an app type ⌘V into another app with Accessibility access. ClipStack uses it to:
- paste the item you choose into the app you're working in,
- notice your ⌘V presses during a Paste Queue,
- place the list next to your text cursor, if you turn that on.

ClipStack never logs keys. Without the permission it still works: it copies the item and you press ⌘V yourself.

**After updating or rebuilding** an ad-hoc signed copy, macOS may treat it as a new app. If pasting stops working, remove ClipStack from the Accessibility list and add it again. To avoid this, sign builds with a stable certificate: `SIGN_IDENTITY="Your Cert Name" make app`.

## Privacy

- History is saved to `~/Library/Application Support/ClipStack/`, readable only by your user account. Nothing is sent over the network.
- Copies that password managers mark as concealed or temporary are skipped, and so are copies made in 1Password, Bitwarden, Apple Passwords, Keychain Access, LastPass, Dashlane and KeePassXC.
- Add any other app under **Settings › Never save copies from**.
- Choose how long to keep items (1 day to forever, 30 days by default) and how many (50 to 1000).
- Use **Pause Saving Copies** from the menu bar when you're handling something sensitive.

## How it works

| File | Role |
|---|---|
| `ClipboardMonitor.swift` | Checks the clipboard's change count every 0.35 s (macOS has no change notification) and saves new items |
| `HistoryStore.swift` | Keeps the history in memory and saves it as JSON, with images stored as PNG files |
| `HotKey.swift` | Registers the system-wide shortcut through Carbon `RegisterEventHotKey` (needs no permission) |
| `PanelController.swift` | Shows the list in a window that takes the keyboard without switching away from your app, and handles keys |
| `PanelView.swift`, `PreviewPane.swift` | The SwiftUI interface |
| `PasteService.swift` | Writes the item to the clipboard and sends ⌘V |
| `PasteQueue.swift` | Paste Queue logic |
| `SettingsView.swift` | Settings window and shortcut recorder |
