# Micropub setup guide

For other ways to post, see **More help**.

## Steps

1. In NEFORUM, add **Micropub**.
2. Enter **your site URL**, for example `alice.micro.blog` or `https://alice.example/`.
   - WordPress: first install the **IndieAuth** and **Micropub** plugins and check that your home page shows the `rel` links listed under *How it works*.
3. Leave **App token** empty and press **Connect**. Your site's sign-in page opens in the browser.
4. Approve the request. NEFORUM asks for:
   - **create** (write posts)
   - **media** (upload files)
   - **profile** (so your server may send your name and photo)
5. Wait for the browser to send you back to NEFORUM:
   - Windows and Linux: `http://127.0.0.1:52771/callback`
   - Android, iOS and macOS: `neforum://callback`

You don't register anything. On Android, iOS and macOS, servers that check redirect addresses refuse this sign-in (see *Client ids*): sign in on Windows or Linux, or use a Micro.blog app token.

## More help

### Steps: Micro.blog app token

1. Sign in at https://micro.blog and open **Account > App tokens**.
2. Create a token named `NEFORUM`.
3. In NEFORUM, add **Micropub** and enter your blog address (`yourname.micro.blog` or your custom domain).
4. Paste the token into **App token**.

Micro.blog publishes no end date for app tokens. They stop working when you delete them.

### Ways to connect

As of October 2026, Micropub and IndieAuth are open standards.
| Tier | What you need | Cost | Limits |
|---|---|---|---|
| **Open API** (the only tier) | A site with Micropub and IndieAuth turned on, or a Micro.blog app token | Free protocol. Micro.blog needs a paid hosted plan if Micro.blog hosts your blog. Your own site costs whatever your hosting costs. | No published rate limits. File sizes are set by your site. |

**WordPress:** with the **IndieAuth** and **Micropub** plugins, use the browser sign-in above.

### How it works

### When you connect

- **Discovery.** NEFORUM reads your home page, then the IndieAuth metadata document, if there is one.
  - `rel="indieauth-metadata"`, or the older `rel="authorization_endpoint"` and `rel="token_endpoint"`
  - `rel="micropub"`
  It checks both the HTTP `Link` header and the HTML `<link>` tags.
- **Sign-in.** It uses the IndieAuth authorization code flow with PKCE (S256), the `me` parameter and a random `state`. If your server sends an `iss` value back, NEFORUM checks it against the metadata's `issuer`.
- **Token.** It exchanges the code at your token endpoint. If the token response names a different `me`, NEFORUM checks that the new URL uses the same authorization server, or it refuses.
- **Configuration.** It calls `GET <micropub>?q=config` to find:
  - your **media endpoint**
  - your **syndication targets** (`syndicate-to`)
  - your **destinations** (Micro.blog blogs)
- **Token refresh.** If your server issues expiring tokens with a refresh token, NEFORUM renews them before posting.

### Client ids

You don't register anything.
- **On Windows and Linux** NEFORUM uses the loopback client id `http://127.0.0.1:52771/`. The IndieAuth spec says servers must not fetch a loopback client id, and the redirect address is on the same host and port, so your server has nothing to check.
- **On Android, iOS and macOS** the redirect `neforum://callback` is on a different "host" than any web client id. A server that checks redirect addresses only accepts it if the client id page lists it. NEFORUM uses `https://neforum.app/`, but as of October 2026 that page does not exist yet, so servers that check will refuse the sign-in.

Leave **Client ID (advanced)** empty unless you host your own client metadata page that lists NEFORUM's redirect address. Some servers refuse loopback client ids; then you need such a page or an app token.

### Posting

NEFORUM sends a form-encoded `h=entry` request. Every Micropub server must accept this format.
| Post field | Micropub property |
|---|---|
| Text | `content`. Micro.blog and most servers render Markdown. |
| Title (optional) | `name`. With a title, the post is a full article. Without one, it's a note. |
| Tags | `category[]` |
| Link | Added to the end of the text |
| Images and video | Uploaded one by one to your **media endpoint**, then sent as `photo` / `photo[]` / `video` URLs |
| Alt text | `mp-photo-alt` / `mp-photo-alt[]` (Micro.blog supports this) |

**If your site has no media endpoint,** the files go in a single `multipart/form-data` request with the post.

Your server answers with `201 Created` or `202 Accepted`. The `Location` header is the post's address, and NEFORUM links to it.

**Micropub options** (the post's **Customize** sheet; all but Publish as are under **More options**):
| Option | What it does | Micropub parameter |
|---|---|---|
| Publish as: Draft | Creates a draft | `post-status=draft` |
| Address (slug) | Sets the post's slug | `mp-slug` |
| Syndicate to | Cross-posts to targets from `q=config`, as UIDs separated by commas. You can also save a default in the account settings. | `mp-syndicate-to[]` |
| Destination | Picks one blog on a multi-blog Micro.blog account | `mp-destination` |

### Hand-off

- **Micro.blog:** NEFORUM shares the post to the Micro.blog app. On Android that's `blog.micro.android`. On iOS it uses `microblog://post?text=...`.
- **Other sites:** NEFORUM copies the text and opens your home page.

### Limits

- **Alt text.** In form-encoded and multipart requests, the Micropub spec has no standard field for alt text. NEFORUM sends `mp-photo-alt`.
- **Micro.blog timeline.** Untitled posts longer than 300 characters are shortened in the timeline (600 if the post contains a block quote).
- **No server-side scheduling.** Micropub has no standard way to schedule.
- **No threads, content warnings or visibility.** None of these are part of core Micropub, so NEFORUM doesn't send them.
- **Images per post.** The spec sets no limit. NEFORUM sends at most 10 images and 1 video per post.
- **File types and sizes** depend on your server.
- **Discovery limits.** NEFORUM finds links with a lightweight parser.
- **Client id on Android, iOS and macOS.** `https://neforum.app/` does not publish NEFORUM's redirect address yet, so servers that verify redirects refuse sign-ins from these devices.
- **Profile.** Servers may ignore the `profile` scope.

### Sources

- Micropub specification (W3C Recommendation): https://micropub.spec.indieweb.org/
- IndieAuth specification: https://indieauth.spec.indieweb.org/
- Micropub extensions (`post-status`, `mp-slug`, `mp-destination`, ...): https://indieweb.org/Micropub-extensions
- Micro.blog posting API: https://help.micro.blog/t/posting-api/96 (formerly https://help.micro.blog/2017/api-posting/)
- Micro.blog JSON / app tokens: https://help.micro.blog/2017/api-json/
- Micro.blog for Android (share target): https://www.manton.org/2023/10/30/microblog-for-android.html
