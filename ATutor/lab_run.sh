#!/usr/bin/env bash
# Cross-platform launcher for the ATutor 2.2.1 OSWE lab (Linux/Kali/macOS bash).
# Windows PowerShell users: run .\lab_run.ps1 with the same actions.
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
  echo "[-] Docker Compose was not found. Install the docker compose plugin." >&2
  exit 1
fi

WEB_PORT="${ATUTOR_WEB_PORT:-8009}"
PMA_PORT="${ATUTOR_PMA_PORT:-8010}"
MAIL_UI_PORT="${ATUTOR_MAIL_UI_PORT:-8025}"
MAIL_SMTP_PORT="${ATUTOR_MAIL_SMTP_PORT:-1025}"
WEB_URL="http://127.0.0.1:${WEB_PORT}/"
PMA_URL="http://127.0.0.1:${PMA_PORT}/"
MAIL_URL="http://127.0.0.1:${MAIL_UI_PORT}/"

usage() {
  cat <<'EOF'
Usage: ./lab_run.sh [action]

  run      Build (if needed), start the lab, wait until it is ready
  stop     Stop and remove this lab's containers (DB/content volumes are kept)
  clean    Stop and delete this lab's DB/content volumes; next run reseeds ATutor
  status   Show this lab's container status
  logs     Follow the MySQL general query log inside the mysql container
  ports    Check whether local web/phpMyAdmin/Mailpit ports are in use

Optional environment variables:
  ATUTOR_WEB_PORT=8009      Host port for ATutor (set 80 if it is free)
  ATUTOR_PMA_PORT=8010      Host port for phpMyAdmin
  ATUTOR_MAIL_UI_PORT=8025  Host port for Mailpit web UI
  ATUTOR_MAIL_SMTP_PORT=1025 Host port for Mailpit SMTP
  ATUTOR_BIND=127.0.0.1     Use 0.0.0.0 to reach the lab from another VM/host
EOF
}

open_port() {
  local port="$1"
  (timeout 1 bash -c "</dev/tcp/127.0.0.1/${port}" 2>/dev/null) >/dev/null 2>&1
}

wait_for_atutor() {
  for _ in $(seq 1 60); do
    if curl -fsS --max-time 3 "${WEB_URL}login.php" >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  return 1
}

print_ready() {
  cat <<EOF
[+] ATutor is running.
    Web:        ${WEB_URL}
    phpMyAdmin: ${PMA_URL}   (root / password)
    Mailpit:    ${MAIL_URL}   (read Forgot Password / reset mail)
    SMTP sink:  mailpit:1025 inside Compose; 127.0.0.1:${MAIL_SMTP_PORT} on the host
    Accounts:   teacher / teacher123   (instructor, matches the WEB-300 book)
                admin / admin123       (ATutor super administrator)
    General query log: ./lab_run.sh logs
    Source in container: /var/www/html/ATutor
EOF
}

case "${1:-run}" in
  run)
    "${COMPOSE[@]}" up -d --build
    echo "[*] Waiting for ATutor..."
    if wait_for_atutor; then
      print_ready
    else
      echo "[!] ATutor did not answer yet. Check container status." >&2
      "${COMPOSE[@]}" ps
      exit 1
    fi
    ;;
  stop)
    "${COMPOSE[@]}" down
    ;;
  clean|reset)
    "${COMPOSE[@]}" down -v --remove-orphans
    echo "[+] Lab containers and volumes removed. The next 'run' imports the seeded ATutor DB."
    ;;
  status)
    "${COMPOSE[@]}" ps
    ;;
  logs)
    "${COMPOSE[@]}" exec -T mysql tail -n 50 -f /var/lib/mysql/general.log
    ;;
  ports)
    for port in "${WEB_PORT}" "${PMA_PORT}" "${MAIL_UI_PORT}" "${MAIL_SMTP_PORT}"; do
      if open_port "${port}"; then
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
