# Bài làm DevOps – ShopLite

Họ tên: Trần Võ Hữu Tài
Mã sinh viên: N24DTCN074
Lớp: HCM-KS24-CNTT1
Repository: https://github.com/TaiTranWork/HCM-KS24-CNTT1_DevOps_DanhGiaNangLuc_TranVoHuuTai

## Pha 1 (không dùng AI) – tự đánh dấu phần đã push trước mốc 1

- [x] 4.1.1 Git  - [x] 4.1.2 Nginx  - [x] 4.1.3 PostgreSQL
- [x] 4.2.1 Dockerfile  - [x] 4.2.2 docker-compose  - [x] 4.2.3 CI

## Pha 2 (được dùng AI)

### Báo cáo sự cố hệ thống junior/

Các lỗi được tìm lần lượt bằng cách chạy `docker compose -f junior/docker-compose.yml up -d --build`, sửa lỗi đang chặn rồi chạy lại để thấy lỗi tiếp theo ("sửa chỗ này thì chỗ khác hỏng").

| # | Hiện tượng (lỗi gì, xem ở đâu) | Nguyên nhân | Cách sửa | Kiểm chứng bằng lệnh nào |
|---|---|---|---|---|
| 1 | `docker compose up` dừng ngay, không tạo container nào. Terminal báo: `service "web" depends on undefined service "api": invalid compose project` | `web.depends_on` trỏ tới dịch vụ `api` không tồn tại (dịch vụ ứng dụng tên là `shop`) | Đổi `depends_on` của `web` thành `shop` (kèm `condition: service_healthy`, xem lỗi 5) | `docker compose -f junior/docker-compose.yml config -q` không báo lỗi |
| 2 | `db`, `shop` được tạo nhưng `web` không chạy. Terminal báo: `error mounting ".../junior/nginx" to rootfs at "/etc/nginx/conf.d/default.conf" ... not a directory: Are you trying to mount a directory onto a file` | Volume gắn **thư mục** `./nginx` vào đường dẫn **tệp** `/etc/nginx/conf.d/default.conf` | Gắn đúng tệp: `./nginx/default.conf:/etc/nginx/conf.d/default.conf:ro` | `docker compose -f junior/docker-compose.yml ps` thấy `web` running; `docker compose -f junior/docker-compose.yml exec web nginx -T` in ra cấu hình proxy |
| 3 | `shop` ở trạng thái `Exited (1)`. `docker compose -f junior/docker-compose.yml logs shop`: `FATAL: database "shoplite" does not exist` | `db` tạo CSDL tên `shop` (`POSTGRES_DB: shop`) nhưng `shop` kết nối CSDL `shoplite` (`DB_NAME: shoplite`). Tên CSDL/user ghi cứng ở hai nơi nên lệch nhau. Lưu ý: volume đã khởi tạo thì đổi `POSTGRES_DB` không còn tác dụng (image postgres chỉ tạo CSDL khi volume trống) | Dùng chung một biến cho cả hai dịch vụ: `POSTGRES_DB`/`DB_NAME` = `${DB_NAME:-shoplite}`, `POSTGRES_USER`/`DB_USER` = `${DB_USER:-shoplite}`; thêm hai khoá này vào `junior/.env.example`. Môi trường đã chạy với tên cũ phải `docker compose -f junior/docker-compose.yml down -v` (chỉ dùng cho môi trường thử, production thì tạo CSDL bằng `createdb` thay vì xoá volume) | `docker compose -f junior/docker-compose.yml logs shop \| grep "Tomcat started"`; `curl http://localhost:8085/actuator/health` có `"db":{"status":"UP"` |
| 4 | `curl http://localhost:8085/api/products` trả `502 Bad Gateway`. `docker compose -f junior/docker-compose.yml logs web`: `connect() failed ... upstream: "http://172.18.0.3:8080/api/products"` | `nginx/default.conf` proxy tới `shop:8080`, nhưng shop chạy ở cổng 9090 (`SERVER_PORT=9090`, không được đổi) | `proxy_pass` tới `shop:9090`. Thêm `resolver 127.0.0.11` + biến `$shop_upstream` để Nginx phân giải lại tên `shop` mỗi lần gọi, tránh 502 khi `shop` khởi động lại và đổi IP | `curl -s -o /dev/null -w '%{http_code}' http://localhost:8085/api/products` trả `200`; `docker compose -f junior/docker-compose.yml restart shop` rồi curl lại vẫn `200` |
| 5 | Rủi ro (chưa tái hiện được trên máy cá nhân: thử 3 lần trên volume trống, Spring Boot khởi động ~8 giây, chậm hơn lúc PostgreSQL khởi tạo xong): nếu PostgreSQL khởi tạo chậm hơn (máy chấm yếu, ổ chậm), `shop` kết nối khi CSDL chưa nghe cổng, lỗi và **dừng hẳn** vì không có `restart`. `db` không có healthcheck nên `docker compose ps` không thấy `db (healthy)` | `depends_on` dạng danh sách chỉ chờ container `db` **được tạo**, không chờ PostgreSQL **sẵn sàng**; `db` không có healthcheck, các dịch vụ không có `restart` | `db`: healthcheck `pg_isready -h 127.0.0.1 ...` (kiểm tra qua TCP: trong lúc khởi tạo, server tạm của postgres chỉ nghe unix socket nên kiểm tra không có `-h` sẽ báo sẵn sàng quá sớm). `shop`: `depends_on: db: condition: service_healthy`, healthcheck `wget http://127.0.0.1:9090/actuator/health`, `restart: on-failure`. `web` chờ `shop` healthy | `docker compose -f junior/docker-compose.yml down -v && docker compose -f junior/docker-compose.yml up -d --build`; `docker compose -f junior/docker-compose.yml ps` thấy `db` và `shop` `(healthy)`; `docker inspect -f '{{.RestartCount}}' shoplite-tk-shop-1` trả `0` |
| 6 | Thiếu `junior/.env` thì compose chỉ cảnh báo `The "DB_PASSWORD" variable is not set. Defaulting to a blank string.` rồi vẫn chạy; `db` dừng với `Database is uninitialized and superuser password is not specified` | `${DB_PASSWORD}` không bắt buộc nên bị thay bằng chuỗi rỗng, lỗi chỉ lộ ra muộn trong log của `db` | Dùng `${DB_PASSWORD:?DB_PASSWORD is required in junior/.env}` để compose dừng ngay với thông báo rõ ràng | Đổi tên `junior/.env` rồi chạy `docker compose -f junior/docker-compose.yml config` báo `required variable DB_PASSWORD is missing a value` |

