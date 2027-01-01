#!/usr/bin/env python3
"""Small controller for the VMware-based ManageEngine 12.9 Windows lab.

The VM is intentionally kept outside this repository (D:\\VMs). This script
uses VMware's bundled vmrun.exe and Python WinRM/NTLM, so it works without a
host administrator account.
"""

import argparse
import os
import re
import socket
import subprocess
import sys
import time
from pathlib import Path

import requests
import urllib3
import winrm


urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_VMX = (
    REPO_ROOT
    / "_lab-assets"
    / "ManageEngine"
    / "windows"
    / "vm"
    / "ManageEngine-Win2012R2"
    / "ManageEngine-Win2012R2.vmx"
)
DEFAULT_VMRUN = Path(
    r"C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe"
)
DEFAULT_LEASES = Path(r"C:\ProgramData\VMware\vmnetdhcp.leases")
FALLBACK_IP = "192.168.217.133"
LAB_MAC = "00:50:56:2A:00:12"

WINRM_PORT = 5985
WINRM_USER = "Administrator"
WINRM_PASSWORD = "LabPass123!"
SERVICE_NAME = "Applications Manager"
HTTP_PORT = 9090
HTTPS_PORT = 8443
DB_PORT = 15432
MANAGEENGINE_ROOT = r"C:\Program Files (x86)\ManageEngine\AppManager12"


def tcp_open(host, port, timeout=1.0):
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except OSError:
        return False


def vmrun(vmrun_path, *arguments, timeout=120):
    return subprocess.run(
        [str(vmrun_path), "-T", "ws", *arguments],
        capture_output=True,
        text=True,
        timeout=timeout,
    )


def vm_is_running(vmrun_path, vmx_path):
    try:
        result = vmrun(vmrun_path, "list", timeout=30)
    except OSError:
        return False
    if result.returncode != 0:
        return False
    wanted = os.path.normcase(os.path.abspath(str(vmx_path)))
    for line in result.stdout.splitlines():
        line = line.strip()
        if line.lower().endswith(".vmx"):
            if os.path.normcase(os.path.abspath(line)) == wanted:
                return True
    return False


def lease_ips(leases_path):
    try:
        text = Path(leases_path).read_text(encoding="utf-8", errors="replace")
    except OSError:
        return []
    ips = []
    for block in re.findall(r"lease\s+([0-9.]+)\s*\{(.*?)\}", text, re.S):
        ip, body = block
        if LAB_MAC.lower() in body.lower():
            ips.append(ip)
    return ips


def find_lab_ip(leases_path, timeout=0.0):
    """Return the address whose WinRM port answers, or a leased/fallback IP."""
    deadline = time.monotonic() + timeout
    candidates = []
    while True:
        candidates = lease_ips(leases_path)
        if FALLBACK_IP not in candidates:
            candidates.append(FALLBACK_IP)
        for ip in candidates:
            if tcp_open(ip, WINRM_PORT):
                return ip
        if time.monotonic() >= deadline:
            break
        time.sleep(2)
    return candidates[0] if candidates else None


def winrm_session(ip):
    return winrm.Session(
        "http://%s:%d/wsman" % (ip, WINRM_PORT),
        auth=(WINRM_USER, WINRM_PASSWORD),
        transport="ntlm",
        read_timeout_sec=90,
        operation_timeout_sec=60,
    )


def run_ps(session, script):
    return session.run_ps(script)


def wait_for_winrm(ip, timeout=180):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if tcp_open(ip, WINRM_PORT):
            try:
                session = winrm_session(ip)
                result = session.run_cmd("cmd", ["/c", "echo oswe-winrm-ok"])
                if result.status_code == 0:
                    return True
            except Exception:
                pass
        time.sleep(2)
    return False


def get_service_state(ip):
    session = winrm_session(ip)
    result = run_ps(
        session,
        "$s = Get-Service -Name 'Applications Manager' -ErrorAction SilentlyContinue; "
        "if ($s) { $s.Status.ToString() } else { 'Missing' }",
    )
    if result.status_code != 0:
        return "Unknown"
    return result.std_out.decode("utf-8", errors="replace").strip().splitlines()[-1]


