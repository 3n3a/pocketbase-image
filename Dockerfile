FROM alpine:latest

ARG BUILDARCH
ARG PB_VERSION=0.43.1

RUN apk add --no-cache \
  unzip \
  ca-certificates \
  curl \
  wget \
  jq

# PocketBase releases are hosted on BugStage (https://ganigeorgiev.com/pocketbase/pocketbase)
COPY ./scripts/download-pocketbase.sh /tmp/download-pocketbase.sh
RUN PB_VERSION=${PB_VERSION} PB_ARCH=${BUILDARCH} PB_DEST=/app \
  sh /tmp/download-pocketbase.sh && rm /tmp/download-pocketbase.sh

COPY ./hooks /app/pb_hooks
COPY ./migrations /app/pb_migrations

EXPOSE 8080

# Add healthcheck
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD curl --fail http://localhost:8080/api/health || exit 1

ENTRYPOINT ["/app/pocketbase", "serve", "--http=0.0.0.0:8080"]
