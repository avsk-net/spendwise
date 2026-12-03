#!/bin/bash
set -e

DOMAIN="finance.lalonhobekotodine.sbs"
EMAIL="${CERTBOT_EMAIL:?set CERTBOT_EMAIL to the LetsEncrypt contact address}"

echo "=== Setting up nginx for $DOMAIN ==="

mkdir -p /var/www/certbot

# Write nginx config (HTTP only first for certbot challenge)
cat > /etc/nginx/sites-available/spendwise << 'NGINXEOF'
server {
    listen 80;
    server_name finance.lalonhobekotodine.sbs;
    location /.well-known/acme-challenge/ { root /var/www/certbot; }
    location / { return 301 https://$host$request_uri; }
}
NGINXEOF

ln -sf /etc/nginx/sites-available/spendwise /etc/nginx/sites-enabled/spendwise
nginx -t && systemctl reload nginx

echo "=== Getting TLS cert from Let's Encrypt ==="
certbot certonly --webroot -w /var/www/certbot -d "$DOMAIN" \
  --non-interactive --agree-tos -m "$EMAIL"

echo "=== Writing full nginx config with SSL ==="
cat > /etc/nginx/sites-available/spendwise << 'NGINXEOF'
server {
    listen 80;
    server_name finance.lalonhobekotodine.sbs;
    location /.well-known/acme-challenge/ { root /var/www/certbot; }
    location / { return 301 https://$host$request_uri; }
}

server {
    listen 443 ssl;
    server_name finance.lalonhobekotodine.sbs;

    ssl_certificate     /etc/letsencrypt/live/finance.lalonhobekotodine.sbs/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/finance.lalonhobekotodine.sbs/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    client_max_body_size 10M;

    location /api/v1/ws {
        proxy_pass         http://127.0.0.1:8001;
        proxy_http_version 1.1;
        proxy_set_header   Upgrade $http_upgrade;
        proxy_set_header   Connection "upgrade";
        proxy_set_header   Host $host;
        proxy_set_header   X-Real-IP $remote_addr;
        proxy_set_header   X-Forwarded-Proto $scheme;
        proxy_read_timeout 86400s;
    }

    location /api/ {
        proxy_pass         http://127.0.0.1:8001;
        proxy_set_header   Host $host;
        proxy_set_header   X-Real-IP $remote_addr;
        proxy_set_header   X-Forwarded-Proto $scheme;
    }

    location / {
        proxy_pass         http://127.0.0.1:3001;
        proxy_set_header   Host $host;
        proxy_set_header   X-Real-IP $remote_addr;
        proxy_set_header   X-Forwarded-Proto $scheme;
    }
}
NGINXEOF

nginx -t && systemctl reload nginx
echo "=== Done! SpendWise nginx config active with TLS ==="
