# WordPress setup guide

Use an application password for automatic posting.

## Steps

1. Sign in to your WordPress dashboard (`https://your-site/wp-admin/`).
2. Open **Users > Profile**.
3. Scroll down to **Application Passwords**.
4. Type `NEFORUM` as the name and press **Add New Application Password**.
5. Copy the password WordPress shows. It is shown only once. Spaces don't matter.
6. In NEFORUM, add **WordPress** and enter:
   - **Site address**: for example `https://example.com`. If WordPress is in a folder, include the folder, for example `https://example.com/blog`.
   - **WordPress username**: the name you log in with, not your display name.
   - **Application password**: the password from step 5.
7. Press the connect button.

## More help

### Steps: approve NEFORUM in the browser instead

1. In NEFORUM, add **WordPress** and enter only the **Site address**. Leave the password empty.
2. Press the connect button. NEFORUM opens your site's **Authorize application** page (`/wp-admin/authorize-application.php`).
3. Sign in if it asks.
4. Press **Yes, I approve of this connection**. WordPress sends you back to `neforum://callback`, and NEFORUM receives the password automatically.
   - WordPress only accepts `https://` or app-scheme addresses here. It refuses `http://127.0.0.1` addresses. So on Windows and Linux, which can't receive `neforum://` links, NEFORUM shows you the authorize page instead. WordPress then displays the new password, and you paste it together with your username (as in *Steps*).
   - You don't need to register any redirect address.

### Steps: hand-off

1. In NEFORUM, add **WordPress** and choose **Hand-off**.
2. Enter your site address. For WordPress.com, leave it empty.
3. Sign in to your site in your browser.
4. When you publish, check the title and text in the editor NEFORUM opens, and add images yourself.
5. Press **Publish**.

### Limits and tips

Self-hosted WordPress 5.6+. Removing an account leaves access active. Use **Users > Profile > Application Passwords > Revoke**. No `http://` passwords except `localhost`, `*.test` and `*.local`. For 401/403 check firewall and `Authorization`. Check `https://your-site/wp-json/` or `https://your-site/?rest_route=/`, `wp/v2`, `authentication.application-passwords` and `home` (`example.com` versus `www.example.com`). WordPress.com uses `public-api.wordpress.com`.

**Unlisted and Followers publish publicly.** Private sends `private`. Override **Publish as** via `status` (`publish`, `draft`, `pending`). Without publishing rights posts await review. Drafts, pending, private and Contributor posts schedule locally. Site schedules can run late without visitors. Ask your host to run `wp-cron.php` every few minutes with `DISABLE_WP_CRON` or schedule locally. Editing, rescheduling, deleting or publishing now permanently removes held copies (`DELETE /wp/v2/posts/<id>?force=true`).

**Customize > Categories** takes names or IDs (`News, 4`). Options: `slug`, `excerpt`, `featuredImage: false`, `html: true`. Formatting includes `## `, `- `, `<br>`. Above about 6000 characters hand-off fills only the title. Paste clipboard text. Links: `https://wordpress.com/post/?url=…&title=…&text=…&v=5`, `https://your-site/wp-admin/post-new.php?post_title=…&content=…`.

Check `GET /wp/v2/users/me?context=edit`, `edit_posts`, `publish_posts`, `upload_files`. Media: `POST /wp/v2/media`, `POST /wp/v2/media/<id>`, `alt_text`, `upload_max_filesize`, `post_max_size`. Tags: `GET /wp/v2/tags?search=`, `POST /wp/v2/tags`, `term_exists`.

### Sources

- https://developer.wordpress.org/rest-api/reference/posts/ (`date_gmt`, `status: future`, `DELETE … force`)
- https://developer.wordpress.org/rest-api/reference/media/
- https://developer.wordpress.org/rest-api/reference/users/ (`capabilities`, `context=edit`)
- https://developer.wordpress.org/rest-api/using-the-rest-api/discovery/ (`/wp-json/` and `?rest_route=`)
- https://developer.wordpress.org/plugins/cron/ (WP-Cron runs on page loads)
- https://developer.wordpress.org/rest-api/reference/application-passwords/
- https://developer.wordpress.org/rest-api/using-the-rest-api/authentication/
- https://make.wordpress.org/core/2020/11/05/application-passwords-integration-guide/
- https://developer.wordpress.org/reference/functions/get_default_post_to_edit/ (prefilled `post-new.php`)
- https://developer.wordpress.com/docs/oauth2/ (why WordPress.com isn't automatic yet)
- https://wordpress.com/support/press-this/