Phần nâng cao 4.3.4 a–b: chỉ `web` mở cổng `8085`; `db` (`unless-stopped`), `shop` (`on-failure`), `web` (`unless-stopped`) đều có chính sách khởi động lại; `shop` giới hạn bộ nhớ `mem_limit: 512m`. Kiểm chứng: `docker ps --filter name=shoplite-tk --format '{{.Names}} {{.Ports}}'` và `docker inspect -f '{{.HostConfig.Memory}}' shoplite-tk-shop-1` (trả `536870912`).

### Pipeline phát hành (release.yml): lỗi đã sửa

| # | Lỗi | Hậu quả | Cách sửa |
|---|---|---|---|
| 1 | Kích hoạt bằng `release: types: [published]` | Push tag `phat-hanh-*` không chạy pipeline | `on: push: tags: ['phat-hanh-*']` |
| 2 | `actions/setup-java@v4` thiếu `distribution` (actionlint: `missing input "distribution" which is required`) | Bước cài JDK lỗi | Thêm `distribution: temurin` |
| 3 | `run: gradlew test` | `gradlew: command not found` (thư mục hiện tại không nằm trong `PATH`) | `./gradlew test --no-daemon` |
| 4 | `permissions: contents: read`, không có quyền ghi package | Đẩy image lên GHCR bị từ chối (`denied: permission_denied`) | Job `image` có `packages: write` |
| 5 | `push: false` | Chỉ build, không đẩy image | `push: true` |
| 6 | Tên image dùng `${{ github.repository_owner }}` = `TaiTranWork` | Docker từ chối tên có chữ hoa (`repository name must be lowercase`) | Đổi sang chữ thường bằng bash: `IMAGE=ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/shoplite-shop` → `ghcr.io/taitranwork/shoplite-shop` |

Bổ sung theo 4.3.4 c–d và yêu cầu tag:

- Tách job `test` và `image` (`needs: test`): chỉ đẩy image khi test xanh; gắn thêm tag `latest`.
- Truyền `APP_VERSION=<tên tag>` qua `build-args`; `app/Dockerfile` nhận `ARG APP_VERSION` (mặc định `dev`) và đặt thành `ENV`, nên image trả `{"version":"phat-hanh-1"}`.
- Bước kiểm tra `git merge-base --is-ancestor "$GITHUB_SHA" origin/main`: pipeline đỏ nếu tag không trỏ vào commit trên `main`.
- Thêm nhãn `org.opencontainers.image.source` để package tự liên kết với repository.

Kiểm chứng:

