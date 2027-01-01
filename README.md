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
├── ManageEngine/             # lab Chương 4: ManageEngine 12.9 thật
│   ├── Dockerfile            # CentOS 7 + installer gốc 12.9 build 12900
│   ├── docker-compose.yml
│   ├── entrypoint.sh
│   ├── pty_driver.py         # xử lý prompt EULA/license của bản 2016
│   ├── installer-answers.txt
│   ├── fetch_installer.*     # tải installer gốc từ Wayback
│   ├── seed.sql              # dữ liệu lab cho AM_USERRESOURCESTABLE
│   ├── udf/pg_exec.c         # UDF Linux cho PostgreSQL 9.2.4
│   ├── poc/                  # PoC Python + payload .so
│   ├── lab_run.*
│   └── README.md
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

## ManageEngine Applications Manager 12.9 (Chương 4)

Lab dùng **installer gốc** ManageEngine Applications Manager 12.9 build 12900
(Linux, tải từ Wayback) chạy trong CentOS 7. JAR thật nặng 27.169.436 byte,
`web.xml` mapping đúng servlet `AMUserResourcesSyncServlet`, PostgreSQL bundled
9.2.4 và chuỗi SQLi → `COPY`/large object → UDF. Không còn servlet hay database
tự viết.

> Installer ManageEngine là proprietary nên không nằm trong Git. Repo có
> `fetch_installer.ps1` / `fetch_installer.sh` để tải và kiểm tra SHA-256 trước
> khi build. Bản Windows trong video dùng DLL/VBS; bản Linux thật này dùng `.so`
> cho bước UDF cuối. Xem chi tiết giới hạn license/edition trong tài liệu lab.

```powershell
# Windows — chạy từ repo root
.\ManageEngine\lab_run.ps1 run
```

```bash
# Linux / Kali — chạy từ repo root
bash ManageEngine/lab_run.sh run
```

| Thành phần | URL |
|---|---|
| Web | https://127.0.0.1:8443/ (admin / admin) |
| HTTP | http://127.0.0.1:9090/ |
| PostgreSQL | bên trong container: `127.0.0.1:15432`, db `amdb`, postgres / appmanager |

- Lần chạy đầu cài bản gốc vào volume `/opt/ME`, có thể mất vài phút.
- Tài liệu, nguồn installer, bảng đối chiếu bài học và toàn bộ lệnh PoC: [ManageEngine/README.md](ManageEngine/README.md).
- PoC: `ManageEngine/poc/me_basic_poc.py`, `me_isdba.py`, `me_quote_bypass.py`,
  `me_copy_write.py`, `me_large_object_rce.py`.

## DotNetNuke (DNN)

Module 06 yêu cầu DNN 9.1.0 trên ASP.NET Web Forms, .NET Framework, IIS và SQL Server; không chạy được bằng Docker Linux. Xem giới hạn và phương án học tập tại [DotNetNuke-DNN/README.md](DotNetNuke-DNN/README.md).

## Ghi chú

- ATutor source trong container nằm tại `/var/www/html/ATutor/`; content tại `/var/content/`.
- ManageEngine thật nằm ở `/opt/ME/AppManager12/` trong container; JAR tại
  `working/WEB-INF/lib/AdventNetAppManagerWebClient.jar`, mapping tại
  `working/WEB-INF/web.xml`.
- Không expose lab ra Internet; chỉ chạy trong máy hoặc mạng lab tin cậy.
- Các lab này chứa lỗ hổng và payload webshell/reverse shell có chủ đích, chỉ dùng cho học tập và nghiên cứu bảo mật có uy quyền.
