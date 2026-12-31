# ATutor 2.2.1 OSWE lab

Lab ATutor 2.2.1 chạy bằng Docker cho khóa OSWE/WEB-300.

## Truy cập

| Thành phần | URL |
|---|---|
| ATutor | http://127.0.0.1:8009/ |
| phpMyAdmin | http://127.0.0.1:8010/ |
| Mailpit UI | http://127.0.0.1:8025/ |
| Mailpit SMTP | `127.0.0.1:1025` (trong Compose: `mailpit:1025`) |

## Chạy lab

Chạy từ thư mục `ATutor`:

- Windows: `.\lab_run.cmd run`
- Kali Linux / Linux: `bash lab_run.sh run`

## Tài khoản

- `teacher` / `teacher123`: giảng viên, hash khớp với bài học.
- `admin` / `admin123`: super admin ATutor.
- MySQL: `root` / `password`, database `atutor`. phpMyAdmin dùng cùng tài khoản.

## Cấu trúc

- `Dockerfile`: PHP 5.6 và Apache, build từ `../ATutor.zip`, có các extension `mysql`, `mysqli`, `gd`.
- `docker-compose.yml`: các service `webserver` (cổng 8009), `mysql` (MySQL 5.6), `phpmyadmin` (cổng 8010) và `mailpit` (SMTP 1025, UI 8025).
- `config.inc.php`: cấu hình ATutor đã cài, kết nối tới DB host `mysql`.
- `db/atutor-seed.sql.gz`: database đã cài sẵn tài khoản và dữ liệu nền.
- `content/`: dữ liệu mặc định, được mount tại `/var/content/` trong container để các payload directory traversal trong sách dùng đúng đường dẫn `../../../../../var/www/html/ATutor/mods/...`.
- `lab_run.sh`, `lab_run.ps1`, `lab_run.cmd`: launcher đa nền tảng.

## Vòng đời lab

- `run`: tạo container nếu cần, dùng lại DB và volume nội dung nếu đã có.
- `stop`: dừng container nhưng giữ dữ liệu.
- `clean`: xoá container và volume; lần `run` sau MySQL sẽ nhập lại seed.

## Ghi chú

- Source trong container nằm tại `/var/www/html/ATutor/`. Vào container bằng `docker compose exec webserver bash`.
- General query log: `docker compose exec mysql tail -f /var/lib/mysql/general.log`, hoặc dùng lệnh `logs`.
- ATutor gửi mail qua PHPMailer chế độ SMTP tới `mailpit:1025` (`MAIL_USE_SMTP=true` trong `config.inc.php` và `SMTP=mailpit:1025` trong PHP ini). Mọi mail được giữ tại Mailpit UI, không cần Atmail/Postfix và không gửi ra Internet. Dùng chức năng **Forgot your password** rồi mở `http://127.0.0.1:8025/` để lấy link reset.
- Có thể đổi cổng bằng các biến `ATUTOR_WEB_PORT`, `ATUTOR_PMA_PORT`, `ATUTOR_MAIL_UI_PORT` và `ATUTOR_MAIL_SMTP_PORT` trước khi chạy. Thêm `127.0.0.1 atutor` vào file hosts nếu muốn dùng tên `atutor`.
- Khi cần truy cập từ máy khác trong mạng lab, đặt `ATUTOR_BIND=0.0.0.0`. Không dùng cấu hình này ngoài môi trường lab tin cậy.
- Cấu hình Apache ánh xạ `.phtml` sang PHP để payload của bài WEB-300 được thực thi.

Đây là lab cố ý chứa lỗ hổng. Không expose ra Internet.
