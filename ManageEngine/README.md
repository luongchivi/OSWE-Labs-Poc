# ManageEngine Applications Manager 12.9 (build 12900) — Chương 4 OSWE/WEB-300

Thư mục này có **hai bản lab dùng installer gốc** của ManageEngine Applications
Manager 12.9 build 12900. Chúng độc lập, không dùng chung vendor installer hay
Docker/VM:

| | [`windows/`](windows/README.md) | [`linux/`](linux/README.md) |
|---|---|---|
| Vai trò | **Đúng target của bài học** | Bản Linux thay thế, chạy nhanh bằng Docker |
| Target OS | Windows Server 2012 R2 Standard Evaluation x64 (VMware) | CentOS 7 trong Docker |
| Installer | `ManageEngine_ApplicationsManager.exe` 32-bit (Windows) | `ManageEngine_ApplicationsManager_64bit.bin` (Linux) |
| App path | `C:\Program Files (x86)\ManageEngine\AppManager12` | `/opt/ME/AppManager12` |
| DB | PostgreSQL 9.2.4 32-bit x86 bundled | PostgreSQL 9.2.4 bundled |
| RCE cuối | PostgreSQL large object → `rev_shell.dll` → `cmd.exe` dưới **SYSTEM** | large object → `pg_exec.so` dưới user `postgres` (UID 1000) |
| Chạy | `ManageEngine\windows\lab_run.ps1` + VMware Workstation | `ManageEngine\linux\lab_run.ps1` hoặc `.sh` + Docker Compose |
| UI | `https://192.168.217.133:8443/` (admin/admin) | `https://127.0.0.1:8443/` (admin/admin) |

## Chọn bản nào?

- **Muốn làm đúng bài khóa học**: dùng [`windows/`](windows/README.md). Bản này
  dùng Windows Server 2012 R2, installer `.exe` Windows, PostgreSQL 9.2.4 x86
  và kết thúc bằng DLL UDF trả shell dưới tài khoản service SYSTEM.
- **Chỉ cần nhanh bằng Docker / nghiên cứu JAR, SQLi, PostgreSQL**:
  dùng [`linux/`](linux/README.md). Đây vẫn là installer Linux gốc 12.9 build
  12900, không phải bản mô phỏng, nhưng bước UDF cuối dùng `.so` thay cho DLL
  Windows nên shell chạy dưới user `postgres`, không phải SYSTEM.

## Chạy bản Windows từ OVA

OVA `ManageEngine-Win2012R2.ova` (4,881,645,568 bytes, SHA-256
`B06503089254900F2567F3B6646A16D3560995622466C379EE9B08616B6C853A`) có sẵn
Windows Server 2012 R2 + ManageEngine 12.9 + PostgreSQL + seed:

- Folder Drive: [OSWE-Labs-Poc-ManageEngine-Windows](https://drive.google.com/drive/folders/1Iy1wIXTdaAk3wSid09stzyrNFARygPPV?usp=sharing)
- OVA: [ManageEngine-Win2012R2.ova](https://drive.google.com/file/d/1Gpt5ITWeCvloYjSrfAJGICwgB-BEkaHf/view?usp=sharing)

```powershell
.\ManageEngine\windows\lab_run.ps1 import
.\ManageEngine\windows\lab_run.ps1 status
```

Chi tiết, yêu cầu VMware Workstation/`gdown` và các flag import: xem
[`windows/README.md`](windows/README.md).

## Lưu ý chung

- ManageEngine Applications Manager là phần mềm **proprietary**. Repo chỉ chứa
  lab, launcher, PoC, tài liệu và các file cấu hình; installer gốc không nằm
  trong Git.
- Mỗi bản có script fetch installer riêng (kiểm tra kích thước + SHA-256) và
  vendor folder được `.gitignore` loại:
  - Windows: `windows\vendor\ManageEngine_ApplicationsManager.exe`
  - Linux: `linux\vendor\ManageEngine_ApplicationsManager_64bit.bin`
- VM Windows đã được gom vào (gitignored)
  `_lab-assets\ManageEngine\windows\vm\ManageEngine-Win2012R2\ManageEngine-Win2012R2.vmx`.
  OVA nằm trên Google Drive; script import và tài liệu nằm trong `windows/`
  (xem README Windows).
- Lab chỉ dùng trong mạng local/isolated. Không expose RDP/WinRM/ManageEngine
  ra Internet.
