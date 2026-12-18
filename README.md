<p align="center"><img src="docs/assets/mark.png" width="112" alt="CopyMany icon: three cards numbered 1, 2 and 3"></p>
<h1 align="center">CopyMany</h1>
<p align="center"><b>Copy many. Paste in order.</b><br>A free, open-source clipboard manager for Mac.</p>
<p align="center"><b>Signed download coming soon.</b> Until then, <a href="#install">build it yourself</a> in a few minutes. · <a href="https://vishalmaniya.github.io/copymany/">Website</a> · macOS 14+, Apple silicon and Intel</p>

![Opening CopyMany, numbering three items, and pasting them together in order](docs/screenshots/demo.gif)

Your Mac pastes one thing at a time. CopyMany remembers everything you copy, lets you number the items you want, and pastes them in that order.

### Copied over something you still needed?

It's still there. Press ⇧⌘V, then ⌘2 to paste the one you copied before.

![Copying a tracking number, then copying something else, then pasting the tracking number with ⌘2](docs/screenshots/previous-copy.gif)

## What it does

- **Get back what you copied earlier.** A new ⌘C doesn't replace the old one. Both stay in your history.
- **Paste several things at once.** ⌘-click items to number them, then press ↩. They're joined with a new line, space, comma or tab, so tab fills spreadsheet columns.
- **Or one at a time.** Press ⌥↩, and each ⌘V pastes the next item. Good for forms.
- **Search everything, including text inside images.** Type “invoice” to find a screenshot of one, and press ⇧↩ to paste its text.
- **Keep snippets.** Name and pin the replies, commands and addresses you use often. Pinned items are never deleted automatically.
- **See before you paste.** Full previews of text, code, images, links and files.

| | |
|---|---|
| ![Searching for text inside a copied image](docs/screenshots/02-search-images.png) | ![Named snippets in the Pinned tab](docs/screenshots/04-snippets.png) |
| **Find text in screenshots** | **Named snippets** |
| ![Dark mode](docs/screenshots/03-dark.png) | ![Three items numbered and ready to paste](docs/screenshots/01-pick-several.png) |
| **Light and dark** | **Numbered, in your order** |

## Privacy

- **There's no network code.** No account, no analytics, no update checks. History stays in `~/Library/Application Support/CopyMany/`, in a folder only your user account can open. It isn't encrypted by CopyMany, so turn on FileVault if you want it encrypted on disk.
- **Passwords are skipped.** CopyMany never saves copies that password managers mark as concealed or temporary, or anything copied in 1Password, Bitwarden, Apple Passwords, Keychain Access, LastPass, Dashlane or KeePassXC. You can block more apps in Settings.
- **You choose how long things stay:** from 1 day to forever (30 days by default). You can also pause saving from the menu bar.
- **Text in images is read on your Mac** with Apple's Vision framework. You can turn this off.

### Why it asks for Accessibility access

macOS requires it before an app can press ⌘V in another app. CopyMany uses it to paste for you, to notice your ⌘V presses while a Paste Queue is running, and to open next to your text cursor if you choose that. It doesn't record what you type. Without access, CopyMany copies the item and you press ⌘V yourself.

## Shortcuts

| Key | Action |
|---|---|
| **⇧⌘V** | Open or close CopyMany (you can change this) |
| Type | Search |
| ↑ ↓ | Move (⌘↑ and ⌘↓ jump to the top or bottom) |
| ↩ | Paste |
| ⇧↩ | Paste as plain text. For images, paste the text in them; for files, the paths |
| ⌘↩ | Copy without pasting |
| ⌘1 to ⌘9 | Paste that item right away |
| ⌘-click, ⌘S, ⇧↑ or ⇧↓ | Select several items, numbered in order |
| ⌥↩ | Paste the selected items one by one |
| ⌘N, ⌘E | New snippet, or edit the current item |
| ⌘P | Pin or unpin |
| ⌘⌫ | Delete |
| ⇥ | Next filter: All, Text, Links, Images, Files, Pinned |
| Esc | Clear the search, then the selection, then close |

### Paste Queue

You can also decide the order while you copy. Click **Queue**, copy things in order, then press ⌘V once for each. The menu bar icon shows how many are left.

If you select a mix that can't be joined, such as a screenshot and some text, CopyMany uses the queue for you.

## Install

A signed download is coming soon. For now, build it on your Mac. You need the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/vishalmaniya/copymany.git
cd copymany
make install       # build, copy to /Applications, open
```

Then follow the welcome window. The 1.0 release is the older ClipStack app, without the features above.

**Coming from ClipStack?** CopyMany 1.1 is ClipStack with a new name. It brings your history along the first time it opens. Your settings start fresh, and you'll need to allow Accessibility access again. Delete ClipStack from Applications afterwards.

### Development

```bash
make test          # run the tests
make screenshots   # redraw the images on this page from sample data
```

Self-built copies are signed ad hoc, so macOS may ask for Accessibility access again after each rebuild.

## Contributing

Bug reports and pull requests are welcome. The code is about 2,900 lines of Swift with no dependencies. Good places to start:

| File | Role |
|---|---|
| `ClipboardMonitor.swift` | Notices new copies and decides what to skip |
| `HistoryStore.swift` | Keeps and saves the history |
| `PanelController.swift`, `PanelView.swift` | The window, its keys and its selection |
| `PasteService.swift`, `PasteQueue.swift` | Pasting together, and one by one |
| `TextRecognizer.swift` | Reads text in images |

## License

[MIT](LICENSE)
