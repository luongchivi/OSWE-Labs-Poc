#!/usr/bin/env bash
# Launcher for the genuine ManageEngine Applications Manager 12.9 (build
# 12900) OSWE lab. Linux/Kali/macOS version.
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

if ! command -v docker >/dev/null 2>&1; then
  echo "[-] docker was not found in PATH. Install Docker Engine / Docker Desktop first." >&2
  exit 1
fi

if docker compose version >/dev/null 2>&1; then
  COMPOSE=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
  COMPOSE=(docker-compose)
else
  echo "[-] Docker Compose was not found." >&2
  exit 1
fi

usage() {
  cat <<'EOF'
Usage: bash ManageEngine/linux/lab_run.sh [action]

  run      Build the image, install/start the genuine product (first run only)
           and wait for HTTPS 8443 (first install can take several minutes)
  stop     Stop and remove the container; /opt/ME volume is kept
  clean    Stop and delete the /opt/ME volume; next run reinstalls 12.9
  status   Show container status and health
  logs     Follow the container console (installer, license, server output)
  psql     Open the bundled PostgreSQL 9.2.4 client inside the container
  ports    Check whether 8443/9090 are in use

Access after startup:
  https://127.0.0.1:8443/        admin / admin
  http://127.0.0.1:9090/
  PostgreSQL inside container:   127.0.0.1:15432, postgres / appmanager, db amdb

The original ManageEngine installer is proprietary and is not stored in Git.
If vendor/ManageEngine_ApplicationsManager_64bit.bin is missing, run:
  bash ManageEngine/linux/fetch_installer.sh
EOF
}

installer="vendor/ManageEngine_ApplicationsManager_64bit.bin"

case "${1:-run}" in
  run)
    if [ ! -f "${installer}" ]; then
      echo "[-] Original ManageEngine 12.9 installer is missing." >&2
      echo "    Run: bash ManageEngine/linux/fetch_installer.sh" >&2
      exit 1
    fi
    "${COMPOSE[@]}" up -d --build --remove-orphans
    echo "[*] Waiting for ManageEngine..."
    echo "    First start installs the genuine 12.9 build 12900 and may take several minutes."
    ready=0
    for i in $(seq 1 300); do
      if curl -k -fsS --max-time 4 https://127.0.0.1:8443/index.do >/dev/null 2>&1; then
        ready=1
        break
      fi
      state="$(docker inspect -f '{{.State.Status}}' oswe-manageengine 2>/dev/null || true)"
      if [ "${state}" = "exited" ] || [ "${state}" = "dead" ]; then
        echo "[!] Container stopped before the web UI became ready (${state})." >&2
        break
      fi
      if [ $((i % 15)) -eq 0 ]; then
        echo "[*] still waiting..."
      fi
      sleep 2
    done
    if [ "${ready}" = "1" ]; then
      cat <<'EOF'
[+] Genuine ManageEngine Applications Manager 12.9 is running.
    Web:        https://127.0.0.1:8443/       admin / admin
    HTTP:       http://127.0.0.1:9090/
    Build:      12900 (genuine installer)
    JAR:        /opt/ME/AppManager12/working/WEB-INF/lib/AdventNetAppManagerWebClient.jar
    DB access:  bash ManageEngine/linux/lab_run.sh psql
    Server log: bash ManageEngine/linux/lab_run.sh logs
EOF
    else
      echo "[!] The web UI did not answer. Check container status and logs." >&2
      "${COMPOSE[@]}" ps
      echo "    bash ManageEngine/linux/lab_run.sh logs" >&2
      exit 1
    fi
    ;;
  stop)
    "${COMPOSE[@]}" down
    ;;
  clean|reset)
    "${COMPOSE[@]}" down -v --remove-orphans
    echo "[+] Installer volume removed. The next run reinstalls the genuine 12.9 product."
    ;;
  status)
    "${COMPOSE[@]}" ps
    ;;
  logs)
    "${COMPOSE[@]}" logs -f manageengine
    ;;
  psql)
    "${COMPOSE[@]}" exec -e PGPASSWORD=appmanager manageengine \
      /opt/ME/AppManager12/working/pgsql/bin/psql \
      -h 127.0.0.1 -p 15432 -U postgres -d amdb
    ;;
  ports)
    for port in 8443 9090; do
      if (timeout 1 bash -c "</dev/tcp/127.0.0.1/${port}" 2>/dev/null) >/dev/null 2>&1; then
        echo "[!] 127.0.0.1:${port} is already in use."
      else
        echo "[+] 127.0.0.1:${port} looks free."
      fi
    done
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    usage >&2
    exit 1
    ;;
esac
