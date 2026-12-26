# OSWE-Labs-Poc — bản sửa cho Windows và Kali Linux

**Repo cá nhân:** https://github.com/luongchivi/OSWE-Labs-Poc

Repo này được phát triển tiếp từ `svdwi/OSWE-Labs-Poc`. Bản hiện tại đã sửa **lab ATutor 2.2.1** để chạy bằng Docker trên **cả Windows (Docker Desktop) và Kali Linux**, đồng thời giữ các tool PoC đi kèm.

> ⚠️ **DotNetNuke/DNN không chạy được trong Docker Linux trên Kali.** DNN 9.1.0 dùng .NET Framework + IIS + SQL Server, không có bản Linux. Xem [DotNetNuke-DNN/README.md](DotNetNuke-DNN/README.md) trước khi thử module 06. Phần ATutor bên dưới đã được kiểm thử thực tế.

## ATutor 2.2.1 — chạy ngay

Yêu cầu: Docker đang chạy ở **Linux containers mode** (mặc định của Docker Desktop trên Windows) và có Docker Compose v2 (`docker compose`) hoặc `docker-compose`.

### Windows (PowerShell / CMD)

```powershell
cd C:\Users\chivi\Desktop\OSWE-Labs-Poc
.\ATutor\lab_run.cmd run
```

### Kali Linux / Linux

```bash
cd ~/OSWE-Labs-Poc       # đường dẫn repo của bạn
bash ATutor/lab_run.sh run
```

Script sẽ build image từ `ATutor.zip` có sẵn trong repo, khởi động MySQL + Apache/PHP 5.6 + phpMyAdmin, chờ web sẵn sàng rồi in thông tin đăng nhập. Lần đầu cần tải image `php:5.6-apache`, `mysql:5.6`, `phpmyadmin:5.2-apache` và build PHP extensions (vài phút).

### Truy cập

| Thành phần | URL / tài khoản |
|---|---|
| ATutor | http://127.0.0.1:8009/ |
| Giảng viên (đúng bài học) | `teacher` / `teacher123` — email `teacher@example.com` |
| Super admin ATutor | `admin` / `admin123` |
| phpMyAdmin | http://127.0.0.1:8010/ — `root` / `password` |
| Database | `atutor`, MySQL 5.6, user `root` / `password` (chỉ trong Docker network) |

ATutor đã được **cài sẵn** trong database seed; không cần chạy wizard cài đặt. Password hash của `teacher` là `8635fc4e2a0c7d9d2d9ee40ea8bf2edd76d5757e` — đúng hash xuất hiện trong sách WEB-300.

### Các action của launcher

| Windows | Kali/Linux | Tác dụng |
|---|---|---|
| `.\ATutor\lab_run.cmd run` | `bash ATutor/lab_run.sh run` | Build nếu cần, start, chờ web sẵn sàng |
| `... status` | `... status` | Xem trạng thái container |
| `... logs` | `... logs` | Xem general query log MySQL (tương đương `tail -f` trong bài) |
| `... stop` | `... stop` | Dừng container, giữ DB/content |
| `... clean` | `... clean` | Xoá container + DB/content volume; lần `run` sau tự nhập lại seed |
| `... ports` | `... ports` | Kiểm tra port 8009/8010 có bị chiếm không |

Các biến môi trường tuỳ chọn: `ATUTOR_WEB_PORT` (mặc định `8009`), `ATUTOR_PMA_PORT` (`8010`), `ATUTOR_BIND` (`127.0.0.1`). Nếu muốn dùng URL không cổng như sách, đặt `ATUTOR_WEB_PORT=80` khi cổng 80 trống.

Ví dụ Kali muốn truy cập từ VM/host khác: đặt `ATUTOR_BIND=0.0.0.0` trước khi chạy và dùng IP của máy đang chạy Docker. Chỉ làm việc này trong mạng lab tin cậy.

### Làm theo bài học

- Source trong container nằm đúng đường dẫn sách dùng: `/var/www/html/ATutor/`.
- Xem/sửa source: `docker compose -f ATutor/docker-compose.yml exec webserver bash` rồi `cd /var/www/html/ATutor`, hoặc `docker cp oswe-atutor-web:/var/www/html/ATutor ./atutor-src`.
- Query log nằm ở `/var/lib/mysql/general.log` trong container `mysql`; xem bằng action `logs` ở trên. Log đã bật sẵn (`general_log=1`).
- `display_errors` đã bật sẵn trong PHP để white-box debug.
- Lab dùng port 8009 (không phải 80) và path root `/` (không phải `/ATutor/` trong URL). Các đường dẫn/credentials khác đã khớp bài. Khi viết request, dùng `127.0.0.1:8009` (hoặc `atutor:8009` nếu bạn thêm hosts entry).
- Chỉ chạy lab này trong máy/mạng học tập cô lập. Đây là ứng dụng cố ý chứa lỗ hổng.

## Những gì đã sửa

- Viết lại `ATutor/docker-compose.yml` vì bản gốc trỏ tới `./bin/webserver`, `./bin/mysql`, `./bin/phpmyadmin` và `./www` — các thư mục không hề tồn tại trong repo.
- Thêm Dockerfile PHP 5.6/Apache dùng chính `ATutor.zip` trong repo, cài extensions `mysql`, `mysqli`, `gd`; sửa branch `$addslashes` để ATutor chạy được với mysqli đúng như mô tả trong sách.
- Thêm seed DB đã cài ATutor + `teacher`/`teacher123` + `admin`; thêm volume nội dung để upload không mất khi restart.
- Bật MySQL general query log; bỏ healthcheck `mysqladmin ping` để log không bị spam mỗi 5 giây; launcher tự chờ web sẵn sàng; ánh xạ port ra `127.0.0.1`.
- Thay `lab_run.sh` cũ (dùng `sudo`, `docker-compose`, `nc`, xoá **tất cả** container trên máy) bằng launcher chỉ thao tác trong project này và chạy được trên Linux; thêm `lab_run.ps1` + `lab_run.cmd` cho Windows.

## DotNetNuke/DNN

Không nằm trong phần đã sửa để chạy trên cả hai hệ điều hành. Xem [DotNetNuke-DNN/README.md](DotNetNuke-DNN/README.md) để biết lý do và cách học module 06.

## Miễn trừ trách nhiệm

Các lab chứa lỗ hổng/webshell/reverse-shell payload được cung cấp cho mục đích học tập và nghiên cứu bảo mật có uy quyền. Không expose ra Internet và không chạy payload ngoài môi trường lab.
