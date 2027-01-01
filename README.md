# OSWE Labs PoC

Bộ lab và PoC cho khóa OSWE/WEB-300, phát triển từ [svdwi/OSWE-Labs-Poc](https://github.com/svdwi/OSWE-Labs-Poc). Mỗi lab là một thư mục độc lập: source/cấu hình (Docker hoặc VM), tài liệu và PoC của lab đó nằm cùng một chỗ.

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
│   ├── README.md             # chọn bản Windows hay Linux
│   ├── windows/              # Windows Server 2012 R2 + installer .exe (giống bài)
│   └── linux/                # installer .bin trong Docker/CentOS 7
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

Có hai bản lab dùng **installer gốc** ManageEngine Applications Manager 12.9
build 12900, tách riêng trong hai thư mục:

| | `ManageEngine/windows/` | `ManageEngine/linux/` |
|---|---|---|
| Vai trò | **Đúng target của bài học** | Bản Docker thay thế |
| Target OS | Windows Server 2012 R2 trong VMware VM | CentOS 7 trong Docker |
| Installer | `.exe` Windows 32-bit | `.bin` Linux |
| Bước RCE cuối | large object → `rev_shell.dll` → **SYSTEM** | large object → `.so` → user `postgres` (UID 1000) |
| Chạy | `ManageEngine\windows\lab_run.ps1` | `ManageEngine\linux\lab_run.ps1` / `.sh` |

```powershell
# Windows target giống bài — chạy từ repo root
.\ManageEngine\windows\lab_run.ps1 status
.\ManageEngine\windows\lab_run.ps1 import     # clone mới: tải/import OVA
.\ManageEngine\windows\lab_run.ps1 poc

# Linux / Docker — chạy từ repo root
.\ManageEngine\linux\lab_run.ps1 run
bash ManageEngine/linux/lab_run.sh run
```

- Bản Windows dùng Windows Server 2012 R2 Standard Evaluation, installer `.exe`
  32-bit, PostgreSQL 9.2.4 32-bit và UDF DLL; VM/OVA/ISO được gom vào
  `_lab-assets/ManageEngine/windows/` (gitignored). Web đang ở `https://192.168.217.133:8443/`
  (`admin` / `admin`), chạy theo service `Applications Manager`. Người clone
  repo có thể tải OVA đã cài sẵn từ [Google Drive](https://drive.google.com/drive/folders/1Iy1wIXTdaAk3wSid09stzyrNFARygPPV?usp=sharing)
  rồi chạy `import-ova.ps1`/`lab_run.ps1 import` (xem README Windows).
- Bản Linux dùng installer `.bin` gốc, PostgreSQL bundled 9.2.4 và Web
  `https://127.0.0.1:8443/` (`admin` / `admin`), DB `amdb` trong container.
- Installer ManageEngine là proprietary nên không nằm trong Git; mỗi bản có
  `fetch_installer.*` riêng để tải và kiểm tra SHA-256.
- Tài liệu đầy đủ và toàn bộ lệnh PoC:
  [ManageEngine/windows/README.md](ManageEngine/windows/README.md) và
  [ManageEngine/linux/README.md](ManageEngine/linux/README.md).

## DotNetNuke (DNN)

Module 06 yêu cầu DNN 9.1.0 trên ASP.NET Web Forms, .NET Framework, IIS và SQL Server; không chạy được bằng Docker Linux. Xem giới hạn và phương án học tập tại [DotNetNuke-DNN/README.md](DotNetNuke-DNN/README.md).

## Ghi chú

- ATutor source trong container nằm tại `/var/www/html/ATutor/`; content tại `/var/content/`.
- Bản ManageEngine Linux thật nằm ở `/opt/ME/AppManager12/` trong container; JAR
  tại `working/WEB-INF/lib/AdventNetAppManagerWebClient.jar`, mapping tại
  `working/WEB-INF/web.xml`. Bản Windows nằm ở
  `C:\Program Files (x86)\ManageEngine\AppManager12` trong VM.
- Không expose lab ra Internet; chỉ chạy trong máy hoặc mạng lab tin cậy.
- Các lab này chứa lỗ hổng và payload webshell/reverse shell có chủ đích, chỉ dùng cho học tập và nghiên cứu bảo mật có uy quyền.
