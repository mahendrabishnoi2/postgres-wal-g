# syntax=docker/dockerfile:1.7

ARG GO_VERSION=1.25
ARG POSTGRES_VERSION=18

FROM golang:${GO_VERSION}-alpine AS wal-g-builder

ARG WAL_G_VERSION=3.0.8
ARG WAL_G_COMMIT=f81943e64bdf97aa66f6c52fec55114703f97af7
ENV GOEXPERIMENT=jsonv2

RUN apk add --no-cache \
        brotli-dev \
        build-base \
        git \
        libsodium-dev \
        lzo-dev

WORKDIR /src

RUN git clone --branch "v${WAL_G_VERSION}" --depth 1 \
        https://github.com/wal-g/wal-g.git . && \
    test "$(git rev-parse HEAD)" = "${WAL_G_COMMIT}"

WORKDIR /src/main/pg

RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    go build \
        -mod=mod \
        -tags "brotli libsodium lzo" \
        -trimpath \
        -ldflags "-s -w \
          -X github.com/wal-g/wal-g/cmd/pg.gitRevision=v${WAL_G_VERSION} \
          -X github.com/wal-g/wal-g/cmd/pg.walgVersion=v${WAL_G_VERSION}" \
        -o wal-g && \
    ./wal-g --version

FROM postgres:${POSTGRES_VERSION}-alpine

ARG POSTGRES_VERSION
ARG WAL_G_VERSION=3.0.8
ARG BUILD_DATE
ARG VCS_REF

LABEL org.opencontainers.image.title="PostgreSQL ${POSTGRES_VERSION} with WAL-G" \
      org.opencontainers.image.description="Official PostgreSQL Alpine image with WAL-G backup tooling" \
      org.opencontainers.image.source="https://github.com/${VCS_REF}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.version="postgres-${POSTGRES_VERSION}-wal-g-${WAL_G_VERSION}"

RUN apk add --no-cache \
        brotli-libs \
        ca-certificates \
        libsodium \
        lzo \
        tzdata

COPY --from=wal-g-builder /src/main/pg/wal-g /usr/local/bin/wal-g

RUN wal-g --version
