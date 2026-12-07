#!/bin/sh
set -e

: "${CLIENT_DOMAIN:=app.localhost}"
: "${ADMIN_DOMAIN:=admin.localhost}"
: "${PARTNER_DOMAIN:=partner.localhost}"
# Unused placeholder so nginx server_name is never empty when unset
: "${SYS_REPORT_DOMAIN:=_sys-report-disabled.invalid}"
: "${SSL_ENABLED:=false}"

echo "EndPlan reverse proxy"
echo "  Client domain:  $CLIENT_DOMAIN"
echo "  Admin domain:   $ADMIN_DOMAIN"
echo "  Partner domain: $PARTNER_DOMAIN"
echo "  SYS report:     $SYS_REPORT_DOMAIN"
echo "  SSL:            $SSL_ENABLED"

if [ "$SSL_ENABLED" = "true" ]; then
    TEMPLATE_FILE="/etc/nginx/templates/nginx-ssl.conf.template"
    mkdir -p /etc/nginx/ssl

    if [ ! -f /etc/nginx/ssl/cert.pem ] || [ ! -f /etc/nginx/ssl/key.pem ]; then
        echo "Generating self-signed certificate for $CLIENT_DOMAIN, $ADMIN_DOMAIN, $PARTNER_DOMAIN, and $SYS_REPORT_DOMAIN..."
        if touch /etc/nginx/ssl/.write-test 2>/dev/null; then
            rm -f /etc/nginx/ssl/.write-test
            # SAN: each space-separated CLIENT/ADMIN/PARTNER/SYS_REPORT domain as DNS:, plus localhost and 127.0.0.1
            SAN=""
            for d in $CLIENT_DOMAIN $ADMIN_DOMAIN $PARTNER_DOMAIN $SYS_REPORT_DOMAIN; do
                [ -n "$d" ] && SAN="${SAN}DNS:${d},"
            done
            SAN="${SAN}DNS:localhost,IP:127.0.0.1"
            CN=$(echo "$CLIENT_DOMAIN" | awk '{print $1}')
            [ -z "$CN" ] && CN="localhost"
            openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
                -keyout /etc/nginx/ssl/key.pem \
                -out /etc/nginx/ssl/cert.pem \
                -subj "/CN=${CN}/O=EndPlan/C=US" \
                -addext "subjectAltName=$SAN"
            echo "Self-signed certificate created."
        else
            echo "ERROR: Cannot write to /etc/nginx/ssl/"
            exit 1
        fi
    fi
else
    TEMPLATE_FILE="/etc/nginx/templates/nginx.conf.template"
fi

export CLIENT_DOMAIN
export ADMIN_DOMAIN
export PARTNER_DOMAIN
export SYS_REPORT_DOMAIN
echo "Generating nginx config..."
envsubst '${CLIENT_DOMAIN} ${ADMIN_DOMAIN} ${PARTNER_DOMAIN} ${SYS_REPORT_DOMAIN}' < "$TEMPLATE_FILE" > /etc/nginx/conf.d/default.conf

nginx -t
exec nginx -g "daemon off;"
