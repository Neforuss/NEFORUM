# YouTube videos setup guide

Upload one video with a required title and a description. For channel posts, use [YouTube Posts](youtube_posts.md).

## Steps

These steps create your own Google app for "Your own API keys" (about 10 minutes). Read *Before you use the API* below first, and connect from NEFORUM on Windows, macOS or Linux.

1. Open <https://console.cloud.google.com/projectcreate> and create a project (any name, e.g. "NEFORUM for me").
2. Open <https://console.cloud.google.com/apis/library/youtube.googleapis.com> and click **Enable** on **YouTube Data API v3**.
3. Open **Google Auth Platform** (called "OAuth consent screen" in older guides) at <https://console.cloud.google.com/auth/overview> and click **Get started**.
4. Enter an app name and your e-mail address, choose **External** as the audience, add your contact e-mail and finish.
5. Go to **Audience** and click **Publish app** so the status is **In production**.
   - If you'd rather stay in *Testing*, add your own Google address under **Test users** and expect to reconnect weekly.
6. Go to **Data Access**, click **Add or remove scopes**, add these three and **Save**:
   - `https://www.googleapis.com/auth/youtube.upload` (upload videos)
   - `https://www.googleapis.com/auth/youtube.readonly` (lets NEFORUM show which channel is connected)
   - `https://www.googleapis.com/auth/youtube.force-ssl` (lets NEFORUM delete a video YouTube is holding for a scheduled post when you edit, reschedule or delete that post; `videos.delete` accepts no narrower scope)
7. Go to **Clients**, click **Create client**, and pick Application type **Desktop app**.
   - A Desktop app client has no redirect-URI setting. NEFORUM signs in through **`http://127.0.0.1:52771/callback`**, which Google allows for Desktop clients automatically.
   - Do **not** choose "Web application", "Android" or "iOS". They don't accept this sign-in address.
8. Give the client any name and click **Create**.
9. Copy the **Client ID** (ends in `.apps.googleusercontent.com`) and the **Client secret**.
10. In NEFORUM: **Accounts > Add > YouTube videos > Your own API keys**. Paste both values.
11. Click **Connect**. Your browser opens Google.
12. Pick the Google account that owns your channel.
13. When Google says *"Google hasn't verified this app"*, click **Advanced**, then **Go to (your app name) (unsafe)**. It is your own app.
14. **Tick every YouTube checkbox** and continue.
    - Without the "manage your videos" box everything works, but scheduled posts stay on this device instead of being held by YouTube.

## More help

### Steps: hand-off

1. In NEFORUM: **Accounts > Add > YouTube videos > Hand-off**. Nothing else to set up.
2. Publish your post. NEFORUM copies the title, description and tags to your clipboard and opens YouTube:
   - **Android / iOS:** the share sheet opens with your video. Pick **YouTube**. The YouTube app opens its upload editor with the video (the iOS YouTube app has a share extension since version 19.47.7).
   - **Desktop:** NEFORUM opens <https://www.youtube.com/upload> (YouTube Studio's upload dialog). Drop the file in.
3. Paste the title and description.
4. Choose the visibility.
5. Tap **Upload** (on desktop, publish).

### Limits and tips

Free. For guaranteed public visibility use hand-off. Help 7300965 says unaudited uploads can be locked private without appeal and require reupload through YouTube. The `videos.insert` reference disagrees. Check the visibility warning. Don't share OAuth clients. Removing the account revokes the grant across devices. Tokens and client secret stay in secure storage.

Testing sign-ins end every 7 days even if the date isn't shown. **Publish app** avoids this. Expect an unverified warning for your own app. Reconnect after 6 months unused. Google silently ends the oldest beyond 100 sign-ins per account per app. Desktop redirects use `http://127.0.0.1`, not `neforum://`.

### Uploads

- Standard channels: 15 minutes. [Verify by phone](https://www.youtube.com/verify) then reconnect to refresh `longUploadsStatus`. Pre-1.4.4 connections retain 12 hours until reconnect. See [paid plans](../paid-tiers.md). Square or vertical videos up to 3 minutes become Shorts.
- Title 100 characters (first line fallback), description 5,000 bytes (emoji and accents 2 to 4 bytes), tags 500 characters including commas and quotes around spaced tags. `<` and `>` become `‹ ›`. Thumbnail JPEG/PNG 1280 x 720 under 2 MB recommended, API allows 50 MB.
- **Customize**: **Category** defaults to People & Blogs, **Tell my subscribers** on, **Made for kids** off (turning it on disables comments and personalised ads). Declare realistic AI changes under **Altered or synthetic content** for a viewer label.
- `privacyStatus`: `public`, `unlisted` (anyone with link), otherwise `private`. Link `https://youtu.be/<video id>`. YouTube-held schedules upload privately immediately and **go public** at `publishAt` even offline. Private, unlisted, locked or missing `youtube.force-ssl` stay local. Editing, rescheduling, deleting or publishing now deletes held videos (`videos.delete`, 50 units). Reupload consumes quota.

### Quota

100 uploads/project/day, 10,000 other units (channel read 1), reset midnight Pacific. Failures count. Channel limits can cause `uploadLimitExceeded`. Whole videos load into RAM and may fail. Interrupted uploads resume up to 3 times. Expired sessions consume another upload.

### Sources

- https://developers.google.com/youtube/v3/docs/videos/insert (checked 2026-10-10, page updated 2026-10-08)
- https://developers.google.com/youtube/v3/docs/videos (title, description and tag limits; publishAt only on private, never-published videos; a past publishAt publishes right away; checked 2026-10-11)
- https://developers.google.com/youtube/v3/docs/videos/delete (scopes youtube / youtube.force-ssl / youtubepartner, 50 units, 204 or 404 videoNotFound; checked 2026-10-11)
- https://developers.google.com/youtube/v3/guides/using_resumable_upload_protocol
- https://developers.google.com/youtube/v3/determine_quota_cost (checked 2026-10-10, page updated 2026-10-08)
- https://developers.google.com/youtube/v3/revision_history (2025-12-04 and 2026-06-01 quota changes)
- https://developers.google.com/youtube/v3/guides/quota_and_compliance_audits
- https://developers.google.com/youtube/v3/guides/auth/installed-apps
- https://developers.google.com/identity/protocols/oauth2/native-app
- https://developers.google.com/youtube/terms/developer-policies
- https://support.google.com/youtube/answer/7300965 (private lock, no appeal; checked 2026-10-10)
- https://support.google.com/youtube/contact/yt_api_form (compliance audit form)
- https://support.google.com/cloud/answer/15549945 (Google Auth Platform, testing vs. production)
