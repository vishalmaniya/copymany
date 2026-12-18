# Releasing CopyMany

A signed and notarized app opens with a normal double-click. Don't publish a release without it: macOS blocks the app, and people leave.

## Set up once

1. Join the [Apple Developer Program](https://developer.apple.com/programs/).
2. Create a **Developer ID Application** certificate and install it in your login keychain. Check that it's there:
   ```bash
   security find-identity -v -p codesigning
   ```
3. Create an app-specific password at [account.apple.com](https://account.apple.com), then save it in your keychain:
   ```bash
   xcrun notarytool store-credentials copymany --apple-id "YOUR_APPLE_ID" --team-id "YOUR_TEAM_ID"
   ```
   It asks for the password, so the password never ends up in a file or your shell history.

## Every release

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`.
2. Write `docs/release-notes/<version>.md`.
3. Build, sign, notarize and check:
   ```bash
   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" make release
   ```
4. Run the command it prints to publish. The file must be called `CopyMany.zip`, because the download links depend on it.
5. On a Mac that has never run CopyMany, download it from the release page and open it.

### First signed release only

- Put the download button back in `README.md`, linking to `https://github.com/vishalmaniya/copymany/releases/latest/download/CopyMany.zip`, and replace the build steps under Install.
- Turn on GitHub Pages (branch `main`, folder `/docs`), then add the website link to the README and the repo.

## Homebrew

Create a repo called `homebrew-tap` and add `Casks/copymany.rb`, with the version and SHA-256 from step 3:

```ruby
cask "copymany" do
  version "1.1.0"
  sha256 "PASTE_SHA_HERE"

  url "https://github.com/vishalmaniya/copymany/releases/download/v#{version}/CopyMany.zip"
  name "CopyMany"
  desc "Clipboard manager that pastes several items in order"
  homepage "https://vishalmaniya.github.io/copymany/"

  depends_on macos: ">= :sonoma"

  app "CopyMany.app"

  zap trash: [
    "~/Library/Application Support/CopyMany",
    "~/Library/Preferences/io.github.vishalmaniya.copymany.plist",
  ]
end
```

People can then run `brew install --cask vishalmaniya/tap/copymany`.
