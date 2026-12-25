# Instagram setup guide

Hand-off works for personal accounts too. Automatic posting requires a professional account.

## Steps

There is nothing to set up for hand-off.

1. In NEFORUM, add **Instagram**, choose **Hand off to the app** and click **Add Instagram**.
   - The username is optional and only labels the account in NEFORUM.
2. Publish the post in NEFORUM. It copies your caption to the clipboard.
3. On a phone, the share sheet opens with your photo(s) or video: choose **Instagram**, then Feed, Reel or Story.
   - On a computer, NEFORUM opens https://www.instagram.com/ instead. Click **Create** there and pick the files.
4. Long-press the caption box and tap **Paste**.
5. Tap **Share**.

## More help

### Steps: Your own API keys (professional accounts)

### Before you start

1. Make your account professional: in the Instagram app, go to *Settings > Account type and tools > Switch to professional account*.
   - Business and Creator both work. You do **not** need a Facebook Page: "This API setup does not require a Facebook Page to be linked to the Instagram professional account."
2. Pick a media host under *Settings > Media hosting*, even if you only post text. Without one, NEFORUM cannot post anything to Instagram, including text-only posts.
   - **To start:** pick **Litterbox**. It needs no account and no setup. It is a free service run by a volunteer, with no guarantee: uploads can fail when its server has problems.
   - **For regular posting:** use a storage bucket you own (Backblaze B2, Cloudflare R2, Amazon S3) or a Nextcloud/WebDAV share. A bucket is the most reliable choice.
   - The [media hosting guide](../media-hosts.md) explains each host step by step (in NEFORUM also under *Settings > Media hosting > Guide*).

### Create your Meta app (about 5 minutes)

3. Open <https://developers.facebook.com/apps/creation/> and log in. Accept the developer terms if this is your first app.
4. Give the app any name, for example "My NEFORUM".
5. Choose the use case **Manage messaging & content on Instagram**.
   - Meta's docs write *Manage messaging and content on Instagram*; the dashboard's use case switcher later calls it **Instagram API**.
   - If the dashboard instead asks for an app type, pick **Business**: the get-started guide warns that the Instagram Login setup needs a Business app.
   - Want Threads too? Also tick **Access the Threads API**. One app can serve both (see the Threads guide).
6. If the wizard asks *Which business portfolio do you want to connect to this app?*, pick **I don't want to connect a business portfolio yet** and finish the wizard. That is fine for posting to your own accounts.
   - Meta creates a second, Instagram-only app for you, named after yours with `-IG` at the end (for example "My NEFORUM-IG"). It has its own **Instagram app ID**, which is different from the Meta App ID. You only need it for browser sign-in.
7. In the left menu open **Use cases** and click **Customize** on the Instagram use case.
   - The left menu may also list *Facebook Login for Business* even though you did not choose it. You can ignore it.
8. On **Permissions and features**, click **+ Add** next to **`instagram_business_basic`** and next to **`instagram_business_content_publish`**. In October 2026 neither was added by default.
   - The list cuts the names off ("instagram_busines…"). The rows are in alphabetical order: `…_basic`, `…_content_publish`, `…_manage_comments`, `…_manage_insights`, `…_manage_messages`. Each row's description starts with the full name, for example "The instagram_business_content_publish permission…".
   - The card **1. Add required messaging permissions** on *API setup with Instagram login* has a button **Add all required permissions**. It adds `instagram_business_basic` and two messaging permissions, but **not** `instagram_business_content_publish`, so add that one yourself. NEFORUM does not use the messaging permissions; they do no harm.

### Make your account an Instagram Tester (required)

**Generate token** only works for accounts that have the **Instagram Tester** role. The *Generate access tokens* section says so too: it asks you to assign the role in the Roles tab before you go on.

