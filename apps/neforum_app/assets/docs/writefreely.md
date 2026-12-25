# Write.as and WriteFreely setup guide

Connect your blog for automatic posts.

## Steps

1. In NEFORUM, add **Write.as / WriteFreely**.
2. Under **Server**, keep `https://write.as`, or enter your WriteFreely server, for example `https://blog.example.org`.
3. Enter your **Username** and **Password**.
   - For **anonymous posting** on Write.as, leave the username empty.
4. Optionally enter a **Blog alias**: the blog to post to, for example `poems` for `write.as/poems`.
   - If you leave it empty, NEFORUM uses your first blog.
5. Turn on **Upload images to Snap.as** only for a Write.as account that has Snap.as access (see *Images*).
6. Press **Connect**.

You don't register any redirect address: there is no OAuth.

## More help

### Steps: hand-off

1. In NEFORUM, add **Write.as / WriteFreely**, choose **Hand-off** and enter your server.
2. Sign in to your account in the browser.
3. When you publish, paste the text into a new post on the site NEFORUM opens.
4. Press **Publish**.

### Limits and tips

Blog settings control visibility (public, unlisted, private or password), not individual posts. NEFORUM discards anonymous edit tokens. You cannot edit or delete anonymous posts here. Free Write.as accounts start with a few posts daily, increasing with age. Bursts cause 429. Paid plans exempt. Other servers vary.

`POST /api/auth/login` stores only a token. Self-hosted tokens have no expiry, Write.as publishes none. Removal revokes via `DELETE /api/auth/me`. Blogs use `GET /api/me/collections`, `POST /api/collections/{alias}/posts` and links like `https://write.as/alice/my-title`. Other posts use `POST /api/posts` and `https://write.as/{id}`.

Schedule locally. Images use `POST https://snap.as/api/photos/upload` or public S3, R2 or WebDAV storage and `![alt text](url)`. Markdown: `# Title`, `#`, `#hashtags`, `#tags`. Options include `slug`, `lang`, `rtl`, `font` (`mono`, `sans`, `serif`).

### Sources

- https://developers.write.as/docs/api/
- https://developers.snap.as/docs/api/
- https://discuss.write.as/t/new-rate-limits-on-publishing/2658
- https://writefreely.org/
