# Changelog

## [0.1.0] - 2026-12-24

### Añadido
- Primera versión. Conecta **LocalCA** (routers ASUS) con **Home Assistant**:
  - Se conecta por **SSH** a 1 o a los **2 routers** (lista `routers` con `enabled`).
  - Descarga la **CA raíz** de cada router y la consolida en `/ssl/localca_ca.pem` (bundle si hay dos CA).
  - Emite y coloca el **certificado de servidor** de HA en `/ssl/localca_fullchain.pem` + `/ssl/localca_privkey.pem` (del primer router habilitado).
  - Emite el **certificado de cliente `.p12`** en cada router y lo deja en `/share/localca/` (para instalar en el móvil) con su contraseña en el log.
  - Prepara el **mTLS**: muestra el bloque `http:` listo para pegar (`ssl_certificate` + `ssl_key` + `ssl_peer_certificate`).
  - Opción `write_ha_config` (por defecto **off**): añade el bloque `http:` a `configuration.yaml` solo si aún no existe uno (con copia de seguridad).
