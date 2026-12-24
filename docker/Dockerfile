# syntax=docker/dockerfile:1

# Both build stages run on the builder's own platform; only the published
# runtime identifier follows the target platform.
FROM --platform=$BUILDPLATFORM node:20.19.4-bookworm@sha256:572a90df10a58ebb7d3f223d661d964a6c2383a9c2b5763162b4f631c53dc56a AS frontend
WORKDIR /src
COPY package.json yarn.lock .yarnrc ./
RUN --mount=type=cache,target=/usr/local/share/.cache/yarn,id=bookshelf-yarn \
    yarn install --frozen-lockfile --network-timeout 120000
COPY tsconfig.json ./
COPY frontend frontend
RUN yarn run build --env production

FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:6.0@sha256:c8fdd06e430de9f4ddd066b475ea350d771f341b77dd5ff4c2fafa748e3f2ef2 AS backend
ARG TARGETARCH
ARG READARRVERSION
ARG GIT_BRANCH=develop
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1 \
    READARRVERSION=${READARRVERSION} \
    BUILD_SOURCEBRANCHNAME=${GIT_BRANCH}
WORKDIR /src
COPY .editorconfig build.sh test.sh LICENSE.md ./
COPY distribution distribution
COPY Logo Logo
COPY src src
RUN --mount=type=cache,target=/root/.nuget/packages,id=bookshelf-nuget \
    case "$TARGETARCH" in \
    amd64) RID=linux-musl-x64 ;; \
    arm64) RID=linux-musl-arm64 ;; \
    *) echo "Unknown architecture: $TARGETARCH" && exit 1 ;; \
    esac && \
    ./build.sh --backend -f net6.0 -r "$RID" && \
    mkdir -p /app/readarr && \
    cp -r "_output/net6.0/$RID/publish" /app/readarr/bin

FROM ghcr.io/linuxserver/baseimage-alpine:3.24@sha256:9ef3f082b77939b6720b3f25a061029f30f07c4bedf5f428d905aa4d53888e4f

ENV XDG_CONFIG_HOME="/config/xdg" \
    COMPlus_EnableDiagnostics=0 \
    TMPDIR=/run/readarr-temp

RUN apk upgrade -U --no-cache && \
    apk add -U --upgrade --no-cache \
    icu-libs \
    sqlite-libs \
    xmlstarlet

ARG GIT_BRANCH=develop
ARG COMMIT_HASH
ARG BUILD_DATE
ARG METADATA_URL=https://hardcover.bookinfo.pro
ARG HARDCOVER=true

LABEL maintainer="bryanlabs"

ENV METADATA_URL=${METADATA_URL}
ENV HARDCOVER=${HARDCOVER}

COPY --from=backend /app/readarr /app/readarr
COPY --from=frontend /src/_output/UI /app/readarr/bin/UI

RUN echo -e "UpdateMethod=docker\nBranch=${GIT_BRANCH}\nPackageVersion=${COMMIT_HASH}\nPackageAuthor=bryanlabs" > /app/readarr/package_info && \
    printf "version: ${COMMIT_HASH}\nBuild-date: ${BUILD_DATE}" > /build_version

# copy local files
COPY docker/root/ /

# ports and volumes
EXPOSE 8787

VOLUME /config