def start_guest_service(ip):
    session = winrm_session(ip)
    result = run_ps(
        session,
        "try { Start-Service -Name 'Applications Manager' -ErrorAction Stop; "
        "'service-start-issued' } catch { 'error: ' + $_.Exception.Message }",
    )
    output = result.std_out.decode("utf-8", errors="replace").strip()
    print("    " + output)
    return "service-start-issued" in output


def wait_for_ports(ip, timeout=240):
    deadline = time.monotonic() + timeout
    # PostgreSQL only listens on loopback inside the guest. HTTPS and HTTP are
    # the ports that must be reachable from the VMware host.
    required = [HTTPS_PORT, HTTP_PORT]
    while time.monotonic() < deadline:
        open_ports = [port for port in required if tcp_open(ip, port)]
        if len(open_ports) == len(required):
            return True
        time.sleep(3)
    return False


def guest_port_open(ip, port):
    session = winrm_session(ip)
    result = run_ps(
        session,
        "$c = New-Object System.Net.Sockets.TcpClient; $ok = $false; "
        "try { $ar = $c.BeginConnect('127.0.0.1', %d, $null, $null); "
        "if ($ar.AsyncWaitHandle.WaitOne(1500)) { $c.EndConnect($ar); $ok = $true } "
        "} catch {} finally { $c.Close() }; "
        "if ($ok) { 'open' } else { 'closed' }" % port,
    )
    lines = result.std_out.decode("utf-8", errors="replace").strip().splitlines()
    return bool(lines) and lines[-1] == "open"


def ensure_lab_ready(ip, timeout=300):
    state = get_service_state(ip)
    print("[*] ManageEngine service: %s" % state)
    if state == "Missing":
        raise RuntimeError(
            "the 'Applications Manager' service is not installed in the guest"
        )
    if state != "Running":
        if not start_guest_service(ip):
            raise RuntimeError("could not start the Applications Manager service")
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            state = get_service_state(ip)
            if state == "Running":
                break
            time.sleep(3)
        else:
            raise RuntimeError("service did not leave %s" % state)
        print("[*] ManageEngine service: Running")

    if not wait_for_ports(ip, timeout=timeout):
        raise RuntimeError("ManageEngine web/database ports did not open")
    if not guest_port_open(ip, DB_PORT):
        raise RuntimeError(
            "PostgreSQL is not listening on 127.0.0.1:%d inside the guest" % DB_PORT
        )


def ui_probe(ip):
    session = requests.Session()
    session.verify = False
    session.trust_env = False
    response = session.get("https://%s:%d/index.do" % (ip, HTTPS_PORT), timeout=20)
    print(
        "[*] UI: HTTP %s, Server=%s"
        % (response.status_code, response.headers.get("Server"))
    )


def access_summary(ip):
    print("    Guest IP:   %s" % ip)
    print("    Web UI:     https://%s:%d/ (admin / admin)" % (ip, HTTPS_PORT))
    print("    WinRM:      http://%s:%d/wsman (NTLM)" % (ip, WINRM_PORT))
    print("    RDP:        %s:%d (Administrator / %s)" % (ip, 3389, WINRM_PASSWORD))
    print("    PostgreSQL: 127.0.0.1:%d inside the guest (postgres / appmanager)" % DB_PORT)


