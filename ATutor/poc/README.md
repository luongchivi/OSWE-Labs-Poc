# ATutor POCs — Docker lab

Thư mục này chứa PoC theo từng chương của lab ATutor. Các file nguồn, Dockerfile, Compose, DB seed, tài liệu và PoC đều nằm trong `ATutor/`; không còn thư mục PoC riêng ở root repo.

## Cấu trúc

```text
ATutor/
├── Dockerfile
├── docker-compose.yml
├── ATutor.zip
├── config.inc.php
├── content/
├── db/
├── README.md
└── poc/
    ├── chapter_02/poc_rce.py
    └── chapter_03/poc_type_juggling.py
```

## Chạy lab trước

Từ repo root:

```powershell
.\ATutor\lab_run.ps1 run
```

hoặc trên Linux/Kali:

```bash
bash ATutor/lab_run.sh run
```

Đường dẫn Docker:

| Thành phần | Giá trị |
|---|---|
| ATutor (host) | `http://127.0.0.1:8009/` |
| Webroot trong container | `/var/www/html/ATutor/` |
| Nội dung upload trong container | `/var/content/` |
| phpMyAdmin | `http://127.0.0.1:8010/` |
| Mailpit UI | `http://127.0.0.1:8025/` |
| SQL seed | `ATutor/db/atutor-seed.sql.gz` |

POC chạy trên host và gửi request tới URL Docker; không copy script vào container.

## Chapter 02 — Authentication bypass + RCE

Yêu cầu: Python 3 có `httpx` (`pip install httpx`).

```powershell
# Từ repo root; target mặc định là http://127.0.0.1:8009/
python ATutor/poc/chapter_02/poc_rce.py

# Hoặc chạy trong thư mục POC
cd ATutor/poc/chapter_02
python poc_rce.py

# Qua Burp
python poc_rce.py --proxy http://127.0.0.1:8080
```

PoC tạo `poc.zip` cạnh file script, không ghi vào webroot của host. ZIP gồm `.htaccess` (bật handler PHP cho `.phtml`), `poc.phtml` và `imsmanifest.xml` lỗi. Nó dùng đúng webroot Docker `/var/www/html/ATutor/` cho entry traversal và upload qua `import_test.php`.

## Chapter 03 — ATutor Type Juggling

```powershell
# Từ repo root; target/id/date/domain lấy mặc định theo seed Docker hiện tại
python ATutor/poc/chapter_03/poc_type_juggling.py

# Chỉ định tham số cụ thể
python ATutor/poc/chapter_03/poc_type_juggling.py -t http://127.0.0.1:8009/ -i 1 -d "2026-12-26 11:57:53" -D offsec.local -p 5
```

Các default:

| Tham số | Default |
|---|---|
| `-t/--target` | `http://127.0.0.1:8009/` |
| `-i/--id` | `1` (`teacher`) |
| `-d/--date-time` | `2026-12-26 11:57:53` (creation_date của seed hiện tại) |
| `-D/--domain` | `offsec.local` |
| `-p/--prefix-length` | `5` |

PoC brute-force email magic rồi gọi `confirm.php` để đổi email teacher. Sau khi thành công, hoàn tất account takeover bằng Mailpit:

1. Gửi “Forgot your password” với magic email vừa tìm được.
2. Mở `http://127.0.0.1:8025/`, lấy mail **ATutor OSWE Lab: Forgot Password**.
3. Copy link `password_reminder.php?...`, mở link và đặt mật khẩu mới.
4. Đăng nhập `teacher`.

Mailpit nhận mọi địa chỉ (`abc@offsec.local`, ...) mà không cần tạo mailbox. Nếu DB bị reset/tạo lại, `creation_date` có thể khác; cập nhật `-d` hoặc lấy giá trị từ MySQL.

PoC chỉ thực hiện bước đổi email; không tự đặt lại mật khẩu. Chỉ chạy trong lab được phép.
