# LinkedIn setup guide

For other ways to post, see **More help**.

## Steps

1. Sign in to LinkedIn and open <https://www.linkedin.com/developers/apps>.
2. Click **Create app**.
3. Fill in:
   - **App name**: anything, e.g. `NEFORUM for Ada`.
   - **LinkedIn Page**: a company Page you administer. If you have none, create a free one at <https://www.linkedin.com/company/setup/new/> (a "company" with just your name is fine).
   - **App logo**: any square image.
4. Accept the API Terms of Use and click **Create app**.
5. On the app's **Settings** tab, click **Verify** next to the Page.
6. Open the verification link and approve it.
   - If you are the Page's admin, approval is instant. Otherwise the Page admin has 30 days to approve it.
7. Open the **Products** tab and click **Request access** for both of these. Both are approved immediately.
   - **Share on LinkedIn**
   - **Sign In with LinkedIn using OpenID Connect**
8. Open the **Auth** tab. Under **OAuth 2.0 settings > Authorized redirect URLs for your app**, click the pencil and add exactly

   ```
   http://127.0.0.1:52771/callback
   ```

   It must match exactly: `http`, `127.0.0.1`, port `52771`, path `/callback`, no trailing slash.
9. Click **Update**.
10. Still on the **Auth** tab, check that the **OAuth 2.0 scopes** list shows `openid`, `profile` and `w_member_social`.
11. Copy the **Client ID** and the **Primary Client Secret** (click the eye icon to reveal it).
12. In NEFORUM, choose **Add account > LinkedIn > Your own API keys** and paste both values.
13. Click **Sign in with LinkedIn**. Your browser opens LinkedIn's consent screen.
14. Click **Allow**. The browser comes back to NEFORUM.

## More help

### Steps: Hand-off without keys

1. In NEFORUM, add **LinkedIn**, choose **Hand off to the app** and click **Add LinkedIn**. Nothing else is needed.
2. Publish the post in NEFORUM. It copies your text to the clipboard and opens LinkedIn:
   - **Text only**: a new post, usually with your text already in it.
   - **With a link**: LinkedIn's share page for the link.
   - **With photos or video** (phones): the share sheet with your files. Pick LinkedIn.
3. Paste your text if it is missing (above the preview, for a link).
4. On a computer, attach photos or video yourself.
5. Press **Post**.

### Limits and tips

Free profile posting. Connect on Windows, macOS or Linux. Phones use hand-off. Company Page administration is for app creation. Reconnect every 60 days. No automatic renewal. Keep NEFORUM running and signed in for schedules.

**Unlisted becomes public. Private and Followers become connections-only.** Override `linkedinVisibility` with `PUBLIC`, `CONNECTIONS` or `LOGGED_IN`.

3000 characters. Formatting `( ) [ ] { } < > @ | ~ _ * \ #` is escaped. Use hashtags like `#word` or `#flutter`. Plain `@` isn't a profile tag. Link field: `linkDescription`. Use 1 or 2 to 20 JPG, PNG or GIF images (250 frames maximum), each under 36,152,320 pixels, or one MP4 (3 seconds to 30 minutes, 75 KB to 500 MB). Allow about 3 minutes for processing.

Older estimate 150 calls/member/day, reset 00:00 UTC. Check **Analytics** after posting. Text costs 1 call, images 2 more each, video at least 3. Scopes `openid profile w_member_social`. Version `YYYYMM` such as `202609`.

Hand-off: `https://www.linkedin.com/feed/?shareActive=true&text=…`, `https://www.linkedin.com/sharing/share-offsite/?url=…`, Android `com.linkedin.android`.

### Sources

- <https://learn.microsoft.com/en-us/linkedin/consumer/integrations/self-serve/share-on-linkedin>
- <https://learn.microsoft.com/en-us/linkedin/shared/authentication/getting-access>
- <https://learn.microsoft.com/en-us/linkedin/shared/authentication/authorization-code-flow>
- <https://learn.microsoft.com/en-us/linkedin/shared/authentication/authorization-code-flow-native>
- <https://learn.microsoft.com/en-us/linkedin/shared/authentication/programmatic-refresh-tokens>
- <https://learn.microsoft.com/en-us/linkedin/consumer/integrations/self-serve/sign-in-with-linkedin-v2>
- <https://learn.microsoft.com/en-us/linkedin/marketing/community-management/shares/posts-api>
- <https://learn.microsoft.com/en-us/linkedin/marketing/community-management/shares/little-text-format>
- <https://learn.microsoft.com/en-us/linkedin/marketing/community-management/shares/images-api>
- <https://learn.microsoft.com/en-us/linkedin/marketing/community-management/shares/videos-api>
- <https://learn.microsoft.com/en-us/linkedin/marketing/community-management/shares/multiimage-post-api>
- <https://learn.microsoft.com/en-us/linkedin/marketing/versioning>
- <https://learn.microsoft.com/en-us/linkedin/shared/api-guide/concepts/rate-limits>
- <https://learn.microsoft.com/en-us/linkedin/consumer/integrations/self-serve/plugins/share-plugin>
- <https://www.linkedin.com/help/linkedin/answer/a548360/associate-an-app-with-a-linkedin-page>
- <https://www.linkedin.com/help/linkedin/answer/a525301>
