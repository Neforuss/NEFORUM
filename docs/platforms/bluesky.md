# Bluesky setup guide

Use an app password for automatic posts.

## Steps

1. Sign in at <https://bsky.app> (or in the Bluesky app).
2. Go to **Settings > Privacy and security > App passwords**.
   - Direct link: <https://bsky.app/settings/app-passwords>
3. Tap **Add App Password** and name it `NEFORUM`.
4. Leave **"Allow access to your direct messages"** **off**. NEFORUM does not need DMs.
5. Copy the password it shows (format `xxxx-xxxx-xxxx-xxxx`). Bluesky shows it only once.
6. In NEFORUM choose **Add account > Bluesky > Open API**.
7. Enter your **Handle**: e.g. `alice.bsky.social` (or your custom-domain handle, or your login email).
8. Enter the **App password** you just created.
   - **Never** use your main password. NEFORUM refuses anything that does not look like an app password.
9. Leave **Hosting provider** at `https://bsky.social` unless your account lives on your own PDS.
   - Then enter that server's address, e.g. `https://pds.example.org`.
10. Press **Connect**.

## More help

### Steps: Hand-off without an app password

1. In NEFORUM, add **Bluesky**, choose **Hand off to the app** and click **Add Bluesky**.
   - The handle is optional and only used as a label.
2. Publish the post in NEFORUM. It opens the Bluesky composer with your text filled in: the Bluesky app on phones, the web app on desktop.
   - With images or video on Android or iOS, NEFORUM uses the share sheet instead: pick **Bluesky**.
3. On desktop, attach the media in the composer yourself.
4. Tap **Post**.
   - For threads, only the first part is prefilled. The whole text is on your clipboard.

### Limits and tips

Free. Posts are public. No content-warning text. Sensitive media defaults to `graphic-media`. Set `bluesky.selfLabel` to `sexual`, `nudity` or `porn`. Language uses `langs`.

300 visible characters (emoji count 1, full URLs), 3,000 bytes. Up to 4 JPEG/PNG/WebP/GIF images of 2,000,000 bytes each or one MP4 (300 MB, 10 minutes). Without media NEFORUM fetches link metadata and images up to 1,000,000 bytes. Hand-off link `https://bsky.app/intent/compose?text=...` carries text only.

About 1,666 posts/hour and 11,666/day (3 points each, budgets 5,000 and 35,000). Bluesky-hosted video requires verified email. Daily quota varies (launch 25 videos/10 GB).

Account settings include DID (`did:plc:...`), handle and server addresses. Secure storage holds app password and tokens. Access refreshes after about 2 hours, refresh lasts about 90 days, then the password signs in again. Removal ends the session (`deleteSession`). Also revoke the app password in Bluesky settings.

Browser login isn't available. Serverless OAuth would require sign-in every 14 days (2 weeks), PKCE S256, PAR and DPoP. Neither `http://127.0.0.1:52771/callback` nor `neforum://callback` fits. Hosted metadata needs matching `org.example.neforum:/callback` style redirects instead of `http://127.0.0.1`. Only development `client_id=http://localhost?...` allows `http://127.0.0.1/<path>`. Scopes: `atproto` with `transition:generic` or `repo:app.bsky.feed.post`, `blob:image/*`, `blob:video/*`, `rpc:<method>?aud=*`.

### Sources

- <https://atproto.com/specs/oauth>
- <https://atproto.com/specs/permission>, <https://atproto.com/guides/permission-requests>
- <https://atproto.com/guides/sdk-auth>
- <https://github.com/bluesky-social/bsky-docs/blob/main/docs/advanced-guides/rate-limits.md>
- <https://github.com/bluesky-social/bsky-docs/blob/main/docs/advanced-guides/posts.md>
- <https://github.com/bluesky-social/bsky-docs/blob/main/docs/advanced-guides/intent-links.md>
- <https://github.com/bluesky-social/bsky-docs/blob/main/docs/tutorials/video.mdx>
- <https://github.com/bluesky-social/bsky-docs/blob/main/docs/support/developer-guidelines.md>
- Lexicons: [feed/post](https://github.com/bluesky-social/atproto/blob/main/lexicons/app/bsky/feed/post.json),
  [embed/images](https://github.com/bluesky-social/atproto/blob/main/lexicons/app/bsky/embed/images.json),
  [embed/video](https://github.com/bluesky-social/atproto/blob/main/lexicons/app/bsky/embed/video.json),
  [embed/external](https://github.com/bluesky-social/atproto/blob/main/lexicons/app/bsky/embed/external.json),
  [richtext/facet](https://github.com/bluesky-social/atproto/blob/main/lexicons/app/bsky/richtext/facet.json),
  [server/createSession](https://github.com/bluesky-social/atproto/blob/main/lexicons/com/atproto/server/createSession.json),
  [repo/uploadBlob](https://github.com/bluesky-social/atproto/blob/main/lexicons/com/atproto/repo/uploadBlob.json)
- <https://bsky.app/settings/app-passwords>
