# Guía del proyecto: cómo funciona el Médico de servidores

Esta guía explica cómo está hecho el plugin por dentro: qué hace cada archivo, cómo se conectan las piezas y cómo ampliarlo sin romper nada. Para instalarlo y usarlo basta con el [README](README.es.md).

---

## 1. La idea en una frase

Un **script de solo lectura** (`chequeo.sh`) revisa el servidor y escupe una línea por cada problema. Todo lo demás se apoya en esa salida:

```
                        ┌──────────────────────────┐
                        │  chequeo.sh (solo lee)   │
                        │  NIVEL|area|clave|mensaje│
                        └────────────┬─────────────┘
          ┌──────────────────────────┼──────────────────────────┐
          ▼                          ▼                          ▼
  Skill revisar-servidor     Hook al abrir Claude        Vigilancia cada hora
  (Claude lo lee, lo         (aviso.sh: "hay N           (vigilar.sh: compara con
   explica y propone          problemas graves")          la pasada anterior y
   arreglos)                                              avisa por ntfy/Telegram)
```

El script **nunca cambia nada**. Los arreglos los hace Claude, siempre preguntando antes, siguiendo las reglas de `SKILL.md`.

---

## 2. Estructura de archivos

```
plugin-servers/
├── .claude-plugin/
│   ├── plugin.json            # nombre, versión y descripción del plugin
│   └── marketplace.json       # permite instalarlo con /plugin marketplace add usuario/repo
├── skills/revisar-servidor/
│   ├── SKILL.md               # instrucciones para Claude: cómo diagnosticar y cómo tratar
│   └── scripts/
│       ├── chequeo.sh             # EL chequeo: 14 bloques de revisión, solo lectura
│       ├── vigilar.sh             # una pasada de vigilancia: diff + aviso
│       └── instalar-vigilancia.sh # programa vigilar.sh cada hora (systemd o cron)
├── hooks/
│   ├── hooks.json             # registra aviso.sh en el arranque de Claude Code
│   └── aviso.sh               # aviso rápido usando el último chequeo guardado
├── tests/
│   ├── run.sh                 # lanza todas las pruebas
│   ├── vigilancia.sh          # prueba la lógica de vigilar.sh (sin Docker)
│   ├── Dockerfile, preparar.sh# imagen de prueba por distro
│   ├── escenario.sh           # siembra fallos + firewall y comprueba el chequeo
│   └── instalador.sh          # prueba instalar/quitar la vigilancia
├── .github/workflows/pruebas.yml  # CI: las pruebas en cada push
├── README.md                  # para el usuario final
├── GUIA.md                    # esto
└── NOTAS-ESTE-SERVIDOR.md     # lo configurado en TU servidor (no se sube a GitHub)
```

---

## 3. El formato de salida (el contrato)

Cada hallazgo es una línea:

```
NIVEL|area|clave|mensaje
ALTO|docker|docker-bucle:langfuse|El contenedor langfuse se está reiniciando en bucle. Mira por qué: ...
```

| Campo | Qué es | Para qué sirve |
|---|---|---|
| `NIVEL` | `ALTO`, `MEDIO` o `INFO` | Orden del informe; el hook solo cuenta los `ALTO`; la vigilancia ignora los `INFO` (salvo IPs de login) |
| `area` | Grupo del hallazgo (`docker`, `ssh`...) | Agrupar en el informe |
| `clave` | Identificador **estable**: no cambia entre pasadas aunque cambien las cifras del mensaje | La vigilancia compara claves, no mensajes. Así "10.980 intentos" → "11.200 intentos" no genera un aviso nuevo |
| `mensaje` | Texto en lenguaje llano, con el comando para arreglarlo | Lo que lee la persona. Puede contener `|` (por eso va el último) |

> **Regla de oro:** si cambias el formato, hay que tocar `aviso.sh`, `vigilar.sh`, `SKILL.md` y el patrón de formato de `tests/escenario.sh`. Las pruebas comprueban que todas las líneas lo cumplen.

---

## 4. Qué revisa `chequeo.sh`, bloque a bloque

Antes de los bloques, el script **lee el firewall** una sola vez y lo deja en variables:

