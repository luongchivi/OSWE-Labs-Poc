# OSWE Labs PoC

Bộ lab và PoC cho khóa OSWE/WEB-300, phát triển từ [svdwi/OSWE-Labs-Poc](https://github.com/svdwi/OSWE-Labs-Poc). Phiên bản này hỗ trợ chạy lab ATutor 2.2.1 bằng Docker trên Windows và Kali Linux.

## Phạm vi hỗ trợ

- ATutor 2.2.1: hỗ trợ Docker trên Windows và Kali Linux, kèm Mailpit để nhận email của lab (Forgot password, reset link).
- DotNetNuke 9.1.0: cần .NET Framework, IIS và SQL Server; không chạy được trong Docker Linux. Xem [DotNetNuke-DNN/README.md](DotNetNuke-DNN/README.md).

## Chạy ATutor

Yêu cầu: Docker đang chạy ở chế độ Linux containers (mặc định trên Docker Desktop for Windows), cùng Docker Compose v2 (`docker compose`) hoặc `docker-compose`.

### Windows

```powershell
cd C:\path\to\OSWE-Labs-Poc
.\ATutor\lab_run.cmd run
```

### Kali Linux / Linux

```bash
cd /path/to/OSWE-Labs-Poc
bash ATutor/lab_run.sh run
```

Lần đầu chạy, script sẽ build image từ `ATutor.zip`, cài các extension PHP `mysql`, `mysqli`, `gd`, khởi động MySQL, Apache/PHP 5.6, phpMyAdmin và Mailpit. Quá trình này có thể mất vài phút.

## Truy cập

| Thành phần | Địa chỉ | Tài khoản |
|---|---|---|
| ATutor | http://127.0.0.1:8009/ | `teacher` / `teacher123` (giảng viên, email `teacher@example.com`); `admin` / `admin123` (super admin) |
| phpMyAdmin | http://127.0.0.1:8010/ | `root` / `password` |
| Mailpit (web UI) | http://127.0.0.1:8025/ | Không cần đăng nhập; xem toàn bộ mail do lab gửi |
| Mailpit SMTP | `127.0.0.1:1025` (trong Compose: `mailpit:1025`) | Không cần tài khoản; nhận mọi địa chỉ email |
| MySQL | `mysql:3306` trong mạng Docker | `root` / `password`, database `atutor` |

ATutor được cài sẵn từ database seed; không cần chạy trình cài đặt. Hash mật khẩu của `teacher` là `8635fc4e2a0c7d9d2d9ee40ea8bf2edd76d5757e`, khớp với sách WEB-300.

### Đọc email reset trong lab

Lab không cần Atmail hay Postfix. ATutor dùng PHPMailer ở chế độ SMTP và chuyển mọi mail tới `mailpit:1025`; Mailpit giữ lại mail để đọc trên web.

1. Gửi yêu cầu "Forgot your password" trên ATutor, ví dụ bằng `http://127.0.0.1:8009/password_reminder.php` (field `form_email`).
2. Mở `http://127.0.0.1:8025/`.
3. Mở mail **ATutor OSWE Lab: Forgot Password**; copy URL `password_reminder.php?id=...&g=...&h=...` trong body.
4. Dùng link để đặt mật khẩu mới (hoặc chỉ kiểm tra email nếu chưa muốn đổi mật khẩu).

Có thể xem mail qua API của Mailpit:

```powershell
(Invoke-RestMethod http://127.0.0.1:8025/api/v1/messages).messages | Format-Table ID,Subject,From,To
```

Link trong mail lấy hostname/port từ request đã kích hoạt reset; dùng `http://127.0.0.1:8009/` để link mở trực tiếp trên máy này.

## Điều khiển lab

Launcher hỗ trợ các hành động `run`, `status`, `logs`, `stop`, `clean`, `ports`. Chạy từ thư mục gốc repo:

- Windows: `.\ATutor\lab_run.cmd <action>`
- Kali Linux / Linux: `bash ATutor/lab_run.sh <action>`

| Hành động | Mô tả |
|---|---|
| `run` | Build nếu cần, khởi động và chờ web sẵn sàng |
| `status` | Xem trạng thái container |
| `logs` | Xem general query log của MySQL |
| `stop` | Dừng container, giữ DB và dữ liệu nội dung |
| `clean` | Xoá container, DB và volume nội dung |
| `ports` | Kiểm tra các cổng web, phpMyAdmin, Mailpit UI và SMTP |

Sau `clean`, lần `run` tiếp theo sẽ tự nhập lại database seed.

Các biến môi trường tuỳ chọn: `ATUTOR_WEB_PORT` (mặc định `8009`), `ATUTOR_PMA_PORT` (`8010`), `ATUTOR_MAIL_UI_PORT` (`8025`), `ATUTOR_MAIL_SMTP_PORT` (`1025`) và `ATUTOR_BIND` (`127.0.0.1`). Đặt `ATUTOR_WEB_PORT=80` khi cổng 80 còn trống để dùng URL không có cổng như trong sách. Để truy cập lab từ máy khác trong mạng học tập, đặt `ATUTOR_BIND=0.0.0.0` và dùng IP của máy chạy Docker. Chỉ thực hiện việc này trong mạng lab tin cậy.

## Ghi chú khi làm bài

- Source trong container nằm tại `/var/www/html/ATutor/`, đúng đường dẫn sách sử dụng. Vào container bằng `docker compose -f ATutor/docker-compose.yml exec webserver bash`, sau đó chuyển vào thư mục source. Có thể copy source ra ngoài bằng `docker cp oswe-atutor-web:/var/www/html/ATutor ./atutor-src`.
- General query log nằm tại `/var/lib/mysql/general.log` trong container MySQL (`general_log=1`); dùng lệnh `logs` để theo dõi. `display_errors` được bật sẵn trong PHP cho gỡ lỗi white-box.
- Web root của lab là `/`, ATutor chạy tại `http://127.0.0.1:8009/`. Các đường dẫn và thông tin đăng nhập khác khớp với bài học. Khi viết request, dùng `127.0.0.1:8009`, hoặc thêm dòng `atutor` vào file hosts nếu muốn dùng tên này.
- Chỉ chạy lab trong máy hoặc mạng học tập cô lập. Ứng dụng cố ý chứa lỗ hổng.

## Các thay đổi chính

- Bổ sung handler `.phtml` cho Apache để payload của bài WEB-300 được PHP thực thi thay vì được trả về dưới dạng văn bản.
- Bổ sung service Mailpit, bật `MAIL_USE_SMTP` và cấu hình PHP `SMTP=mailpit:1025` để mọi mail của ATutor được bắt và đọc tại `http://127.0.0.1:8025/`.
- Viết lại `ATutor/docker-compose.yml` vì các đường dẫn `./bin/webserver`, `./bin/mysql`, `./bin/phpmyadmin` và `./www` trong bản gốc không tồn tại.
- Thêm Dockerfile PHP 5.6/Apache, build từ `ATutor.zip`, cài các extension `mysql`, `mysqli`, `gd` và sửa điều kiện khởi tạo `$addslashes` để ATutor chạy với mysqli như mô tả trong sách.
- Thêm database seed đã cài ATutor với hai tài khoản `teacher` và `admin`.
- Thêm volume cho DB và nội dung để dữ liệu không mất khi container được tạo lại.
- Bật MySQL general query log, bỏ healthcheck `mysqladmin ping` để tránh ghi log mỗi 5 giây, thêm bước chờ web sẵn sàng và ánh xạ cổng ra `127.0.0.1`.
- Thay `lab_run.sh` cũ bằng launcher chỉ thao tác trong project này, không dùng `sudo`, `docker-compose` hay `nc` và không xoá container khác trên máy. Thêm `lab_run.ps1` và `lab_run.cmd` cho Windows.

## Miễn trừ trách nhiệm

Các lab này chứa lỗ hổng và payload webshell/reverse shell một cách cố ý, chỉ dùng cho học tập và nghiên cứu bảo mật có uy quyền. Không expose lab ra Internet và không chạy payload ngoài môi trường lab.