9. In the left menu open **App roles > Roles**.
10. Click **Add People**, choose **Instagram Tester** and enter your Instagram username.
11. Accept the invite in Instagram: **Settings > Apps and websites > Tester invites**.
12. Open **API setup with Instagram login** (left menu, under the Instagram use case; older dashboards: *Instagram > API setup with Instagram business login*).
    - Don't confuse it with *API setup with Facebook login*. The **Instagram app ID** and **Instagram app secret** are shown at the top.
13. In **2. Generate access tokens**, find your account, with its Instagram user ID and a **Generate token** link. In October 2026 no **Add account** click was needed.
    - If your account is not listed, check that you accepted the invite and reload the page.
    - Some dashboards show **Add account** instead: click it, log in to Instagram in the pop-up and follow the prompts.
    - Repeat steps 9 to 13 for every other Instagram account you want to post to.

### Paste a token (quickest, recommended)

14. Still in **Generate access tokens**, click **Generate token** next to your account. An Instagram login pop-up opens.
15. Log in, confirm and copy the token.
16. In NEFORUM go to *Add account > Instagram > Your own API keys* and paste it into **Access token from "Generate token"**.
    - Leave the app ID, secret and redirect fields empty.
17. Press **Connect**. NEFORUM checks the token with `GET /me?fields=user_id,username,...` and refuses personal accounts with a hint. A professional account connects straight away.

### Steps: Browser sign-in instead of a token

Use these instead of steps 14 to 17 if you prefer not to copy a token.

1. On **API setup with Instagram login**, in **Set up Instagram business login**, click **Set up**, then **Business login settings**.
2. Under **OAuth redirect URIs** enter

   ```
   https://localhost:52771/callback
   ```

   Type it exactly. Meta's examples only use `https://` addresses; plain `http://127.0.0.1` and `neforum://callback` are rejected by the dashboard.
3. **Click the suggestion in the dropdown** so it turns into a grey chip, then **Save**.
   - The dashboard sometimes adds a trailing slash; if it does, enter the URI with the slash in NEFORUM's *Redirect URI* field too.
4. Fill in the **Deauthorization callback URL** and **Data deletion request URL** on the same screen if the dashboard insists (the same address is fine).
5. In NEFORUM paste the **Instagram app ID** and **Instagram app secret** from the top of *API setup with Instagram login*.
   - That is the ID of the `-IG` app from step 6, **not** the Meta App ID under *App settings > Basic*.
6. Press **Sign in with Instagram**.
7. Log in and allow `instagram_business_basic` and `instagram_business_content_publish`.
8. Instagram sends your browser to `https://localhost:52771/callback?code=...#_`. That page **will not load**, which is expected. Copy the **whole address** from the address bar.
9. Paste it into NEFORUM. This works on phones too.

### Limits and tips

If only role users see posts, **Publish** the app with a **Privacy policy URL**. Use `https://neforus.com/neforum/privacy/` if appropriate or [write your own](../meta-privacy-policy.md). After 90 days without logins, API calls or webhooks, an admin must restore the inactive app in App Dashboard. Reconnect afterwards.

### Access and hosting

Dashboard tokens last 60 days. Paste a fresh complete token on 190. Browser codes work once for 1 hour. `POST https://api.instagram.com/oauth/access_token` then `GET /access_token?grant_type=ig_exchange_token` gives 60 days. App secret isn't kept. NEFORUM renews when posting after 24 hours, then roughly weekly (`GET /refresh_access_token?grant_type=ig_refresh_token`). Reconnect after 60 days without renewal (about 53 to 60 days after your last post). Until its first renewal, a pasted token has at most 60 days left.

Even text becomes an image on a public media host. Use **Settings > Media hosting**. Serve direct files without redirects, bot checks or expired links. Check host after two failures (500) or 9004/2207052. Scheduling stays local. Containers expire after 24 hours. Processing beyond about five minutes may fail.

### Media

