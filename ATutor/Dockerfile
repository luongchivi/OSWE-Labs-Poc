FROM php:5.6-apache

# The php:5.6 base image is Debian 9 (stretch), whose normal package mirrors
# have been retired. Use the Debian archive and skip the expired-Release check.
RUN sed -i \
        -e 's|deb.debian.org|archive.debian.org|g' \
        -e 's|security.debian.org|archive.debian.org|g' \
        -e '/stretch-updates/d' \
        /etc/apt/sources.list \
    && echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/99no-check-valid

# ATutor 2.2.1 needs the old mysql extension plus mysqli, mbstring and GD.
RUN apt-get update -o Acquire::AllowInsecureRepositories=true \
    && apt-get install -y --no-install-recommends --allow-unauthenticated \
        unzip libpng-dev libjpeg62-turbo-dev libfreetype6-dev libxml2-dev \
    && docker-php-ext-configure gd \
        --with-freetype-dir=/usr/include/ --with-jpeg-dir=/usr/include/ \
    && docker-php-ext-install mysql mysqli gd \
    && rm -rf /var/lib/apt/lists/*

# Docker build context is this ATutor/ directory. Build from the bundled
# ATutor 2.2.1 source archive and keep /var/www/html/ATutor as in the book.
COPY ATutor.zip /tmp/ATutor.zip
RUN mkdir -p /var/www/html/ATutor \
    && unzip -q /tmp/ATutor.zip -d /tmp/atutor-src \
    && cp -a /tmp/atutor-src/ATutor/. /var/www/html/ATutor/ \
    && rm -rf /tmp/atutor-src /tmp/ATutor.zip \
    && sed -i "96s/if(!defined('MYSQLI_ENABLED'))/if(defined('MYSQLI_ENABLED'))/" \
        /var/www/html/ATutor/include/lib/mysql_connect.inc.php

# The lab is pre-installed with admin/admin123 and teacher/teacher123
# (the teacher hash matches the one used in the WEB-300 lessons).
# This avoids depending on the legacy browser installer for every reset.
COPY config.inc.php /var/www/html/ATutor/include/config.inc.php
COPY content/ /var/content/

# Serve ATutor at the web root while retaining its directory name on disk.
COPY apache-atutor.conf /etc/apache2/sites-available/000-default.conf
# Global ServerName avoids Apache's AH00558 startup warning; UseCanonicalName Off
# in the vhost still preserves the Host header for generated URLs.
RUN a2enmod rewrite \
    && printf 'ServerName atutor\n' > /etc/apache2/conf-available/zz-atutor.conf \
    && a2enconf zz-atutor

# Runtime settings: the installer requires upload_max_filesize >= 2M and
# post_max_size >= 8M. display_errors is on intentionally for white-box study.
# ATutorMailer reads the PHP SMTP directive as its PHPMailer host; PHPMailer
# accepts host:port, so all mail is handed to the Mailpit SMTP sink.
RUN printf '%s\n' \
        'date.timezone = UTC' \
        'display_errors = On' \
        'error_reporting = E_ALL & ~E_NOTICE & ~E_DEPRECATED & ~E_STRICT & ~E_WARNING' \
        'upload_max_filesize = 20M' \
        'post_max_size = 24M' \
        'memory_limit = 256M' \
        'short_open_tag = On' \
        'SMTP = mailpit:1025' \
        > /usr/local/etc/php/conf.d/zz-atutor.ini

# Keep ATutor's content directory outside the webroot, as in the WEB-300 lab
# (/var/content/import/1/...), so the directory-traversal payloads match the book.
RUN mkdir -p /var/content \
    && chown -R www-data:www-data /var/www/html/ATutor /var/content \
    && chmod 2777 /var/content \
    && chmod 0644 /var/www/html/ATutor/include/config.inc.php

EXPOSE 80
