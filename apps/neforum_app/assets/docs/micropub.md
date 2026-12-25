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

### Limits and tips

Free protocol. Pay for hosting, including a hosted Micro.blog plan. No published rate limits. File limits depend on server. Up to 10 images and 1 video. Micro.blog documents JPEG. Untitled timeline posts shorten after 300 characters (600 with block quote). Add a title for full articles.

Windows/Linux client ID `http://127.0.0.1:52771/`. On Android/iOS/macOS, `https://neforum.app/` lacks the callback listing. For strict servers or refused loopback, use a Micro.blog app token or **Client ID (advanced)** with your own metadata page. Reconnect if renewal fails.

Discovery via `Link` or `<link>`: `rel="micropub"`, `rel="indieauth-metadata"` or `rel="authorization_endpoint"` and `rel="token_endpoint"`. Sign-in checks PKCE S256, `state`, `me`, `iss` against `issuer`. Without `profile`, the hostname labels the account.

`GET <micropub>?q=config` returns `q=config` options including `syndicate-to`. Fields: `h=entry`, `content`, `name`, `category[]`, `mp-syndicate-to[]`, `post-status=draft`, `photo`, `photo[]`, `video`, `mp-photo-alt`, `mp-photo-alt[]`. Check `multipart/form-data` support. `201 Created` or `202 Accepted` returns `Location`. Micro.blog links: `microblog://post?text=...`, `blog.micro.android`.

### Sources

- https://micropub.spec.indieweb.org/
- https://indieauth.spec.indieweb.org/
- Micropub extensions (`post-status`, `mp-slug`, `mp-destination`, ...): https://indieweb.org/Micropub-extensions
- https://help.micro.blog/t/posting-api/96 (formerly https://help.micro.blog/2017/api-posting/)
- https://help.micro.blog/2017/api-json/
- https://www.manton.org/2023/10/30/microblog-for-android.html