def cmd_status(args):
    print("VMX: %s" % args.vmx)
    running = vm_is_running(args.vmrun, args.vmx)
    print("VM running: %s" % ("yes" if running else "no"))
    if not running:
        print("Start it with: lab_run.ps1 start")
        return 0

    ip = find_lab_ip(args.leases, timeout=3)
    if not ip:
        print("Guest IP: unknown (no WinRM answer yet)")
        return 0
    print("Guest IP: %s" % ip)
    print("WinRM reachable: %s" % ("yes" if tcp_open(ip, WINRM_PORT) else "no"))
    if not tcp_open(ip, WINRM_PORT):
        print("WinRM is not ready; the guest may still be booting.")
        return 0

    print("ManageEngine service: %s" % get_service_state(ip))
    print(
        "Ports: HTTPS %d %s, HTTP %d %s, PostgreSQL %d %s (guest-local)"
        % (
            HTTPS_PORT,
            "open" if tcp_open(ip, HTTPS_PORT) else "closed",
            HTTP_PORT,
            "open" if tcp_open(ip, HTTP_PORT) else "closed",
            DB_PORT,
            "open" if guest_port_open(ip, DB_PORT) else "closed",
        )
    )
    if tcp_open(ip, HTTPS_PORT):
        ui_probe(ip)
    access_summary(ip)
    return 0


def cmd_ip(args):
    if not vm_is_running(args.vmrun, args.vmx):
        print("VM is not running.", file=sys.stderr)
        return 1
    ip = find_lab_ip(args.leases, timeout=60)
    if not ip:
        print("No guest IP found.", file=sys.stderr)
        return 1
    print(ip)
    return 0


def cmd_start(args):
    if not args.vmx.is_file():
        print(
            "VMX not found: %s\nRun ManageEngine\\windows\\import-ova.ps1 first."
            % args.vmx,
            file=sys.stderr,
        )
        return 1
    if not args.vmrun.is_file():
        print("vmrun.exe not found: %s" % args.vmrun, file=sys.stderr)
        return 1

    if not vm_is_running(args.vmrun, args.vmx):
        print("[*] Starting VMware VM...")
        result = vmrun(args.vmrun, "start", str(args.vmx), "nogui", timeout=120)
        if result.returncode != 0:
            print(result.stdout, result.stderr, file=sys.stderr)
            return 1
    else:
        print("[*] VM is already running.")

    ip = find_lab_ip(args.leases, timeout=180)
    if not ip:
        print("No guest IP / WinRM endpoint found.", file=sys.stderr)
        return 1
    print("[*] Guest IP: %s" % ip)
    if not wait_for_winrm(ip, timeout=180):
        print("WinRM did not become ready.", file=sys.stderr)
        return 1
    print("[*] WinRM ready (NTLM).")
    try:
        ensure_lab_ready(ip)
    except RuntimeError as exc:
        print("[-] %s" % exc, file=sys.stderr)
        return 1
    if tcp_open(ip, HTTPS_PORT):
        ui_probe(ip)
    access_summary(ip)
    return 0


def guest_graceful_shutdown(ip):
    """Ask ManageEngine to stop, then shut the Windows guest down."""
    try:
        session = winrm_session(ip)
        run_ps(
            session,
            "$root = 'C:\\Program Files (x86)\\ManageEngine\\AppManager12'; "
            "if (Get-Service -Name 'Applications Manager' -ErrorAction SilentlyContinue) { "
            "  Push-Location $root; try { & cmd.exe /c shutdownApplicationsManager.bat "
            "    >$null 2>&1 } finally { Pop-Location } "
            "  Start-Sleep -Seconds 10 "
            "}",
        )
        # shutdown.exe is intentionally sent after the graceful product stop.
        run_ps(session, "shutdown.exe /s /t 0 /f")
    except Exception as exc:
        print("[!] Guest shutdown request failed: %s" % exc)
        return False
    return True


def cmd_stop(args):
    if not vm_is_running(args.vmrun, args.vmx):
        print("VM is already stopped.")
        return 0
    ip = find_lab_ip(args.leases, timeout=10)
    print("[*] Asking guest at %s to shut down..." % (ip or "unknown IP"))
    if ip:
        guest_graceful_shutdown(ip)
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        if not vm_is_running(args.vmrun, args.vmx):
            print("[+] VM stopped.")
            return 0
        time.sleep(2)
    if args.force:
        print("[!] Graceful stop timed out; forcing power off.")
        result = vmrun(args.vmrun, "stop", str(args.vmx), "hard", timeout=60)
        if result.returncode == 0:
            print("[+] VM stopped (hard).")
            return 0
        print(result.stdout, result.stderr, file=sys.stderr)
    else:
        print("Guest did not shut down within 120 seconds. Try: lab_run.ps1 stop --force")
    return 1


