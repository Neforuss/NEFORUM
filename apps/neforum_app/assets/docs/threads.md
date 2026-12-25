# Threads setup guide

From March 22, 2027, Meta's Threads API requires a **public 18+ profile**. Private profiles and profiles belonging to people under 18 cannot connect, and Meta revokes their existing tokens.

## Steps

These steps create your own Meta app for automatic posting. Then connect it with a token or through the browser (the next two sections).

1. Open <https://developers.facebook.com/apps/creation/> and log in with the Facebook/Meta account you use for development.
2. Choose the use case **Access the Threads API**. This adds the Threads API to the app.
3. If the wizard asks *Which business portfolio do you want to connect to this app?*, pick **I don't want to connect a business portfolio yet**.
4. Finish the wizard.
5. In the left menu open **Use cases** and click **Access the Threads API** (or its pencil icon).
6. Click **Add** next to `threads_content_publish` (lets NEFORUM publish).
7. In the left menu open **App roles > Roles**.
8. Click **Add People**, choose **Threads Tester** and enter your Threads username.
9. Open Threads (app or website), go to **Settings > Account > Website permissions > Invites** and **accept** the invite.

### Connect with a token

1. Make sure your Threads profile is public.
2. In the left menu open the use case's **Settings** (*Use cases > Access the Threads API > Settings*).
3. Find the **User Token Generator** below the Threads app ID and secret.
4. Click **Generate Access Token** next to your profile. A pop-up opens.
5. Sign in to Threads if asked, allow access and copy the token.
6. In NEFORUM: **Add account > Threads > Your own API keys**.
7. Paste the token into **Access token from the User Token Generator** (the first field).
8. Press the connect button. NEFORUM checks the token and stores it (see *What NEFORUM checks when you paste a token*).

## More help

### Setup notes

- If asked, register as a developer (free).
- Want Instagram too? Also tick **Manage messaging & content on Instagram**: one app can serve both Threads and Instagram (see the Instagram guide).
- That is fine for posting to your own profile.
- The left menu may also list *Facebook Login for Business* even though you did not choose it. You can ignore it.
- `threads_basic` is required and already shows "Ready for testing", so it needs no click. NEFORUM asks for nothing else.
- The button **Add or Remove Threads Testers** on the use case's **Settings** page leads there too.
- Your developer login is a Facebook account; your Threads profile is a separate identity, so it needs its own role.
- *Get Started*: the invite is accepted under Website permissions in the account settings of the Threads website or app, after signing in.
- Repeat steps 8 and 9 for every extra Threads profile you want to post to.
- This is a different page from *App settings > Basic*.
- It says it makes long-lived access tokens for the app's Threads Testers, and only for **public** Threads accounts. It lists every tester who accepted the invite.
- Leave the app ID, secret and redirect fields as they are.

### Steps: connect through the browser instead

