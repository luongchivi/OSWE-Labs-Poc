# ATutor 2.2.1 OSWE lab

Web: http://127.0.0.1:8009/ — phpMyAdmin: http://127.0.0.1:8010/

Chạy:

- Windows: `.\lab_run.cmd run`
- Kali/Linux: `bash lab_run.sh run`

Tài khoản:

- `teacher` / `teacher123` (instructor; hash đúng bài học)
- `admin` / `admin123` (ATutor super admin)
- MySQL: `root` / `password`, database `atutor`; phpMyAdmin dùng cùng tài khoản.

Cấu trúc:

- `Dockerfile`: PHP 5.6 + Apache, build từ `../ATutor.zip` (ATutor 2.2.1), có extension `mysql`, `mysqli`, `gd`.
- `docker-compose.yml`: `webserver` (port 8009), `mysql` (MySQL 5.6), `phpmyadmin` (port 8010).
- `config.inc.php`: cấu hình ATutor đã cài (DB host `mysql`).
- `db/atutor-seed.sql.gz`: database đã cài sẵn tài khoản và dữ liệu nền.
- `content/`: dữ liệu content mặc định, được mount ở `/var/content/` trong container (giống VM khóa học) để các payload directory traversal trong sách dùng đúng `../../../../../var/www/html/ATutor/mods/...`.
- `lab_run.sh`, `lab_run.ps1`, `lab_run.cmd`: launcher đa nền tảng.

Vòng đời:

- `run` tạo container nếu cần, dùng lại DB/content volume nếu đã có.
- `stop` dừng nhưng giữ dữ liệu.
- `clean` xoá container + volume; lần `run` sau MySQL tự nhập lại seed.

Gợi ý:

- Source code trong container: `/var/www/html/ATutor/`. Vào bằng `docker compose exec webserver bash`.
- General query log: `docker compose exec mysql tail -f /var/lib/mysql/general.log` hoặc action `logs`.
- Có thể đổi cổng: đặt `ATUTOR_WEB_PORT=80` / `ATUTOR_PMA_PORT=8010` trước khi chạy, và thêm `127.0.0.1 atutor` vào file hosts nếu muốn dùng tên `atutor`.
- Nếu chạy trong Docker network và cần truy cập từ máy khác (ví dụ Kali VM tới Windows host), đặt `ATUTOR_BIND=0.0.0.0`; chỉ dùng trong mạng lab.

Lưu ý: đây là lab cố ý chứa lỗ hổng, không được expose ra Internet.
