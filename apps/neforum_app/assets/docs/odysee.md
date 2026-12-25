# Odysee setup guide

Automatic uploads require LBRY desktop. Hand-off works on any device.

## Steps

1. Install the LBRY desktop app from <https://lbry.com/get>.
2. Open the LBRY app.
3. Sign in with your **Odysee account**, so the app's wallet holds your channel (it syncs with Odysee).
4. Make sure the wallet has a little **LBC**.
   - Each upload locks a deposit (0.001 LBC by default), which comes back if you remove the video.
5. In NEFORUM, add an account, open **Video sites**, choose **Odysee**, then **Auto**.
6. Enter your **channel**, for example `@mychannel`.
   - Leave it empty to publish without a channel.
7. Click **Connect**. NEFORUM checks that the LBRY app is running and that the channel is in its wallet.
8. When you publish, **keep the LBRY app open** until the video plays on odysee.com: it uploads in the background.

## More help

### Steps: hand-off

1. In NEFORUM, add an account, open **Video sites**, choose **Odysee**, then **Hand-off**.
2. Publish your post. NEFORUM opens <https://odysee.com/$/upload> and puts the description on the clipboard.
3. Click **Save media to Downloads** in the hand-off window.
4. Pick the video on Odysee.
5. Copy the **Title** and **Tags** from the hand-off window into Odysee's fields.
6. Choose your channel.
7. Publish.

### Limits and tips

Free web uploads up to 4 GB. Automatic uploads allow any size and cost a tiny network fee plus 0.001 LBC deposit per upload, returned on removal. Keep LBRY open with enough LBC. Its local SDK (`lbrynet`, `http://localhost:5279`) runs `publish`. The title defaults to the first line. Up to five tags. Unique claims like `my-first-video-3f9a1c` prevent replacement. Result: `https://odysee.com/<name>:<claim id>`.

### Sources

- LBRY SDK API (`publish`, `channel_list`, `status`): <https://lbry.tech/api/sdk>
- <https://odysee.com/$/upload>
