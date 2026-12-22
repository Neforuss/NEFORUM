# Instagram setup guide

This guide connects Instagram to NEFORUM in one of two ways: hand-off works with any account, **personal included**, and you tap **Share** in Instagram; your own API keys let NEFORUM post for you, but only to a **professional** account. You can add the same Instagram account twice, once per way.

## Steps

There is nothing to set up for hand-off.

1. In NEFORUM, add **Instagram**, choose **Hand off to the app** and click **Add Instagram**.
   - The username is optional and only labels the account in NEFORUM.
2. Publish the post in NEFORUM. It copies your caption to the clipboard.
3. On a phone, the share sheet opens with your photo(s) or video: choose **Instagram**, then Feed, Reel or Story.
   - On a computer, NEFORUM opens https://www.instagram.com/ instead. Click **Create** there and pick the files.
4. Long-press the caption box and tap **Paste**.
5. Tap **Share**.

## Steps: Your own API keys (professional accounts)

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

## Steps: Browser sign-in instead of a token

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

## How it works

*Last checked against Meta's developer documentation (the new `developers.facebook.com/documentation` pages and their `llms.txt` index) on 11 October 2026, and against Meta's App Dashboard during a real setup on the same day. NEFORUM uses the "Instagram API with Instagram Login" on `graph.instagram.com`, Graph API v25.0.*

| | Hand-off (default) | Your own API keys |
|---|---|---|
| Account type | Any account, **personal included** | **Professional only** (Business or Creator) |
| What you do | Paste the caption and tap **Share** in Instagram | Nothing. NEFORUM posts for you |
| Cost | Free | Free (Meta does not charge for the API) |
| Quota | None from NEFORUM | 100 API posts per account per rolling 24 hours according to the publishing guide; other pages say 50 (see "Where Meta's documentation disagrees") |
| App review | Not needed | Not needed, as long as you only post to **your own** accounts |
| Extra setup | None | A Meta developer app, the Instagram Tester role **and** a media host |

**Personal accounts cannot post through any official API.** The old Basic Display API, which worked with personal accounts but could never publish, was shut down on 4 December 2024. For personal accounts use Hand-off, or switch the account to professional: it is free and takes a minute in the Instagram app.

**A free Meta developer account and your own Meta app.** NEFORUM is open source, so it cannot ship a secret app key; everyone uses their own app. Standard Access, which every new app gets, covers accounts you own or manage and have added to your app in the App Dashboard (Business Login page). App Review is "Not required" when "My app is only for a business I own or manage" (App Review page).

**Why a media host.** Instagram does not take photo uploads: "the media must be hosted on a publicly accessible server at the time of the attempt." Every Instagram post needs a photo or video, so NEFORUM turns a text-only post into a text card (an image of your words), and that image goes through the host too. Without a host the composer says "Instagram needs a public media host (Settings → Media hosting)". NEFORUM uploads each file to your host just before posting and deletes it right after, where the host allows it.

### Tokens

"Access tokens from the App Dashboard are long-lived and are valid for 60 days" (get-started guide). Instagram does not tell NEFORUM how old a pasted token is, so NEFORUM renews it with `GET /refresh_access_token?grant_type=ig_refresh_token` the first time it publishes after the token is a day old (Meta only refreshes tokens that are at least 24 hours old and not expired). From then on it knows the expiry date and renews about once a week. No app secret is needed for any of this.

With browser sign-in, NEFORUM exchanges the code (valid for 1 hour, usable once) for a short-lived token (`POST https://api.instagram.com/oauth/access_token`), swaps that for a 60-day token (`GET /access_token?grant_type=ig_exchange_token`, needs the app secret) and renews it when it posts, about once a week. Your app secret is used only while connecting and is not stored. "Tokens that have not been refreshed in 60 days will expire and can no longer be refreshed": the 60 days run from the last renewal, so with a weekly renewal the token ends about 53 to 60 days after your last post. Then connect again. Until NEFORUM first renews a pasted token, it knows only that it ends within 60 days.

### Hand-off

