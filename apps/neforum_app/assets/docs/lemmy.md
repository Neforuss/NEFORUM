# Lemmy setup guide

For other ways to post, see **More help**.

## Steps

1. In NEFORUM, add **Lemmy** and enter your instance, for example `lemmy.world`.
   - You can also paste your handle (`@you@lemmy.world`).
2. Enter your **username** (without `@instance`) or your **email**.
3. Enter your **password**.
4. If you turned on two-factor authentication (Settings > Account > 2FA), also enter the current 6-digit code from your authenticator app.
   - If you leave it out, NEFORUM asks for it.
5. Optionally enter a **default community**, for example `!technology@lemmy.world`.
   - You can also paste the community's web address (`https://lemmy.world/c/technology`).
   - For communities on your own instance, the bare name (`asklemmy`) is enough.
6. Press **Connect**.
7. Optional: tick **Bot account** in your Lemmy settings if you mostly cross-post. Many communities and instances ask automated or cross-posting accounts to do this.

## More help

### Steps: Hand-off without a password

1. Log in to your instance in your browser.
2. In NEFORUM, add **Lemmy**, choose **Hand off to the app** and enter your instance and, optionally, a default community.
3. Click **Add Lemmy**.
4. Publish the post in NEFORUM. It opens the instance's **Create post** page with the title, link, text and community filled in, and puts your text on the clipboard.
5. Upload the image on the page with the image button next to the URL field, if your post has one.
6. Press **Create**.

### Limits and tips

Free. Password login only. NEFORUM checks `GET /api/v3/site` and stores only the token from `POST /api/v3/user/login`. No expiry on 0.19 (including 0.19.20). On 1.0 NEFORUM requests persistent login. Pre-1.4 connections there expire after one week. Reconnect after password change, logout or removal (`POST /api/v3/user/logout`).

One community per target. Repeated cross-posts may count as spam. Defaults per IP: 6 posts per 10 minutes and 6 image uploads hourly. Title 3 to 200 characters, first line fallback. Markdown 50,000 characters, no threads. HTTP, HTTPS or magnet URL up to 2,000 characters. One image (`POST /pictrs/image`) becomes the URL, `alt_text` up to 1,500 characters. Assumed 20 MB, but instances may lower or disable uploads. Audio since 1.4.1 becomes still-image video at 1 fps (900 frames, 15 minutes), otherwise a hosted link. Schedule locally.

`GET /api/v3/community?name=...` accepts `name` or `name@instance`. Check federation for `resolve_object` issues. PieFed's claimed 95% similarity doesn't make `/api/alpha` compatible (`title`, `{username, password}`). Use federation. Mbin/Kbin OAuth2 (`POST /api/client`, sometimes admin-only, default 2 threads per 6 minutes) isn't supported. Use federation with `https://kbin.earth/m/fediverse`. Tags use `#tags`.

### Sources

- https://join-lemmy.org/api/
- https://join-lemmy.org/docs/contributors/09-api-v4.html
- https://join-lemmy.org/news/2026-05-19_-_Open_beta_testing_for_Lemmy_1.0.0
- `CreatePost` type (0.19): https://github.com/LemmyNet/lemmy-js-client/blob/release/v0.19/src/types/CreatePost.ts
- https://github.com/LemmyNet/lemmy-js-client/blob/release/v0.19/src/http.ts
- https://github.com/LemmyNet/lemmy/blob/release/v0.19/crates/utils/src/error.rs
- https://github.com/LemmyNet/lemmy/blob/main/crates/utils/src/utils/validation.rs
- https://github.com/LemmyNet/lemmy/blob/release/v0.19/crates/utils/src/rate_limit/mod.rs
- https://github.com/LemmyNet/lemmy-ui/blob/release/v0.19/src/shared/components/post/create-post.tsx
- https://docs.joinmbin.org/app_developers/
- PieFed API: `https://<instance>/api/alpha/swagger`
