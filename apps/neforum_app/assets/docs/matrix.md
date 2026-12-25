# Matrix setup guide

Use a Matrix account for one room. Consider a separate posting account.

## Steps

1. In NEFORUM, add **Matrix**.
2. Under **Homeserver**, enter your server name, for example `matrix.org` or `example.org`.
   - NEFORUM finds the real address through `https://<server>/.well-known/matrix/client`.
   - You can leave it empty if your user id contains the server.
3. Sign in one of two ways:
   - **Access token (preferred).** In Element (desktop/web), open **Settings > Help & About > Advanced > Access Token**, reveal it and copy it. The token belongs to that Element session. **If you sign that session out, the token stops working**, so it's best to sign in to a separate session (or a separate posting account) just to get the token.
   - **User id + password.** Enter `@you:server` and your password. NEFORUM signs in once as a new device called **NEFORUM**, keeps only the resulting token and **never stores the password**.
4. Under **Room**, enter the alias (`#room:server`) or the room id (in Element under **Room settings > Advanced**).
   - Older rooms have ids like `!abc123:server`. Rooms of room version 12 and later have ids without a server part, like `!Nhcu5BS-UMnFX7hBVfVSoXiD7OgH6iRT-xyIuqDnpYQ`.
   - If the account isn't in the room yet, NEFORUM joins it. That works for public rooms and rooms you've been invited to.
   - With a version 12 room id NEFORUM cannot tell your server where to find the room, so use the alias or accept an invite first.
   - The room must **not** be end-to-end encrypted (see *Limits*).
5. Under **Formatting**, choose `markdown` or `plain`.
   - `markdown` (default) sends `**bold**`, `*italic*`, `` `code` ``, `> quotes` and `[label](https://…)` links as formatted text, with your text as written as the plain-text fallback.
   - `plain` sends plain text only.
6. Press **Connect**.

There is no redirect URI and nothing to register.

## More help

### Limits and tips

Free. Encryption cannot be turned off later. Choose an unencrypted room at creation. OAuth 2.0-only servers need an access token. The server decides expiry. NEFORUM renews when given a refresh token (`/_matrix/client/v3/refresh`). Removal signs the NEFORUM device out.

Synapse defaults: 0.2 messages/second, bursts of 10, files 50 MB. Stay under about 60 KB per message (64 KiB event). Text stays together. Files upload via `POST /_matrix/media/v3/upload` then send separately (3 images plus text make 4 messages). After waits up to 10 seconds, failures leave earlier messages live without retry. Check the error before continuing. Empty `m.mentions` avoids pings.

Checks: `/account/whoami`, `m.login.password`, `/directory/room/…`, `/_matrix/client/v1/media/config`. Links: `https://matrix.to/#/<room>/<event>`.

### Sources

- https://spec.matrix.org/latest/client-server-api/
- Server discovery (`.well-known`): https://spec.matrix.org/latest/client-server-api/#server-discovery
- https://spec.matrix.org/latest/client-server-api/#login
- https://spec.matrix.org/latest/client-server-api/#room-aliases
- https://spec.matrix.org/latest/client-server-api/#put_matrixclientv3roomsroomidsendeventtypetxnid
- https://spec.matrix.org/latest/client-server-api/#content-repository
- Message types (`m.text`, `m.image`, `m.video`) and HTML formatting: https://spec.matrix.org/latest/client-server-api/#mroommessage-msgtypes
- Rate limiting (`M_LIMIT_EXCEEDED`, `Retry-After`): https://spec.matrix.org/latest/client-server-api/#rate-limiting
- https://spec.matrix.org/latest/client-server-api/#oauth-20-api
- https://spec.matrix.org/latest/appendices/#matrixto-navigation
- https://element-hq.github.io/synapse/latest/usage/configuration/config_documentation.html
