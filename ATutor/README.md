# ATutor 2.2.1 OSWE lab

Lab ATutor 2.2.1 chạy bằng Docker cho khóa OSWE/WEB-300. Toàn bộ source archive, cấu hình Docker, database seed, nội dung, launcher, tài liệu và PoC của lab nằm trong thư mục này.

## Cấu trúc

```text
ATutor/
├── Dockerfile
├── docker-compose.yml
├── ATutor.zip
├── apache-atutor.conf
├── config.inc.php
├── content/                 # mount vào /var/content trong container
├── db/atutor-seed.sql.gz
├── src/                     # snapshot source để đọc/whitebox (không track git)
├── lab_run.sh / lab_run.ps1 / lab_run.cmd
├── logs.sh
├── README.md
└── poc/
    ├── README.md
    ├── chapter_02/poc_rce.py
    └── chapter_03/poc_type_juggling.py
```

Docker build dùng chính thư mục `ATutor/` làm context (`context: .`); không còn phụ thuộc `ATutor.zip` hay source paths ở root repo.

## Chạy lab

Từ repo root:

```powershell
# Windows
.\ATutor\lab_run.ps1 run

# Linux / Kali
bash ATutor/lab_run.sh run
```

Hoặc từ thư mục `ATutor/`:

```powershell
.\lab_run.cmd run
```

Lần đầu chạy, script build image từ `ATutor.zip`, cài các extension PHP `mysql`, `mysqli`, `gd`, khởi động MySQL, Apache/PHP 5.6, phpMyAdmin và Mailpit. Quá trình này có thể mất vài phút.

## Truy cập

| Thành phần | URL | Tài khoản |
|---|---|---|
| ATutor | http://127.0.0.1:8009/ | `teacher` / `teacher123` (giảng viên, email `teacher@example.com`); `admin` / `admin123` (super admin) |
| phpMyAdmin | http://127.0.0.1:8010/ | `root` / `password` |
| Mailpit (web UI) | http://127.0.0.1:8025/ | Không cần đăng nhập |
| Mailpit SMTP | `mailpit:1025` trong Compose; `127.0.0.1:1025` từ host | Nhận mọi địa chỉ email |
| MySQL | `mysql:3306` trong mạng Docker | `root` / `password`, database `atutor` |

ATutor được cài sẵn từ database seed; không cần chạy trình cài đặt. Hash mật khẩu của `teacher` là `8635fc4e2a0c7d9d2d9ee40ea8bf2edd76d5757e`, khớp với sách WEB-300.

## Email trong lab — Mailpit thay Atmail

Lab không cần Atmail hay Postfix. ATutor dùng PHPMailer ở chế độ SMTP và chuyển mọi mail tới `mailpit:1025`; Mailpit giữ lại mail để đọc trên web.

- ATutor config: `MAIL_USE_SMTP=true` trong `config.inc.php`.
- PHP ini trong image: `SMTP=mailpit:1025`.
- Mailpit nhận **mọi địa chỉ**, không cần tạo mailbox hay DNS cho `offsec.local`.

Quy trình đọc mail reset:

1. Gửi “Forgot your password” trên `http://127.0.0.1:8009/password_reminder.php` (field `form_email`).
2. Mở `http://127.0.0.1:8025/`.
3. Mở mail **ATutor OSWE Lab: Forgot Password**, copy link `password_reminder.php?id=...&g=...&h=...`.
4. Dùng link để đặt mật khẩu mới.

Có thể đọc mail qua API:

```powershell
(Invoke-RestMethod http://127.0.0.1:8025/api/v1/messages).messages | Format-Table ID,Subject,From,To
```

Link reset lấy host/port từ request đã kích hoạt; dùng `http://127.0.0.1:8009/` để link mở trực tiếp trên máy.

## PoC

- [ATutor/poc/README.md](poc/README.md) — hướng dẫn chạy PoC theo chương.
- Chapter 02: `ATutor/poc/chapter_02/poc_rce.py` — SQLi → auth bypass → ZIP upload → RCE.
- Chapter 03: `ATutor/poc/chapter_03/poc_type_juggling.py` — brute-force magic email → đổi email teacher → dùng Mailpit để reset mật khẩu.

PoC chạy trên host, gửi request tới URL Docker; không copy script vào container. Các default của PoC khớp lab Docker hiện tại.

## Điều khiển lab

| Hành động | Mô tả |
|---|---|
| `run` | Build nếu cần, khởi động và chờ web sẵn sàng |
| `status` | Xem trạng thái container |
| `logs` | Xem general query log của MySQL |
| `stop` | Dừng container, giữ DB và dữ liệu nội dung |
| `clean` | Xoá container và volume; lần `run` sau MySQL nhập lại seed |
| `ports` | Kiểm tra cổng web, phpMyAdmin, Mailpit UI và SMTP |

Sau `clean`, lần `run` tiếp theo sẽ tự nhập lại database seed.

Biến môi trường tuỳ chọn: `ATUTOR_WEB_PORT` (`8009`), `ATUTOR_PMA_PORT` (`8010`), `ATUTOR_MAIL_UI_PORT` (`8025`), `ATUTOR_MAIL_SMTP_PORT` (`1025`) và `ATUTOR_BIND` (`127.0.0.1`). Đặt `ATUTOR_WEB_PORT=80` khi cổng 80 còn trống để dùng URL không có cổng như trong sách. Đặt `ATUTOR_BIND=0.0.0.0` nếu cần truy cập từ máy khác trong mạng lab tin cậy.

## Ghi chú whitebox

- Source trong container: `/var/www/html/ATutor/`. Vào container bằng `docker compose exec webserver bash`.
- Có thể copy source ra ngoài: `docker cp oswe-atutor-web:/var/www/html/ATutor ./atutor-src`.
- General query log: `/var/lib/mysql/general.log` trong container MySQL; dùng lệnh `logs`.
- Webroot của lab là `/`, ATutor chạy tại `http://127.0.0.1:8009/`.
- Apache cũng phục vụ cùng thư mục tại `http://127.0.0.1:8009/ATutor/` cho các
  PoC/công cụ dùng URL cài đặt mặc định `/ATutor/...`.
- File upload/content nằm tại `/var/content/` trong container.
- Apache/PHP giữ handler mặc định (chỉ `.php`); vhost không map riêng `.phtml`.
  PoC upload `.htaccess` vào `mods/poc` để tự thêm handler `.phtml`, nhờ
  `AllowOverride All` (mặc định của image PHP và shared hosting).
  Không thêm WAF/ModSecurity hoặc rule chặn `.htaccess` trong lab.
- Vhost dùng `ServerName atutor`, `UseCanonicalName Off`, tắt directory listing
  (`Options -Indexes`) và `ServerSignature Off`; URL trong app/mail vẫn theo Host
  của request (`127.0.0.1:8009` hoặc `atutor:8009`).

Đây là lab cố ý chứa lỗ hổng. Không expose ra Internet.
