@echo off
setlocal EnableExtensions
set "LOG=C:\oswe-firstlogon.log"
echo [%DATE% %TIME%] first logon started> "%LOG%"

rem Isolated NAT lab: open the management ports.
netsh advfirewall set allprofiles state off >> "%LOG%" 2>&1

reg add "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server" /v fDenyTSConnections /t REG_DWORD /d 0 /f >> "%LOG%" 2>&1
sc config TermService start= auto >> "%LOG%" 2>&1
net start TermService >> "%LOG%" 2>&1

sc config WinRM start= auto >> "%LOG%" 2>&1
net start WinRM >> "%LOG%" 2>&1
winrm quickconfig -q >> "%LOG%" 2>&1
winrm set winrm/config/service/auth @{Basic="true"} >> "%LOG%" 2>&1
winrm set winrm/config/service @{AllowUnencrypted="true"} >> "%LOG%" 2>&1

netsh advfirewall firewall add rule name="OSWE WinRM 5985" dir=in action=allow protocol=TCP localport=5985 >> "%LOG%" 2>&1
netsh advfirewall firewall add rule name="OSWE RDP 3389" dir=in action=allow protocol=TCP localport=3389 >> "%LOG%" 2>&1

ipconfig > "C:\oswe-firstlogon-ip.txt"
echo [%DATE% %TIME%] first logon finished>> "%LOG%"
exit /b 0
