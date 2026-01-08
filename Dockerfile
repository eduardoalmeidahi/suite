# Build stage for assets
FROM node:20-alpine AS assets
WORKDIR /app
COPY package.json package-lock.json* yarn.lock* pnpm-lock.yaml* ./
RUN npm ci --no-audit --no-fund || yarn install || pnpm install
COPY resources ./resources
COPY vite.config.js ./vite.config.js
RUN npm run build || yarn build || pnpm build

# Runtime stage for PHP/Laravel
FROM php:8.2-fpm-alpine
WORKDIR /var/www/html

# System deps
RUN apk add --no-cache bash git curl libpng libjpeg-turbo libwebp libzip icu-dev oniguruma-dev zip unzip freetype-dev libjpeg-turbo-dev libpng-dev libwebp-dev libzip-dev

# PHP extensions
RUN docker-php-ext-configure gd \
    --with-freetype \
    --with-jpeg \
    --with-webp \
    && docker-php-ext-install -j$(nproc) gd pdo pdo_mysql mbstring bcmath zip intl

# Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# App files
COPY . /var/www/html

# Copy built assets from node stage
COPY --from=assets /app/dist /var/www/html/public/dist

# Permissions
RUN addgroup -g 1000 www && adduser -G www -g www -D -u 1000 www \
    && chown -R www:www /var/www/html \
    && mkdir -p storage bootstrap/cache \
    && chown -R www:www storage bootstrap/cache

USER www

# Composer install (no dev)
RUN composer install --no-dev --prefer-dist --no-interaction --no-progress --optimize-autoloader

# Laravel optimize
ENV APP_ENV=production
ENV APP_DEBUG=false
RUN php artisan config:cache && php artisan route:cache || true

EXPOSE 9000

CMD ["php-fpm"]