# Mastodon setup guide

Use `mastodon` for compatible servers or [Pixelfed](pixelfed.md) for artwork only.

## Steps

1. In NEFORUM choose **Add account → Mastodon → Open API**.
2. Type your server address, e.g. `mastodon.social`, `fosstodon.org` or `pixelfed.social`.
   - Pasting your whole handle (`@you@mastodon.social`) also works.
3. Press **Sign in with Mastodon**. NEFORUM registers itself on your server and opens your browser on the server's approval page.
4. Sign in on your server if asked.
5. Check that the app is called **NEFORUM**, and press **Authorize**.
6. When the browser says "Signed in", close it. Your account appears in NEFORUM.

## More help

### Steps: if your server does not allow automatic app registration

Some admins block `POST /api/v1/apps`, and Pixelfed answers 404 when OAuth is switched off. In that case, create the app yourself:

1. On your server open **Preferences → Development → New application** (Mastodon).
   - Other software has a similar page, e.g. Pixelfed **Settings → Applications**.
2. Name it `NEFORUM`.
3. Set the website to `https://github.com/Neforuss/NEFORUM`.
4. Under **Redirect URI** enter the address for your device:
   - Windows and Linux: `http://127.0.0.1:52771/callback`
   - Android, iOS and macOS: `neforum://callback`
   - Paste-the-code fallback: `urn:ietf:wg:oauth:2.0:oob` (the server shows a code that you copy into NEFORUM)
   - To use one app on both desktop and phone, put both addresses on separate lines.
5. Tick the scopes `write:statuses`, `write:media` and `profile`.
   - On older Mastodon, tick `read:accounts` instead of `profile`. On other servers, tick `read` and `write`.
6. Save.
7. Copy the **Client key** and **Client secret** into the advanced fields in NEFORUM's connect form.

### Steps: hand-off

1. In NEFORUM choose **Add account → Mastodon → Hand-off**.
2. Type your server address.
3. When you publish, check the post in the composer or app NEFORUM opens, and press **Publish** yourself.

### Limits and tips

Free. Akkoma `preview` and local-only posts aren't supported. Public is `public`, Unlisted is quiet public (`unlisted`), Followers is `private`, Private is `direct` **including mentioned people** (`@user`, `@user@other.server`). Text uses `content_type=text/plain`, language such as `en` or `en-GB`. Browser hand-off `https://your.server/share?text=...` carries only text and preselects only stricter visibility. Android: `org.joinmastodon.android`.

Mastodon 4.3+ requests `write:statuses write:media profile`, older versions `read:accounts write:statuses write:media`. Other servers may require `read write`. Mastodon and GoToSocial have no expiry. **Preferences → Account → Authorized apps**, account removal or password changes revoke access. Pleroma/Akkoma renew on posting. Mitra defaults to 30 days without renewal.

Server limits come from `/.well-known/nodeinfo`, `/api/v1/instance` and `/api/v2/instance`. Mastodon defaults: 500 characters including warning, links count 23. Up to 4 images at 16 MB, 33,177,600 pixels (7680 x 4320), or one video at 99 MB. Alt text 1500 (`description_limit`). `POST /api/v2/media` processing waits about 3 minutes. GoToSocial, Akkoma and Mitra allow 5000 characters. GoToSocial allows 6 files, 40 MB images. Pixelfed: caption 500, warning 140, about 15 MB, 2,073,600 pixels, alt 1000. Video needs admin permission.

300 calls per 5 minutes per account and IP (GoToSocial by IP), one plus one per file. 30 uploads per 30 minutes. Registration may allow 5 per IP per 10 minutes. Wait until `X-RateLimit-Reset`. Pixelfed 1000 posts/day.

Mastodon and GoToSocial (0.20+) allow 25 scheduled posts/day, 300 pending. Minimum 5 minutes, NEFORUM uses 6. Closer times and threads stay local. Server schedules use `scheduled_at`, cancellation `DELETE /api/v1/scheduled_statuses/:id`. Mastodon deduplicates unchanged retries within an hour via `Idempotency-Key`. Edits and new schedules change it. GoToSocial ignores it: check before retrying. Partial threads stay live without automatic retry. Check listed IDs.

### Sources

- https://docs.joinmastodon.org/methods/apps/
- https://docs.joinmastodon.org/methods/oauth/
- https://docs.joinmastodon.org/spec/oauth/
- https://docs.joinmastodon.org/api/oauth-scopes/
- https://docs.joinmastodon.org/methods/statuses/
- https://docs.joinmastodon.org/methods/scheduled_statuses/
- https://docs.joinmastodon.org/methods/media/
- https://docs.joinmastodon.org/entities/Instance/
- https://docs.joinmastodon.org/api/rate-limits/
- https://github.com/mastodon/mastodon/blob/main/app/validators/status_length_validator.rb
- https://github.com/mastodon/mastodon/blob/main/app/models/scheduled_status.rb
- https://github.com/mastodon/mastodon/blob/main/config/initializers/doorkeeper.rb
- https://github.com/mastodon/mastodon/blob/main/app/services/post_status_service.rb
- https://codeberg.org/superseriousbusiness/gotosocial/releases (v0.20.0: scheduled statuses)
- https://codeberg.org/superseriousbusiness/gotosocial/src/branch/main/internal/processing/status/create.go
- https://github.com/friendica/friendica/blob/develop/doc/en/spec/api/mastodon.md
- https://docs.gotosocial.org/en/latest/api/authentication/
- https://docs.gotosocial.org/en/latest/api/ratelimiting/
- https://docs.gotosocial.org/en/latest/configuration/statuses/
- https://docs.gotosocial.org/en/latest/configuration/media/
- https://docs.akkoma.dev/stable/development/API/differences_in_mastoapi_responses/
- https://docs-develop.pleroma.social/backend/development/API/differences_in_mastoapi_responses/
- https://github.com/pixelfed/pixelfed/blob/dev/app/Http/Controllers/Api/ApiV1Controller.php
- https://codeberg.org/silverpill/mitra/src/branch/main/docs/openapi.yaml
- https://github.com/mastodon/mastodon-android/blob/master/mastodon/src/main/AndroidManifest.xml
