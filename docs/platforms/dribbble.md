# Dribbble setup guide

For other ways to post, see **More help**.

## Steps

1. In NEFORUM, go to **Accounts > Add > Dribbble > Hand-off (share sheet)**.
2. Click **Connect**. Nothing is signed in.
3. Publish a post with Dribbble selected.
4. Follow the numbered steps in the hand-off window.
   - NEFORUM opens the uploader (`https://dribbble.com/uploads/new`), puts the description on the clipboard and lists the title and tags to copy.
   - With the NEFORUM browser extension on a computer, the uploader is filled in for you. See [Browser extension](../browser-extension.md).
   - Otherwise, save the images with **Save media to Downloads** and drop them on the page, add a **Text** block for the description, click **Continue**, add the tags in **Final Touches** and press **Publish**.

## More help

### Steps: post automatically with your own app

1. Sign in to Dribbble and open <https://dribbble.com/account/applications/new>.
2. Fill in a name (for example `NEFORUM for Ada`), a description and a website.
3. As **Callback URL**, enter exactly:

   ```
   http://127.0.0.1:52771/callback
   ```

4. Register the application.
5. Copy the **Client ID** and the **Client Secret**.
6. In NEFORUM, go to **Accounts > Add > Dribbble > Your own API keys**.
7. Paste both values.
8. Click **Connect**.
9. In the browser window that opens, allow access.
   - NEFORUM asks for `public` (read your profile) and `upload` (create shots).

### Limits and tips

One PNG, JPG or GIF per `POST /v2/shots`, 8 MB maximum, exactly 800 x 600 or 400 x 300. **Settings** photo fitting crops or pads to 4:3. Resize GIFs yourself. First 12 tags only. Website accepts 10 files, images up to 10 MB, MOV/MP4 up to 20 MB. Aim for 1600 pixels wide.

Shots face human review. Adult work is blocked. Mature triggers a warning and conflicts with guidelines. No wholly AI work. Describe AI assistance. HTTP 403 requires player or team access. Apply for Designer or use hand-off.

Match **Callback URL** exactly, including `http://localhost:52771/callback` if used. Client Secret isn't retained. Revoke access manually, no published expiry. Per user 60 requests/minute and 1,440/day, one per shot. Older API v2 guidance (2015) on caps of 5 shots/day and 48/month may be outdated.

### Sources

- <https://developer.dribbble.com/v2/>
- OAuth (authorize, token, scopes `public` and `upload`): <https://developer.dribbble.com/v2/oauth/>
- Shots (image sizes, 8 MB, 12 tags, 202 with `Location`, player or team): <https://developer.dribbble.com/v2/shots/>
- User (`can_upload_shot`): <https://developer.dribbble.com/v2/user/>
- <https://developer.dribbble.com/terms/>
- <https://developer.dribbble.com/changes/2015-02-18-can-upload-shot/>
- <https://help.dribbble.com/en/articles/11062601-creating-dribbble-shots>
- <https://help.dribbble.com/en/articles/11056171-designer-accounts>
- <https://help.dribbble.com/en/articles/11123194-shot-review-process>
- <https://help.dribbble.com/en/articles/11056039-dribbble-shot-guidelines>
