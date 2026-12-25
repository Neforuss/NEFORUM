# Reddit setup guide

Without an approved Reddit app, use hand-off under More help.

## Steps

These steps set up "Your own API keys" (once, about 5 minutes).

1. Sign in to Reddit in your browser and open **https://www.reddit.com/prefs/apps**.
   - If you only see the Responsible Builder Policy, first request access through the form Reddit links to there. Describe NEFORUM as a personal, open-source (GPL-3.0) cross-posting app that only posts what you write, to subreddits you choose.
2. Press **create another app…** (or **are you a developer? create an app…**).
3. Fill in the form:
   - **name:** `NEFORUM` (or anything you like)
   - **type:** choose **installed app**. Don't choose *script*: a script app can only sign in with your password. Don't choose *web app*: it needs a secret that NEFORUM can't keep.
   - **description / about url:** optional. For example `https://github.com/Neforuss/NEFORUM`
   - **redirect uri:** enter exactly `http://127.0.0.1:52771/callback` for NEFORUM on **Windows and Linux**, or `neforum://callback` for NEFORUM on **Android, iOS and macOS**.

     A Reddit app has **only one** redirect uri, and Reddit compares it character for character. If you use NEFORUM on devices from both groups (Windows or Linux, and Android, iOS or macOS), create two installed apps (one per redirect uri), or connect from devices of one group only.
4. Press **create app**.
5. Copy the **client ID**: the short code right under the words *installed app* at the top of the app box. An installed app has no secret.
6. In NEFORUM: **Add account → Reddit → Your own API keys**.
7. Paste the client ID.
8. Optionally enter a default subreddit.
   - Leave out `r/`. Use `u_yourname` to post on your own profile.
9. Press **Connect**. Your browser opens Reddit's consent page (a compact version on Android, iOS and macOS).
10. Press **Allow**. NEFORUM shows `u/yourname`.

## More help

### Steps: hand-off

1. In NEFORUM: **Add account → Reddit → Hand-off**.
2. Sign in to Reddit in your browser (or use the Reddit app on your phone).
3. When you publish, check the title and text on Reddit's *Create post* page, and attach images or videos by hand on a computer.
4. Press **Post**.

### Limits and tips

Reddit aims to answer within 7 days but often declines small projects. Free non-commercial use up to 100 requests/minute per client ID. Higher usage costs $0.24 per 1,000 calls. Commercial use requires written approval. No training AI on Reddit data. Account anti-spam limits still apply. Check subreddit rules, required flair and banned domains yourself.

NEFORUM counts one request per post (`reddit.requests_per_minute`), but images take about 4 and videos 6. On 429 wait for `X-Ratelimit-Reset`. For 401/403 reconnect or hand off. Access may be revoked, unapproved or suspended.

### Access

Scopes `identity`, `submit`, `read`, `mysubreddits`, `flair`. Secure storage holds the 1-hour access token renewed on posting and refresh token (`duration=permanent`, [lifetime unconfirmed](../sign-in-lifetimes.md)). Removal revokes via `/api/v1/revoke_token`. Requests identify `<platform>:org.neforum.app:v0.1.0 (by /u/yourname)`.

### Posting

- Title 300 characters (first line fallback), Markdown body 40,000, no threads. Link and single-image text becomes a first comment (10,000 characters). Disable via `bodyAsComment` = `false`. Galleries retain body. Media links go in text.
- One image or 2 to 20 gallery items, JPEG/PNG/GIF, 20 MB each. Alternatively one MP4/MOV, 1 GB and 15 minutes. Limits from Help weren't independently confirmed. Set `videoPoster` or get a dark 16:9 thumbnail. `videogif: true` loops silently.
- `subreddit` (`pics` or `r/pics`), `flairId` 36 characters, `flairText` 64, `nsfw`, `spoiler`, `sendReplies` and `resubmit` (last two default true), `videogif`.
- `POST /api/media/asset.json` then `POST /api/submit` (`kind=image`, `kind=video`) or `POST /api/submit_gallery_post.json`. If processing confirmation fails after 90 seconds the post likely exists. Check **Submitted** before resending.

Hand-off: `reddit.com/submit`, `https://www.reddit.com/r/<subreddit>/submit?title=…&text=…`, `https://www.reddit.com/submit?…`, `?text=`, `?url=`, `?title=…&url=…`, Android `com.reddit.frontpage`.

Reddit documents arbitrary redirect URIs for installed apps. Only `http://localhost:8080` has independent confirmation. Report a rejected callback.

### Sources

- https://www.reddit.com/dev/api/oauth (endpoint reference: `/api/submit`, `/api/comment`, scopes)
- https://github.com/reddit-archive/reddit/wiki/OAuth2 (authorize, token, refresh and revoke)
- https://github.com/reddit-archive/reddit/wiki/OAuth2-App-Types (installed apps, redirect URIs)
- https://github.com/reddit-archive/reddit/wiki/API (User-Agent rules, rate-limit headers)
- https://support.reddithelp.com/hc/en-us/articles/42728983564564-Responsible-Builder-Policy
- https://www.reddit.com/r/redditdev/comments/1oug31u/
- https://www.reddit.com/r/reddit/comments/145bram/
- PRAW `Subreddit.submit_image` / `submit_video` / `submit_gallery` (media lease flow): https://github.com/praw-dev/praw/blob/v7.8.1/praw/models/reddit/subreddit.py
- https://github.com/Docile-Alligator/Infinity-For-Reddit
- https://www.reddit.com/.well-known/apple-app-site-association (iOS universal link for `/submit`)
- https://play.google.com/store/apps/details?id=com.reddit.frontpage
