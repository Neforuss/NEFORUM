<p align="center">
  <img src="apps/neforum_app/assets/brand/icon.png" width="96" alt="NEFORUM logo">
</p>

<h1 align="center">NEFORUM</h1>

<p align="center"><strong>One app, one message, every platform.</strong><br>
Write a post once and publish it to 51 platforms, now or on a schedule.<br>
Free and open source, for Windows, macOS, Linux, Android, iPhone and iPad.</p>

<p align="center">
  <strong><a href="https://neforus.com/neforum/">Download</a></strong> ·
  <a href="docs/features.md">All features</a> ·
  <a href="docs/platforms">Setup guides</a> ·
  <a href="https://github.com/Neforuss/NEFORUM/releases">Releases</a>
</p>

<p align="center">
  <img src="docs/screenshots/compose-dark.png" alt="The NEFORUM composer: one post, live previews for every network" width="900">
</p>

## What you can do

- **Post everywhere at once.** Mastodon, Bluesky, Instagram, TikTok, YouTube, X, WordPress and 44 more.
- **See it before it goes out.** A live preview for each network, with a warning if something does not fit.
- **Change it per network.** Give each one its own text, title, link and photos.
- **Schedule it.** One time for all, or a different time for each network.
- **Make photos and videos fit.** NEFORUM adjusts a copy for each network and leaves your original alone.
- **Go beyond short posts.** Threads, stories, polls, blog articles, text cards and sound files.
- **Use all your devices.** Sync through one encrypted file in your own cloud storage.
- **Keep it yours.** No subscription, no NEFORUM account and no NEFORUM server.

See [everything NEFORUM does](docs/features.md).

## Three ways to post

| | How it works | Setup |
|---|---|---|
| **Auto** | Posts for you through the platform's open API | Sign in |
| **Your keys** | Posts for you through the official API | Create a developer app once |
| **Hand-off** | Opens the platform with your post ready, and you press Post | None |

Hand-off works on almost every platform, including the ones that charge for their API or have none. The [browser extension](docs/browser-extension.md) for Chrome and Firefox can fill in the page for you.

## Download

Get NEFORUM from **[neforus.com/neforum](https://neforus.com/neforum/)** or the **[latest release](https://github.com/Neforuss/NEFORUM/releases/latest)**.

| Platform | File | Good to know |
|---|---|---|
| Windows 10 or 11 | `NEFORUM-Setup-1.4.4.exe` | A normal installer |
| macOS 10.15 or newer | `NEFORUM-macOS.dmg` | The first time, allow it in System Settings → Privacy & Security → **Open Anyway** |
| Android 7 or newer | `neforum-android.apk` | Allow installing from your browser or file manager |
| iPhone and iPad | `neforum-ios-unsigned.ipa` | You sign it yourself: [step by step](docs/install-iphone.md). Install over Wi-Fi if your sideloading app shows 192.0.0.2 |
| Linux | `NEFORUM-x86_64.AppImage` | Run `chmod +x` on it, then open it |

Other files and how to check a download: [docs/install.md](docs/install.md).

## Your first post

1. **Add an account.** In **Accounts**, press **Add account** and pick a platform. Mastodon, Bluesky and any hand-off account are the quickest.
2. **Write it.** In **Compose**, type your text and add photos or videos.
3. **Pick where it goes.** Choose the accounts and check the previews.
4. **Post or schedule.** For a hand-off account, press Post in the page or app that opens.

Just looking? Settings → Workspace has a demo with sample accounts and posts.

## Supported platforms

| Kind | Platforms |
|---|---|
| Open networks | Mastodon and compatible servers, Bluesky, Misskey, Nostr, Lemmy, Matrix |
| Big platforms | X, Threads, Facebook, LinkedIn, Reddit, Tumblr, Parler |
| Photo and video | Instagram, TikTok, YouTube, YouTube Posts, Pinterest, Snapchat, Odysee, Rumble, BitChute |
| Messaging | Telegram, Discord, WhatsApp |
| Blogs and newsletters | WordPress, Ghost, EmDash, WriteFreely, Micropub, DEV, Hashnode, Substack Notes, Locals |
| Business | Google Business Profile |
| Art and portfolios | DeviantArt, Dribbble, Pixelfed, Flickr, Inkbunny, Behance, ArtStation, Cara, pixiv, Itaku, Newgrounds, Fur Affinity, Weasyl, Ko-fi, Artfol, 500px |

[Limits, media and scheduling for each platform](docs/platforms.md) · [Rules the platforms set](docs/features.md#limits-set-by-the-platforms-as-of-october-2026)

## Good to know

- **Scheduled posts have no server behind them.** Some networks hold the post for you. For the rest, your computer or phone sends it, so it has to be on. On iPhone you get a notification to tap. [How scheduling works](docs/features.md#scheduling-without-a-server)
- **Hand-off needs you.** You press Post yourself, unless you turn on automatic posting in the browser extension.

## Screenshots

<p align="center">
  <img src="docs/screenshots/phone-compose-dark.png" alt="Composer on a phone" width="260">
  &nbsp;
  <img src="docs/screenshots/phone-preview-light.png" alt="Per-network previews on a phone" width="260">
  &nbsp;
  <img src="docs/screenshots/phone-handoff-dark.png" alt="Hand-off to Instagram" width="260">
</p>

| | |
|---|---|
| ![One version per network](docs/screenshots/differentiation-dark.png) | ![Queue](docs/screenshots/queue-dark.png) |
| ![Accounts](docs/screenshots/accounts-dark.png) | ![Composer, light theme](docs/screenshots/compose-light.png) |

## Privacy

Your posts, accounts and settings stay on your device, and your keys stay in its system keychain. There are no analytics.

NEFORUM contacts only the platforms you post to and what you turn on yourself:

- the media host and sync storage you choose (sync storage only receives the encrypted file);
- neforus.com if you turn on the update check, and github.com when you press **Update now** in the Linux AppImage;
- api.fontsource.org and cdn.jsdelivr.net if you turn on font downloads. Those two see your IP address and the font names you look up, never your posts.

In Settings → Data and privacy you can [move everything to another device](docs/backup.md), export your posts, or delete all accounts, keys, posts and downloaded fonts. Backup files you made yourself are not deleted.

## Build and contribute

[docs/building.md](docs/building.md) covers building, testing and the project layout. Bugs and ideas are welcome in [Issues](https://github.com/Neforuss/NEFORUM/issues).

## License

NEFORUM is free software under the [GNU General Public License v3](LICENSE). A font you download through NEFORUM keeps its own open licence. Everything else it is built with is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Platform logos come from Font Awesome Brands (CC BY 4.0) and belong to their owners; NEFORUM is not affiliated with any of the platforms it posts to.
