# proton-drive-webdav-image

Container image of [rclone-proton-drive-webdav](https://github.com/jaxonwang/rclone-proton-drive-webdav),
a WebDAV gateway to Proton Drive built on Proton's official
[Drive SDK and CLI](https://github.com/ProtonDriveApps/sdk). Neither project
publishes an image.

Nothing of either project lives here. The `Containerfile` fetches both at
build time, assembles them as the gateway's `scripts/setup.sh` does, and
compiles two standalone binaries with the SDK's `scripts/build-cli.mjs`:

| Binary | What |
|---|---|
| `serve` (entrypoint) | The gateway: WebDAV on the Unix socket `PROTON_WEBDAV_SOCKET`, no auth, serving `PROTON_WEBDAV_ROOT`. |
| `proton-drive` | Proton's CLI, for the one-time `proton-drive auth login` that creates the session. |

Image: `ghcr.io/aslafy-z/proton-drive-webdav:<gateway commit>-<SDK tag>`,
for example `1d2b6ad-cli-v0.8.0`. `linux/amd64` only. Deploy by tag; there
is no `latest`.

## Running it

It runs as uid 1000 with:

| Variable | Default here |
|---|---|
| `PROTON_DRIVE_CACHE_DIR` | `/data/state`: the session (`auth-session.json`, a refresh token Proton rotates) and caches. Keep it on a volume. |
| `PROTON_DRIVE_CREDENTIALS_STORE` | `unsafe_file`: the session as a plain file, since no keyring runs in a container. |
| `PROTON_WEBDAV_SOCKET` | `/run/proton-drive-webdav/dav.sock`, mode 0600: a client in another container must run as uid 1000. |
| `PROTON_WEBDAV_ROOT` | the gateway's default, `/my-files` |

Without a session, `serve` exits 3. Log in with the CLI against the same
`/data`, while `serve` is not running (one client per session):

```sh
proton-drive auth login   # prints a URL to open on any device
```

Both `auth-session.lock` and `events.lock` record a pid. In a container that
pid is usually 1, so after an unclean stop the next start can see its own pid
holding the lock: clear both before starting `serve` when nothing else uses
the volume.

The rclone side (`vendor = nextcloud`, `nextcloud_chunk_size = 0`,
`unix_socket`, `--timeout 0`) is documented in the gateway's README.

## Building

The `build` workflow runs on a push to `main` and by hand (Actions → build →
Run workflow) for another gateway commit or SDK tag.

Both projects are MIT licensed: the sources of an image are the commits its
tag names.
