# Inkbunny setup guide

Enable API access before connecting.

## Steps

1. Sign in on inkbunny.net and open your **Account Settings**.
2. Tick **Enable API Access** and save.
   - If you set an **Allowed IP Range** there, the device NEFORUM runs on must be inside it.
3. In NEFORUM, go to **Accounts > Add > Inkbunny > Open API**.
4. Enter your Inkbunny username and password.
5. Click **Connect**.

## More help

### Steps: post by hand-off

1. In NEFORUM, go to **Accounts > Add > Inkbunny > Hand-off (share sheet)**.
2. Click **Connect**. Nothing is signed in.
3. Publish a post with Inkbunny selected.
4. Follow the numbered steps in the hand-off window.
   - NEFORUM opens inkbunny.net, puts the description on the clipboard and lists the title and keywords to copy. Start a new submission with Inkbunny's upload wizard, save the files with **Save media to Downloads** and pick them there.
   - Tick the content ratings as the steps say, then submit.

### Limits and tips

Only the session stays in secure storage. Removing the account signs out. After several idle days a post may fail. Click **Reconnect**.

Unlisted stays public without watcher alerts. Followers means friends only. Private stays hidden. Mature maps to Nudity, Adult to Sexual Themes. Describe AI choices in text or keywords. New accounts may be hidden from search.

At least 4 keywords. Up to 20 JPEG/PNG/GIF files or one MP4 through NEFORUM. No published file limit. Inkbunny also accepts SWF, FLV, MP3, DOC, RTF and TXT. If `api_upload.php` succeeds but `api_editsubmission.php` fails, finish the hidden submission at `https://inkbunny.net/s/<number>`. Retrying duplicates files.

### Sources

- <https://wiki.inkbunny.net/wiki/API>
- <https://raw.githubusercontent.com/mvdicarlo/postybirb/main/apps/client-server/src/app/websites/implementations/inkbunny/inkbunny.website.ts>
