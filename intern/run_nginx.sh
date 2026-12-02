#!/bin/sh
# Mục 4.1.2 – chạy trang tĩnh bằng image nginx có sẵn. Viết lệnh bên dưới.
# Script phải chạy được nhiều lần liên tiếp mà không lỗi.

SITE_DIR="$(cd "$(dirname "$0")/site" && pwd)"

docker rm -f web-static >/dev/null 2>&1 || true

docker run -d \
  --name web-static \
  --restart on-failure:3 \
  -p 8084:80 \
  -v "$SITE_DIR:/usr/share/nginx/html:ro" \
  nginx:1.27-alpine
