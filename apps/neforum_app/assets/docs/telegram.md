# Telegram setup guide

Your bot posts to a channel or group, never as you or to personal chats.

## Steps

1. In Telegram, open a chat with **@BotFather** (check for the blue verified tick).
2. Send `/newbot`.
3. Choose a display name, then a username that ends in `bot`, for example `my_news_poster_bot`.
4. Copy the **token** BotFather replies with. It looks like `110201543:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw`.
   - Anyone who has this token controls your bot, so don't paste it anywhere else.
   - If it leaks, send `/revoke` to BotFather and connect again with the new token.
5. Add the bot to where it should post:
   - **Channel:** open the channel > **Administrators** > **Add Admin**, search for your bot's username, and leave **Post Messages** switched on. Adding it as a plain subscriber is not enough.
   - **Group:** add the bot as a member. It needs permission to send messages, and to send media if you post images.
6. In NEFORUM, add **Telegram** and paste the token.
7. Enter the chat:
   - a public channel or group: `@channelusername` (or its `https://t.me/channelusername` link)
   - a private channel or group: its numeric id. Channels and supergroups start with `-100`, for example `-1001234567890`; a small basic group has a shorter negative id such as `-123456789`. Bots can't use invite links (`t.me/+…`).
   - To find the id, forward one post from the channel to a bot such as @userinfobot, or open the channel in Telegram Web, where the id is in the address bar.
8. Pick **Formatting**:
   - `markdown` (default) turns `**bold**`, `*italic*`, `` `code` ``, `~~strike~~`, `> quotes` and `[label](https://…)` links into Telegram formatting.
   - `plain` sends your text exactly as written.
9. Press **Connect**. If anything is missing, NEFORUM tells you what to fix.

There is no redirect URI and nothing to register. Telegram publishes no end date for bot tokens. A new token from `/token` in @BotFather replaces the old one.

## More help

### Steps: hand-off

1. In NEFORUM, add **Telegram** and choose **Hand-off**.
2. When you publish, pick the chat on Telegram's share page (or in the share sheet when you attach media).
3. Press **Send**.

### Limits and tips

Free. Tokens have no published expiry. Replace via `/token`. Connection checks `getMe`, `getChat`, `getChatMember`. Hand-off: `https://t.me/share/url`. Public posts: `https://t.me/<channel>/<id>`. Members only: `https://t.me/c/<id>/<message>`.

About 1 message/second per chat and 20/minute per group. Text splits into replies at 4096 characters. Above 1024 caption characters, full text follows media. After waits up to 10 seconds a failed part leaves earlier messages live. Check the error and finish manually to avoid duplicates.

Up to 10 photos or MP4 videos (H.264/AAC). Photos 10 MB, width plus height 10000 pixels maximum, aspect ratio up to 20:1. Videos and GIFs 50 MB. Album GIFs count as photos (10 MB), single GIFs use `sendAnimation`.

**Send silently** (`disable_notification`), **Pin the post** (`pinChatMessage`, first message, needs **Edit messages of others** or **Pin messages**, failure leaves it live), **No link preview** (`link_preview_options.is_disabled`). **More options** includes **Protect from forwarding and saving** (`protect_content`), **Link to preview** (`link_preview_options.url`) and **Topic** (`message_thread_id` from `t.me/c/<group>/<topic>/<message>`). Media flags: `has_spoiler`, `show_caption_above_media`, `prefer_large_media`, `prefer_small_media`, `show_above_text`. No `allow_paid_broadcast` (Stars per message) or private-chat `message_effect_id`.

### Sources

- https://core.telegram.org/bots/api
- https://core.telegram.org/bots/api#sending-files
- `sendMessage`, `sendPhoto`, `sendVideo`, `sendMediaGroup`: https://core.telegram.org/bots/api#available-methods
- https://core.telegram.org/bots/api#formatting-options
- https://core.telegram.org/bots/faq
- https://core.telegram.org/bots/features
- https://core.telegram.org/widgets/share
- Deep links (`tg://`): https://core.telegram.org/api/links