- Instagram ignores any caption that arrives through the share sheet, on both Android and iOS. That is why the caption goes on the clipboard instead. On iOS, Instagram may ask "Allow Paste?" the first time.
- Instagram has no web link that opens a pre-filled post, so there is no "web intent" for Instagram.
- Some phones share only the first file when you hand over several at once. If only one arrives, add the rest from your gallery inside Instagram.
- Long posts cannot be split into a thread. Instagram has no threads.

## What gets posted

| Your post | Instagram post |
|---|---|
| 1 photo | Feed photo, with alt text if you wrote one |
| 1 video | Reel (`media_type=REELS`) |
| 2–10 photos/videos | Carousel. Instagram crops every image to the first image's aspect ratio |
| Story | Story with one photo or video. Stories have no caption and no alt text via the API |
| Post + Story | The feed post with your caption, and the same photos or videos as a story on the same account |

Choose **Post**, **Story** or **Post + Story** on the Instagram preview in the composer, under the account's name. The highlighted choice is the one that goes out. NEFORUM remembers it for that account: your next new post starts with the same choice, on every device you sync. Posts you already wrote keep their own.

A story has no caption field, and the API offers no link or post stickers. So when text on photos is on for Instagram (**Edit photos** under the photos in the composer), the story's photos get that text too, in the story's 9:16 frame and the same style. **Write the caption on the Instagram story too** in Settings > Posting, or **Instagram story** in the photo editor, switches this off.

### Photos that don't fit are adjusted for you

A photo outside 4:5 to 1.91:1 (a 3:4 phone photo, a tall screenshot, a panorama), a PNG or WebP, or a file over 8 MB does not stop the post. When you save or post, NEFORUM makes an adjusted copy for Instagram only; every other network gets your photo as it is:

- **Add borders** (the default): the whole photo stays, on a soft blur of its own colours, widened to 4:5 or heightened to 1.91:1.
- **Crop it to fit**: the edges are cut, keeping the middle.
- **Never change my photos**: Instagram shows the error and you replace the photo yourself.

Choose under **Settings > Posting > When a photo does not fit a network**. The composer says what will happen ("art.jpg will be given borders to 4:5 for Instagram"). The copy is a JPEG within 8 MB and keeps the photo's alt text. Videos are never changed; a HEIC photo cannot be read, so convert it to JPEG first.

**GIFs become videos.** Instagram's API takes no GIF. When you save or post, NEFORUM turns an animated GIF into an MP4 video (H.264, 30 frames a second, a silent sound track) that keeps the GIF's own timing and plays it over until the video lasts at least 5 seconds (at most 60). It is fitted to the frame the way photos are: 4:5 in the feed, 9:16 in a story when **Fill the whole frame** is on for Instagram. A single GIF goes out as a Reel, a GIF in a carousel as a video item, and a GIF in a story as a video story. The composer says "party.gif plays as a video on Instagram". A GIF that does not move becomes a JPEG like any photo. On a device that cannot make videos (Linux, or a Windows N edition without the Media Feature Pack), an animated GIF goes as a still picture of its first frame, and the composer says so. With **Never change my photos**, a GIF stops the post. Hand-off hands the GIF itself to the Instagram app. NEFORUM also makes adjusted copies for other networks' limits: Threads (1:10 to 10:1), Telegram (width + height up to 10000), LinkedIn (under 36 million pixels), X (photos up to 5 MB) and file types a network refuses.

Hand-off posts go through the Instagram app, which crops by itself, so only file types it cannot open are converted there.

## Limits

NEFORUM checks these before posting. All numbers are from the IG User Media reference, the content publishing guide and the error-code reference:

- Caption: 2,200 characters, at most 30 hashtags and 20 @mentions. Links in captions are not clickable.
- Photos: "JPEG is the only image format supported" (PNG/GIF/WebP are refused; MPO and JPS too), up to 8 MB, aspect ratio between 4:5 and 1.91:1, 320 to 1440 px wide (others are scaled).
- Alt text: up to 1,000 characters, single photos and carousel photos only ("Reels and stories are not supported").
- Reels: MOV or MP4, 3 seconds to 15 minutes, up to 300 MB, 23–60 fps, at most 1920 px wide, 9:16 recommended.
- Story videos: 3 to 60 seconds, up to 100 MB.
- Carousels: 2 to 10 items, photos and videos mixed; "Carousels count as a single post".
- Publishing quota: see "Where Meta's documentation disagrees".