1. In the left menu open the use case's **Settings**. (This is a different page from *App settings > Basic*.)
2. Under **Redirect Callback URLs** (Meta's docs and some dashboards: **Client OAuth Settings**) add

   ```
   https://127.0.0.1:52771/callback
   ```

   - Type it in, then **click the suggestion that appears** so the address turns into a grey "chip". Otherwise the page shows "Please enter an OAuth redirect URI".
3. Put the same address in **Uninstall Callback URL** and **Delete Callback URL** (Meta's docs and some dashboards: *Deauthorize callback URL* and *Data Deletion Requests URL*).
   - Some dashboards do not save until all three are filled in.
4. Click **Save**.
5. Copy the **Threads app ID** and **Threads app secret** shown on that page.
   - *App settings > Basic* shows them too, next to *Threads display name*.
   - Meta creates two app ID/secret pairs for a Threads app; use the Threads app ID and its matching secret, **not** the Facebook App ID.
6. In NEFORUM: **Add account > Threads > Your own API keys**, and paste both.
7. Leave the redirect URI as `https://127.0.0.1:52771/callback` (unless you registered something else).
8. Press **Sign in with Threads**. Threads opens in your browser.
9. Sign in and allow access.
10. The browser lands on a page that does not load. **That is expected** (see *Why the sign-in page does not load*). Copy the **whole address** from the address bar.
    - It looks like `https://127.0.0.1:52771/callback?code=AQB...#_` ("`#_` will be appended to the end of the redirect URI, but it is not part of the code itself"; NEFORUM strips it).
11. Paste it into NEFORUM. A bare code also works.

### Steps: media host for images and videos

Text-only posts need none.

1. In NEFORUM, open **Settings > Media hosting**.
2. Pick a host:
   - **To start:** pick **Litterbox**. It needs no account and no setup. It is a free service run by a volunteer, with no guarantee: uploads can fail when its server has problems.
   - **For regular posting:** use a storage bucket you own (Backblaze B2, Cloudflare R2, Amazon S3) or a Nextcloud/WebDAV share. A bucket is the most reliable choice.
   - The [media hosting guide](../media-hosts.md) explains each host step by step (in NEFORUM also under *Settings > Media hosting > Guide*).

### Steps: hand-off (no setup)

1. In NEFORUM: **Add account > Threads > Hand-off**.
2. When you publish, check the post in the Threads composer NEFORUM opens.
   - Images and videos: on a phone, pick Threads in the share sheet; on a computer, drag the files into the composer.
   - Threads (several posts): only the first part is prefilled. Paste the rest from the clipboard with **Add to thread**.
3. Tap **Post**.

### Limits and tips

If only role users see posts, **Publish** the app with a **Privacy policy URL**. Use `https://neforus.com/neforum/privacy/` if appropriate or [write your own](../meta-privacy-policy.md). After 90 days without logins, API calls or webhooks, an admin must restore the inactive app in App Dashboard. Reconnect afterwards.

### Access

For 1349245 accept the tester invite. Token Generator requires a public profile. NEFORUM checks `GET /v1.0/debug_token` (`debug_token`) and `GET /v1.0/me` (`/me`). Errors 190 or 10/200-299: reconnect with `threads_content_publish`. Redirects require `https://`, not `http://127.0.0.1` or `neforum://callback`. Paste the return address each time.

Single-use codes and short tokens last 1 hour. `GET /access_token?grant_type=th_exchange_token` gives 60 days. Posting renews eligible tokens after 24 hours (`GET /refresh_access_token?grant_type=th_refresh_token`), measured from connection for unknown ages. After 60 days unrefreshed reconnect. Permissions extend with refresh but before March 22, 2027 private profiles may need approval again after 90 days.

### Posting

Media needs direct public HTTPS files, no redirects, bot checks or short expiry. Cleanup is best effort. Litterbox expires automatically. Text alone needs no host.

- 500 characters (emoji count UTF-8 bytes, often 4). Up to 5 links or `THREADS_API__LINK_LIMIT_EXCEEDED`. Text-only preview `link_attachment`. One `topic_tag`, 1 to 50 characters without `.` or `&`. `reply_control`: `everyone`, `accounts_you_follow`, `mentioned_only`, `followers_only`, `parent_post_author_only`.
- One item or 2 to 20 mixed. Alt text 1,000 characters each. JPEG/PNG sRGB up to 8 MB, 320 to 1440 pixels wide, ratio up to 10:1. MOV/MP4 with moov first, H.264/HEVC and AAC, 5 minutes (300 seconds), 1 GB, 23 to 60 fps, width up to 1920, 0.01:1 to 10:1 (prefer 9:16).
- 4, 17, 32, 613 or 429: wait. `GET /{user-id}/threads_publishing_limit`: 250 posts (each thread part counts), 1,000 replies, 100 deletes per 24 hours (86,400 seconds).
- 24/4279009: media still processing. `EXPIRED`: retry after container expired at 24 hours. `ERROR`: check host (`FAILED_DOWNLOADING_VIDEO`) or video (`INVALID_ASPEC_RATIO`, `INVALID_BIT_RATE`, `INVALID_DURATION`, `INVALID_FRAME_RATE`).

Hand-off: `https://www.threads.com/intent/post?text=…`, `threads.com`, `threads.net/intent/post`, `com.instagram.barcelona`. API: `graph.threads.net/v1.0`, `graph.threads.net` and `graph.threads.com` (`https://graph.threads.com/oauth/access_token`, `https://graph.threads.net/access_token`). Reference: `developers.facebook.com/documentation/threads`, `llms.txt`.

### Sources

New LLM-oriented pages (index: <https://developers.facebook.com/documentation/threads/llms.txt>):

- <https://developers.facebook.com/documentation/threads>
- <https://developers.facebook.com/documentation/threads/get-started>
- <https://developers.facebook.com/documentation/threads/get-started/create-an-app>
- <https://developers.facebook.com/documentation/development/create-an-app/threads-use-case>
- <https://developers.facebook.com/documentation/threads/get-started/get-access-tokens-and-permissions>
- <https://developers.facebook.com/documentation/threads/get-started/long-lived-tokens>
- <https://developers.facebook.com/documentation/threads/troubleshooting/debug-access-token>
- <https://developers.facebook.com/documentation/threads/posts>
- <https://developers.facebook.com/documentation/threads/reference/publishing>
- <https://developers.facebook.com/documentation/threads/troubleshooting>
- <https://developers.facebook.com/documentation/threads/threads-web-intents>
- <https://developers.facebook.com/documentation/threads/changelog>
- <https://developers.facebook.com/documentation/development/build-and-test/app-roles>, <https://developers.facebook.com/documentation/development/build-and-test/app-modes>, <https://developers.facebook.com/documentation/development/create-an-app/app-dashboard/app-states>

Other sources: Threads permissions reference <https://developers.facebook.com/docs/permissions/threads>; HTTPS-only redirect URIs (Meta sample README and issue #32) <https://github.com/fbsamples/threads_api>, <https://github.com/fbsamples/threads_api/issues/32>.
