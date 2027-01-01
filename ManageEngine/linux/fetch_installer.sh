#!/usr/bin/env bash
# Fetch and verify the original ManageEngine Applications Manager 12.9 Linux
# installer. Set PROXY for a per-request proxy, for example:
#   PROXY=socks5h://127.0.0.1:40000 bash ManageEngine/linux/fetch_installer.sh
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUT="${ROOT}/vendor/ManageEngine_ApplicationsManager_64bit.bin"
URL="${URL:-https://web.archive.org/web/20231108134739id_/https://archives.manageengine.com/applications_manager/12900/ManageEngine_ApplicationsManager_64bit.bin}"
SIZE=102640606
SHA256="FA6069CAF8856EF187816791C99FBE4CA2ED60B761BE3D1BD2B5A90E77535086"

if [ -f "${OUT}" ] && [ "$(wc -c < "${OUT}" | tr -d ' ')" = "${SIZE}" ] \
   && [ "$(sha256sum "${OUT}" | awk '{print toupper($1)}')" = "${SHA256}" ]; then
  echo "[+] Installer already present and verified: ${OUT}"
  exit 0
fi

mkdir -p "$(dirname "${OUT}")"
PART="${OUT}.part"
if [ -f "${PART}" ] && [ "$(wc -c < "${PART}" | tr -d ' ')" -ge "${SIZE}" ]; then
  rm -f "${PART}"
fi
ARGS=(--fail --location --retry 20 --retry-all-errors --retry-delay 5 \
      --speed-time 90 --speed-limit 1000 --continue-at - --output "${PART}" "${URL}")
if [ -n "${PROXY:-}" ]; then
  ARGS=(--proxy "${PROXY}" "${ARGS[@]}")
fi

echo "[*] Downloading ManageEngine Applications Manager 12.9 build 12900..."
echo "[*] Source: ${URL}"
curl "${ARGS[@]}"

if [ "$(wc -c < "${PART}" | tr -d ' ')" != "${SIZE}" ] \
   || [ "$(sha256sum "${PART}" | awk '{print toupper($1)}')" != "${SHA256}" ]; then
  echo "[-] Verification failed." >&2
  exit 1
fi
mv -f "${PART}" "${OUT}"
echo "[+] Installer verified: ${OUT}"