- `R4` / `R6`: todas las reglas de entrada para IPv4 / IPv6. Junta `iptables -S INPUT` **y todas las subcadenas a las que salta** (así ve las de ufw), más las tablas nativas de nftables (sin las de iptables-nft, que ya salen por iptables).
- `DENY4` / `DENY6`: si la entrada lo bloquea todo por defecto (policy DROP, un DROP/REJECT final sin condiciones, una cadena nft con `policy drop`, o firewalld activo). Con eso activado, un puerto escuchando **no** es un problema.
- `cubierto PUERTO REGLAS`: dice si un puerto aparece mencionado en alguna regla (entiende `--dport 80`, `--dports 80,443`, `1000:2000`, `dport { 80, 443 }`, `1000-2000`).

| # | Bloque | Claves que genera | Nivel |
|---|---|---|---|
| 1 | Puertos del host abiertos a internet sin filtrar | `puerto:N` | MEDIO |
| 2 | Contenedores Docker que publican puertos (Docker se salta INPUT, ufw y firewalld) | `docker-puerto:contenedor:N`, `docker-sin-ip6tables` | ALTO / INFO |
| – | IPv6: puerto cerrado por IPv4 pero abierto por IPv6 (la trampa real) | `ipv6:N` | ALTO |
| 3 | Reglas de firewall que no sobreviven a un reinicio | `persistencia` | ALTO / MEDIO |
| 4 | SSH: root con contraseña, contraseñas activadas | `ssh-root`, `ssh-password` | MEDIO |
| 5 | Secretos: `.env`/claves legibles por todos, copias `.bak` con contraseñas | `secreto:ruta`, `bak:ruta` | ALTO / MEDIO |
| 6 | Fuerza bruta contra SSH y si hay fail2ban/CrowdSec/sshguard | `ssh-fuerza-bruta` | MEDIO / INFO |
| 7 | Disco o inodos ≥85% / ≥95% | `disco:montaje:espacio\|inodos` | MEDIO / ALTO |
| 8 | Procesos matados por falta de RAM | `oom` | MEDIO |
| 9 | Docker: bucles, unhealthy, salidas con error, logs sin límite, espacio recuperable | `docker-bucle:`, `docker-unhealthy:`, `docker-exited:`, `docker-logs`, `docker-espacio` | ALTO…INFO |
| 10 | Servicios systemd caídos | `servicio:unidad` | MEDIO |
| 11 | Reinicio pendiente, parches de seguridad, actualizaciones automáticas (apt y dnf) | `reinicio`, `parches`, `auto-updates` | MEDIO / INFO |
| 12 | Certificados HTTPS (Let's Encrypt y Caddy) caducados o a punto | `cert:dominio` | ALTO / INFO |
| 13 | Reloj sin sincronizar | `ntp` | MEDIO |
| 14 | **¿Me han colado?** cuentas UID 0, IPs de entrada, procesos desde /tmp, CPU al 90%+, cron que descarga y ejecuta, `authorized_keys` tocado | `uid0:`, `login-ip:`, `proc-tmp:`, `cpu:`, `cron:`, `authkeys:` | ALTO…INFO |

Además: `sin-root` (INFO) si se lanza sin sudo.

### Decisiones que conviene conocer

- **El puerto 22 no se reporta** como abierto: se da por hecho que SSH tiene que estar accesible (lo revisan los bloques 4 y 6).
- **`cubierto` es una aproximación**: mira si el puerto se menciona en una regla, no si esa regla lo bloquea. Por eso `SKILL.md` pide a Claude confirmar lo dudoso antes de informar.
- **IPs de entrada**: se sacan de `last` (wtmp), que es instantáneo. El journal solo se usa de respaldo, porque en un servidor muy atacado leer 30 días tarda unos 20 s.
- **OOM**: se mira `dmesg` (solo desde el último arranque) en vez de `journalctl -k`, que tardaba más de 8 s.
- **Logs de SSH**: journal (`sshd` y `sshd-session`, el nombre del OpenSSH nuevo) y, si no hay, `/var/log/auth.log` o `/var/log/secure`.
- **Secretos**: se ignoran `node_modules`, `.git`, entornos virtuales y las plantillas (`.example`, `.template`, `.sample`, `.dist`).
- Los atajos con un límite conocido están marcados en el código con un comentario `# ponytail:` que explica el límite y cómo mejorarlo.

Tiempo típico: **~8 s** en un servidor con muchos contenedores (lo que más pesa es `docker system df`).

---

## 5. La skill (`SKILL.md`)

Es el "criterio médico" que sigue Claude. Tiene tres fases:

1. **Consulta**: ejecuta `chequeo.sh` (con sudo).
2. **Diagnóstico**: confirma lo dudoso con comandos de solo lectura, agrupa, ordena por gravedad y da el comando exacto para cada arreglo. Pregunta qué puertos son públicos a propósito (80, 443...).
3. **Tratamiento**: solo con un sí explícito, cambio a cambio. Incluye las trampas que rompen servidores en silencio:
   - *hairpin*: apps que usan la IP pública para hablar consigo mismas;
   - Docker se salta INPUT → reglas en `DOCKER-USER`;
   - IPv6 va aparte;
   - persistencia de las reglas;
   - comprobar **desde fuera**;
   - SSH: no quitar contraseñas sin una clave probada (si no, te quedas fuera);
   - fail2ban: tu IP en `ignoreip`;
   - cambiar `daemon.json` reinicia todos los contenedores;
   - nunca `docker volume prune` sin preguntar.

También explica cómo instalar la **vigilancia** y qué hacer ante **señales de intrusión** (guardar pruebas antes de tocar nada).

---

## 6. El aviso al abrir Claude Code (`hooks/`)

`hooks.json` registra `aviso.sh` en el evento `SessionStart` (solo en `startup`).

- Lee el último chequeo guardado en `~/.cache/medico-servidores.txt`.
- Si tiene más de 6 h (o no existe), lanza un chequeo nuevo **en segundo plano** (`setsid`), así el arranque no espera.
- Si hay hallazgos `ALTO`, devuelve un JSON con:
  - `systemMessage`: lo que ve la persona;
  - `additionalContext`: lo que sabe Claude.
- Tarda unos 0,03 s. Fuera de Linux no hace nada.

---

## 7. La vigilancia

### `vigilar.sh` (una pasada)

1. Lee la configuración de `/etc/medico-servidores.conf` (`NTFY_URL`, `TELEGRAM_TOKEN`, `TELEGRAM_CHAT`, `CARPETAS`).
2. Ejecuta el chequeo y se queda con lo vigilado: `ALTO`, `MEDIO` e `INFO|intrusion|login-ip:*`.
3. Compara las parejas `NIVEL|clave` con la pasada anterior (`/var/lib/medico-servidores/ultimo.txt`) usando `comm`:
   - claves nuevas → 🔴 / 🟠 / 👤;
   - claves desaparecidas → ✅ Resuelto (menos las IPs, que dejar de verse no es noticia).
4. Envía el aviso por ntfy y/o Telegram (corta a 3.500 caracteres).
5. **Solo guarda el estado si el envío ha ido bien.** Si falla, sale con error y la próxima pasada lo vuelve a intentar: no se pierden avisos.

La primera pasada no manda una avalancha, sino un resumen ("N graves y M medios"), que de paso sirve de prueba del canal.

Como la clave lleva el nivel, si un problema pasa de MEDIO a ALTO cuenta como nuevo y avisa.

Variables para pruebas: `MEDICO_CONF`, `MEDICO_ESTADO`, `MEDICO_CHEQUEO`.

### `instalar-vigilancia.sh`

```bash
sudo bash instalar-vigilancia.sh --ntfy https://ntfy.sh/<tema> [--carpetas "/opt /srv"]
sudo bash instalar-vigilancia.sh --telegram <TOKEN> <CHAT_ID>
sudo bash instalar-vigilancia.sh --quitar
```

- **Copia** `chequeo.sh` y `vigilar.sh` a `/usr/local/lib/medico-servidores/`. La ruta del plugin cambia con cada actualización, y un timer apuntando ahí se rompería. Por eso, **si cambias los scripts, reinstala** para que la vigilancia use la versión nueva.
- Escribe `/etc/medico-servidores.conf` con permisos `600`, porque lleva el token.
- Con systemd crea `medico-servidores.service` (oneshot, prioridad baja) y `medico-servidores.timer`: a los 5 min del arranque y luego cada hora. Sin systemd usa `/etc/cron.d/medico-servidores`.
- Hace la primera pasada al momento. Si falla, lo dice.
- `--quitar` borra todo menos la configuración.

Comandos útiles en el servidor:

```bash
systemctl list-timers medico-servidores.timer     # cuándo toca la siguiente
journalctl -u medico-servidores -n 30             # qué hizo en las últimas pasadas
sudo systemctl start medico-servidores.service    # forzar una pasada ahora
cat /var/lib/medico-servidores/ultimo.txt         # lo que la vigilancia "sabe" ahora
```

---

## 8. Las pruebas

```bash
bash tests/run.sh                       # todo (necesita Docker)
DISTROS=debian:12 bash tests/run.sh     # solo una distro
bash tests/vigilancia.sh                # solo la lógica de la vigilancia, sin Docker
```

| Prueba | Dónde corre | Qué comprueba |
|---|---|---|
| `vigilancia.sh` | En la máquina, con `curl` y chequeo simulados | Resumen inicial, silencio sin cambios, misma clave con otra cifra no avisa, avisa lo nuevo / resuelto / IP nueva, reintento si falla el envío |
| `escenario.sh` × 11 | Contenedores Ubuntu 24.04, Debian 12 y Rocky 9, con firewall `abierto`, `iptables`, `nft` y `ufw` (ufw solo en Debian/Ubuntu) | Detecta todos los fallos sembrados, no da falsos positivos (plantillas `.env.example`, `.env` con permisos bien, puertos bloqueados) y todas las líneas cumplen el formato |
| `instalador.sh` × 3 | Los mismos contenedores, contra un ntfy falso | Instala, copia scripts, configuración en `600`, programa en cron, llega el resumen, se niega sin canal, `--quitar` limpia |

Fallos sembrados en cada escenario:
- `.env` legible por todos y `config.bak` con contraseña;
- cuenta `toor` con UID 0;
- un "minero" (copia de python) ejecutándose desde `/tmp`;
- un cron con `curl | sh`;
- un puerto 8081 por IPv4 y un 8082 solo por IPv6;
- SSH con root y contraseñas activadas;
- 60 intentos fallidos y un login desde una IP de documentación en `auth.log`.

Las reglas de firewall se ponen **dentro** del contenedor (`--cap-add NET_ADMIN`, cada contenedor con su propia red): no tocan la máquina donde corren las pruebas.

En GitHub, `.github/workflows/pruebas.yml` lanza la sintaxis y las pruebas de cada distro en paralelo con cada push.

---

## 9. Cómo añadir un chequeo nuevo

1. **Escríbelo en `chequeo.sh`** como un bloque nuevo antes de `exit 0`:
   ```bash
   # ---------- 15) Lo que sea ----------
   if tiene herramienta; then
     ... && out MEDIO area "clave-estable:$identificador" "Mensaje en llano. Cómo arreglarlo: comando"
   fi
   ```
   - **Solo lectura.** Nada de cambiar el sistema.
   - **Clave estable.** Que no lleve cifras que cambian (contadores, PIDs, porcentajes). Sí puede llevar nombres: contenedor, ruta, puerto.
   - **Que no rompa si falta la herramienta** (`tiene` y `2>/dev/null`) y que sea rápido: piensa en un servidor con mucho log.
   - Si tiene un límite conocido, márcalo con `# ponytail:`.
2. **Añade a `SKILL.md`** las trampas del arreglo, si las tiene: qué puede romper y cómo evitarlo.
3. **Siembra el fallo en `tests/escenario.sh`** y añade `espera tu-clave`. Si hay un caso parecido que **no** debe saltar, añade también `no_espera`.
4. Pasa `bash tests/run.sh`. Contraprueba recomendada: estropea a propósito tu chequeo en una copia y comprueba que la prueba falla.
5. Sube la versión en `.claude-plugin/plugin.json` y `marketplace.json`, y actualiza el README.

---

## 10. Publicarlo en GitHub

1. Crea en GitHub un repo vacío llamado `medico-servidores` y súbelo (`git init`, commit y push).
2. Comprueba que el workflow de pruebas sale en verde en la pestaña Actions.
3. Opcional: añade autor en `plugin.json` y un icono (`.claude-plugin/icon.png`, cuadrado, 512–2048 px). Son los avisos que da `claude plugin validate .`.
4. Para instalarlo:
   ```
   /plugin marketplace add usuario/medico-servidores
   /plugin install medico-servidores@medico-servidores
   ```

**No subas** `NOTAS-ESTE-SERVIDOR.md` (está en `.gitignore`): lleva datos de tu servidor y el tema secreto de ntfy.

---

## 11. Límites conocidos

- Solo distros con GNU (Ubuntu, Debian, RHEL y derivadas). Alpine (busybox) y Arch, no por ahora.
- firewalld se da por "bloquea todo" si está activo. No se leen sus zonas una a una.
- No se prueba desde fuera qué puertos se ven realmente desde internet. Sería la ampliación pendiente de "escaneo desde fuera".
- Certificados: solo los de Let's Encrypt (`/etc/letsencrypt`) y Caddy.
- La vigilancia avisa una vez por problema: si el contador de OOM o de ataques crece, no vuelve a avisar hasta que el problema desaparezca y reaparezca.
