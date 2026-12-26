# DotNetNuke (DNN) lab — trạng thái và giới hạn

Module 06 (DotNetNuke Cookie Deserialization RCE, CVE-2017-9822) cần DNN 9.1.0 chạy trên **ASP.NET Web Forms / .NET Framework, IIS và SQL Server**. DNN không có bản Linux.

## Vì sao bản Docker gốc không chạy ngay được

1. Dockerfile gốc dùng `microsoft/dotnet-framework:4.7.1-windowsservercore-1709` — image nền Windows Server 2016/1709 đã ngừng phát hành, không còn pull được. Docker Desktop trên Windows 11 hiện tại chỉ chạy được Windows container với image nền mới (ví dụ `ltsc2022`).
2. Dockerfile chỉ build web IIS, không có SQL Server. DNN cần SQL Server để cài đặt; `docker-compose.yml` gốc chỉ có một service `web-dnn`.
3. Các service SQL Server đi kèm dùng image Windows/Linux cũ; khi Docker Desktop đang ở Windows containers mode thì không thể chạy đồng thời image SQL Server Linux.
4. **Kali Linux / Docker Linux không thể chạy DNN native.** Đây là giới hạn của nền tảng .NET Framework/IIS, không phải lỗi cấu hình có thể vá bằng compose.

## Cách học module 06 trên máy hiện tại

- Trên Windows 11 có thể chạy Windows containers (`docker desktop engine use windows`); mình đã xác nhận engine Windows hoạt động với `nanoserver:ltsc2022`. Tuy nhiên repo này chưa có bản DNN + SQL Server tự động hoàn chỉnh, nên không nên dùng các file Dockerfile gốc để trông chờ một lệnh `docker compose up` là có website.
- Phương án chắc chắn nhất theo bài: dùng **Windows VM / Windows Server VM** (VMware/VirtualBox/Hyper-V) cài IIS + .NET Framework + SQL Server như sách, hoặc dùng chính VM DNN trong khóa WEB-300. Từ Kali, mở `http://<IP-Windows-VM>/dotnetnuke`; khi đó Kali chỉ là máy tấn công, DNN vẫn chạy trên Windows.
- Nếu chỉ cần luyện phân tích payload `DNNPersonalization`, có thể dùng bài lab/source DNN có sẵn trong khóa; không cần cài DNN trên Kali.

Lưu ý: đổi Docker Desktop sang Windows containers sẽ dừng các container Linux (ATutor, web course). Sau khi học xong DNN, chạy `docker desktop engine use linux` để quay lại.