- Captions 2,200 characters, 30 hashtags, 20 mentions. Links aren't clickable. Photo alt text 1,000 characters. One video becomes a Reel (`media_type=REELS`). Carousels crop 2 to 10 items to the first ratio.
- JPEG, 8 MB, 4:5 to 1.91:1, width 320 to 1440. No raw PNG/GIF/WebP/MPO/JPS. For 3:4 or other mismatches use **Settings > Posting > When a photo does not fit a network**. **Add borders** keeps all, **Crop it to fit** cuts edges, **Never change my photos** risks rejection. Hand-off crops in Instagram.
- MOV/MP4 Reels 3 seconds to 15 minutes, 300 MB, 23 to 60 fps, width 1920 maximum, prefer 9:16. Story video 3 to 60 seconds, 100 MB. GIFs convert to silent H.264 MP4 at 30 fps, 5 to 60 seconds, 4:5 feed or 9:16 Story with **Fill the whole frame**. Animated GIFs keep their timing and loop to reach 5 seconds. A single GIF becomes a Reel, a carousel GIF a video item, and a Story GIF a video Story. Static GIFs become JPEGs. Linux and Windows N without Media Feature Pack send only the first frame when video conversion is unavailable. **Never change my photos** stops a GIF post. Hand-off passes the original GIF. Other photo adjustments include Threads (1:10 to 10:1), Telegram (width + height up to 10000), LinkedIn (under 36 million pixels) and X (5 MB).
- **Post + Story** sends both. Story takes one photo or video, no caption, alt text or link/post stickers. Text from **Edit photos** (under the photos in the composer) goes on Story photos too. Turn that off with **Write the caption on the Instagram story too** in Settings > Posting, or **Instagram story** in the photo editor.

### Errors

- 9/2207042: wait until next day. Rolling 24 hours: NEFORUM allows 100 posts but `content_publishing_limit` gives `quota_total` of `50`. 4, 17, 80002: 4800 calls per impression per day. New accounts may throttle quickly.
- 4/2207051: spam restriction, wait. 25/2207050: complete account checks in Instagram. 24/2207008: allow 1 to 2 retries over 30 seconds to 2 minutes.
- 36003/2207009: ratio. 36000/2207004: size. 36001/2207005: convert to JPEG. 352/2207026: use MOV/MP4.

API v25.0: `graph.instagram.com`, `rupload.facebook.com`, `developers.facebook.com/documentation`, `llms.txt`.

### Sources

New LLM-oriented pages (index: <https://developers.facebook.com/documentation/instagram-platform/llms.txt>):

- <https://developers.facebook.com/documentation/instagram-platform/overview>
- <https://developers.facebook.com/documentation/instagram-platform/instagram-api-with-instagram-login>
- Get started (Generate token, `/me`): <https://developers.facebook.com/documentation/instagram-platform/instagram-api-with-instagram-login/get-started>
- <https://developers.facebook.com/documentation/instagram-platform/instagram-api-with-instagram-login/business-login>
- <https://developers.facebook.com/documentation/instagram-platform/create-an-instagram-app>
- <https://developers.facebook.com/documentation/development/create-an-app/instagram-use-case>
- <https://developers.facebook.com/documentation/instagram-platform/content-publishing>
- <https://developers.facebook.com/documentation/instagram-platform/instagram-graph-api/reference/ig-user/content_publishing_limit>
- <https://developers.facebook.com/documentation/instagram-platform/instagram-graph-api/reference/ig-user/media>
- Access token (`ig_exchange_token`): <https://developers.facebook.com/documentation/instagram-platform/reference/access_token>
- <https://developers.facebook.com/documentation/instagram-platform/reference/refresh_access_token>
- <https://developers.facebook.com/documentation/instagram-platform/instagram-graph-api/reference/error-codes>
- <https://developers.facebook.com/documentation/instagram-platform/app-review>
- <https://developers.facebook.com/documentation/development/create-an-app/app-dashboard/app-states>
- <https://developers.facebook.com/documentation/instagram-platform/sharing-to-feed>, <https://developers.facebook.com/documentation/instagram-platform/sharing-to-stories>

Older pages: Graph API rate limiting <https://developers.facebook.com/docs/graph-api/overview/rate-limiting>, permissions reference <https://developers.facebook.com/docs/permissions>.
