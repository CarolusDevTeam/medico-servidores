<p align="center"><img src="assets/banner-es.svg" alt="medico-servidores" width="100%"></p>

<p align="center">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/actions/workflows/pruebas.yml"><img src="https://img.shields.io/github/actions/workflow/status/CarolusDevTeam/medico-servidores/pruebas.yml?style=flat-square&labelColor=1b2340&label=pruebas" alt="Pruebas"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licencia-Apache%202.0-d9b26b?style=flat-square&labelColor=1b2340" alt="Licencia: Apache 2.0"></a>
  <img src="https://img.shields.io/badge/probado%20en-Ubuntu%20%7C%20Debian%20%7C%20Rocky-d9b26b?style=flat-square&labelColor=1b2340" alt="Probado en Ubuntu, Debian y Rocky">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/stargazers"><img src="https://img.shields.io/github/stars/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Estrellas"></a>
  <img src="https://img.shields.io/github/last-commit/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Último cambio">
</p>

<p align="center"><a href="README.md">English</a> · <b>Español</b></p>

<p align="center"><a href="#en-pocas-palabras">En pocas palabras</a> · <a href="#instalación">Instalación</a> · <a href="#qué-detecta">Qué detecta</a> · <a href="#también-puede-vigilar">Vigilancia</a> · <a href="#para-quien-quiera-los-detalles-técnicos">Detalles técnicos</a></p>

<table>
<tr>
<td width="50%" valign="top">

### 🔍 Una revisión completa
Firewall, Docker, accesos, contraseñas olvidadas, señales de intrusos, espacio en disco y actualizaciones. Solo mira; no cambia nada.

</td>
<td width="50%" valign="top">

### 💬 Explicado en lenguaje llano
Cada problema viene con por qué importa y el comando exacto para arreglarlo.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 🤝 Arregla contigo
No toca nada sin tu permiso, y de uno en uno. Conoce los errores típicos que dejan un servidor sin servicio.

</td>
<td width="50%" valign="top">

### 🔔 Lo vigila por ti
Puede revisarlo cada hora y mandarte un mensaje (ntfy o Telegram) solo cuando algo cambia.

</td>
</tr>
</table>

## En pocas palabras

Un **servidor** es el ordenador, normalmente alquilado en un centro de datos, donde viven tu web, tu aplicación o tu
base de datos. Con el tiempo, los servidores acumulan problemas en los que nadie se fija: una puerta abierta a
internet, una contraseña antigua en un archivo que cualquiera puede leer, un disco a punto de llenarse. No duelen hasta
el día en que duelen.

**medico-servidores** le **pasa consulta** a ese ordenador, como haría un médico: lo revisa todo, te cuenta qué falla
con palabras que se entienden y te propone cómo arreglarlo. Funciona dentro de **Claude Code**, el asistente de
inteligencia artificial de Anthropic para la línea de comandos, así que basta con preguntarle *«¿es seguro mi
servidor?»*.

Está pensado para servidores que han crecido con prisas: unos cuantos proyectos en Docker, un firewall que alguien
montó una vez y un acceso remoto que nadie ha vuelto a mirar.

![Salida del chequeo en un servidor de prueba con fallos metidos a propósito](assets/chequeo.svg)

<sub>El chequeo tal cual, en uno de nuestros servidores de prueba, donde los fallos están metidos a propósito. Dentro de
Claude Code recibes lo mismo, agrupado, explicado y con el comando exacto para arreglar cada cosa.</sub>

## Instalación

Desde Claude Code, en el servidor:

```
/plugin marketplace add CarolusDevTeam/medico-servidores
/plugin install medico-servidores@medico-servidores
```

Después pídeselo con tus palabras: *«revisa mi servidor»*, *«¿es seguro mi servidor?»*. O llámalo directamente con
`/medico-servidores:revisar-servidor`.

## Qué detecta

Lo que se repite una y otra vez en servidores de verdad, empezando por lo que casi nadie sabe:

| Problema | Dicho llanamente |
|---|---|
| Docker se salta el firewall | Tu firewall dice «cerrado», pero un programa que corre en Docker sigue accesible desde internet. Docker entra por una puerta lateral que las reglas habituales no cubren |
| IPv6 abierto | La puerta está cerrada en la dirección de internet de siempre (IPv4) y abierta de par en par en la nueva (IPv6) |
| Reglas que se pierden al reiniciar | Las reglas del firewall puestas a mano desaparecen la próxima vez que el servidor se reinicia |
| Servicios expuestos | Programas escuchando a todo internet sin que lo sepas |
| Acceso remoto (SSH) | Entrar con contraseña en vez de con llave, entrar como el usuario todopoderoso «root», o atacantes probando contraseñas sin nada que los frene |
| Contraseñas tiradas por el disco | Archivos de configuración con contraseñas que puede leer cualquiera, o copias de seguridad viejas con contraseñas dentro |
| Señales de intrusos | Cuentas de administrador de más, programas funcionando desde carpetas temporales, tareas programadas que descargan y ejecutan código, llaves de acceso añadidas hace poco, entradas desde sitios nuevos |
| Salud de Docker | Programas que se caen y se reinician una y otra vez, registros que crecen hasta llenar el disco, gigas de copias viejas |
| Disco y memoria | Un disco a punto de llenarse, programas cerrados por quedarse sin memoria |
| Mantenimiento | Servicios que no arrancaron, actualizaciones de seguridad pendientes, actualizaciones automáticas apagadas, un reinicio pendiente, certificados de la web a punto de caducar, el reloj desajustado |

![Revisar, confirmar, explicar, arreglar contigo, vigilar](assets/flujo-es.svg)