### Known limitations

- **No scheduling on Instagram's side.** NEFORUM keeps scheduled posts itself and publishes at the chosen time. Instagram's upload containers expire after 24 hours, so NEFORUM sends nothing to Instagram early.
- **Video processing takes time.** NEFORUM checks the status for about five minutes ("once per minute, for no more than 5 minutes"). Long Reels can take longer. If they do, the post fails with a "still processing" message and you can retry.
- Not supported yet: tagging people or products, locations, collaborators, music, cover images for Reels, trial Reels, and resumable video uploads (`rupload.facebook.com`, which Meta only offers to apps using Facebook Login for Business).
- If you ever let *other* people's accounts use your Meta app, Meta requires App Review and Business Verification (Advanced Access). NEFORUM is built for everyone to use their own app.
- Hand-off for stories with stickers, or Android/iOS "Add to Story" deep links, need a Facebook App ID and are not used. The normal share sheet still offers Story.

## Troubleshooting

| What you see | What it means and what to do |
|---|---|
| "This is a personal Instagram account" | Switch to a professional account in Instagram, or use Hand-off. |
| Your account is not listed under *Generate access tokens*, or **Generate token** fails | The account does not have the Instagram Tester role yet, or the invite is not accepted. Do steps 9 to 13. |
| Instagram refuses the pasted token (error 190) | The token expired or was cut off. Click **Generate token** again and paste all of it. |
| "Instagram did not grant permission to publish" | `instagram_business_content_publish` was not added (step 8) or was switched off during sign-in. Add it, then generate a new token or sign in again. |
| "Instagram needs a public media host (Settings → Media hosting)" | No media host is set. Pick one under *Settings > Media hosting*. Text-only posts need one too, because they are posted as a text card image. |
| "... couldn't store the file" or "... refused to store the file" | NEFORUM could not put the file on your media host, even after trying twice. "Couldn't store" (HTTP 500 and similar) is a problem on the host's side, often Litterbox's: try again later, or switch to a bucket you own (see the [media hosting guide](../media-hosts.md)). "Refused" means the host turned this file or your settings down; the message says why. |
| "Error validating verification code ... redirect_uri is identical" | The redirect URI in NEFORUM does not match the one under *Business login settings* character for character (watch the trailing slash), or the code was older than 1 hour / used twice. |
| Error 9 / 2207042 | Daily publishing limit reached; try again the next day. |
| Error 4 / 2207051 | Instagram's spam filter flagged the action (activity restricted to protect the community). Wait before posting again. |
| Error 25 / 2207050 | The account is inactive, checkpointed or restricted. Open the Instagram app and complete what it asks. |
| Error 9004 / 2207052 | Instagram could not download from your media host. Check that the link is public, not behind bot protection or a redirect, not expired, and returns the file itself. |
| Error 36003 / 2207009 | Aspect ratio outside 4:5 to 1.91:1. NEFORUM normally fits photos itself (see "Photos that don't fit are adjusted for you"); check that **Settings > Posting > When a photo does not fit a network** is not set to *Never change my photos*. |
| Error 36000 / 2207004 | Image larger than 8 MB. |
| Error 352 / 2207026 | Unsupported video: use MP4 or MOV. |
| Errors 4, 17, 80002 | Rate limit ("Calls within 24 hours = 4800 * Number of Impressions"). A brand-new account with almost no views can be throttled after a few posts. NEFORUM waits and retries later. |
| Error 24 / 2207008 right after creating the post | Normal for a few seconds; NEFORUM retries as the error-code reference recommends (1–2 retries over 30 seconds to 2 minutes). |
| Other people do not see your posts | Meta's general App modes rule is that data created by an app in Development mode "can only be seen by role users". If that happens, **Publish** the app (left menu). As of October 2026 the only required item was a **Privacy policy URL**; an app icon and a data deletion URL were optional. You can enter NEFORUM's, `https://neforus.com/neforum/privacy/`, or your own: see [A privacy policy URL for your Meta app](../meta-privacy-policy.md). |
| Everything stopped after months of silence | Meta marks an app **Inactive** after 90 days with no logins, API calls or webhooks and invalidates its tokens. An admin must first restore the app in the App Dashboard, then reconnect. Permissions removed for disuse need approving again. |

