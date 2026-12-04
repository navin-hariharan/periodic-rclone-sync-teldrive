FROM rclone/rclone:master

RUN apk add --no-cache bash python3 py3-pip curl tzdata \
    && python3 -m pip install --no-cache-dir --break-system-packages croniter \
    && curl -fsSL https://instl.vercel.app/rclone | bash \
    && /usr/bin/rclone help backend teldrive >/dev/null

COPY entrypoint.sh /entrypoint.sh

RUN sed -i 's/\r$//' /entrypoint.sh \
    && chmod +x /entrypoint.sh

ENTRYPOINT ["/bin/bash", "/entrypoint.sh"]
