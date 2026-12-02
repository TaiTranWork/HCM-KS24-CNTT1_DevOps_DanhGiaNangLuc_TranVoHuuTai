#!/bin/sh
# Mục 4.1.3 – chạy PostgreSQL bằng image có sẵn. Viết lệnh bên dưới.
# Script phải chạy được nhiều lần liên tiếp mà không lỗi.

docker rm -f pg-tim-kiem >/dev/null 2>&1 || true

docker run -d \
  --name pg-tim-kiem \
  --restart unless-stopped \
  --memory 256m \
  -e POSTGRES_DB=timkiem \
  -e POSTGRES_USER=tk \
  -e POSTGRES_PASSWORD=tk2026 \
  -p 5436:5432 \
  -v pgdata-tk:/var/lib/postgresql/data \
  postgres:16-alpine

i=0
until docker exec pg-tim-kiem pg_isready -h 127.0.0.1 -U tk -d timkiem >/dev/null 2>&1; do
  i=$((i + 1))
  if [ "$i" -ge 60 ]; then
    echo "pg-tim-kiem is not ready after 60s" >&2
    exit 1
  fi
  sleep 1
done
echo "pg-tim-kiem is ready"