## Where Meta's documentation disagrees

- **Posts per 24 hours.** The content publishing guide's overview says "Instagram accounts are limited to 100 API-published posts within a 24-hour moving period". The carousel section of the same guide says "50 published posts within a 24-hour period", and the `content_publishing_limit` reference gives `quota_total` as "currently `50`". NEFORUM's own counter allows 100; if Instagram's real limit is lower, Instagram answers with error 9 / 2207042, which NEFORUM reports as a quota problem (fall back to Hand-off, or wait a day).
- **App type.** The App Dashboard page calls the use case *Manage messaging and content on Instagram* (the dashboard itself showed *Manage messaging & content on Instagram* in October 2026); the get-started guide says to "select Business during the creation process". Both work for NEFORUM.
- **Where the token button lives.** The get-started guide says *Instagram > API setup with Instagram business login > Generate token*; the App Dashboard guide calls the page *API setup with Instagram Login* and the section *Generate access tokens*. Same screen, different dashboard generations.
- **Adding your account.** Meta's guides describe adding the account with **Add account** under *Generate access tokens*. In October 2026 the dashboard instead asked for the Instagram Tester role first (steps 9 to 11), and the account then appeared by itself.
- **Error 36001 / 2207005** ("unsupported image format"): the reference lists a fix about permissions and token expiry, which looks like a copy error. NEFORUM treats it as a format problem (convert to JPEG).

## Sources

New LLM-oriented pages (index: <https://developers.facebook.com/documentation/instagram-platform/llms.txt>):

- Overview (access levels, tokens, rate limits): <https://developers.facebook.com/documentation/instagram-platform/overview>
- Instagram API with Instagram Login: <https://developers.facebook.com/documentation/instagram-platform/instagram-api-with-instagram-login>
- Get started (Generate token, `/me`): <https://developers.facebook.com/documentation/instagram-platform/instagram-api-with-instagram-login/get-started>
- Business Login for Instagram (authorize, code exchange, long-lived token, refresh): <https://developers.facebook.com/documentation/instagram-platform/instagram-api-with-instagram-login/business-login>
- Create an app: <https://developers.facebook.com/documentation/instagram-platform/create-an-instagram-app>
- Instagram use case in the App Dashboard: <https://developers.facebook.com/documentation/development/create-an-app/instagram-use-case>
- Publish content: <https://developers.facebook.com/documentation/instagram-platform/content-publishing>
- Content publishing limit: <https://developers.facebook.com/documentation/instagram-platform/instagram-graph-api/reference/ig-user/content_publishing_limit>
- IG User Media (image and video specifications): <https://developers.facebook.com/documentation/instagram-platform/instagram-graph-api/reference/ig-user/media>
- Access token (`ig_exchange_token`): <https://developers.facebook.com/documentation/instagram-platform/reference/access_token>
- Refresh access token: <https://developers.facebook.com/documentation/instagram-platform/reference/refresh_access_token>
- Error codes: <https://developers.facebook.com/documentation/instagram-platform/instagram-graph-api/reference/error-codes>
- App Review: <https://developers.facebook.com/documentation/instagram-platform/app-review>
- App states (inactive apps): <https://developers.facebook.com/documentation/development/create-an-app/app-dashboard/app-states>
- Sharing to Feed / Stories (hand-off): <https://developers.facebook.com/documentation/instagram-platform/sharing-to-feed>, <https://developers.facebook.com/documentation/instagram-platform/sharing-to-stories>

Older pages: Graph API rate limiting <https://developers.facebook.com/docs/graph-api/overview/rate-limiting>, permissions reference <https://developers.facebook.com/docs/permissions>.
