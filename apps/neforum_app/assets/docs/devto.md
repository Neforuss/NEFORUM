# DEV Community setup guide

For other ways to post, see **More help**.

## Steps

1. Sign in at https://dev.to.
2. Open **Settings > Extensions**: https://dev.to/settings/extensions
3. Under **DEV Community API Keys**, enter `NEFORUM` as the description.
4. Press **Generate API Key**.
5. Copy the key.
6. In NEFORUM, add **DEV Community** and paste the key.
7. Leave **Forem community** set to `https://dev.to` unless you post to another Forem community; then enter its address.
8. Press **Connect**.
9. If your posts have images, set up a media host that keeps files **permanently** under **Settings > Media hosting**.

## More help

### Steps: Hand-off without a key

1. Sign in to DEV in your browser.
2. In NEFORUM, add **DEV Community**, choose **Hand off to the app** and click **Add DEV Community**.
3. Publish the post in NEFORUM. It opens the DEV editor with your title, tags and text filled in, and copies the full Markdown to the clipboard.
4. Upload your images in the editor. They can't travel in the link.
5. Check the preview.
6. Press **Publish**.

### Limits and tips

Free, non-expiring key. Revoke in settings. Keep images on permanent S3 or R2 storage. Missing hosting fails the post, temporary hosting loses images. First image becomes `main_image` (`cover_image`), others use `![alt](url)`. Hand-off uses `https://dev.to/new?prefill=...`.

Required `title` (first line fallback) 128 characters, `body_markdown` 800 KB. Up to 4 `tags` of 30 characters. Only lowercase letters and digits remain (`Web-Dev` becomes `webdev`). Extra or overlong tags disappear. Avoid duplicate titles within five minutes and reused published `canonical_url` values.

About 10 articles/30 seconds and 1 write/second, community dependent. New accounts roughly one per 5 minutes. On 429 follow `Retry-After` (e.g. `Retry-After: 300`).

`GET /api/users/me` checks `api-key`. `POST /api/articles` uses `Accept: application/vnd.forem.api-v1+json`, `{"article": {...}}`, `description`, `organization_id`, `series` and `published: true`. **Save as a draft** or **Publish as** draft sets `published: false`. Scheduling stays local because future `published_at` is undocumented.

### Sources

- https://developers.forem.com/api/v1
- Article API controller (tags array, 201 + Location, 422 `{error, status}`): https://github.com/forem/forem/blob/main/app/controllers/concerns/api/articles_controller.rb
- https://github.com/forem/forem/blob/main/app/models/article.rb
- https://github.com/forem/forem/blob/main/config/initializers/rack_attack.rb and https://github.com/forem/forem/blob/main/app/services/rate_limit_checker.rb (defaults in https://github.com/forem/forem/blob/main/app/models/settings/rate_limit.rb)
- https://github.com/forem/forem/blob/main/app/models/tag.rb
- https://dev.to/share-to-dev-button
- https://dev.to/p/editor_guide
