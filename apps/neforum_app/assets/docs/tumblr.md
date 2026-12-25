# Tumblr setup guide

Use your own app for automatic posts.

## Steps

These steps set up "Your own API keys". Registering the app takes about a minute.

1. Sign in to Tumblr in your browser and open <https://www.tumblr.com/oauth/apps>.
2. Click **Register application**.
3. Fill in:
   - **Application Name**: anything, e.g. `NEFORUM for Ada`.
   - **Application Website**: any web address, for example `https://github.com/Neforuss/NEFORUM`.
   - **Application Description**: e.g. `Posting from my own NEFORUM app`.
   - **Administrative contact email**: your e-mail address.
   - **Default callback URL**:

     ```
     http://localhost:52771/callback
     ```

   - **OAuth2 redirect URLs** (space separated). Enter both addresses on one line:

     ```
     http://localhost:52771/callback neforum://callback/
     ```

     The first one is for NEFORUM on Windows and Linux, the second for Android, iPhone and macOS. **Keep the slash at the end of `neforum://callback/`**: Tumblr only accepts app addresses like this one when they end in a slash. Each address must match exactly, character for character. Use `localhost`, not `127.0.0.1`: Tumblr refuses to save `127.0.0.1` addresses.
4. Click **Register**. Tumblr only switches on OAuth 2 for an app once it has at least one OAuth2 redirect URL.
5. On the app list, copy the **OAuth Consumer Key**.
6. Click **Show secret key** and copy the **Secret Key** too.
7. In NEFORUM go to **Accounts > Add > Tumblr > Your own API keys** and paste both keys.
   - Leave **Redirect URI (advanced)** empty.
8. Optionally fill in **Blog name**: the blog to post to, i.e. the part before `.tumblr.com`.
   - Leave it empty to use your main blog.
   - To post to several blogs, add one NEFORUM account per blog. They can all use the same keys.
9. Click **Connect**. Your browser opens Tumblr's permission page.
10. Click **Allow**. NEFORUM asks for `basic` (read your blog list), `write` (create posts) and `offline_access` (stay signed in).

## More help

### Steps: stay connected on several devices (OAuth 1.0a keys)

1. Register the app as above. Sign in at <https://api.tumblr.com/console>. Paste the same app's **OAuth Consumer Key** and **Secret Key**. Select **Authenticate**, **Allow**, then **Show keys**.
2. In **Accounts > Add > Tumblr > Your own API keys**, paste both app keys, **Token** into **OAuth Token**, and **Token Secret** into **OAuth Token Secret**. Set **Blog name** for a side blog. **Connect** checks your blog list without a browser or redirect.
3. Use the same four keys on each device or copy them with **Settings > Move to another device**. Anyone holding them can post to your blogs. Remove the app's Tumblr access to revoke them. Correct clock drift of more than a few minutes if Tumblr rejects the keys.

Each token belongs to your user and app: the same keys work for all your blogs. Reconnect an existing account with keys to replace its browser sign-in and keep its posts associated.

Browser sign-in lasts 42 minutes. After 42 days of inactivity, or if access was revoked, click **Reconnect**. Renewal on one device invalidates another device's copy. OAuth 1.0a keys require no renewal and have no published lifetime. Your Secret Key stays in secure storage and is sent only to Tumblr.

### Hand-off

1. Choose **Accounts > Add > Tumblr > Hand-off**. Check the editor when publishing. Title, text and link are on the clipboard; copy tags and alt text individually from the hand-off window.
2. On mobile choose **Tumblr** (Android: `com.tumblr`; iPhone: share extension). Paste missing text and add tags.
3. On desktop, the [paired browser extension](../browser-extension.md) fills the full editor, including files, without a media host. Use **Insert** for tags. Editors: `https://www.tumblr.com/new/text`, `https://www.tumblr.com/new/photo`, `https://www.tumblr.com/new/video`, `https://www.tumblr.com/new/link` (link card above text).
4. Without the extension, `https://www.tumblr.com/widgets/share/tool` fills title, text and tags. For photos, configure a **media host** in **Settings** (S3/R2, WebDAV, Litterbox or your links). NEFORUM requests a 24-hour lifetime. The photo post or photoset includes caption, tags and source (link or `tumblrSourceUrl`). Add alt text manually.
5. Without a host, after a failed upload, or for local video, use **Save media to Downloads** and attach files in the photo/video editor. No host means no upload. The share tool accepts video-service links or embed codes only. Paste text, add tags and click **Post now**.

### Post types

Text, photo, video and link are automatic. For others, open **Customize for Tumblr** (sliders beside Tumblr) > **Post type**:

- **Quote**: enter the quote as text and attribution in **Quote source** or title. Tumblr displays quote styling and source.
- **Chat**: one line per speaker, e.g. `Alex: Did you see it?`. Tumblr shows the title and bold speaker names.
- **Audio**: put a SoundCloud, Spotify or Bandcamp track URL in Link or text. Commentary appears below the player.
- Hand-off prefills quote/chat in the share tool; paste audio links at `https://www.tumblr.com/new/audio`. The extension opens `/new/quote`, `/new/chat` or `/new/audio`, fills the audio URL and text, and offers **Insert** for quote sources.

