# Hashnode setup guide

API access requires paid Pro. For free hand-off see **More help**.

## Steps

1. If you haven't already, put your blog on Pro: open the blog **Dashboard > Billing > Upgrade to Pro**.
2. Open **Account settings > Developer**: https://hashnode.com/settings/developer
3. Press **Generate new token** and name it `NEFORUM`.
4. Copy the token. Treat it like a password: it can publish, edit and delete posts on all your blogs.
5. In NEFORUM, add **Hashnode** and paste the token.
6. Enter your blog's address, either `alice.hashnode.dev` or your custom domain.
   - You can also enter the 24-character publication id.
   - If you have only one blog, leave the address empty.
7. Press **Connect**.

## More help

### Steps: Hand-off without Pro

1. In NEFORUM, add **Hashnode**, choose **Hand off to the app** and click **Add Hashnode**.
2. Publish the post in NEFORUM. It copies your article (Markdown) to the clipboard and opens https://hashnode.com/.
3. Start a new draft on your blog.
4. Paste the article.
5. Add the title and tags.
6. Upload any images.
7. Press **Publish**.

### Limits and tips

Pro required for reads and writes. Reportedly $5 per seat monthly, check dashboard. Hand-off is free. Revoke tokens where created. No published expiry. Target 500 writes/minute (unenforced), 1 plus 2 per image.

Keep requests under 100 KB. Up to 15 tags (`Web Dev` becomes `web-dev`). Images up to 8 MB, `image/*` except SVG. First becomes cover, rest `![alt](url)`. Schedule locally: `scheduledPost` is read-only and `publishedAt` backdates.

For 301/302 set **API endpoint (advanced)** to the new address. Check `apidocs.hashnode.com`, `https://gql.hashnode.com` and `https://gql-beta.hashnode.com`. Inspect `errors` even on HTTP 200. Reconnect on `UNAUTHENTICATED`, check access for `FORBIDDEN`, blog for `NOT_FOUND`, content for `BAD_USER_INPUT` or `GRAPHQL_VALIDATION_FAILED`.

API fields: `Authorization`, `Bearer `, `me`, `publication(host:)`, `publication(id:)`, `createImageUploadURL`, `confirmImageUpload`, `publishPost(input: PublishPostInput!)`. `PublishPostInput` includes `title`, `contentMarkdown`, `subtitle`, `tags: [{slug, name}]`, `slug`, `disableComments`, `originalArticleURL`, and `coverImage`. The obsolete `coverImageOptions` causes `BAD_USER_INPUT`.

### Sources

- https://hashnode.com/announcements/graphql-api
- Image upload change (`presignedPut`, `presignedPost` removed 7 September 2026): https://hashnode.com/changelog/2026-09-01-presigned-post-deprecated
- Hashnode GQL skill (official; production endpoint `gql-beta.hashnode.com`, `Bearer` optional): https://hashnode.com/blog/hashnode-gql-agent-skill and https://github.com/Hashnode/gql-skill/blob/main/skills/gql-api/SKILL.md
- https://github.com/Hashnode/gql-skill/blob/main/skills/gql-api/references/schema.graphql
- https://github.com/Hashnode/gql-skill/blob/main/skills/gql-api/references/auth-and-roles.md
- https://github.com/Hashnode/gql-skill/blob/main/skills/gql-api/references/errors-and-limits.md
- https://github.com/Hashnode/gql-skill/blob/main/skills/gql-api/references/recipes.md
- https://hashnode.com/settings/developer
