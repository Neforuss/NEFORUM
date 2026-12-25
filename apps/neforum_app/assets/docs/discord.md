# Discord setup guide

Each webhook posts to one channel and mentions **@everyone** by default.

## Steps

1. In Discord (desktop or web is easiest), hover over the channel and click the gear icon (**Edit Channel**).
2. Open **Integrations** > **Webhooks** > **New Webhook**.
   - If you don't see this, ask a server admin for the *Manage Webhooks* permission.
3. Click the new webhook.
4. Set the name and avatar your posts should have, and check that the **Channel** is right.
5. Click **Copy Webhook URL**.
   - It looks like `https://discord.com/api/webhooks/123456789012345678/AbCdEf…`.
6. In NEFORUM, add **Discord** and paste the URL.
7. Optional: fill in **Post as** to replace the webhook's name on NEFORUM posts.
   - Up to 80 characters, and it may not contain "discord" or "clyde". Discord refuses posts with such a name, so NEFORUM checks it when you connect.
8. If the webhook belongs to a forum or media channel, turn on **Forum or media channel**.
   - Each post then starts a new forum post, named after the post title (or its first line).
9. Click **Connect**.
10. Optional: to post without notifying everyone, turn off **Mention @everyone on Discord** under **Settings > Posting**.
    - To change it for one post only, open **Customize** for the Discord target and switch **Mention @everyone**.

## More help

### Limits and tips

Free. Never automate a user account. Anyone with the URL can post. Delete and replace leaked webhooks. Anyone with Manage Webhooks can delete them. Repeated failures can temporarily block your network. NEFORUM checks `GET /webhooks/{id}/{token}` and stores server and channel IDs for `https://discord.com/channels/<server>/<channel>/<message>`.

Only the first message pings `@everyone`. Other mentions including `@here` stay text. Discord Markdown works (`**bold**`, `*italic*`, `` `code` ``, `> quote`). **Customize > No link preview** disables previews.

Messages split at 2000 characters without threads in normal channels. NEFORUM waits up to 10 seconds between parts when asked. If delivery fails later, earlier parts stay live. Check the error before resending to avoid duplicates. Keep the device online for schedules.

Up to 10 files per message, 20 MiB each by default (boosts vary), 25 MiB total. Alt text up to 1024 characters. Sensitive files become spoilers.

### Sources

- https://docs.discord.com/developers/resources/webhook
- https://docs.discord.com/developers/resources/message
- https://docs.discord.com/developers/reference
- https://docs.discord.com/developers/topics/rate-limits
- https://discord.com/terms
