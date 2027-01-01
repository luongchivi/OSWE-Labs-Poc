# OSWE Labs PoC

Bộ lab và PoC cho khóa OSWE/WEB-300, phát triển từ [svdwi/OSWE-Labs-Poc](https://github.com/svdwi/OSWE-Labs-Poc). Mỗi lab là một thư mục độc lập: source, Docker, tài liệu và PoC của lab đó nằm cùng một chỗ.

## Cấu trúc

```text
OSWE-Labs-Poc/
├── README.md                 # mục lục chung (file này)
├── ATutor/                   # toàn bộ lab ATutor
│   ├── Dockerfile
│   ├── docker-compose.yml
│   ├── ATutor.zip
│   ├── config.inc.php
│   ├── content/
│   ├── db/
│   ├── src/                  # snapshot source để đọc whitebox, không track git
│   ├── lab_run.*
│   ├── README.md             # hướng dẫn đầy đủ của lab ATutor
│   └── poc/
│       ├── README.md
│       ├── chapter_02/poc_rce.py
│       └── chapter_03/poc_type_juggling.py
└── DotNetNuke-DNN/           # tài liệu và cấu hình tham khảo cho lab DNN
    └── README.md
```

Không còn thư mục PoC riêng ở root. Docker build của ATutor dùng `ATutor/` làm context và đọc `ATutor/ATutor.zip`, nên có thể build/restart độc lập mà không phụ thuộc file ở ngoài.

## ATutor 2.2.1

Hỗ trợ Docker trên Windows và Kali Linux, kèm Mailpit để nhận email của lab (Forgot password, reset link).

```powershell
# Windows — chạy từ repo root
.\ATutor\lab_run.ps1 run
```

```bash
# Linux / Kali — chạy từ repo root
bash ATutor/lab_run.sh run
```

Các cổng mặc định:

| Thành phần | URL |
|---|---|
| ATutor | http://127.0.0.1:8009/ |
| phpMyAdmin | http://127.0.0.1:8010/ |
| Mailpit UI | http://127.0.0.1:8025/ |
| Mailpit SMTP | `mailpit:1025` trong Compose |

- Tài liệu đầy đủ (tài khoản, Mailpit, biến môi trường, whitebox): [ATutor/README.md](ATutor/README.md).
- Hướng dẫn PoC: [ATutor/poc/README.md](ATutor/poc/README.md).
- PoC chạy trên host, không copy vào container; target mặc định là `http://127.0.0.1:8009/`.

## DotNetNuke (DNN)

Module 06 yêu cầu DNN 9.1.0 trên ASP.NET Web Forms, .NET Framework, IIS và SQL Server; không chạy được bằng Docker Linux. Xem giới hạn và phương án học tập tại [DotNetNuke-DNN/README.md](DotNetNuke-DNN/README.md).

## Ghi chú

- ATutor source trong container nằm tại `/var/www/html/ATutor/`; content tại `/var/content/`.
- Không expose lab ra Internet; chỉ chạy trong máy hoặc mạng lab tin cậy.
- Các lab này chứa lỗ hổng và payload webshell/reverse shell có chủ đích, chỉ dùng cho học tập và nghiên cứu bảo mật có uy quyền.
