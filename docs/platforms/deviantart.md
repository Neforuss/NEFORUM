# DeviantArt setup guide

For other ways to post, see **More help**.

## Steps

1. Sign in to DeviantArt in your browser and open <https://www.deviantart.com/developers/register>.
2. Give the app a name, for example `NEFORUM for Ada`.
3. Choose the client type **Public**.
   - A Public app has no secret: NEFORUM signs in with PKCE instead.
4. Under **OAuth2 Redirect URI Whitelist**, enter exactly:

   ```
   http://127.0.0.1:52771/callback
   ```

   - This one address works on every device: phones and Macs pass it on to NEFORUM by themselves.
5. Save the app.
   - You find it again at <https://www.deviantart.com/studio/apps>.
6. Copy the app's **client_id**.
7. In NEFORUM, go to **Accounts > Add > DeviantArt > Your own API keys**.
8. Paste the client_id into **Client ID** and leave **Client secret** empty.
9. Click **Connect**.
10. In the browser window that opens, allow access.
    - NEFORUM asks for `basic` and `user` (read your username), `stash` (put a file in your Sta.sh) and `publish` (publish it).

## More help

### Steps: post by hand-off

1. In NEFORUM, go to **Accounts > Add > DeviantArt > Hand-off (share sheet)**.
2. Click **Connect**. Nothing is signed in.
3. Publish a post with DeviantArt selected.
4. Follow the numbered steps in the hand-off window.
   - On a computer, NEFORUM opens the submit page (`https://www.deviantart.com/studio?new=1`), puts the description on the clipboard and lists the title and tags to copy. Save the images with **Save media to Downloads** and pick them on the page.
   - On a phone, NEFORUM shares the images to the DeviantArt app.
   - Set the rating, **Created using AI tools** and **NoAI** as the steps say, then press **Submit**.

### Limits and tips

API uploads one image via private Sta.sh. If publishing fails, finish the Sta.sh draft. Retrying uploads again. Website limit 10, or 100 with Core. Title or first line up to 50 characters. Tags lose punctuation (`oil-painting` becomes `oilpainting`). Mature maps to Moderate, Adult to Strict. Mark AI work. NoAI defaults on.

Sign-in lasts an hour, renewed on posting. After 3 idle months **Reconnect**. Renewal keys may rotate. Use **Settings > Sync** across devices. Match redirects exactly, including `http://localhost:52771/callback` if registered. Verify email for `unverified_account`. For policy errors 0 or 1 submit manually once. HTTP 429 retries later.

Free API. Fees require 60 days' notice, termination 30 days.

### Sources

- The signed-in user (`user/whoami`, scopes `basic` and `user`): <https://deviantart.readme.io/reference/user_whoami.md>
- Sta.sh submit (fields `file`, `title`, `artist_comments`, `tags[]`, `is_ai_generated`, `noai`): <https://deviantart.readme.io/reference/stash_submit.md>
- Sta.sh publish (`itemid`, `is_mature`, `mature_level` strict or moderate, error codes 0 to 9): <https://deviantart.readme.io/reference/stash_publish.md>
- <https://deviantart.readme.io/docs/authentication.md>
- <https://deviantart.readme.io/docs/getting-started.md>
- <https://deviantart.readme.io/docs/errors.md>
- <https://www.deviantart.com/about/policy/api/>
- <https://www.deviantart.com/team/journal/Extend-your-creativity-with-multi-image-deviations-1127107538>
- <https://www.deviantart.com/team/journal/A-New-Standard-for-Opting-Out-of-AI-Datasets-934500371>
