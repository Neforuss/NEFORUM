# EmDash setup guide

For other ways to post, see **More help**.

## Steps

1. Open your EmDash admin: `https://your-site/_emdash/admin`.
2. Go to **Settings > API Tokens**.
   - Only an Administrator sees this page.
3. Press **Create token** and name it `NEFORUM`.
4. Tick **Content Read**, **Content Write** and **Media Write**.
   - Content Write also lets NEFORUM make new tags.
5. For **Expiry**, choose **No expiry**, or an end date you will remember.
6. Create the token and copy it. It starts with `ec_pat_` and is shown only once.
7. In NEFORUM, add **EmDash** and enter your **Site address**, for example `https://blog.example.com`.
8. Paste the token into **API token**.
9. Choose **Publish as**: `published` or `draft`.
10. Press **Connect**.

## More help

### Steps: Hand-off without a token

1. In NEFORUM, add **EmDash** and choose **Hand off to the app**.
2. Enter your **Site address**.
3. Click **Add EmDash**.
4. Publish the post in NEFORUM. It copies the post text to the clipboard and opens `https://your-site/_emdash/admin/content/posts/new`.
5. Type the title and paste the text.
6. Add your photos and the tags NEFORUM shows you.
7. Press **Publish**.

### Limits and tips

Free for Administrators. Protect the token, which can change site content. Revoke under **Settings > API Tokens**. Single public posts only, no content warnings or threads. Schedule locally. **Customize > Publish as** overrides **Keep these for every EmDash post from this account**, then account defaults. Retries check marked drafts and alternate slugs like `my-title-3fa2c1` to avoid duplicates.

Reconnect when a dated token expires. MP4, WebM and MOV play inline. Default 50 MB per file, no published quota. Markdown includes `` `code` `` and fenced blocks.

Also supported: `#` through `######`, `===`, `**bold**`, `*italic*`, `~~struck~~`, `-`, `1.`, `>`, `---`, `[text](https://...)` and `![alt](https://...)`. HTML like `<b>` stays literal. Links require `http`, `https`, `mailto` or `/...`.

Check `https://`, `/_emdash/api/`, `GET /_emdash/api/health`, `GET /_emdash/api/content/posts?limit=1` and `Authorization: Bearer ec_pat_...`. Upload via `POST /_emdash/api/media`. The `posts` template uses `/posts/<slug>` (`https://your-site/posts/<slug>`).

### Sources

- https://emdashcms.com
- https://github.com/emdash-cms/emdash
- https://github.com/emdash-cms/emdash/blob/main/packages/core/src/api/handlers/api-tokens.ts
- EmDash 1.5 source, read on 2026-11-13: `packages/core/src/astro/middleware/auth.ts` (token permissions per route), `packages/core/src/api/schemas/content.ts` (the post body), `packages/core/src/content/converters/types.ts` (Portable Text blocks), `packages/core/src/astro/routes/api/media.ts` (uploads)
