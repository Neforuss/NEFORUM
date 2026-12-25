# X (Twitter) setup guide

API posts spend your X credits. Hand-off is free.

## Steps

Allow about 10 minutes for setup.

1. Sign in at **https://console.x.com** with an X account you own. Accept the Developer Agreement and pay-per-use terms. Open billing and **buy credits**. Set a monthly spending limit if desired.
2. Create a **Project**, then an **App** inside it. Open **User authentication settings** and configure **OAuth 2.0**:
   - **App permissions:** *Read and write*.
   - **Type of app:** *Native App* (no secret). *Web App* and *Automated App or Bot* require a Client Secret.
   - **Callback URI / Redirect URL:** enter both `http://127.0.0.1:52771/callback` (Windows/Linux) and `neforum://callback` (Android/iOS/macOS). No trailing slash or `localhost`. X allows 10 callbacks.
   - **Website URL:** your page or `https://github.com/Neforuss/NEFORUM`. Save.
3. Under **Keys and tokens**, copy the **OAuth 2.0 Client ID** and, for confidential apps, the **Client Secret**. Paste them under **Add account > X > Your own API keys**.
4. Press **Sign in with X**, approve in the browser and check your name and @handle. Enable **Settings > Sync** to share renewed sign-ins across devices.

## More help

### Sign-in and permissions

Scopes: `tweet.read tweet.write users.read media.write offline.access`. Renewing the two-hour sign-in invalidates other devices' copies without Sync. Reconnect after about six months of inactivity or if X "refused to renew the sign-in". Client ID and sign-in method stay in account settings. Removing a browser-connected account revokes its token at X. Removing a keys account leaves the keys active on other devices. To switch methods, reconnect the same account with keys; existing posts retain their account. Tokens and secrets stay in your device's secret store.

X stops accepting **OAuth 1.0a on 31 January 2027**. Reconnect by browser before then; NEFORUM warns you and does not use token exchange. Until then, four non-renewing keys support the same posts, replies, uploads, status checks, alt text and profile reads across devices:

1. Configure the app as above, including callback and website. In **Keys and tokens > API Key and Secret**, copy the Consumer Key and Secret. X shows them once. Regeneration invalidates the old pair everywhere.
2. Under **Access Token and Secret**, choose **Generate** or **Regenerate** *after* granting **Read and write**. Older tokens retain read-only access. Copy both values. The Access Token begins with your numeric user ID and a dash. The app's **Bearer Token** cannot post.
3. Under **Your own API keys**, leave Client ID empty. Fill **API Key**, **API Key Secret**, **Access Token** and **Access Token Secret**. Press **Connect**. NEFORUM reads your profile and rejects read-only keys.
4. Repeat on each device or use **Settings > Move to another device**. Anyone holding the keys can post as you. Regenerate the Access Token and Secret to revoke access everywhere. For HTTP 401, correct clock drift of more than a few minutes.

### Costs and limits

- Self-serve apps can post immediately after funding, without review. Successful posts cost about **$0.015**, or **$0.20 with a URL**. Credits never expire and are nonrefundable (EU/UK: 14-day withdrawal right). Configure spending limits and auto-recharge in the console. Saving an eligible card may earn a one-time starter credit.
- No free API tier for new developers. The former Free tier received a one-time $10 voucher; the former $200/month Basic plan migrated to credits. Self-serve apps cannot quote-post, like or follow.
- Maximum 100 posts per user per 15 minutes and 10,000 per app per 24 hours. Adjust NEFORUM's `x.posts_per_month` warning (default 500) in account settings. Pay-per-use has no fixed monthly cap. NEFORUM cannot see your balance. **CreditsDepleted** (HTTP 402) offers hand-off.
- X rejects duplicate text posted close together. Its policy forbids identical or very similar posts across accounts. Polls, communities, quote posts and editing are unsupported. If a thread fails midway, check which parts posted. NEFORUM reports them and avoids automatic retries.

### Text and media

