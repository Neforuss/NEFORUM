# Pixelfed setup guide

For other ways to post, see **More help**.

## Steps

1. In NEFORUM, go to **Accounts > Add > Pixelfed > Open API**.
2. Type the address of your server, for example `pixelfed.social`.
   - Your full handle (`@you@pixelfed.social`) works too.
3. Click **Connect**.
4. Sign in to your server in the browser window, if it asks.
5. Approve the app called **NEFORUM**.

## More help

### Steps: personal access token

1. On your Pixelfed server, open **Settings > Applications**.
2. Under **Personal Access Tokens**, create a new token.
   - Give it a name you will recognise, such as `NEFORUM`.
   - Tick the scopes `read` and `write`.
3. Copy the token. Pixelfed shows it only once.
4. Note the token's end date. On a server with Pixelfed's own settings it is one year from today.
5. In NEFORUM, go to **Accounts > Add > Pixelfed > Open API**.
6. Type the address of your server, for example `pixelfed.social`.
7. Paste the token into **Personal access token**.
8. Optional: type the end date into **Token end date** as `YYYY-MM-DD`.
   - Leave it empty and NEFORUM reads the date from the token itself, or counts one year from today.
9. Click **Connect**. NEFORUM checks the token and signs in. No browser opens.

NEFORUM warns you 14, 7, 3 and 1 days before the token ends. Before then, create a new token and reconnect with it.

### Steps: post by hand-off

1. In NEFORUM, go to **Accounts > Add > Pixelfed > Hand-off (share sheet)**.
2. Type the address of your server.
3. Click **Connect**. Nothing is signed in.
4. Publish a post with Pixelfed selected.
5. Follow the numbered steps in the hand-off window.
   - On a computer, NEFORUM opens your server's **Create New Post** page (`https://your.server/i/compose`) and puts the caption on the clipboard. Save the images with **Save media to Downloads** and add them there.
   - On a phone, NEFORUM shares the images to the app you pick.

### Limits and tips

For other posts use [Mastodon](mastodon.md). No direct posts. Mature and Adult hide media behind a sensitive warning. Content warning up to 140 characters.

Server defaults: 4 JPEG/PNG/GIF photos, 15,000 KB each, caption 500 characters. pixelfed.social allows 20 JPEG/PNG/WebP/MP4 files of 15,360,000 bytes, caption 2,000 and alt text 1,000 characters. Daily cap 1,000 posts.

Automatic registration (`POST /api/v1/apps`) defaults to 3 attempts per 30 minutes. If blocked, register manually with `read write` and `http://127.0.0.1:52771/callback` (Windows/Linux) or `neforum://callback` (Android/iOS/macOS). Enter client ID and secret under advanced fields.

For 403/404 after **Authorize** on 0.15, try one fresh tab or a personal token. NEFORUM verifies via `GET /api/v1/accounts/verify_credentials` and stores it in the keychain. Non-renewable, one year by default. Check **Sign-ins**. Replace on 401. For 403 check scopes or storage. Wait on 429.

### Sources

- <https://developers.pixelfed.org/>
- <https://developers.pixelfed.org/api/authentication>
- <https://developers.pixelfed.org/api/media>
- <https://developers.pixelfed.org/api/statuses>
- <https://pixelfed.social/api/v1/instance>
- <https://raw.githubusercontent.com/pixelfed/pixelfed/dev/config/pixelfed.php>
- Web routes (`/i/compose`, `/oauth/authorize`, personal access tokens): <https://raw.githubusercontent.com/pixelfed/pixelfed/dev/routes/web.php>
- <https://github.com/laravel/passport/blob/13.x/src/Http/Controllers/RetrievesAuthRequestFromSession.php>
- How long a personal access token lasts (Passport's `personalAccessTokensExpireIn`, one year): <https://github.com/laravel/passport/blob/13.x/src/Passport.php>
