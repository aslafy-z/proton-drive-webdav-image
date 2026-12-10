# Proton Drive WebDAV gateway (jaxonwang/rclone-proton-drive-webdav) built
# on Proton's official Drive SDK and CLI, as that project's
# scripts/setup.sh assembles them. Nothing of either project lives in this
# repository: both are fetched at the refs below.
ARG BUN_VERSION=1.3.14

FROM docker.io/oven/bun:${BUN_VERSION}-debian AS build
ARG SDK_REF=cli/v0.8.0
ARG GATEWAY_REF=1d2b6ad3e1d0a36b630d8982f753d316812dee80
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates \
    && rm -rf /var/lib/apt/lists/*
RUN git clone -q --depth 1 --branch "${SDK_REF}" https://github.com/ProtonDriveApps/sdk.git /src/sdk \
    && git init -q /tmp/gateway \
    && git -C /tmp/gateway fetch -q --depth 1 https://github.com/jaxonwang/rclone-proton-drive-webdav.git "${GATEWAY_REF}" \
    && git -C /tmp/gateway checkout -q FETCH_HEAD \
    && cp -r /tmp/gateway/src/service /src/sdk/cli/src/service
RUN for pkg in cli client/js incubating/account/js; do \
      (cd "/src/sdk/${pkg}" && bun install) || exit 1; \
    done
WORKDIR /src/sdk/cli
# The official CLI, for the one-time `proton-drive auth login`, and the
# gateway, with the version names setup.sh gives them.
RUN bun ./scripts/build-cli.mjs \
    && CLI_APP_VERSION_NAME=external-drive-rclone CLI_VERSION=0.1.0 JS_VERSION=0.21.0 \
       bun ./scripts/build-cli.mjs src/service/serve.ts

FROM docker.io/library/debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd -g 1000 proton && useradd -u 1000 -g 1000 -M -d /data proton
COPY --from=build /src/sdk/cli/release/proton-drive /src/sdk/cli/release/serve /usr/local/bin/
# The socket is 0600: a client in another container must run as uid 1000.
USER 1000:1000
ENV HOME=/data \
    PROTON_DRIVE_CACHE_DIR=/data/state \
    PROTON_DRIVE_CREDENTIALS_STORE=unsafe_file \
    PROTON_DRIVE_LOG_LEVEL=INFO \
    PROTON_WEBDAV_SOCKET=/run/proton-drive-webdav/dav.sock
ENTRYPOINT ["serve"]
