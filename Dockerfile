FROM rclone/rclone:master

RUN apk add --no-cache bash python3 py3-pip curl \
    && python3 -m pip install --no-cache-dir --break-system-packages croniter

COPY entrypoint.sh /entrypoint.sh

RUN sed -i 's/\r$//' /entrypoint.sh \
    && chmod +x /entrypoint.sh

ENTRYPOINT ["/bin/bash", "/entrypoint.sh"]
