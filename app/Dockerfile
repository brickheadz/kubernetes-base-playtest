FROM php:8.2-fpm-alpine

# Install PHP extensions
RUN apk add --no-cache \
    mysql-client \
    && docker-php-ext-install pdo pdo_mysql mysqli

# Install Redis extension
RUN apk add --no-cache $PHPIZE_DEPS \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && apk del $PHPIZE_DEPS

WORKDIR /var/www/html

COPY index.php .

RUN chown -R www-data:www-data /var/www/html

EXPOSE 9000
