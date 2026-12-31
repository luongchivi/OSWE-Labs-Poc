# DotNetNuke (DNN) lab: trạng thái và giới hạn

Module 06 (DotNetNuke Cookie Deserialization RCE, CVE-2017-9822) yêu cầu DNN 9.1.0 chạy trên ASP.NET Web Forms, .NET Framework, IIS và SQL Server. DNN không có bản Linux.

## Vì sao cấu hình Docker gốc không chạy được

1. Dockerfile gốc dùng image `microsoft/dotnet-framework:4.7.1-windowsservercore-1709`. Image nền Windows Server 2016/1709 đã ngừng phát hành và không còn pull được; Docker Desktop hiện tại cần image nền mới hơn, ví dụ `ltsc2022`.
2. Dockerfile gốc chỉ build web IIS, không có SQL Server. DNN cần SQL Server để cài đặt, trong khi `docker-compose.yml` gốc chỉ có một service `web-dnn`.
3. Các service SQL Server đi kèm dùng image Windows hoặc Linux cũ. Khi Docker Desktop ở chế độ Windows containers, không thể chạy đồng thời các image SQL Server Linux.
4. Kali Linux và Docker Linux không thể chạy DNN native. Đây là giới hạn nền tảng của .NET Framework và IIS, không phải lỗi cấu hình có thể sửa bằng compose.

## Cách học module 06

- Trên Windows 11, Windows containers có thể chạy image `nanoserver:ltsc2022`. Tuy nhiên, repo chưa có cấu hình DNN và SQL Server tự động hoàn chỉnh; các Dockerfile gốc không đủ để có website chỉ với một lệnh `docker compose up`.
- Phương án theo bài: dùng Windows VM hoặc Windows Server VM (VMware, VirtualBox hoặc Hyper-V), cài IIS, .NET Framework và SQL Server như sách, hoặc dùng VM DNN có sẵn trong khóa WEB-300. Từ Kali, truy cập `http://<IP-Windows-VM>/dotnetnuke`; Kali chỉ là máy tấn công.
- Nếu chỉ cần luyện phân tích payload `DNNPersonalization`, dùng lab hoặc source DNN có sẵn trong khóa; không cần cài DNN trên Kali.

Đổi Docker Desktop sang chế độ Windows containers sẽ dừng các container Linux như ATutor. Sau khi học xong DNN, chạy `docker desktop engine use linux` để quay lại.
