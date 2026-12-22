# Pinterest setup guide

Use a business account on Windows, macOS or Linux. Trial access creates private test Pins only.

## Steps

1. Use a business account.
   - If your Pinterest account is personal, open Pinterest **Settings > Account management** and choose **Convert to a business account**. It is free and keeps your profile, Pins and followers. Pinterest no longer shows developer apps that belong to personal accounts.
2. Open <https://developers.pinterest.com/apps/> while signed in.
3. Click **Connect app** (or **Create app**).
4. Fill in the request form:
   - **App name**: anything, e.g. `NEFORUM for Ada`.
   - **Description**: e.g. "Personal cross-posting: I create Pins on my own boards from the NEFORUM app."
   - **Website** and **privacy policy**: a page you control. Your profile page or a short page on GitHub is fine.
5. Under **Redirect URIs**, add this address exactly as written:

   ```
   http://localhost:52771/callback
   ```

6. Submit the form.
7. Wait until the app card shows **Trial access**. Only then does Pinterest show the **App secret key**.
8. In NEFORUM, open **Accounts > Add account > Pinterest > Your own API keys**.
9. Fill in the form:
   - **App ID** and **App secret key**, both from the app's page at developers.pinterest.com. Click **Show key** to see the secret.
   - **Board**: the name of the board your Pins should go to, for example `Summer Recipes`. You can also paste its id or the board's web address. You can leave it empty if you have only one board. 
   - **Access level of your app**: `trial` or `standard`, exactly as your app card shows it. With `standard`, Pins are public.
   - **Sandbox access token**: leave it empty to sign in through the browser. See *Steps: paste a sandbox token* for the other way.
   - **Redirect URI you registered**: keep `localhost`. Pick `127.0.0.1` only if your app already lists exactly `http://127.0.0.1:52771/callback`.
10. Click **Connect**. Your browser opens Pinterest.
11. Sign in if asked.
12. Allow every permission NEFORUM asks for:
    - see and edit your boards (`boards:read`, `boards:write`)
    - see and create Pins (`pins:read`, `pins:write`)
    - see your account (`user_accounts:read`)

    Pinterest refuses to create Pins without the board-editing permission.

## More help

### Setup notes

Trial creates a missing sandbox board (default `NEFORUM`).

- Add it now. Pinterest locks redirect URIs while it reviews the app.
- Use `http`, not `https`. Pinterest's form accepts `https`, an app's own scheme, or `http` with `localhost`, and NEFORUM listens on `http`. An `https://...` address never matches what NEFORUM sends.
- Use `localhost`, not `127.0.0.1`. Pinterest accepts `http` only with `localhost`.
- Pinterest compares the address character for character: `http`, `localhost`, port `52771`, path `/callback`, no trailing slash. A mismatch ends the sign-in with "The provided redirect URI does not match the registered URI".

### Steps: paste a sandbox token (Trial access, no browser)

1. On <https://developers.pinterest.com/apps/>, click **Manage** on your app.
2. Open the **Configure** tab and scroll to **Generate access token**.
3. Choose **Sandbox** as the environment and click **Generate token**.
4. In NEFORUM, open **Accounts > Add account > Pinterest > Your own API keys**.
5. Fill in **App ID**, **Board** and **Access level** `trial`, and paste the token into **Sandbox access token**. The App secret key is not needed.
6. Click **Connect**.
   - Paste the token the day you generate it: it lasts 30 days from then, and NEFORUM counts the 30 days from the moment you connect.
   - It cannot be renewed. NEFORUM warns you 14, 7, 3 and 1 days before it ends. Then generate a new one and reconnect.

### Steps: get Standard access (public Pins)

1. On <https://developers.pinterest.com/apps/>, click **Upgrade** on your app card.
2. Check the app details.
3. Upload a screen recording that shows NEFORUM sending you through the Pinterest sign-in and then creating a Pin.
4. Submit and wait.
   - Developers report waits of about 1 to 4 weeks, and rejections are common when the video does not show the sign-in.
5. Once you are approved, remove the Pinterest account in NEFORUM and add it again with **Access level** `standard`. Sandbox tokens do not work in production, so the account needs a new sign-in.
6. Raise the daily limit in NEFORUM's quota settings, because Standard allows 100 writes per minute.

### Steps: hand-off (you press Save)

1. In NEFORUM, open **Accounts > Add account > Pinterest > Hand-off**.
2. When you publish, NEFORUM copies the description to the clipboard and opens Pinterest (see *Hand-off* under *How it works*).
3. Add the image if it is not filled in, and paste the description.
4. Choose a board.
5. Press **Save**.

### Limits and tips

Free. Each user needs approval, which can take over a week or be denied. Trial allows only sandbox test Pins, no video. 300 writes and 1000 calls per app daily. Standard allows public Pins, 100 writes/minute. Choose each Pin yourself. Only public and group boards appear, never secret boards. Keep NEFORUM running for schedules.

Trial uses <https://api-sandbox.pinterest.com> (`https://api-sandbox.pinterest.com/v5/`). For code 29 on Trial accounts added before 1.4.4, choose **Reconnect and retry**. Browser sign-in lasts 30 days. Posting renews after at least 7 days. Reconnect 60 days after last renewal. Sandbox renewal via `https://api-sandbox.pinterest.com/v5/oauth/token` isn't confirmed live. Phone callback `neforum://callback` isn't supported.

### Pin details

- Title 100 characters, description 800 (UTF-16 emoji count 2 here versus 1 on Pinterest), link 2048, image alt 500.
- One JPEG or PNG up to 20 MB or 2 to 5 carousel images. Aim for 2:3 (1000 x 1500). One MP4/M4V video, 4 seconds to 5 minutes, preferably 9:16. Default cover at 1 second (`cover_image_key_frame_time`).
- Overrides: `pinterestBoardId`, `pinterestBoardSectionId`, `pinterestCoverImageUrl`, `pinterestCoverKeyFrameSeconds`.
- Online image: `https://www.pinterest.com/pin/create/button/`. Local file: **Save media to Downloads** then <https://www.pinterest.com/pin-creation-tool/> (`/pin-builder/` redirects). On phones paste the description because Pinterest treats shared text as a link. App identifiers: `com.pinterest`, `pinterest://`.

### Sources

- <https://raw.githubusercontent.com/pinterest/api-description/main/v5/openapi.json>
- <https://developers.pinterest.com/docs/api/v5/pins-create/>
- <https://developers.pinterest.com/docs/getting-started/set-up-authentication-and-authorization/>
- <https://developers.pinterest.com/docs/getting-started/connect-app/>
- <https://developers.pinterest.com/docs/key-concepts/access-tiers/>
- <https://developers.pinterest.com/docs/developer-tools/sandbox/>
- <https://developers.pinterest.com/docs/reference/rate-limits/>
- <https://developers.pinterest.com/docs/web-features/buttons/>
- <https://policy.pinterest.com/en/developer-guidelines>
- <https://help.pinterest.com/article/review-pin-specs>
- <https://github.com/pinterest/api-quickstart>
- <https://community.pinterest.biz/t/known-issue-support-for-trial-access-pending-or-denied-access/50249>
