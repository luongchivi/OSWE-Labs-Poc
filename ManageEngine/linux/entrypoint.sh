#!/bin/bash
# First-start bootstrap for the genuine ManageEngine Applications Manager
# 12.9 (build 12900) Linux installer. The installation lives in /opt/ME so it
# survives container restarts and is removed by "docker compose down -v".
set -u

APP_HOME=/opt/ME/AppManager12
INSTALLER=/opt/installer/ManageEngine_ApplicationsManager_64bit.bin
ANSWERS=/opt/installer/installer-answers.txt
PTY_DRIVER=/usr/local/bin/pty_driver.py

log() {
    echo "[manageengine] $*"
}

if [ ! -x "$APP_HOME/startApplicationsManager.sh" ]; then
    log "First start: installing the genuine 12.9 build 12900 installer (this takes a few minutes)..."
    if [ -d "$APP_HOME" ]; then
        rm -rf "$APP_HOME"
    fi
    mkdir -p /opt/ME
    cd /tmp || exit 1
    chmod +x "$INSTALLER"

    "$INSTALLER" -console < "$ANSWERS"
    rc=$?
    if [ "$rc" -ne 0 ] || [ ! -x "$APP_HOME/startApplicationsManager.sh" ]; then
        log "Installation failed (rc=$rc). Remove the volume with 'docker compose down -v' and retry."
        exit 1
    fi
    log "Installation finished."
fi

# The 2016 trial activation is no longer usable in the current year. The
# installer bundles FreeLicense.xml, which is the legitimate Free/OEM mode for
# this product. The CLI expects that file under the name Free.xml before it
# offers the "f" option; copy it untouched only for the initial bootstrap.
if [ ! -f "$APP_HOME/working/classes/AdventNetLicense.xml" ] \
   && [ ! -f "$APP_HOME/working/classes/Free.xml" ]; then
    cp "$APP_HOME/working/classes/FreeLicense.xml" \
       "$APP_HOME/working/classes/Free.xml"
    log "Prepared bundled Free Edition license for first startup."
fi

# The 2007 certificate shipped by this build is RSA-1024/MD5withRSA, which
# modern browsers and Windows Schannel reject. Replace it with a self-signed
# RSA-2048/SHA-256 certificate for lab access, keeping the original as a backup.
# Set ME_KEEP_ORIGINAL_TLS=1 to retain the byte-for-byte original TLS setup.
ensure_modern_certificate() {
    keystore="$APP_HOME/working/apache/tomcat/appmanager.keystore"
    keytool="$APP_HOME/working/jre/bin/keytool"
    if [ "${ME_KEEP_ORIGINAL_TLS:-0}" = "1" ]; then
        if [ -f "${keystore}.original" ]; then
            cp -p "${keystore}.original" "$keystore"
            log "Restored original ManageEngine TLS certificate (ME_KEEP_ORIGINAL_TLS=1)."
        else
            log "Keeping original ManageEngine TLS certificate (ME_KEEP_ORIGINAL_TLS=1)."
        fi
        return
    fi
    if [ ! -f "$keystore" ]; then
        return
    fi
    if "$keytool" -list -v -keystore "$keystore" -storepass appmanager 2>/dev/null \
       | grep -q "MD5withRSA"; then
        tmp_keystore="${keystore}.oswe-modern"
        cp -p "$keystore" "${keystore}.original"
        rm -f "$tmp_keystore"
        "$keytool" -genkeypair -alias bessl -keyalg RSA -keysize 2048 \
            -sigalg SHA256withRSA -validity 3650 \
            -dname "CN=manageengine, OU=OSWE Lab, O=OSWE Lab, L=Lab, ST=Lab, C=VN" \
            -ext "SAN=dns:manageengine,dns:localhost,ip:127.0.0.1" \
            -keystore "$tmp_keystore" -storetype JKS \
            -storepass appmanager -keypass appmanager >/dev/null 2>&1
        if [ "$?" -eq 0 ]; then
            mv "$tmp_keystore" "$keystore"
            log "Replaced original 1024-bit MD5 certificate with a modern lab certificate."
        else
            rm -f "$tmp_keystore"
            log "Could not replace the legacy certificate; keeping the original one."
        fi
    fi
}

ensure_modern_certificate

