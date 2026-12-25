# YouTube Posts setup guide

Use **YouTube videos** instead for videos and Shorts.

## Steps

1. In NEFORUM, add an account and choose **YouTube Posts**.
2. Type your channel handle (`@yourchannel`) or channel link.
   - Recommended: NEFORUM then opens your channel's **Posts** tab, where the post box is.
3. Optionally type a label.
4. Tap **Add YouTube Posts**. That's it.

## More help

### Steps: post automatically from a computer

Automatic posting is off until you turn it on, and works only on a computer with the browser extension.

1. Install the NEFORUM browser extension and pair it with NEFORUM (see the [browser extension guide](../browser-extension.md)).
2. Sign in to YouTube in the paired browser.
3. In NEFORUM, open **Settings > Browser extension** and turn on **Post automatically**.
4. Check that **YouTube Posts** is among the networks that post automatically there (it is unless you excluded it).
5. Publish your post. NEFORUM opens your channel's **Posts** tab in the browser by itself, the extension fills in the post and, after a 3-second countdown, presses **Post**.
6. To stop a post, click **Stop** in the extension's panel before the countdown ends.

### Steps: when you publish (manual hand-off)

These steps apply on phones, and on computers without the extension or with automatic posting off.

1. Publish your post. NEFORUM copies your text to the clipboard and opens your channel's Posts tab, for example `https://www.youtube.com/@yourchannel/posts`.
   - Without a channel it opens youtube.com; on a phone, the YouTube app.
2. Click the post box at the top of the Posts tab (or **Create** > **Create post**).
   - In the app, tap **+** (Create), then **Post**.
3. Press Ctrl+V (⌘V on a Mac) to paste your text.
4. To add images, choose the image option:
   - On a computer, copy each image with its button in NEFORUM and paste it if the post box takes pasted images, or use **Save media to Downloads** (it saves them with clear names and opens the folder) and drag them in.
   - On a phone, tap **Share with media** first and save the images to your photos.
5. For a poll or quiz, choose the poll or quiz option under the text box and paste each answer, caption and the explanation with its **Copy** button, in order.
6. Select **Post**, or the arrow next to it and **Schedule post** to let YouTube publish it later.

If you schedule the post in NEFORUM, it reminds you at the scheduled time (with automatic posting on, NEFORUM posts it instead; see *Automatic posting*).

### Limits and tips

Free. In YouTube Studio open **Settings > Channel > Feature eligibility** for advanced features. Verify by video or ID if needed. Allow 48 hours. No subscriber minimum (ignore older 500 or 1,000 figures). **Made for Kids** channels and supervised accounts cannot post.

Phones always require manual posting. Automatic clicks in a paired Windows, macOS or Linux browser may count as automation. Leave **Post automatically** off to click yourself. Never use private API tools with login cookies. They violate terms and may flag your channel.

### Limits

- Unpublished daily cap. If reached, try next day after the 24-hour window.
- No published text limit. About 280 characters before **Read more**.
- Up to 10 JPG/PNG/GIF/WEBP images, 16 MB each, ideally 1:1.
- Polls: 2 to 4 answers of 65 characters or 2 to 4 images with 36-character captions.
- Quizzes: 2 to 4 answers of 80 characters, one correct, optional explanation 500 characters.

### Sources

- https://support.google.com/youtube/answer/7124474
- https://support.google.com/youtube/answer/9890437
- https://developers.google.com/youtube/v3/docs
- https://developers.google.com/youtube/v3/revision_history

### A post with words only (1.4.1)

YouTube Posts takes the words alone or with an image, so a post with words and no photo can go either way:

- **By default** it gets the post's **text card** when NEFORUM makes one for another network of the post (Instagram, TikTok, or the card on every network). The extension adds the card through the post box's image button. When no other network gets a card, the words go alone.
- **Customize > YouTube Posts options > A post with words only** chooses for this post: **With a text card** (even when no other network gets one) or **Text only** (never a card).
