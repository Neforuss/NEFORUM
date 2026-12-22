# TikTok setup guide

Choose hand-off for public posts. Personal developer apps publish privately.

## Steps

These steps set up hand-off (recommended).

1. In NEFORUM, add **TikTok** and choose **Hand-off**. Nothing else to set up.
2. Publish your post. NEFORUM copies your caption to the clipboard and opens TikTok:
   - **Phone:** the share sheet opens with your video/photos. Pick **TikTok**.
   - **Desktop:** TikTok Studio's upload page opens on the right tab: [photo](https://www.tiktok.com/tiktokstudio/upload?tab=photo) for photo posts, including the text card NEFORUM makes from a words-only post, and [video](https://www.tiktok.com/tiktokstudio/upload?tab=video) otherwise. Use **Save media to Downloads** and drag the files in.
3. Paste the caption: long-press the caption box on a phone, or press Ctrl+V in the caption box on a computer.
4. Choose who can watch.
5. Tap **Post**.

## More help

### Steps: your own API keys (advanced; private posts only)

Read *Before you use the API* below first. Do the last steps in NEFORUM on Windows, macOS or Linux.

1. Set your TikTok account to private: TikTok app > Settings and privacy > Privacy > Private account.
   - Otherwise TikTok refuses the upload with `unaudited_client_can_only_post_to_private_accounts`.
2. Sign in at <https://developers.tiktok.com/> with any TikTok account and open **Manage apps**.
3. Create an app.
   - Fill in the name, a 1024x1024 icon, category, description, and the Terms of Service and Privacy Policy URLs it asks for. You do not need to submit it for review.
4. Click **Add products** and add **Login Kit** and **Content Posting API**.
5. In Content Posting API, turn on **Direct Post**.
6. Switch to **Sandbox** (top of the app page) and create a sandbox.
7. Under **Sandbox settings > Target users**, add your own TikTok account.
   - You log into that account and accept the developer terms. It can take up to an hour to appear.
8. In the sandbox's **Login Kit** settings, choose the **Desktop** platform and add this redirect URI exactly:

   ```
   http://127.0.0.1:52771/callback
   ```

   - TikTok also allows a wildcard port, `http://127.0.0.1:*/callback`, but NEFORUM always uses port 52771.
9. Make sure the scopes **user.info.basic**, **video.publish** and **video.upload** are enabled.
10. If the portal asks you to verify a URL or domain for the Content Posting API, do it (Manage URL properties).
    - This is **required for photo posts**: TikTok downloads photos from an HTTPS URL, so set up a media host in NEFORUM and verify that host's domain or URL prefix.
11. In NEFORUM, open **Add account > TikTok > Your own API keys** and paste the sandbox **Client key** and **Client secret**.
12. Click **Connect** and approve in the browser.

### Limits and tips

Free. Windows/macOS/Linux only for API setup (`http://127.0.0.1:PORT/...`, not `neforum://`). Unreviewed apps need a sandbox, up to 10 target users. Personal apps are unlikely to pass the separate Content Posting API audit requiring a demo video. **Only me** applies until audited. Branded content cannot be private.

Secure storage holds secret and tokens. TikTok reports conflicting lifetimes (2 hours/180 days versus 24 hours/365 days). Reconnect by the displayed expiry. Renewal rotates keys on posting. Use **Settings > Sync** or only one device stays connected.

- Around 15 API posts per account daily, 6 upload starts/minute, 5 pending inbox drafts per 24 hours. Daily app user caps vary.
- MP4/MOV/WebM, 360 to 4096 pixels per side, 23 to 60 fps, up to 10 minutes within account limits, 4 GB. Caption 2200 characters. One chunk through 64 MB, then 16 MiB chunks.
- 1 to 35 JPEG/WebP photos hosted on a verified domain, 20 MB each, 1080p maximum. Title 90 characters, description 4000.

### Options

`privacyLevel` defaults to `SELF_ONLY`. Audited apps may offer `PUBLIC_TO_EVERYONE`, `MUTUAL_FOLLOW_FRIENDS` or `FOLLOWER_OF_CREATOR`. Private posts keep `publish_id` instead of a public link. `postMode` defaults to `direct`. Finish `draft` in your inbox. **Video drafts lose captions.** Public posting of unaudited drafts is unconfirmed.

Set `true` for `allowComments`, `allowDuet`, `allowStitch`, `autoAddMusic` (photos), or `isAigc` (AI label). Use `coverTimestampMs` for video, `photoCoverIndex` from 0 for photos. `brandContent` marks paid partnerships, `brandOrganic` your business.

### Sources

- https://developers.tiktok.com/doc/content-posting-api-get-started
- https://developers.tiktok.com/doc/content-posting-api-reference-direct-post
- https://developers.tiktok.com/doc/content-posting-api-reference-photo-post
- https://developers.tiktok.com/doc/content-posting-api-reference-upload-video
- https://developers.tiktok.com/doc/content-posting-api-media-transfer-guide
- https://developers.tiktok.com/doc/content-posting-api-reference-query-creator-info
- https://developers.tiktok.com/doc/content-posting-api-reference-get-video-status
- https://developers.tiktok.com/doc/content-sharing-guidelines
- https://developers.tiktok.com/doc/login-kit-desktop
- https://developers.tiktok.com/doc/oauth-user-access-token-management
- https://developers.tiktok.com/doc/tiktok-api-v2-get-user-info
- https://developers.tiktok.com/doc/tiktok-api-v2-rate-limit
- https://developers.tiktok.com/docs/en/add-a-sandbox
- https://developers.tiktok.com/docs/en/getting-started-create-an-app
- https://developers.tiktok.com/docs/en/app-review-guidelines
