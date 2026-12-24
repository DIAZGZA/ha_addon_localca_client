<p align="center">
  <img src="localca_client/logo.png" alt="LocalCA Client for Home Assistant" width="480">
</p>

# LocalCA Client · *for Home Assistant*

Complemento (add-on) que **conecta [LocalCA](https://github.com/DIAZGZA/asus_scripts-rmel) de tus routers ASUS con Home Assistant** y lo configura por ti: descarga la **CA raíz**, emite el **certificado de servidor** y el **cliente `.p12`**, los coloca en `/ssl` y `/share`, y prepara el **mTLS**.

Puedes apuntar a **uno o a los dos routers** (p. ej. dos casas).

[![Añadir repositorio a tu Home Assistant](https://my.home-assistant.io/badges/supervisor_add_addon_repository.svg)](https://my.home-assistant.io/redirect/supervisor_add_addon_repository/?repository_url=https%3A%2F%2Fgithub.com%2FDIAZGZA%2Fha_addon_localca_client)

## ✨ Qué hace

- 🔑 Descarga la **CA raíz** de LocalCA y la deja en `/ssl/localca_ca.pem` (combina las dos si usas dos routers).
- 📜 Emite y coloca el **certificado de servidor** de HA en `/ssl` (`localca_fullchain.pem` + `localca_privkey.pem`).
- 🪪 Emite el **certificado de cliente `.p12`** (uno por router) en `/share/localca/` para instalar en tu móvil.
- 🔒 Prepara el **mTLS**: te da el bloque `http:` listo (`ssl_certificate` + `ssl_key` + `ssl_peer_certificate`).
- 🧭 Elige **1 o los 2 routers** desde la configuración.

> La clave privada de la CA **nunca sale del router**: el `.p12` lo genera LocalCA allí y el complemento solo lo descarga por SSH.

## 🚀 Instalación

1. Pulsa el botón de arriba (**Añadir repositorio**) o añade manualmente esta URL en *Ajustes → Complementos → Tienda → ⋮ → Repositorios*:
   `https://github.com/DIAZGZA/ha_addon_localca_client`
2. Instala **LocalCA Client**, configura tus routers en *Configuración* e inícialo.
3. Revisa el **registro**: verás dónde quedaron los certificados, la contraseña del `.p12` y el bloque `http:` para el mTLS.

## 📋 Requisitos

- Add-on **LocalCA** instalado en el router y con la **CA inicializada**.
- **SSH habilitado** en el router (puerto `222` en estos equipos).

## 📖 Documentación

Guía completa (opciones, rutas, cómo activar mTLS y advertencias) en **[DOCS](localca_client/DOCS.md)**.

## 🔒 Seguridad

- La contraseña del router se guarda solo en las opciones locales del Supervisor.
- `.p12` y clave de servidor con permisos `600`. Nada sale de tu red.
- Con `ssl_peer_certificate` activo, **solo entra quien tenga el `.p12`**: instálalo antes de reiniciar HA.

## 📄 Licencia

MIT · by **DIAZGZA**
