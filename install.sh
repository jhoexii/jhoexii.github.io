
#!/bin/bash

set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive

trap '
    echo
    echo "=========================================="
    echo " JHOELSOFT INSTALLATION FAILED"
    echo "=========================================="
    echo "Line: $LINENO"
    echo "Command: $BASH_COMMAND"
    echo "=========================================="
' ERR

echo "=========================================="
echo " JHOELSOFT - PHP + APACHE INSTALLER"
echo "=========================================="
echo "Starting installation..."
date

# Check root
if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: Run this installer as root."
    exit 1
fi

# Check package manager
echo
echo "[1/7] Checking package manager..."

if ps -eo comm | grep -E '^(apt|apt-get|dpkg)$' >/dev/null; then
    echo "ERROR: Another apt/dpkg process is running."
    exit 1
fi

AUDIT="$(dpkg --audit 2>&1 || true)"

if [ -n "$AUDIT" ]; then
    echo "ERROR: Incomplete package installation detected."
    echo "$AUDIT"
    echo "Please repair dpkg before continuing."
    exit 1
fi

# Update repositories
echo
echo "[2/7] Updating package lists..."

apt-get update

# Install Apache and PHP
echo
echo "[3/7] Installing Apache and PHP..."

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

# Configure Apache port
echo
echo "[4/7] Configuring Apache port 8080..."

cat > /etc/apache2/ports.conf <<'APACHE'
Listen 8080
APACHE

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

# Create website
echo
echo "[5/7] Creating JHOELSOFT PHP test page..."

mkdir -p /var/www/html

cat > /var/www/html/index.php <<'PHP'
<?php
date_default_timezone_set('Asia/Manila');
?>
<!DOCTYPE html>
<html lang="en">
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

.ok {
    color: #4ade80;
}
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

# Create service startup command
echo
echo "[6/7] Creating automatic startup command..."

cat > /usr/local/bin/jhoelsoft-start <<'START'
#!/bin/bash

set -e

mkdir -p /run/sshd
mkdir -p /var/lock/apache2
mkdir -p /var/run/apache2

if ! pgrep -x sshd >/dev/null 2>&1; then
    /usr/sbin/sshd
fi

if ! pgrep -x apache2 >/dev/null 2>&1; then
    apachectl -k start
fi

echo
echo "JHOELSOFT SERVICES STARTED"
echo "SSH: Port 2222"
echo "Apache: Port 8080"
echo "Website: http://192.168.100.248:8080/"
START

chmod +x /usr/local/bin/jhoelsoft-start

# Validate and start Apache
echo
echo "[7/7] Validating and starting services..."

apachectl configtest

mkdir -p /run/apache2 /var/lock/apache2

apachectl -k start

echo
echo "Checking PHP..."
php -v

echo
echo "Checking PHP extensions..."

php -m

echo
echo "Checking Apache process..."

pgrep -a apache2 || true

echo
echo "Checking port 8080..."

if command -v ss >/dev/null 2>&1; then
    ss -lntp | grep ':8080' || true
fi

echo
echo "=========================================="
echo " JHOELSOFT INSTALLATION COMPLETED"
echo "=========================================="

echo "PHP Version: $(php -r 'echo PHP_VERSION;')"
echo "Apache Port: 8080"
echo "Website: http://192.168.100.248:8080/"
echo
echo "Startup command:"
echo "jhoelsoft-start"
echo
echo "MariaDB: NOT INSTALLED"
echo "=========================================="
