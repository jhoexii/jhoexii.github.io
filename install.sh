
cat > install-php.sh <<'INSTALLER'
#!/bin/bash

set -Eeuo pipefail

LOG="/root/jhoelsoft-php-install.log"
exec > >(tee -a "$LOG") 2>&1

trap 'echo; echo "INSTALLATION FAILED sa line $LINENO"; echo "Check log: $LOG"' ERR

echo "=========================================="
echo " JHOELSOFT - PHP + APACHE INSTALLER"
echo "=========================================="

echo
echo "[1/6] Checking package manager..."

if ps -eo comm | grep -E '^(apt|apt-get|dpkg)$' >/dev/null; then
    echo "ERROR: May ibang apt/dpkg process na tumatakbo."
    exit 1
fi

AUDIT="$(dpkg --audit 2>&1 || true)"
if [ -n "$AUDIT" ]; then
    echo "ERROR: May incomplete package installation."
    echo "$AUDIT"
    echo "Ayusin muna ang package manager bago mag-install."
    exit 1
fi

echo
echo "[2/6] Updating package lists..."
export DEBIAN_FRONTEND=noninteractive
apt-get update

echo
echo "[3/6] Installing PHP and Apache..."
apt-get install -y \
    apache2 \
    php \
    libapache2-mod-php \
    php-cli \
    php-common \
    php-intl \
    php-mysql \
    php-curl \
    php-mbstring \
    php-xml \
    php-zip \
    php-gd \
    curl \
    wget \
    unzip \
    nano

echo
echo "[4/6] Configuring Apache port 8080..."

# Apache will listen on port 8080 only.
cat > /etc/apache2/ports.conf <<'APACHE'
Listen 8080
APACHE

# Default website configuration.
cat > /etc/apache2/sites-available/000-default.conf <<'VHOST'
<VirtualHost *:8080>
    ServerName 192.168.100.248
    DocumentRoot /var/www/html

    <Directory /var/www/html>
        Options FollowSymLinks
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog ${APACHE_LOG_DIR}/error.log
    CustomLog ${APACHE_LOG_DIR}/access.log combined
</VirtualHost>
VHOST

if ! grep -q '^[[:space:]]*ServerName' /etc/apache2/apache2.conf; then
    echo "ServerName localhost" >> /etc/apache2/apache2.conf
fi

a2enmod rewrite

PHP_VERSION="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
a2enmod "php${PHP_VERSION}"

echo
echo "[5/6] Creating PHP test page..."

mkdir -p /var/www/html

cat > /var/www/html/index.php <<'PHP'
<?php
date_default_timezone_set('Asia/Manila');
?>
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>JHOELSOFT Phone VPS</title>
    <style>
        body {
            background: #101827;
            color: #e5e7eb;
            font-family: Arial, sans-serif;
            padding: 30px;
        }
        .box {
            max-width: 600px;
            margin: 40px auto;
            padding: 25px;
            background: #1e293b;
            border-radius: 12px;
        }
        .ok { color: #4ade80; }
    </style>
</head>
<body>
<div class="box">
    <h2>JHOELSOFT PHONE VPS</h2>
    <h3 class="ok">PHP IS WORKING!</h3>
    <p>PHP Version: <?= PHP_VERSION ?></p>
    <p>Server: Apache</p>
    <p>Port: 8080</p>
    <p>Date: <?= date('Y-m-d H:i:s') ?></p>
</div>
</body>
</html>
PHP

chown -R www-data:www-data /var/www/html

echo
echo "[6/6] Creating startup command..."

cat > /usr/local/bin/jhoelsoft-start <<'START'
#!/bin/bash

mkdir -p /run/sshd /var/lock/apache2 /var/run/apache2

if ! pgrep -x sshd >/dev/null 2>&1; then
    /usr/sbin/sshd
fi

if ! pgrep -x apache2 >/dev/null 2>&1; then
    apachectl -k start
fi

echo "JHOELSOFT services started."
echo "Website: http://192.168.100.248:8080/"
START

chmod +x /usr/local/bin/jhoelsoft-start

echo
echo "Checking Apache configuration..."
apachectl configtest

echo
echo "Starting Apache..."
apachectl -k start

echo
echo "Checking PHP..."
php -v | head -n 2

echo
echo "Checking Apache..."
pgrep -a apache2 || true

echo
echo "=========================================="
echo " INSTALLATION COMPLETED"
echo "=========================================="
echo "Website: http://192.168.100.248:8080/"
echo "PHP Version: $(php -r 'echo PHP_VERSION;')"
echo "Log file: $LOG"
echo
echo "Startup command:"
echo "jhoelsoft-start"
echo "=========================================="
INSTALLER

chmod +x install-php.sh
./install-php.sh
