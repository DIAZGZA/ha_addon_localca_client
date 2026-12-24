# LocalCA Client — documentación

Este complemento conecta **LocalCA** (la autoridad de certificación que corre en tus
routers ASUS) con **Home Assistant**. Hace el trabajo pesado por ti:

1. Se conecta por **SSH** al router (o a los dos) que elijas.
2. Descarga la **CA raíz** y la deja en `/ssl/localca_ca.pem`.
3. Pide a LocalCA que **emita un certificado de servidor** para HA y lo coloca en `/ssl`.
4. Pide a LocalCA que **emita un certificado de cliente `.p12`** y lo deja en `/share/localca/`.
5. Te muestra el bloque `http:` para activar **mTLS** (acceso solo con certificado).

> La clave privada de la CA **nunca sale del router**: el `.p12` lo genera LocalCA allí
> y el complemento solo lo descarga.

## Requisitos

- El add-on **LocalCA** instalado y con su **CA inicializada** (botón *Inicializar CA* del panel, o `cainit`).
- **SSH habilitado** en el router (Administración → Sistema). Puerto por defecto `222` en estos equipos.
- Usuario y contraseña de administrador del router.

## Opciones

```yaml
routers:
  - name: Mi router            # etiqueta (aparece en el nombre de los .p12)
    host: 192.168.1.1          # IP o DDNS del router
    ssh_port: 222
    username: ADMIN
    password: "TU_CONTRASEÑA"
    localca_path: /jffs/scripts/LocalCA
    enabled: true
  # - name: Segundo router     # añade un segundo bloque para el otro router
  #   host: 192.168.2.1
  #   ssh_port: 222
  #   username: ADMIN
  #   password: "..."
  #   enabled: true
ha_cert_cn: homeassistant      # nombre (CN) del certificado de servidor de HA
ha_cert_sans: ""               # SANs separados por coma: "192.168.1.10,ha.tudominio.net"
client_cn: ha-client           # nombre del certificado de cliente (.p12)
deploy_ca: true                # descargar y colocar la CA raíz
deploy_server_cert: true       # emitir/colocar el cert de servidor de HA
issue_client_p12: true         # emitir el .p12 de cliente
write_ha_config: false         # añadir el bloque http: a configuration.yaml (ver abajo)
log_level: info
```

- **Elegir 1 o los 2 routers**: deja en la lista solo el que quieras, o pon los dos con
  `enabled: true`. Si pones los dos, la CA raíz se **combina** (se aceptan clientes de las
  dos casas) y el **certificado de servidor** se toma del **primer** router habilitado.
- `ha_cert_sans`: pon aquí **todas** las direcciones por las que accedes a HA (IP de HAOS,
  DDNS, nombre `.local`) para que el certificado las cubra.

## Qué deja y dónde

| Fichero | Para qué |
|---|---|
| `/ssl/localca_ca.pem` | CA raíz (úsala como `ssl_peer_certificate` del mTLS). |
| `/ssl/localca_fullchain.pem` + `/ssl/localca_privkey.pem` | Certificado de servidor de HA. |
| `/share/localca/<router>_<client_cn>.p12` | Certificado de cliente para tu móvil/PC. |

La **contraseña del `.p12`** se muestra en el **registro** del complemento.

## Activar mTLS (acceso solo con certificado)

1. **Instala primero el `.p12`** en tu móvil/PC (lo tienes por Samba en la carpeta `localca`).
   En el móvil: ajustes → instalar certificado; te pedirá la contraseña del log.
2. Añade a `configuration.yaml` (junto a lo que ya tengas en `http:`) y **reinicia HA**:

   ```yaml
   http:
     ssl_certificate: /ssl/localca_fullchain.pem
     ssl_key: /ssl/localca_privkey.pem
     ssl_peer_certificate: /ssl/localca_ca.pem
   ```

> ⚠️ Con `ssl_peer_certificate` activo, **solo entra quien tenga el `.p12`**. Instálalo
> **antes** de reiniciar o te quedarás fuera. Para desactivarlo, quita esa línea y reinicia.

Si prefieres que el complemento intente escribirlo solo, pon `write_ha_config: true`
(solo lo hace si **no** existe ya un bloque `http:`, y deja copia `.localca.bak`).

## Seguridad

- La contraseña del router se guarda en las opciones del complemento (local, en el Supervisor).
- El `.p12` y la clave del servidor se guardan con permisos `600`.
- Nada se envía fuera de tu red ni a terceros.