**El chequeo solo mira; nunca cambia nada.** Cuando algo es dudoso, Claude lo confirma con más comandos de solo lectura
antes de contártelo. No cambia nada sin preguntarte, y de uno en uno, y conoce las trampas que convierten un arreglo
rápido en una caída (por ejemplo, quedarte fuera del servidor al cerrar una puerta).

## También puede vigilar

Puede revisar el servidor cada hora y avisarte **solo cuando algo cambia**: un problema nuevo, uno que desaparece o una
entrada desde un sitio que no había visto antes. Pídele a Claude *«vigila mi servidor»*, o instálalo tú:

```bash
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --ntfy https://ntfy.sh/un-tema-secreto
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --telegram <TOKEN_DEL_BOT> <CHAT_ID>
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --quitar     # desinstalar
```

También hay un aviso discreto al abrir Claude Code: si la última revisión encontró problemas serios, te sale una línea
sin que preguntes. La revisión se repite en segundo plano como mucho cada seis horas, así que el arranque no se hace
más lento.

---

## Para quien quiera los detalles técnicos

A partir de aquí, detalles para quien lo instala, lo mantiene o lo amplía.

### Qué revisa, técnicamente

| Área | Detalle |
|---|---|
| Firewall | Los puertos que publica Docker pasan por FORWARD, no por INPUT, así que una regla DROP en INPUT no los cubre; las reglas van en `DOCKER-USER`. IPv6 por separado. Reglas puestas a mano con `iptables` sin persistencia |
| Puertos | Servicios escuchando en `0.0.0.0` / `::` |
| SSH | `PasswordAuthentication`, `PermitRootLogin`, fuerza bruta sin fail2ban ni CrowdSec |
| Secretos | `.env` legibles por cualquier usuario, copias `.bak` con contraseñas |
| Intrusión | Cuentas de más con UID 0, procesos desde `/tmp`, cron que descarga y ejecuta código, `authorized_keys` recientes, entradas desde IPs nuevas |
| Docker | Contenedores en bucle de reinicios o no sanos, logs sin límite, imágenes viejas |
| Disco y memoria | Discos o inodos casi llenos, procesos cerrados por el OOM killer |
| Mantenimiento | Unidades de systemd fallidas, actualizaciones de seguridad pendientes, unattended-upgrades apagado, reinicio pendiente, certificados HTTPS a punto de caducar, reloj desincronizado |

También conoce las trampas: aplicaciones que llegan a sus propios servicios por la IP pública (hairpin), y probar una
segunda sesión SSH antes de cerrar la primera.

La vigilancia funciona como un temporizador de systemd. El token de Telegram se guarda en `/etc/medico-servidores.conf`,
que solo puede leer root.

### Sin Claude

El chequeo es un único script de Bash y funciona por su cuenta:

```bash
sudo bash skills/revisar-servidor/scripts/chequeo.sh            # mira en /opt /srv /var/www /home /root
sudo bash skills/revisar-servidor/scripts/chequeo.sh /datos     # o en las carpetas que le digas
```

Saca una línea por hallazgo con el formato `NIVEL|área|clave|mensaje`, fácil de filtrar o de pasar a otra herramienta.

### Requisitos

- Probado en Ubuntu 24.04, Debian 12 y Rocky Linux 9. Alma, RHEL y otras derivadas deberían funcionar.
- Entiende iptables, nftables, ufw y firewalld.
- Necesita `bash` y `ss`. Docker, `sshd` y `curl` (para los avisos) son opcionales; lo que falte se salta.
- Alpine (busybox) y Arch no están soportados por ahora.

### Pruebas

```bash
bash tests/run.sh                       # todo: avisos, instalador, 11 escenarios de firewall en 3 distros (necesita Docker)
DISTROS=debian:12 bash tests/run.sh     # solo una distro
```

Cada escenario arranca un contenedor con fallos metidos a propósito (un `.env` legible por todos, una cuenta root falsa,
un «minero» en `/tmp`, un cron malicioso, puertos abiertos, intentos de fuerza bruta por SSH) detrás de un firewall
distinto: ninguno, iptables, nftables o ufw. Después comprueba que se detecta cada fallo y que no se marca nada
inofensivo. Las reglas de firewall se quedan dentro del contenedor y nunca tocan tu máquina. GitHub Actions lanza todas
las pruebas en cada cambio.

Para entender cómo está hecho o añadir un chequeo nuevo, lee la [guía del proyecto](GUIA.md).

### Pequeño glosario

| Palabra | Qué significa aquí |
|---|---|
| **Servidor** | El ordenador, normalmente alquilado en un centro de datos, donde vive tu web o tu aplicación |
| **Firewall** | El portero que decide qué conexiones de internet pueden entrar |
| **SSH** | La forma en que los administradores entran a un servidor a distancia |
| **Docker** | Una herramienta que ejecuta programas en paquetes cerrados llamados contenedores |
| **Claude Code** | El asistente de IA de Anthropic para la línea de comandos; este proyecto es un plugin para él |

## Más de Carolus

🎙️ **[asistente-voz-local](https://github.com/CarolusDevTeam/asistente-voz-local)**: un asistente de voz en el navegador
con todo funcionando en tu propio ordenador.

## Licencia

[Apache 2.0](LICENSE) © 2026 Pau Marti

---

<p align="center">
  <a href="https://github.com/CarolusDevTeam"><picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/carolus-logo-blanco.svg">
    <img src="assets/carolus-logo.svg" alt="Carolus AI" width="200">
  </picture></a>
</p>

<p align="center"><sub>Hecho por <b>Pau Marti</b> · <a href="https://github.com/CarolusDevTeam">Carolus AI</a>. Si te resulta útil, una estrella ayuda a que otros lo encuentren.</sub></p>
