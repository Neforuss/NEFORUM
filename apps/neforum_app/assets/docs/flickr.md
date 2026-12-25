# Flickr setup guide

For other ways to post, see **More help**.

## Steps

1. In NEFORUM, go to **Accounts > Add > Flickr > Hand-off (share sheet)**.
2. Click **Connect**. Nothing is signed in.
3. Publish a post with Flickr selected.
4. Follow the numbered steps in the hand-off window.
   - On a computer, NEFORUM opens the uploader (`https://www.flickr.com/photos/upload/`), puts the description on the clipboard and lists the title and tags to copy. With the NEFORUM browser extension, the uploader is filled in for you (see [Browser extension](../browser-extension.md)).
   - On a phone, NEFORUM shares the photos to the Flickr app.
   - Set the content type and the safety level as the steps say, then click **Upload**.

## More help

### Steps: upload automatically with your own API key

1. Subscribe to Flickr Pro if you do not have it: only Pro members can request API keys.
2. Signed in to Flickr, open <https://www.flickr.com/services/apps/create/>.
3. Apply for a **non-commercial** key and describe your use, for example "posting my own photos and art from my NEFORUM app".
4. Wait until Flickr issues the key. Flickr reviews each application.
5. Open your app at <https://www.flickr.com/services/apps/by/me> and copy the **Key** and the **Secret**.
6. In NEFORUM, go to **Accounts > Add > Flickr > Your own API keys**.
7. Paste both values.
8. Click **Connect**.
9. In the browser window that opens, allow NEFORUM to access your account.
   - NEFORUM asks for `write`: upload photos.

### Limits and tips

Only Pro members can request keys. Flickr reviews and monitors use. Commercial use needs permission. OAuth 1.0a tokens stay unchanged across devices with no published expiry.

Unlisted is public outside search. Followers means friends and family, Private only you. General/Mature/Adult become Safe/Moderate/Restricted.

Up to 10 files via `https://up.flickr.com/services/upload/`. JPEG, PNG, static GIF, TIFF or BMP (last two convert to JPEG), no RAW. Photos up to 200 MB, maximum ratio 31.25:1. Video 1 GB, 1080p. Free accounts allow 50 non-public items and reportedly 1,000 total. If file 2 of 3 fails, file 1 is live. Upload only the rest manually.

### Sources

- <https://www.flickrhelp.com/hc/en-us/articles/4404070036884-Flickr-API>
- <https://www.flickr.com/services/api/upload.api.html>
- <https://www.flickrhelp.com/hc/en-us/articles/4404079649300-Flickr-upload-requirements>
- <https://www.flickr.com/services/api/misc.api_keys.html>
- <https://www.multcloud.com/tutorials/flickr-upload-limit-1003.html>
