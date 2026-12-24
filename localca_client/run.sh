#!/usr/bin/with-contenv bashio
# =====================================================================
#  LocalCA Client for Home Assistant  ·  by DIAZGZA
#  Conecta LocalCA (routers ASUS) con HAOS: CA raíz + cert de servidor
#  + cliente (.p12) + preparación de mTLS. Elige 1 o los 2 routers.
# =====================================================================
set -uo pipefail

OPTS=/data/options.json
DATADIR="/jffs/addons/LocalCA.d"          # ruta fija de LocalCA en el router
SSL_DIR=/ssl
SHARE_DIR=/share/localca
KH=/tmp/known_hosts
CA_BUNDLE="$SSL_DIR/localca_ca.pem"
SRV_CRT="$SSL_DIR/localca_fullchain.pem"
SRV_KEY="$SSL_DIR/localca_privkey.pem"

log(){ bashio::log.info "$@"; }
warn(){ bashio::log.warning "$@"; }
err(){ bashio::log.error "$@"; }

HA_CN="$(bashio::config 'ha_cert_cn')"
HA_SANS="$(bashio::config 'ha_cert_sans')"
CLIENT_CN="$(bashio::config 'client_cn')"
DEPLOY_CA="$(bashio::config 'deploy_ca')"
DEPLOY_SRV="$(bashio::config 'deploy_server_cert')"
ISSUE_P12="$(bashio::config 'issue_client_p12')"
WRITE_CFG="$(bashio::config 'write_ha_config')"

mkdir -p "$SHARE_DIR"
: > "$KH"
: > "$CA_BUNDLE.tmp"

ssh_run(){ # $1=host $2=port $3=user $4=pass ; resto = comando remoto
  local h="$1" p="$2" u="$3" pw="$4"; shift 4
  sshpass -p "$pw" ssh -o StrictHostKeyChecking=accept-new \
    -o UserKnownHostsFile="$KH" -o ConnectTimeout=15 -o BatchMode=no \
    -p "$p" "$u@$h" "$@"
}

ROUTERS=$(jq -c '.routers[]? | select(.enabled==true)' "$OPTS")
if [ -z "$ROUTERS" ]; then
  err "No hay ningún router habilitado en la configuración. Añade al menos uno y marca 'enabled'."
  exec sleep infinity
fi

PRIMARY_DONE=0
P12_SUMMARY=""
OK_ANY=0

while IFS= read -r r; do
  [ -z "$r" ] && continue
  RNAME=$(echo "$r" | jq -r '.name // "router"')
  RHOST=$(echo "$r" | jq -r '.host')
  RPORT=$(echo "$r" | jq -r '.ssh_port // 22')
  RUSER=$(echo "$r" | jq -r '.username // "admin"')
  RPASS=$(echo "$r" | jq -r '.password // ""')
  RLP=$(echo "$r"   | jq -r '.localca_path // "/jffs/scripts/LocalCA"')

  log "=== Router: $RNAME ($RUSER@$RHOST:$RPORT) ==="
  if [ -z "$RPASS" ]; then warn "[$RNAME] Sin contraseña configurada, lo salto."; continue; fi

  if ! ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "echo ok" >/dev/null 2>&1; then
    err "[$RNAME] No se puede conectar por SSH. Revisa host/puerto/usuario/contraseña."
    continue
  fi
  OK_ANY=1

  # --- CA raíz (siempre, para el bundle de confianza / peer) ---
  if [ "$DEPLOY_CA" = "true" ] || [ "$ISSUE_P12" = "true" ]; then
    if ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "$RLP rootcrt" > /tmp/root_$RNAME.pem 2>/dev/null \
       && grep -q "BEGIN CERTIFICATE" /tmp/root_$RNAME.pem; then
      cat /tmp/root_$RNAME.pem >> "$CA_BUNDLE.tmp"
      log "[$RNAME] CA raíz obtenida."
    else
      warn "[$RNAME] No se pudo obtener la CA raíz (¿CA sin inicializar? ejecuta 'cainit' en el panel)."
    fi
  fi

  # --- Certificado de SERVIDOR para HA (solo del primer router habilitado) ---
  if [ "$DEPLOY_SRV" = "true" ] && [ "$PRIMARY_DONE" = "0" ]; then
    log "[$RNAME] Emitiendo certificado de servidor para '$HA_CN' (SANs: ${HA_SANS:-ninguno})…"
    ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "$RLP server '$HA_CN' '$HA_SANS'" >/dev/null 2>&1
    if ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "cat $DATADIR/certs/$HA_CN/$HA_CN-fullchain.crt" > "$SRV_CRT" 2>/dev/null \
       && grep -q "BEGIN CERTIFICATE" "$SRV_CRT"; then
      ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "cat $DATADIR/certs/$HA_CN/$HA_CN.key" > "$SRV_KEY" 2>/dev/null
      chmod 600 "$SRV_KEY" "$SRV_CRT"
      PRIMARY_DONE=1
      log "[$RNAME] Certificado de servidor colocado en $SRV_CRT (+ clave)."
    else
      warn "[$RNAME] No se pudo recuperar el certificado de servidor."
    fi
  fi

  # --- Certificado de CLIENTE (.p12) para tus dispositivos / mTLS ---
  if [ "$ISSUE_P12" = "true" ]; then
    log "[$RNAME] Emitiendo cliente '$CLIENT_CN' (.p12)…"
    ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "$RLP client '$CLIENT_CN'" >/dev/null 2>&1
    OUT="$SHARE_DIR/${RNAME}_${CLIENT_CN}.p12"
    if ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "openssl base64 -A -in $DATADIR/certs/$CLIENT_CN/$CLIENT_CN.p12" 2>/dev/null | base64 -d > "$OUT" 2>/dev/null \
       && [ -s "$OUT" ]; then
      chmod 600 "$OUT"
      P12PASS=$(ssh_run "$RHOST" "$RPORT" "$RUSER" "$RPASS" "$RLP p12pass '$CLIENT_CN'" 2>/dev/null | tr -d '\r')
      P12_SUMMARY="${P12_SUMMARY}\n  · ${OUT}   (contraseña: ${P12PASS})"
      log "[$RNAME] .p12 guardado en $OUT"
    else
      warn "[$RNAME] No se pudo recuperar el .p12."
      rm -f "$OUT"
    fi
  fi
