# Ghost setup guide

On Ghost(Pro) Starter, use hand-off under **More help**.

## Steps

1. Open your Ghost admin: `https://your-site/ghost/`.
2. Go to **Settings > Advanced > Integrations**.
   - In older versions this is **Settings > Integrations**.
3. Press **Add custom integration**.
4. Name it `NEFORUM` and press **Create**.
5. Copy the **API URL** from the integration page, for example `https://your-site.ghost.io`.
   - This can differ from your public address.
6. Copy the **Admin API key**: a long value with a colon in the middle.
   - Don't use the *Content API key*. That key is read-only.
7. In NEFORUM, add **Ghost** and paste the **API URL** and the **Admin API key**.
8. Choose **Publish as**: `published` or `draft`.
9. Press **Connect**.

## More help

### Steps: Hand-off without an integration

1. In NEFORUM, add **Ghost** and choose **Hand off to the app**.
2. Enter your **Site address**: the address you use to open Ghost admin, without `/ghost/`.
3. Click **Add Ghost**.
4. Publish the post in NEFORUM. It copies the post text to the clipboard and opens `https://your-site/ghost/#/editor/post`.
5. Paste the text.
6. Type the title and add the tags NEFORUM shows you.
7. Press **Publish**.

### Limits and tips

Ghost(Pro) Publisher, Business and Custom support integrations. Starter requires hand-off. Protect the key: it controls your site. Delete the integration or press **Regenerate** to revoke.

**Unlisted is public. Private and Followers are members-only.** Customize > **Who can read it** overrides with **Everyone** (`public`), **Members** (`members`), **Paid members** (`paid`) or **Specific tiers (chosen in Ghost)** (`tiers`). No newsletter email.

Title up to 255 characters (first line fallback). JPEG, PNG, GIF, WebP or SVG. Disable **First photo as the featured image** in Customize > More options for all inline.

Ghost publishes accepted schedules offline (`scheduled`, `status: scheduled`, UTC `published_at`). Drafts and rejected schedules stay local. Changing held posts removes the scheduled copy via `DELETE /ghost/api/admin/posts/<id>/` (204 or 404).

Check `https://` and device time on 401. Per-request HMAC-SHA256 tokens last 5 minutes. No sign-in renewal. Headers `Authorization: Ghost <token>`, `Accept-Version: v5.0`. JWT `{"alg": "HS256", "kid": "<key id>", "typ": "JWT"}` and `{"iat": <now>, "exp": <now + 5 minutes>, "aud": "/admin/"}`.

Checks: `GET /ghost/api/admin/site/`, `GET /ghost/api/admin/posts/?limit=1`. Upload: `POST /ghost/api/admin/images/upload/` (`file`, `purpose=image`). Posts: `POST /ghost/api/admin/posts/?source=html`, `feature_image_alt`, `slug`, `canonical_url`, `custom_excerpt`, tags `[{"name": "..."}]`.

### Sources

- https://docs.ghost.org/admin-api/
- https://docs.ghost.org/admin-api/posts/overview
- https://docs.ghost.org/admin-api/posts/creating-a-post
- https://docs.ghost.org/admin-api/posts/scheduling-a-post
- https://docs.ghost.org/admin-api/posts/deleting-a-post
- https://docs.ghost.org/admin-api/images/uploading-an-image
- https://docs.ghost.org/content-api/errors
- https://ghost.org/integrations/custom-integrations/
- https://ghost.org/pricing/
