# Misskey setup guide

Connect through your server or paste a token under **More help**.

## Steps

1. In NEFORUM, add **Misskey**.
2. Enter your server, for example `misskey.io`.
   - You can also paste your handle (`@you@misskey.io`).
3. Leave **Access token** empty and press **Connect**. Your server opens in the browser.
4. Sign in if your server asks.
5. Check the permissions it lists:
   - *Compose or delete notes* (`write:notes`)
   - *Edit or delete your Drive files and folders* (`write:drive`)
   - *View your account information* (`read:account`)
6. Press **Allow**. The browser sends you back to NEFORUM:
   - on Windows and Linux this is `http://127.0.0.1:52771/callback`
   - on Android, iOS and macOS it is `neforum://callback`

You don't register either address anywhere. Misskey accepts them without any setup.

## More help

### Steps: paste an access token instead

1. On your server, open **Settings > API**.
2. Press **Generate access token**.
3. Name it `NEFORUM`.
4. Turn on **write:notes**, **write:drive** and **read:account**. Turn everything else off.
5. Create the token and copy it. It is shown only once.
6. In NEFORUM, add **Misskey** and enter your server.
7. Paste the token into **Access token**.

### Steps: hand-off

1. In NEFORUM, add **Misskey**, choose **Hand-off** and enter your server.
2. Stay signed in to your server in your browser.
3. When you publish, NEFORUM opens the server's share page with your text filled in. Attach media in the composer and press **Note** yourself.

### Limits and tips

Free. Tokens never expire. Revoke under **Settings > API** or **Settings > Apps** for MiAuth. Reconnect afterwards. Checks: `POST /api/i`, `POST /api/meta`.

Public uses `public` (or `home` if restricted), Unlisted `home`, Followers `followers`. Private (`specified`) includes mentions like `@user@host`. Content warning `cw` up to 100 characters. Tags use `#tags`, reaction options `reactionAcceptance`.

Defaults per user about 300 notes and 120 uploads hourly. Servers vary (`maxNoteTextLength`). Splitting uses 3000 even on Sharkey with 100000. For a single 5000-character note write a network version. UTF-16 counts emoji as 2 versus 1. Mix up to 16 files. Alt text 512 characters. Mark sensitive files. Uploads remain in Drive (often 100 MB). Scheduling stays local even on 2025.10+ because drafts need `write:account`.

### Sources

- https://misskey-hub.net/en/docs/for-developers/api/token/
- https://misskey-hub.net/en/docs/for-developers/api/token/miauth/
- https://misskey-hub.net/en/docs/for-developers/api/permission/
- https://misskey-hub.net/en/docs/for-developers/api/endpoints/
- https://misskey-hub.net/en/docs/for-users/features/share-form/
- https://misskey-hub.net/en/docs/for-users/resources/apps/
- `notes/create`: https://github.com/misskey-dev/misskey/blob/develop/packages/backend/src/server/api/endpoints/notes/create.ts
- `drive/files/create`: https://github.com/misskey-dev/misskey/blob/develop/packages/backend/src/server/api/endpoints/drive/files/create.ts
- `i`: https://github.com/misskey-dev/misskey/blob/develop/packages/backend/src/server/api/endpoints/i.ts
- https://github.com/misskey-dev/misskey/blob/develop/packages/backend/src/server/api/ApiCallService.ts
- https://github.com/misskey-dev/misskey/blob/develop/packages/backend/src/const.ts
- Your server's live API reference: `https://<your-server>/api-doc`