done <<< "$ROUTERS"

if [ "$OK_ANY" = "0" ]; then
  err "No se pudo conectar con ningún router. Revisa la configuración y reinicia el add-on."
  exec sleep infinity
fi

# --- Consolidar la CA raíz (bundle de uno o los dos routers) ---
if [ -s "$CA_BUNDLE.tmp" ]; then
  mv "$CA_BUNDLE.tmp" "$CA_BUNDLE"
  chmod 644 "$CA_BUNDLE"
  cp -f "$CA_BUNDLE" "$SHARE_DIR/localca_ca.pem" 2>/dev/null || true
  log "CA raíz consolidada en $CA_BUNDLE (y copia en $SHARE_DIR/localca_ca.pem)."
else
  rm -f "$CA_BUNDLE.tmp"
fi

# --- Bloque http: sugerido para configuration.yaml ---
SNIPPET="http:"
[ -f "$SRV_CRT" ] && SNIPPET="$SNIPPET\n  ssl_certificate: $SRV_CRT\n  ssl_key: $SRV_KEY"
[ -f "$CA_BUNDLE" ] && SNIPPET="$SNIPPET\n  ssl_peer_certificate: $CA_BUNDLE   # exige certificado de cliente (mTLS)"

# --- Escritura automática en configuration.yaml (opcional, con cuidado) ---
HA_CFG=""
for c in /homeassistant/configuration.yaml /config/configuration.yaml; do
  [ -f "$c" ] && HA_CFG="$c" && break
done
if [ "$WRITE_CFG" = "true" ] && [ -n "$HA_CFG" ]; then
  if grep -qE '^\s*http:' "$HA_CFG"; then
    warn "Ya existe un bloque 'http:' en $HA_CFG; NO lo toco para no romperlo. Añade a mano las líneas de abajo."
  else
    cp -f "$HA_CFG" "$HA_CFG.localca.bak"
    printf '\n# --- LocalCA Client (mTLS) ---\n%b\n' "$SNIPPET" >> "$HA_CFG"
    log "Añadido el bloque http: a $HA_CFG (copia previa en $HA_CFG.localca.bak). Reinicia Home Assistant para aplicarlo."
  fi
fi

echo "" ; echo "=============================================================="
bashio::log.notice "LocalCA Client: aprovisionamiento terminado."
echo "--------------------------------------------------------------"
[ -f "$CA_BUNDLE" ] && echo "CA raíz (confianza / ssl_peer_certificate): $CA_BUNDLE"
[ -f "$SRV_CRT" ]   && echo "Certificado de servidor HA:                  $SRV_CRT (+ $SRV_KEY)"
if [ -n "$P12_SUMMARY" ]; then
  echo "Certificados de cliente .p12 (instálalos en tu móvil):"
  echo -e "$P12_SUMMARY"
  echo "  (en Samba verás la carpeta 'localca' con los .p12)"
fi
echo "--------------------------------------------------------------"
echo "Para activar mTLS, añade a configuration.yaml (junto a lo que ya tengas en http:) y reinicia HA:"
echo -e "$SNIPPET"
echo ""
warn "IMPORTANTE: con ssl_peer_certificate activo, HA SOLO dejará entrar a quien tenga el .p12 instalado. Instálalo PRIMERO en tu móvil/PC antes de reiniciar, o te quedarás fuera."
echo "=============================================================="

# Mantener el add-on vivo para que los logs queden visibles.
exec sleep infinity
