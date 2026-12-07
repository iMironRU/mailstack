#!/bin/sh
# Sync NPM's Let's Encrypt certificate for mail.send2me.ru into poste.io.
# poste does not renew certs itself (cert_domains is empty, port 80 belongs to NPM),
# so the cert in /data/ssl must be refreshed whenever NPM renews the mail.send2me.ru cert.
# Runs from cron; restarts poste only when the certificate actually changed.

set -u
DOMAIN="mail.send2me.ru"
LE_DIR="/var/lib/docker/volumes/mailstack_npm_letsencrypt/_data/live"
POSTE_SSL="/var/lib/docker/volumes/mailstack_poste_data/_data/ssl"
LOG="/var/log/poste-cert-sync.log"

log() { echo "$(date -Is) $*" >> "$LOG"; }

# find the live/ directory whose certificate CN matches DOMAIN
SRC=""
for d in "$LE_DIR"/*/; do
    cn=$(openssl x509 -in "$d/cert.pem" -noout -subject 2>/dev/null | sed -n 's/.*CN *= *//p')
    [ "$cn" = "$DOMAIN" ] && SRC="$d" && break
done
[ -z "$SRC" ] && { log "ERROR: no live cert for $DOMAIN in $LE_DIR"; exit 1; }

NEW_SHA=$(openssl x509 -in "$SRC/cert.pem" -noout -fingerprint -sha256 | sed 's/.*=//')
CUR_SHA=$(openssl x509 -in "$POSTE_SSL/server.crt" -noout -fingerprint -sha256 2>/dev/null | sed 's/.*=//')

if [ "$NEW_SHA" = "$CUR_SHA" ]; then
    exit 0
fi

NOT_AFTER=$(openssl x509 -in "$SRC/cert.pem" -noout -enddate | cut -d= -f2)
ts=$(date +%Y%m%d-%H%M%S)
cp -a "$POSTE_SSL/server.crt" "$POSTE_SSL/server.crt.bak-$ts"
cp -a "$POSTE_SSL/server.key" "$POSTE_SSL/server.key.bak-$ts"
cp -a "$POSTE_SSL/ca.crt"    "$POSTE_SSL/ca.crt.bak-$ts"

cp -L "$SRC/cert.pem"  "$POSTE_SSL/server.crt"   || { log "ERROR: copy cert failed"; exit 1; }
cp -L "$SRC/chain.pem" "$POSTE_SSL/ca.crt"       || { log "ERROR: copy chain failed"; exit 1; }
cp -L "$SRC/privkey.pem" "$POSTE_SSL/server.key" || { log "ERROR: copy key failed"; exit 1; }
chown mail:mail "$POSTE_SSL/server.crt" "$POSTE_SSL/server.key" "$POSTE_SSL/ca.crt"
chmod 600 "$POSTE_SSL/server.key"
chmod 644 "$POSTE_SSL/server.crt" "$POSTE_SSL/ca.crt"

if docker restart poste >/dev/null 2>&1; then
    log "OK: cert updated (valid until $NOT_AFTER), poste restarted, new sha256 $NEW_SHA"
else
    log "ERROR: cert copied but docker restart poste failed"
    exit 1
fi

# prune backups older than 180 days
find "$POSTE_SSL" -name '*.bak-*' -type f -mtime +180 -delete 2>/dev/null
exit 0
