# LuaSlice on iPhone and iPad

LuaSlice for iOS comes as an **unsigned** `.ipa` file. Apple only lets an iPhone or iPad run apps that are signed with an Apple account, so **you have to sign it yourself**. Nobody else can do this for you.

## What you need

- An iPhone or iPad on iOS 16 or newer.
- A Windows PC or a Mac.
- A free Apple Account (the one you use for the App Store is fine).
- [Sideloadly](https://sideloadly.io) or [AltStore](https://altstore.io). Both are free.

## Install it

1. Download `LuaSlice-iOS-unsigned.ipa`.
2. Plug your iPhone or iPad into the computer with a cable and tap **Trust** on the device if it asks.
3. Open Sideloadly (or AltStore), pick the `.ipa` file, type your Apple Account email and press **Start**. It signs the app with your account and installs it.
4. On the device, open **Settings > General > VPN & Device Management**, tap your Apple Account and tap **Trust**.
5. On iOS 16 or newer, also turn on **Settings > Privacy & Security > Developer Mode** and restart when it asks.

## Every 7 days

With a free Apple Account the signature only lasts **7 days**. After that LuaSlice will not open until you sign it again.

- Do steps 2 and 3 again with the same `.ipa` file. Your save data stays.
- AltStore can do this for you automatically when your computer runs AltServer on the same Wi-Fi.
- With a paid Apple Developer account the signature lasts one year instead.

A free Apple Account can have at most 3 sideloaded apps at once.

## Mods

Adding your own mods on iOS is not supported yet.

## Problems

- **"Unable to verify app" or the app closes right away:** the 7 days are over. Sign it again.
- **"Untrusted Developer":** do step 4 again.
- **Sideloadly says the Apple Account needs an app-specific password:** your account uses two-factor login. Make an app-specific password at account.apple.com and use that.