```bash
docker run --rm -v "$PWD:/repo" -w /repo rhysd/actionlint:latest .github/workflows/release.yml
git tag -a phat-hanh-1 -m "Phát hành phat-hanh-1" && git push origin phat-hanh-1
gh run watch
docker run -d --name rel -e SPRING_PROFILES_ACTIVE=local -p 8080:8080 ghcr.io/taitranwork/shoplite-shop:phat-hanh-1
curl http://localhost:8080/api/version
curl http://localhost:8080/actuator/health
```

### Nhật ký dùng AI

| # | Bạn hỏi AI điều gì | AI gợi ý gì | Bạn giữ / sửa / bỏ, vì sao |
|---|---|---|---|
| 1 | Chẩn đoán vì sao `junior/` không lên | Chạy `docker compose up` thật, đọc lỗi/log, sửa lỗi đang chặn rồi chạy lại để thấy lỗi tiếp theo (thay vì đọc tệp rồi đoán) | **Giữ**: cách này tìm ra 4 lỗi nối tiếp nhau (1→4) với thông báo lỗi thật để ghi báo cáo |
| 2 | Lỗi `database "shoplite" does not exist` vẫn còn sau khi đã sửa `POSTGRES_DB` | Volume `tk-db` đã được khởi tạo ở lần chạy đầu với CSDL `shop`; biến `POSTGRES_*` chỉ có tác dụng khi volume trống; gợi ý `down -v` | **Sửa**: chỉ dùng `down -v` cho môi trường thử. Với production ghi rõ là tạo CSDL bằng `createdb`, không xoá volume vì mất dữ liệu |
| 3 | Sửa lệch tên CSDL | Hai cách: đổi `DB_NAME` của shop thành `shop`, hoặc đổi `POSTGRES_DB` thành `shoplite` | **Sửa**: không chọn ghi cứng ở cả hai nơi mà dùng chung biến `${DB_NAME:-shoplite}` / `${DB_USER:-shoplite}` để hai dịch vụ không thể lệch nhau lần nữa |
| 4 | Viết healthcheck cho `db` | `pg_isready -U ... -d ...` | **Sửa**: thêm `-h 127.0.0.1`. Không có `-h`, `pg_isready` dùng unix socket và báo sẵn sàng cả khi postgres đang chạy server tạm để khởi tạo (server tạm không nghe TCP), làm `shop` khởi động sớm và lỗi kết nối |
| 5 | Healthcheck cho `shop` | Dùng `curl` tới `/actuator/health` | **Sửa**: image `eclipse-temurin:17-jre-alpine` không có `curl`, dùng `wget -q -O /dev/null`; cổng là 9090 theo `SERVER_PORT` chứ không phải 8080 |
| 6 | Nginx trả 502 sau khi `shop` khởi động lại | Dùng `resolver 127.0.0.11` (DNS của Docker) và đặt upstream vào biến để Nginx phân giải lại tên mỗi lần | **Giữ**: đã kiểm chứng `docker compose restart shop` rồi curl qua proxy vẫn 200 |
| 7 | Tìm lỗi trong `release.yml` | Chạy `actionlint` | **Giữ nhưng không đủ**: actionlint chỉ bắt lỗi thiếu `distribution`. Các lỗi logic (sai trigger, `gradlew` thiếu `./`, `push: false`, thiếu `packages: write`, chữ hoa trong tên image) phải đối chiếu với yêu cầu đề |
| 8 | Đổi tên tài khoản sang chữ thường trong workflow | Dùng bash `${GITHUB_REPOSITORY_OWNER,,}` ghi vào `$GITHUB_ENV` | **Giữ**: đã thử trong container `bash:5`, `TaiTranWork` → `taitranwork` |
| 9 | Ghi hiện tượng cho lỗi khởi động sớm (lỗi 5) | Ban đầu AI ghi như một lỗi đã thấy: "`shop` khởi động khi PostgreSQL còn khởi tạo nên lỗi và dừng hẳn" | **Sửa**: tự tái hiện bằng compose tạm (`depends_on` dạng danh sách, volume trống) 3 lần đều không lỗi trên máy này, nên ghi lại là rủi ro chưa tái hiện, kèm lý do vẫn phải sửa (đề yêu cầu shop chỉ khởi động khi db sẵn sàng thật) |
| 10 | Làm `/api/version` của image phát hành trả tên tag | Thêm `ARG APP_VERSION` + `ENV APP_VERSION` vào `app/Dockerfile`, truyền `build-args` từ workflow | **Giữ**: kiểm chứng build với `--build-arg APP_VERSION=phat-hanh-1` trả đúng; build mặc định vẫn trả `dev`; compose gốc vẫn trả giá trị `APP_VERSION` trong `.env` vì biến môi trường lúc chạy ghi đè `ENV` của image |
