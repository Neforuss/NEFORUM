# Substack Notes setup guide

Finish publishing in Substack Notes.

## Steps

1. In NEFORUM, add an account and choose **Substack Notes**.
2. Optionally type a label, for example your Substack handle.
3. Tap **Add Substack Notes**. That's it.

## More help

### Steps: when you publish

1. Publish your post. NEFORUM copies your text to the clipboard and opens Substack Notes, <https://substack.com/notes>. Sign in there once if you are not signed in yet.
2. Click **What's on your mind?** at the top (or **Create** > **Note**).
   - In the app, open the **Notes** tab and tap **+**.
   - Substack has no link that opens the composer by itself, so this click is yours.
3. Press Ctrl+V (⌘V on a Mac) to paste your text.
4. Add images with the photo icon, or copy each with its button in NEFORUM and paste it if the composer takes pasted images.
5. Click **Post**.

### Ways to connect

Status as of October 2026.
| Tier | What you need | Cost | Result |
|---|---|---|---|
| **Hand-off** (only tier) | Any Substack account. You do not need your own publication | Free | NEFORUM copies your text and opens Substack. You paste it into the Notes composer and click **Post**. |

### How it works

### Why there is no automatic posting

- Substack has **no publishing API**. Its official Developer API only reads public profile data.

### Limits

- Text: Substack publishes no limit. Its FAQ says "We dare you to try to figure out the character limit."
- Up to **6 images or GIFs** per note. GIFs can only be added on the web. Images and video cannot be mixed. Video in notes is newer and only mentioned for the app.
- Substack can schedule notes itself (three dots at the top of the composer > **Schedule**).

### Known limitations

- The Android app is `com.substack.app` (its Google Play listing), but Substack does not document a share target.

### Sources

- Notes FAQ (character limit, 6 images/GIFs, web-only features): https://on.substack.com/p/notes-faq
- Getting started on Substack Notes: https://support.substack.com/hc/en-us/articles/14564821756308-Getting-started-on-Substack-Notes
- Substack API terms (read-only Developer API): https://substack.com/api-tos
- python-substack (unofficial, not used): https://github.com/ma2za/python-substack
