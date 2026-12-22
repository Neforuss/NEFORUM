# Facebook setup guide

Use a free Meta app for a Page you manage. Profiles and groups require hand-off.

## Steps

### Create the app

1. Open <https://developers.facebook.com/apps/creation/> and log in with the Facebook account that manages the Page.
2. Pick the use case **Manage everything on your Page** and finish the wizard.

### Add the permissions

3. In the left menu open **Use cases**, then **Customize** next to *Manage everything on your Page*.
4. Click **Add** next to **`pages_read_engagement`**. It is not added by default.
5. Click **Add** next to **`pages_manage_posts`** if that one also shows **Add**.

### Copy the App ID and App Secret

6. Open **App settings > Basic**.
7. Copy the **App ID**: the long number, also shown at the top of the dashboard.
8. Click **Show** next to the **App Secret** and copy it. Facebook may ask for your password.
9. Paste both into NEFORUM (*Add account > Facebook > Your own API keys*).

### Get a token from the Graph API Explorer (recommended)

10. Open <https://developers.facebook.com/tools/explorer/>.
11. Check that the **Meta App** dropdown (top right) shows **your** app, not another app and not "Graph API Explorer".
12. Leave the **User or Page** dropdown as it is. Don't pick a Page there.
13. Under **Permissions** add `pages_show_list`, `pages_read_engagement`, `pages_manage_posts` and `business_management`.
14. Click **Generate Access Token** (some screens say *Get Access Token*).
15. In the pop-up, log in if asked, approve the app and pick which Pages to share.
16. Copy the token from the **Access Token** box.
17. Paste it into NEFORUM's **User access token from the Graph API Explorer** field.
18. Optionally fill in the **Page** field. Leave it empty to use the first Page you can post to.
19. Press **Connect**.

### Publish the app so others can see your posts

Only role users can see development posts.

20. Click **Publish** in the left menu.
21. Fill in what the page lists as required. As of October 2026 that is only a **Privacy policy URL**.
22. Click **Publish**. Afterwards the Alert Inbox says the app switched to live mode.

## More help

### Setup notes

- Register as a developer if asked; it is free.
- The wizard asks "Which business portfolio do you want to connect to this app?". To post to your own Page, **I don't want to connect a business portfolio yet** is fine. You can also pick the portfolio that owns your Page.
- `business_management` and `pages_show_list` are added by default and cannot be removed. On 11 October 2026 a new app also started with `pages_manage_posts` and `pages_manage_engagement`.
- `pages_manage_posts` needs `pages_read_engagement` and `pages_show_list` (permissions reference).
- The Graph API Explorer (step 10 on) only offers permissions your app already has. If one is missing there, come back here and add it.
- The Explorer remembers the last app you used. A token made for another app fails with "This token was made for a different Meta app".
- Before you have a token it says **Get Token** and has no "User Token" item; that's fine. **Generate Access Token** creates a User token, which is what NEFORUM needs.
- If a permission is missing from the Explorer's list (typing its name shows no suggestion), it isn't added to your app yet: go back to step 4 (**Use cases > Customize > Add**), then reload the Explorer.
- Picking only the Page you want to post to works.
- Its name, username, ID or link all work, for example `Example Bakery`, `examplebakery` or `https://www.facebook.com/examplebakery`.
- **No privacy policy of your own?** Enter NEFORUM's: `https://neforus.com/neforum/privacy/` (data deletion instructions: `https://neforus.com/neforum/privacy/#data-deletion`).
- **Or publish your own** from the template in [A privacy policy URL for your Meta app](../meta-privacy-policy.md), which also explains when NEFORUM's page fits.
- Once it's filled in, the page says "All required app settings are complete". An app icon, a data deletion URL and a category are optional.
- App Review is a separate step (*Review > App Review*) and only matters for Advanced Access (see "Why no App Review is needed" under How it works).

### Steps: Hand-off for personal profiles and Pages

1. In NEFORUM, add **Facebook** and choose **Hand off to the app**.
2. Optionally enter **Your profile or Page address**. It is opened on desktop when there is no link to share.
3. Click **Add Facebook**.
4. Publish the post in NEFORUM. It puts your text on the clipboard and opens Facebook:
   - on a phone with photos or a video, the share sheet, which attaches them for you;
   - with a link, the share window;
   - otherwise facebook.com, or your Page address.
5. Paste your text.
6. Tap **Post**.
   - On a computer with the NEFORUM browser extension, the extension fills in the post for you instead (see "Known limitations" under Limits).

### Steps: Browser sign-in instead of a token (not recommended)

Use these instead of steps 10 to 19. Whether Facebook accepts the redirect is not confirmed, so this may not work (see "Browser sign-in" under How it works).

1. In NEFORUM leave the token field empty and press **Sign in with Facebook**.
2. Log in, approve and **select your Page(s)**.
3. If you land on a nearly blank page that says *Success*, copy the **whole address** from the address bar. It contains `#access_token=...`.
4. Paste it into NEFORUM.
   - If Facebook's sign-in page says the URL is blocked or not allowed, use the Explorer token (steps 10 to 19) instead.

### Limits and tips

Free Pages API only. No profile (`publish_actions`) or Groups API posting. Hand-off text may disappear: Android keeps only URLs, iOS drops text, and prefill is prohibited (`sharer.php?quote=` deprecated). Paste the clipboard text or use the [Browser extension](../browser-extension.md) with **What's on your mind?**.

### Access