def cmd_restart(args):
    stop_args = argparse.Namespace(
        vmx=args.vmx, vmrun=args.vmrun, leases=args.leases, force=args.force
    )
    rc = cmd_stop(stop_args)
    if rc != 0:
        return rc
    return cmd_start(args)


def cmd_rdp(args):
    if not vm_is_running(args.vmrun, args.vmx):
        print("VM is not running.", file=sys.stderr)
        return 1
    ip = find_lab_ip(args.leases, timeout=30)
    if not ip:
        print("No guest IP found.", file=sys.stderr)
        return 1
    print("RDP: %s  user=Administrator  password=%s" % (ip, WINRM_PASSWORD))
    subprocess.Popen(["mstsc.exe", "/v:%s" % ip])
    return 0


def cmd_logs(args):
    if not vm_is_running(args.vmrun, args.vmx):
        print("VM is not running.", file=sys.stderr)
        return 1
    ip = find_lab_ip(args.leases, timeout=30)
    if not ip:
        print("No guest IP found.", file=sys.stderr)
        return 1
    session = winrm_session(ip)
    result = run_ps(
        session,
        "Get-Content -LiteralPath "
        "'C:\\Program Files (x86)\\ManageEngine\\AppManager12\\logs\\wrapper.log' "
        "-Tail %d" % args.lines,
    )
    print(result.std_out.decode("utf-8", errors="replace").rstrip())
    return result.status_code


def cmd_poc(args):
    if not vm_is_running(args.vmrun, args.vmx):
        print("VM is not running.", file=sys.stderr)
        return 1
    ip = find_lab_ip(args.leases, timeout=30)
    if not ip:
        print("No guest IP found.", file=sys.stderr)
        return 1
    poc = Path(__file__).resolve().parent / "poc" / "me_windows_rev_shell.py"
    command = [
        sys.executable,
        "-u",
        str(poc),
        "--target",
        "https://%s:%d" % (ip, HTTPS_PORT),
    ] + list(args.poc_args)
    return subprocess.run(command).returncode


def build_parser():
    parser = argparse.ArgumentParser(
        description="ManageEngine Windows Server 2012 R2 lab controller"
    )
    parser.add_argument("--vmx", type=Path, default=DEFAULT_VMX)
    parser.add_argument("--vmrun", type=Path, default=DEFAULT_VMRUN)
    parser.add_argument("--leases", type=Path, default=DEFAULT_LEASES)
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("status", help="show VM, service, ports and UI state")
    sub.add_parser("ip", help="print the guest IP")
    sub.add_parser("start", help="power on the VM and wait for ManageEngine")
    stop = sub.add_parser("stop", help="gracefully shut the VM down")
    stop.add_argument("--force", action="store_true", help="hard power off on timeout")
    restart = sub.add_parser("restart", help="stop then start the VM")
    restart.add_argument("--force", action="store_true")
    sub.add_parser("rdp", help="open mstsc to the guest")
    logs = sub.add_parser("logs", help="show the guest ManageEngine wrapper log")
    logs.add_argument("--lines", type=int, default=40)
    poc = sub.add_parser("poc", help="run the Windows SQLi -> SYSTEM shell PoC")
    poc.add_argument("poc_args", nargs=argparse.REMAINDER)
    return parser


def main():
    args = build_parser().parse_args()
    handlers = {
        "status": cmd_status,
        "ip": cmd_ip,
        "start": cmd_start,
        "stop": cmd_stop,
        "restart": cmd_restart,
        "rdp": cmd_rdp,
        "logs": cmd_logs,
        "poc": cmd_poc,
    }
    return handlers[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
