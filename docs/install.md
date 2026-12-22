# Download and install

The short version is in the [README](../README.md#download).

Download NEFORUM from **[neforus.com/neforum](https://neforus.com/neforum/)** or from the **[latest release](https://github.com/Neforuss/NEFORUM/releases/latest)** on GitHub. neforus.com keeps its own copy of every platform's download, so it works without GitHub.

| Platform | Download | How it installs |
|---|---|---|
| Windows | `NEFORUM-Setup-1.4.4.exe` | A normal installer: NEFORUM appears in the Start menu, in Windows search (also Win+R → `neforum`) and in Settings → Apps, and uninstalls cleanly from there. No administrator rights needed; "install for all users" is offered too. Windows 10 or 11, 64-bit. Or `neforum-windows.zip`: unzip and run `NEFORUM.exe`. |
| macOS | `NEFORUM-macOS.dmg` | Open it and drag NEFORUM onto Applications; it then shows up in Launchpad and Spotlight. The app is not signed by Apple, so the first time you open it macOS says it can't check it. Open System Settings → Privacy & Security, scroll down and click **Open Anyway** (on macOS 14 and older, right-click NEFORUM in Applications, then Open). macOS 10.15 or newer. `neforum-macos.zip` has the same app. `NEFORUM-macOS-apple-silicon.dmg` and `NEFORUM-macOS-intel.dmg` are smaller downloads for one kind of Mac. |
| Android | `neforum-android.apk` | Allow installing from your browser or file manager; NEFORUM then sits in the app drawer like any app. Android 7 or newer. Smaller downloads for one kind of phone: `neforum-android-arm64.apk` (nearly every phone), `neforum-android-armv7.apk` (older 32-bit phones), `neforum-android-x86_64.apk` (Chromebooks and emulators). |
| iPhone and iPad | `neforum-ios-unsigned.ipa` | You install this file yourself ("sideloading"): sign it with your own Apple ID in a sideloading app (Feather, AltStore, SideStore or Sideloadly), or build it from source in Xcode. Step by step: [docs/install-iphone.md](install-iphone.md). Install over Wi-Fi: if a sideloading app such as Feather shows 192.0.0.2 or "not connected to the internet" on mobile data, the problem is the sideloading app, not the IPA, and the same file installs on Wi-Fi. |
| Linux | `NEFORUM-x86_64.AppImage` | Make it executable (`chmod +x`) and run it. It works on most distributions from Ubuntu 22.04 on. It updates itself: when the update check finds a new version, **Update now** downloads it from GitHub, checks its SHA-256 and restarts NEFORUM (AppImageUpdate and AppImageLauncher can update it too; see [docs/signing.md](signing.md#appimage-updates)). Or `neforum-linux-x64.tar.gz`: unpack it and run `NEFORUM`. ARM64 builds are in the release too. Needs GTK 3, and a keyring (GNOME Keyring, KWallet or KeePassXC) for your keys. |

The browser extension for Chrome and Firefox comes with the app (Settings → Browser extension → Show extension files) and is also in each release (`neforum-extension-chrome-*.zip`, `neforum-extension-firefox-*.zip`).

Every release file has a build attestation, and each release has a `SHA256SUMS` file, so you can check what you downloaded: `gh attestation verify <file> --repo Neforuss/NEFORUM`. How releases are built and signed is under [Build from source](building.md#build-from-source).