# The installer creates the OS user "postgres" inside the container, but that
# user is not stored in the /opt/ME volume. A recreated container therefore
# loses it while the database files remain owned by UID 1000. Recreate the
# account with the ownership from the volume before running startPGSQL.sh.
if [ -d "$APP_HOME/working/pgsql/data/amdb" ] && ! id postgres >/dev/null 2>&1; then
    db_uid=$(stat -c '%u' "$APP_HOME/working/pgsql/data/amdb")
    db_gid=$(stat -c '%g' "$APP_HOME/working/pgsql/data/amdb")
    getent group "$db_gid" >/dev/null 2>&1 || groupadd -g "$db_gid" postgres
    useradd -u "$db_uid" -g "$db_gid" -m -d /home/postgres -s /bin/bash postgres
    log "Recreated OS user postgres with UID ${db_uid}, GID ${db_gid} to match the database volume."
fi

# The 12.9 server expects to start its bundled PostgreSQL itself when port
# 15432 is free. After a container restart the process is gone but the data
# directory still contains postmaster.pid; remove it if nothing is listening.
# Do NOT start PostgreSQL here: when the port is already occupied, the product
# treats it as a foreign DB and moves its configured port to 15433.
PSQL_BIN="$APP_HOME/working/pgsql/bin/psql"

wait_for_database() {
    attempts="$1"
    n=0
    while [ "$n" -lt "$attempts" ]; do
        if PGPASSWORD=appmanager "$PSQL_BIN" \
              -h 127.0.0.1 -p 15432 -U postgres -d amdb -tAc 'SELECT 1;' \
              >/dev/null 2>&1; then
            return 0
        fi
        n=$((n + 1))
        sleep 1
    done
    return 1
}

if wait_for_database 2; then
    log "Bundled PostgreSQL is already running."
elif [ -f "$APP_HOME/working/pgsql/data/amdb/postmaster.pid" ]; then
    log "Removing stale PostgreSQL postmaster.pid from a previous container run."
    rm -f "$APP_HOME/working/pgsql/data/amdb/postmaster.pid"
fi

# The real product creates the schema when it starts. Insert a small set of
# training rows so the lab endpoint has the same observable normal response
# pattern as the course target. This is test data, not replacement code.
seed_database() {
    psql="$APP_HOME/working/pgsql/bin/psql"
    i=0
    while [ "$i" -lt 300 ]; do
        if PGPASSWORD=appmanager "$psql" \
              -h 127.0.0.1 -p 15432 -U postgres -d amdb -tAc \
              "SELECT 1 FROM pg_tables WHERE schemaname='public' AND tablename='am_userresourcestable';" \
              2>/dev/null | grep -q 1; then
            if PGPASSWORD=appmanager "$psql" \
                  -h 127.0.0.1 -p 15432 -U postgres -d amdb \
                  -v ON_ERROR_STOP=1 -f /opt/lab/seed.sql >/tmp/me-seed.log 2>&1; then
                log "Training rows for AM_USERRESOURCESTABLE are ready."
            else
                log "Seed SQL failed; see /tmp/me-seed.log."
            fi
            return
        fi
        i=$((i + 1))
        sleep 2
    done
    log "PostgreSQL did not become ready for seeding."
}

cd "$APP_HOME" || exit 1
log "Starting genuine ManageEngine Applications Manager..."
python "$PTY_DRIVER" &
DRIVER_PID=$!
seed_database &

STOPPING=0
shutdown() {
    if [ "$STOPPING" = "1" ]; then
        return
    fi
    STOPPING=1
    log "Stopping Applications Manager..."
    if [ -x "$APP_HOME/shutdownApplicationsManager.sh" ]; then
        cd "$APP_HOME" || true
        timeout 40 ./shutdownApplicationsManager.sh >/tmp/me-shutdown.log 2>&1 || true
    fi
    # Give the Java server time to stop PostgreSQL and remove its files.
    waited=0
    while kill -0 "$DRIVER_PID" 2>/dev/null && [ "$waited" -lt 20 ]; do
        sleep 1
        waited=$((waited + 1))
    done
    if kill -0 "$DRIVER_PID" 2>/dev/null; then
        kill -TERM "$DRIVER_PID" 2>/dev/null || true
    fi
    wait "$DRIVER_PID" 2>/dev/null || true
    log "Stopped."
    exit 0
}
trap shutdown TERM INT

wait "$DRIVER_PID"