- Free accounts: 280 characters. Most Latin, Greek and Cyrillic characters count as 1; Chinese, Japanese, Korean and each emoji as 2; links as 23. Overflow becomes numbered replies.
- X Premium (Basic, Premium, Premium+ and The X Subscription): **25,000 characters**, video up to **125 minutes and 16 GB**. NEFORUM reads the plan when connecting with keys (account card: **Read from X**). Correct it there or choose **Ask X again** (one profile read). For hand-off, select the plan during setup or on the account card. See [paid plans](../paid-tiers.md).
- Up to 20 mixed photos/videos per post, in order. Overflow continues in replies. If X rejects 20, NEFORUM retries immediately with 4 photos or 1 video per reply, reusing uploads and keeping that limit for 7 days.
- JPEG, PNG, WEBP or static GIF: 5 MB each. Animated GIF: 15 MB, alone. MP4/MOV: 20 minutes and 8 GB without Premium. Phones may run out of memory loading large videos.
- Photo/GIF alt text: 1000 characters. Set `replySettings` to `following`, `mentionedUsers`, `subscribers` or `verified`. NEFORUM schedules locally and uploads when due; X keeps uploads for 24 hours.
- If X refuses the custom callback, sign in on Windows/Linux using the registered loopback address.

### Free hand-off

1. Choose **Add account > X > Hand-off**. You can add the same account for both methods.
2. Check the prefilled composer (`https://x.com/intent/tweet?text=…&url=…`). Android shares text and up to 4 photos or 1 video to `com.twitter.android`; iOS shares text and media. On Windows/macOS attach files manually.
3. Press **Post**. For threads, reply and paste each following part from the clipboard.

### Sources

- https://docs.x.com/x-api/getting-started/pricing
- https://docs.x.com/changelog
- https://docs.x.com/x-api/posts/creation-of-a-post
- https://docs.x.com/x-api/media/upload-media
- https://docs.x.com/x-api/media/quickstart/media-upload-chunked
- https://docs.x.com/x-api/media/get-media-upload-status
- https://docs.x.com/x-api/media/metadata-create
- https://docs.x.com/x-api/media/quickstart/best-practices
- https://docs.x.com/x-api/fundamentals/rate-limits
- https://docs.x.com/resources/fundamentals/authentication/oauth-2-0/authorization-code
- https://docs.x.com/resources/fundamentals/authentication/oauth-2-0/user-access-token
- https://docs.x.com/resources/fundamentals/authentication/guides/v2-authentication-mapping (OAuth 1.0a user context for `POST /2/tweets` and `GET /2/users/me`)
- https://docs.x.com/resources/fundamentals/authentication/oauth-1-0a/api-key-and-secret
- https://docs.x.com/resources/fundamentals/authentication/oauth-1-0a/obtaining-user-access-tokens (an older page: OAuth 1.0a tokens do not expire)
- https://docs.x.com/fundamentals/authentication/oauth-2-0/oauth-1-0a-token-exchange (OAuth 1.0a ends 2027-01-31; refresh tokens last about 6 months)
- https://docs.x.com/resources/fundamentals/authentication/oauth-1-0a/authorizing-a-request
- https://docs.x.com/resources/fundamentals/authentication/oauth-1-0a/creating-a-signature
- API reference, each listing `OAuth2UserToken` and `UserToken` (OAuth 1.0a): https://docs.x.com/x-api/posts/create-post, https://docs.x.com/x-api/users/get-my-user, https://docs.x.com/x-api/media/upload-media, https://docs.x.com/x-api/media/initialize-media-upload, https://docs.x.com/x-api/media/append-media-upload, https://docs.x.com/x-api/media/finalize-media-upload, https://docs.x.com/x-api/media/get-media-upload-status, https://docs.x.com/x-api/media/create-media-metadata
- https://docs.x.com/fundamentals/developer-apps (OAuth 1.0a app permissions; new tokens after a permission change)
- https://docs.x.com/resources/fundamentals/developer-apps
- https://docs.x.com/resources/fundamentals/counting-characters
- https://docs.x.com/x-for-websites/post-button/guides/web-intent
- https://docs.x.com/developer-terms/policy
- https://docs.x.com/developer-terms/ppu-agreement
