FROM alpine:3.21

ARG SUPERCRONIC_VERSION=0.2.33

RUN apk add --no-cache \
    bash curl unzip postgresql16-client ca-certificates tzdata \
    && curl -fsSL \
        "https://github.com/aptible/supercronic/releases/download/v${SUPERCRONIC_VERSION}/supercronic-linux-amd64" \
        -o /usr/local/bin/supercronic \
    && chmod +x /usr/local/bin/supercronic \
    && curl -fsSL "https://downloads.rclone.org/rclone-current-linux-amd64.zip" \
        -o /tmp/rclone.zip \
    && unzip /tmp/rclone.zip -d /tmp/ \
    && mv /tmp/rclone-*-linux-amd64/rclone /usr/local/bin/rclone \
    && chmod +x /usr/local/bin/rclone \
    && rm -rf /tmp/rclone.zip /tmp/rclone-*

COPY entrypoint.sh /entrypoint.sh
COPY backup.sh /backup.sh

RUN chmod +x /entrypoint.sh /backup.sh

ENTRYPOINT ["/entrypoint.sh"]
