# from https://www.drupal.org/requirements/php#drupalversions
FROM php:8.2.37-apache

# install the PHP extensions we need
RUN set -ex; \
	\
	if command -v a2enmod; then \
		if [ -e /etc/apache2/mods-enabled/http2.load ]; then a2dismod http2; fi; \
		a2enmod rewrite; \
		a2enmod ssl; \
		a2enmod proxy; \
		a2enmod proxy_balancer; \
		a2enmod proxy_http; \
	fi; \
	\
	savedAptMark="$(apt-mark showmanual)"; \
	\
	apt-get update; \
	apt-get install -y --no-install-recommends \
		libjpeg-dev \
		libpng-dev \
		libpq-dev \
                libzip-dev \
	; \
	\
	docker-php-ext-configure gd --with-jpeg; \
	docker-php-ext-install -j "$(nproc)" \
		gd \
		opcache \
		pdo_mysql \
		pdo_pgsql \
		zip \
	; \
	\
# reset apt-mark's "manual" list so that "purge --auto-remove" will remove all build dependencies
	apt-mark auto '.*' > /dev/null; \
	apt-mark manual $savedAptMark; \
	ldd "$(php -r 'echo ini_get("extension_dir");')"/*.so \
		| awk '{ for (i = 1; i <= NF; i++) if ($i ~ /^\/(lib|usr\/lib)\//) print $i }' \
		| sed 's|^/lib/|/usr/lib/|' \
		| sort -u \
		| while read -r lib; do dpkg-query -S "$lib" 2>/dev/null | cut -d: -f1; done \
		| sort -u \
		| xargs -rt apt-mark manual; \
	\
	apt-get purge -y --auto-remove -o APT::AutoRemove::RecommendsImportant=false; \
	rm -rf /var/lib/apt/lists/*

# set recommended PHP.ini settings
# see https://secure.php.net/manual/en/opcache.installation.php
RUN { \
		echo 'opcache.memory_consumption=128'; \
		echo 'opcache.interned_strings_buffer=8'; \
		echo 'opcache.max_accelerated_files=4000'; \
		echo 'opcache.revalidate_freq=60'; \
		echo 'opcache.fast_shutdown=1'; \
		echo 'opcache.enable_cli=1'; \
	} > /usr/local/etc/php/conf.d/opcache-recommended.ini
	

WORKDIR /var/www/html

# https://www.drupal.org/node/3060/release
#ENV DRUPAL_VERSION 7.57
#ENV DRUPAL_MD5 44dec95a0ef56c4786785f575ac59a60

#RUN curl -fSL "https://ftp.drupal.org/files/projects/drupal-${DRUPAL_VERSION}.tar.gz" -o drupal.tar.gz \
#	&& echo "${DRUPAL_MD5} *drupal.tar.gz" | md5sum -c - \
#	&& tar -xz --strip-components=1 -f drupal.tar.gz \
#	&& rm drupal.tar.gz \
#	&& chown -R www-data:www-data sites modules themes

RUN apt-get update
RUN apt-get install -y default-mysql-client

COPY mmoda-frontend-drupal /var/www/mmoda

#ADD dist/less-7.x-4.0.tar.gz /var/www/mmoda/sites/all/modules/less

COPY httpd.conf /etc/apache2/apache2.conf

RUN mkdir -pv /var/www/mmoda/sites/default/files && \
    chown www-data:www-data /var/www/mmoda/sites/default/files

# Drush 8 supports Drupal 7 and PHP 8.2; keep the path used by the Makefile.
RUN curl -fSL https://github.com/drush-ops/drush/releases/download/8.5.0/drush.phar -o /tmp/drush.phar && \
    echo "d814ec11c9990f2f95fc6e91be77ec6f5deb71d1980142c3f8ce3ad651fd1bae  /tmp/drush.phar" | sha256sum -c - && \
    mkdir -p /root/.composer/vendor/bin && \
    install -m 0755 /tmp/drush.phar /root/.composer/vendor/bin/drush && \
    rm /tmp/drush.phar

RUN curl -sS https://getcomposer.org/installer | php && \
    mv composer.phar /usr/local/bin/composer

RUN apt install ssl-cert

COPY default-ssl.conf /etc/apache2/sites-enabled/default-ssl.conf

RUN curl -fSL https://ftp.drupal.org/files/projects/webform-7.x-4.18.tar.gz | tar xzvf - -C /var/www/mmoda/sites/all/modules
RUN curl -fSL https://ftp.drupal.org/files/projects/swiftmailer-7.x-1.7.tar.gz | tar xzvf - -C /var/www/mmoda/sites/all/modules

ADD dev /var/www/mmoda/dev/


ADD mmoda-frontend-drupal/sites/default/files/ /frontend-default-files/

RUN cd /var/www/mmoda && composer require --no-security-blocking "swiftmailer/swiftmailer:^5.0"

#RUN apt-get install netcat -y
