# Nostr setup guide

Keep a backup of your private key. Nobody can recover it.

## Steps

1. Get your private key.
   - If you already use Nostr, open your app's settings and look for *Keys*, *Security* or *Backup*. Copy the key that starts with **`nsec1`**. Your public key (`npub1...`) won't work, because it can't sign.
   - If you're new, any Nostr app can create a key pair for you. Write the `nsec` down somewhere safe, because nobody can recover it for you.
2. In NEFORUM, add **Nostr**.
3. Paste the key into **Private key (nsec)**.
   - You can also paste the 64-character hex form of the key.
4. Under **Relays**, leave the defaults unless you know which relays you write to. The defaults are:
   ```
   wss://relay.damus.io
   wss://nos.lol
   wss://relay.primal.net
   wss://relay.nostr.net
   wss://offchain.pub
   ```
   - With the defaults, NEFORUM also looks up the relay list you published from another Nostr app (NIP-65) and puts your write relays first.
   - Put one `wss://` address per line. If you change the list, NEFORUM uses exactly the relays you entered.
5. Under **Media server (NIP-96)**, leave `https://nostr.build` to upload images and videos there for free.
   - You can enter another NIP-96 server, for example `https://nostrcheck.me`.
   - Leave the field empty if you'd rather upload only to the media host you set up in NEFORUM's settings (S3, WebDAV, ...).
6. Press **Connect**. NEFORUM works out your public key on your device. With the default relays, it asks a few relays for your published relay list, which takes up to 5 seconds. Your private key never leaves the device.

## More help

### Steps: hand-off (your key stays in your Nostr app)

1. In NEFORUM, add **Nostr** and choose **Hand-off**.
2. Optionally type a name for this account.
3. When you publish, share to your Nostr app (Amethyst, Damus, Primal, …), or open Primal on the web.
4. If the text is not filled in, paste it: NEFORUM copied it for you.
5. Attach the media if needed, then post.

### Limits and tips

**Everything is public.** No followers-only or unlisted notes. Relays can ignore NIP-09 deletion. Your `nsec1...` stays in secure storage, never logged or sent. Only signatures leave. No NIP-46 or NIP-55 remote signers.

Free. No protocol quota. Relays often cap events at 64 or 128 KB. Default discovery adds up to 6 write relays (8 total) once from NIP-65 kind 10002. Remove and re-add for changes or pre-1.4.3 lists.

NIP-96 uses `/.well-known/nostr/nip96.json` and signed NIP-98 kind 27235. Free nostr.build requires sign-in and caps files at 20 MB. Larger files are blocked there, warned elsewhere. Paid plans or nostrcheck.me (100 MB free) allow more. No Blossom BUD-02.

Kind 1 notes use BIP-340 signatures, `t`, `r` and `content-warning` tags. NIP-36 warnings and NIP-10 replies attach to notes. Media stays on the first part. After the first relay connects, others get 3 seconds. One acceptance counts as published. NEFORUM handles NIP-42 login. Allow 20 seconds for confirmation. NEFORUM checks delivery before repeating the same signed note after 2 and 5 seconds. Relays deduplicate it. Check logs for `NOTICE`. View via `https://njump.me/note1...` or hand off via `https://primal.net/home`.

### Sources

- NIP-01 Basic protocol (event format, id serialisation, `OK` messages): https://github.com/nostr-protocol/nips/blob/master/01.md
- https://github.com/nostr-protocol/nips/blob/master/10.md
- https://github.com/nostr-protocol/nips/blob/master/19.md
- https://github.com/nostr-protocol/nips/blob/master/36.md
- https://github.com/nostr-protocol/nips/blob/master/42.md
- NIP-92 Media attachments (`imeta`): https://github.com/nostr-protocol/nips/blob/master/92.md
- https://github.com/nostr-protocol/nips/blob/master/96.md
- https://github.com/nostr-protocol/nips/blob/master/98.md
- https://github.com/nostr-protocol/nips/blob/master/11.md
- https://nostr.build/.well-known/nostr/nip96.json
- https://account.nostr.build/plans
- https://github.com/hoytech/strfry/blob/master/strfry.conf
- https://github.com/scsibug/nostr-rs-relay/blob/master/config.toml