### Automatic posting

- One paragraph per line, split at spaces above 4,096 characters. Maximum 524,288 characters per post. Title becomes a heading. Inline links are clickable; the post link becomes a preview and source. Tags occupy their own field, with commas converted to spaces.
- Up to 30 RGB images: JPEG/PNG/WEBP 20 MB each, GIF 10 MB. CMYK is refused. One MP4/MOV up to 500 MB and 10 minutes. If Tumblr says "still processing your previous video", NEFORUM retries a few minutes later.
- Set `state` to `published` (default), `queue`, `draft` or `private`. Private visibility creates a private post. **Unlisted and followers-only publish publicly.** Long text stays in one post. Set mature community labels on tumblr.com after posting; the API lacks content warnings and labels.
- Scheduling sends `state` `queue` with `publish_on` immediately. Edits, rescheduling, deletion and publish-now first remove the queued copy via `/post/delete`. Drafts, private posts and posts due within 5 minutes plus upload time stay scheduled locally. Publication replaces the queued post ID, so scheduled posts link to your blog. If a queued item disappears within 5 minutes of publication, it may already be live.

### Limits

Both tiers are free, without review. Per user across apps and website: 250 new posts, 250 image uploads, 20 videos and 60 minutes of video per Tumblr calendar day. On "daily posting limit reached", wait or use hand-off (same limits). Each app gets 1,000 calls/hour and 5,000/day; posting costs one call. Queues hold 1,000 posts (a Premium page says 2,000) and publish 50/day. NEFORUM warns above 30 tags; Tumblr does not confirm this limit. Tumblr prohibits systematic or automated spam.

### Sign-in failed after Allow

Check **OAuth2 redirect URLs** against the addresses in Steps. For an older registered `http://127.0.0.1:52771/callback`, enter it in **Redirect URI (advanced)** or update the registration to `http://localhost:52771/callback`. Windows/Linux require port `52771` and path `/callback` during sign-in. For "The url's domain is not valid", use `localhost`; Tumblr refuses new `127.0.0.1` or LAN addresses such as `192.168.x.x`. Older NEFORUM versions before 1.0.4 defaulted to the numeric loopback.

### Sources

- Tumblr API documentation (OAuth 2, rate limits, NPF post creation, error codes): <https://github.com/tumblr/docs/blob/master/api.md> (also <https://www.tumblr.com/docs/en/api/v2>)
- OAuth 1.0a (HMAC-SHA1 in the `Authorization` header; the "OAuth" authentication level of `/user/info`, `/posts` and `/post/delete`): the "Authentication" section of <https://github.com/tumblr/docs/blob/master/api.md>
- API console (Consumer Key and Consumer Secret, then **Authenticate**; **Show keys** lists Token and Token Secret): <https://api.tumblr.com/console>
- Neue Post Format specification (blocks, 4,096 code points per text block, 30 images and 1 uploaded video per post): <https://github.com/tumblr/docs/blob/master/npf-spec.md>
- Writing posts (524,288 characters per post): <https://help.tumblr.com/knowledge-base/writing-posts/>
- Images and GIFs (20 MB, GIF 10 MB, RGB only, 30 images on the web): <https://help.tumblr.com/knowledge-base/image-gif-troubleshooting/>
- Posting video (MP4/MOV, 500 MB, 10 minutes, 20 videos and 60 minutes a day): <https://help.tumblr.com/knowledge-base/posting-video/>
- Queue limits: <https://help.tumblr.com/knowledge-base/queue/>
- Share button / share tool parameters (`posttype` text, photo, link, quote, chat or video; `content` is one photo URL or a comma-separated list for a photoset; `caption` for photo, link, video and quote posts; `title` only for text, link and chat posts; comma-separated `tags`; `canonicalUrl`): <https://help.tumblr.com/hc/en-us/share-button-documentation/> (<https://www.tumblr.com/docs/en/share_button> redirects there)
- Video by link must come from a supported video service ("If you provide an unsupported service's URI you may receive a 400 response", legacy post creation in <https://github.com/tumblr/docs/blob/master/api.md>)
- iOS: URL schemes are listed as deprecated, the share extension is the supported route: <https://github.com/tumblr/TMTumblrSDK>
- Register an app: <https://www.tumblr.com/oauth/apps>
- API License Agreement: <https://www.tumblr.com/policy/en/api-license-agreement>
- User Guidelines: <https://www.tumblr.com/policy/en/user-guidelines>
- Redirect URL quirks: <https://github.com/tumblr/docs/issues/122> (custom scheme with trailing slash; `state` is required) and <https://github.com/tumblr/docs/issues/101> (domain validation)
- Token lifetimes (42 minutes / 42 days): <https://github.com/tumblr/docs/issues/134>
- Video media must be an object, not an array: <https://github.com/tumblr/docs/issues/88>