Explorer tokens last about one to two hours. NEFORUM checks `GET /me`, `GET /me/permissions`, exchanges via `GET /oauth/access_token?grant_type=fb_exchange_token` and picks a Page from `GET /me/accounts`. User token lasts about 60 days and isn't retained (reconnect pre-1.4 accounts to clear old tokens). Device secret storage holds App Secret and Page token. `appsecret_proof` supports **App settings > Advanced > Require App Secret**.

Page tokens have no fixed expiry. Reconnect after password or role changes, removal or permissions unused for 90 days. After 90 days without API calls, logins or webhooks, an admin must restore the inactive app in App Dashboard first.

Desktop browser uses `https://www.facebook.com/connect/login_success.html` (`login_success.html`, `response_type=token`), not `http://127.0.0.1:52771/callback` or `neforum://callback`. Select a Page with `CREATE_CONTENT`. Some docs also list `MANAGE` and `MODERATE`. Follow the permissions in Steps. NEFORUM doesn't request `pages_manage_metadata`, `pages_manage_read_engagement` (absent from reference), `pages_read_user_engagement` or `publish_video`.

### Limits

63,206 UTF-16 characters, **See more** near 477, no splitting. Up to 10 JPEG/PNG/GIF/BMP/TIFF photos of 10 MB each (keep PNG below 1 MB), or one video up to 1 GB and 20 minutes.

Facebook schedules from 10 minutes to 30 days (despite 75 in `/feed`), video 180 days (6 months in `/videos`). NEFORUM requires 15 minutes ahead. Outside those windows keep your device on. Changing held posts uses `DELETE /{id}` (404 or 100/33 already gone).

Text: `POST /{page-id}/feed` with `message`, `link`. Photos: `POST /{page-id}/photos`, `source`, `caption`, `alt_text_custom`. Combine via `published=false` and `attached_media[n]={"media_fbid":"..."}`. Video: `POST /{page-id}/videos`, `title`, `description`. Scheduling: `scheduled_publish_time`, multi-photo `published=false&temporary=true` and `unpublished_content_type=SCHEDULED`.

### Errors

- 101 or 1: recopy ID and secret. 190 (458, 460, 463, 464, 467, 2069032): reconnect for a Page token. 1/2853006 or 492: request content tasks. 10 or 200-299: grant missing permissions.
- 4, 17, 32, 613, 80001: wait or hand off. 4,800 calls per engaged user per 24 hours (`X-Business-Use-Case-Usage`, 4800 multiplier). 368/1390008: temporary policy or speed block, wait. 506: duplicate text. 1609005: check link.

Graph API v25.0 reference: `developers.facebook.com/documentation`, `llms.txt`.

### Sources

New LLM-oriented pages (index: <https://developers.facebook.com/documentation/pages-api/llms.txt>):

* Pages API: <https://developers.facebook.com/documentation/pages-api>
* Overview (tokens, tasks, review): <https://developers.facebook.com/documentation/pages-api/overview>
* Create an app (use case customization): <https://developers.facebook.com/documentation/pages-api/create-an-app>
* Get started (Graph API Explorer, `/accounts`, first post): <https://developers.facebook.com/documentation/pages-api/getting-started>
* Posts (publish, schedule, delete): <https://developers.facebook.com/documentation/pages-api/posts>
* Error codes: <https://developers.facebook.com/documentation/pages-api/error-codes>
* Pages use case in the App Dashboard: <https://developers.facebook.com/documentation/development/create-an-app/pages-use-case>
* App roles: <https://developers.facebook.com/documentation/development/build-and-test/app-roles>
* App modes: <https://developers.facebook.com/documentation/development/build-and-test/app-modes>
* App states (inactive apps): <https://developers.facebook.com/documentation/development/create-an-app/app-dashboard/app-states>
* Access levels: <https://developers.facebook.com/documentation/development/graph-api/overview/access-levels>
* Access tokens: <https://developers.facebook.com/documentation/facebook-login/guides/access-tokens>
* Long-lived tokens: <https://developers.facebook.com/documentation/facebook-login/guides/access-tokens/get-long-lived>
* App Dashboard docs index: <https://developers.facebook.com/documentation/development/llms.txt>

Older reference pages NEFORUM also relies on:

* Graph API Explorer: <https://developers.facebook.com/docs/graph-api/explorer>
* Page feed / photos / videos reference: <https://developers.facebook.com/docs/graph-api/reference/page/feed/>, <https://developers.facebook.com/docs/graph-api/reference/page/photos/>, <https://developers.facebook.com/docs/graph-api/reference/page/videos/>
* Video publishing guide: <https://developers.facebook.com/docs/video-api/guides/publishing>
* Manual login flow (desktop redirect): <https://developers.facebook.com/docs/facebook-login/guides/advanced/manual-flow>
* Securing requests (appsecret_proof): <https://developers.facebook.com/docs/graph-api/securing-requests>
* Error handling: <https://developers.facebook.com/docs/graph-api/guides/error-handling>
* Rate limiting: <https://developers.facebook.com/docs/graph-api/overview/rate-limiting>
* Permissions reference: <https://developers.facebook.com/docs/permissions>
* Graph API v19.0 changelog (Groups API removal): <https://developers.facebook.com/docs/graph-api/changelog/version19.0>
* Sharing on Android / iOS: <https://developers.facebook.com/docs/sharing/android>, <https://developers.facebook.com/docs/sharing/ios>
* Share button / sharer: <https://developers.facebook.com/docs/plugins/share-button>
