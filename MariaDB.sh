
cat > /root/mariadb-install.sh <<'INSTALLER'
#!/bin/bash
set -Eeuo pipefail

WORK="/root/mariadb-fix"
DATADIR="/var/lib/mariadb"
SOCKET="/run/mysqld/mysqld.sock"

echo "========================================"
echo " JHOELSOFT - MARIADB FRESH INSTALLER"
echo " Ubuntu Proot / ARM64"
echo "========================================"

if [ "$(id -u)" != "0" ]; then
    echo "ERROR: Run this installer as root."
    exit 1
fi

if [ "$(dpkg --print-architecture)" != "arm64" ]; then
    echo "ERROR: This installer is prepared for ARM64."
    exit 1
fi

echo
echo "[1/9] Stopping existing MariaDB..."
mariadb-admin --socket="$SOCKET" shutdown 2>/dev/null || true
pkill -x mariadbd 2>/dev/null || true
sleep 2

echo
echo "[2/9] Removing old MariaDB packages..."
apt-get purge -y mariadb-server mariadb-server-core \
    mariadb-client mariadb-client-core mariadb-common galera-4 || true
apt-get autoremove -y

echo
echo "[3/9] Removing old database and configuration..."
rm -rf "$DATADIR" /etc/mysql /run/mysqld
rm -rf /var/log/mysql /var/log/mariadb

echo
echo "[4/9] Updating package lists..."
apt-get update

echo
echo "[5/9] Downloading MariaDB package..."
mkdir -p "$WORK"
cd "$WORK"
rm -rf package-root mariadb-server-patched.deb
rm -f mariadb-server_*.deb

apt-get download mariadb-server

DEB="$(find "$WORK" -maxdepth 1 -type f \
    -name 'mariadb-server_*.deb' -print -quit)"

if [ -z "$DEB" ]; then
    echo "ERROR: MariaDB package download failed."
    exit 1
fi

echo "Downloaded: $DEB"

echo
echo "[6/9] Patching Proot compatibility issue..."
dpkg-deb -R "$DEB" "$WORK/package-root"

python3 - "$WORK/package-root/DEBIAN/preinst" <<'PY'
import sys

path = sys.argv[1]

with open(path, "r") as f:
    content = f.read()

old = '''df_available_blocks="$(LC_ALL=C BLOCKSIZE='' df --output=avail "$mariadb_datadir" | tail -n 1)"'''
new = '''df_available_blocks="$(LC_ALL=C BLOCKSIZE='' df --output=avail "$mariadb_datadir" | awk 'NR==2 {print $1}')"'''

if new in content:
    print("Patch already applied.")
elif old in content:
    content = content.replace(old, new, 1)
    with open(path, "w") as f:
        f.write(content)
    print("SUCCESS: Replaced problematic tail pipeline with awk.")
else:
    print("ERROR: Expected preinst command was not found.")
    sys.exit(1)
PY

echo
echo "[7/9] Building patched MariaDB package..."
dpkg-deb -b "$WORK/package-root" "$WORK/mariadb-server-patched.deb"

echo
echo "[8/9] Installing MariaDB..."
apt-get install -y "$WORK/mariadb-server-patched.deb" mariadb-client

echo
echo "Preparing database directory..."
mkdir -p "$DATADIR" /run/mysqld
chown -R mysql:mysql "$DATADIR"
chown mysql:mysql /run/mysqld

if [ ! -d "$DATADIR/mysql" ]; then
    echo "Initializing MariaDB system database..."
    mariadb-install-db --user=mysql --datadir="$DATADIR"
else
    echo "Existing initialized system database detected."
fi

echo
echo "Starting MariaDB manually..."
mariadbd-safe --user=mysql \
    --datadir="$DATADIR" \
    --socket="$SOCKET" \
    --pid-file=/run/mysqld/mysqld.pid &

echo
echo "Waiting for MariaDB startup..."
READY=0

for i in $(seq 1 30); do
    if mariadb-admin --socket="$SOCKET" ping >/dev/null 2>&1; then
        READY=1
        break
    fi
    sleep 1
    echo "Waiting... $i/30"
done

echo
echo "========================================"
if [ "$READY" = "1" ]; then
    echo " SUCCESS: MARIADB IS RUNNING"
    mariadb-admin --socket="$SOCKET" ping
    mariadbd --version
    echo "Socket: $SOCKET"
    echo "Datadir: $DATADIR"
else
    echo " INSTALLATION FAILED: MARIADB DID NOT START"
    echo "Run this command to inspect the startup error:"
    echo "mariadbd --user=mysql --datadir=$DATADIR --socket=$SOCKET --console"
    exit 1
fi
echo "========================================"
INSTALLER

chmod +x /root/mariadb-install.sh
echo "Created: /root/mariadb-install.sh"
