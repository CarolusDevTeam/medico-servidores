<p align="center"><img src="assets/banner-es.svg" alt="medico-servidores" width="100%"></p>

<p align="center">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/actions/workflows/pruebas.yml"><img src="https://img.shields.io/github/actions/workflow/status/CarolusDevTeam/medico-servidores/pruebas.yml?style=flat-square&labelColor=1b2340&label=pruebas" alt="Pruebas"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licencia-Apache%202.0-d9b26b?style=flat-square&labelColor=1b2340" alt="Licencia: Apache 2.0"></a>
  <img src="https://img.shields.io/badge/probado%20en-Ubuntu%20%7C%20Debian%20%7C%20Rocky-d9b26b?style=flat-square&labelColor=1b2340" alt="Probado en Ubuntu, Debian y Rocky">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/stargazers"><img src="https://img.shields.io/github/stars/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Estrellas"></a>
  <img src="https://img.shields.io/github/last-commit/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Último cambio">
</p>

<p align="center"><a href="README.md">English</a> · <b>Español</b></p>

<p align="center"><a href="#instalación">Instalación</a> · <a href="#qué-detecta">Qué detecta</a> · <a href="#vigilancia">Vigilancia</a> · <a href="#sin-claude">Sin Claude</a> · <a href="#pruebas">Pruebas</a></p>

<table>
<tr>
<td width="50%" valign="top">

### 🔍 Un chequeo completo
Firewall, Docker, IPv6, SSH, secretos, signos de intrusión, disco y actualizaciones. Solo lectura.

</td>
<td width="50%" valign="top">

### 💬 En lenguaje llano
Cada hallazgo explicado, con el comando exacto para arreglarlo.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 🤝 Arregla contigo
No cambia nada sin preguntar, de uno en uno, y conoce las trampas que tumban servicios.

</td>
<td width="50%" valign="top">

### 🔔 Sigue vigilando
Chequeo cada hora y aviso por ntfy o Telegram solo cuando algo cambia.

</td>
</tr>
</table>

Un plugin de Claude Code que le pasa consulta a tu servidor Linux y te explica en lenguaje llano qué está mal y cómo arreglarlo. Pensado para servidores que han crecido con prisas: unos cuantos proyectos en Docker, un firewall que alguien montó una vez y un SSH que nadie ha vuelto a mirar.

![Salida del chequeo en un servidor de prueba con fallos metidos a propósito](assets/chequeo.svg)

<sub>El chequeo tal cual, en uno de los contenedores de prueba, donde los fallos están metidos a propósito. Dentro de Claude Code recibes lo mismo agrupado, explicado y con el comando exacto para arreglar cada cosa.</sub>

## Instalación

Desde Claude Code, en el servidor:

```
/plugin marketplace add CarolusDevTeam/medico-servidores
/plugin install medico-servidores@medico-servidores
```

Después pídeselo con tus palabras: *"revisa mi servidor"*, *"¿es seguro mi servidor?"*. O llámalo directamente con `/medico-servidores:revisar-servidor`.

## Qué detecta

Lo que se repite una y otra vez en servidores de verdad, empezando por lo que casi nadie sabe:

| Problema | Por qué importa |
|---|---|
| Docker se salta el firewall | Un puerto publicado por un contenedor queda abierto a internet aunque tengas una regla DROP en INPUT, porque Docker lo encamina por FORWARD. |
| IPv6 abierto | El puerto está cerrado por IPv4 y abierto de par en par por IPv6. |
| Reglas que se pierden al reiniciar | Lo que pones a mano con `iptables` desaparece en el siguiente reinicio. |
| Puertos expuestos | Servicios escuchando en todas las interfaces sin que lo sepas. |
| SSH | Entrar con contraseña, entrar como root, e intentos de fuerza bruta sin nada (fail2ban, CrowdSec) que los frene. |
| Secretos tirados por el disco | `.env` que puede leer cualquier usuario, copias `.bak` con contraseñas dentro. |
| Señales de intrusión | Cuentas de más con UID 0, procesos ejecutándose desde `/tmp`, tareas de cron que descargan y ejecutan código, claves SSH añadidas hace poco, entradas desde IPs nuevas. |
| Salud de Docker | Contenedores reiniciándose en bucle o unhealthy, logs sin límite llenando el disco, gigas de imágenes viejas. |
| Disco y memoria | Discos o inodos casi llenos, procesos que el sistema ha matado por falta de RAM. |
| Mantenimiento | Servicios de systemd caídos, parches de seguridad pendientes, actualizaciones automáticas apagadas, reinicio pendiente, certificados HTTPS a punto de caducar, reloj sin sincronizar. |

![Revisa, confirma, explica, arregla contigo, vigila](assets/flujo-es.svg)

El chequeo es de solo lectura. Claude confirma lo dudoso con sus propios comandos de solo lectura antes de dar el informe, y no cambia nada sin preguntarte antes, cambio a cambio. Además conoce las trampas que convierten un arreglo rápido en una caída: apps que llegan a sus propios servicios por la IP pública, reglas de Docker que van en `DOCKER-USER` y no en INPUT, y quedarte fuera del SSH por no probar antes otra sesión.

## Vigilancia

Puede revisar el servidor cada hora y avisarte solo cuando algo cambia: un problema nuevo, uno que se ha resuelto, una entrada desde una IP que no había visto. Pídeselo a Claude (*"vigila mi servidor"*) o instálalo tú:

```bash
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --ntfy https://ntfy.sh/un-tema-secreto
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --telegram <TOKEN_BOT> <CHAT_ID>
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --quitar
```

Funciona con un timer de systemd. El token de Telegram se guarda en `/etc/medico-servidores.conf`, que solo puede leer root.

También hay un aviso ligero al abrir Claude Code: si el último chequeo encontró problemas graves, te sale una línea sin tener que pedirlo. El chequeo se rehace en segundo plano como mucho cada seis horas, así que no retrasa el arranque.

## Sin Claude

El chequeo es un único script de Bash y funciona solo:

```bash
sudo bash skills/revisar-servidor/scripts/chequeo.sh            # busca en /opt /srv /var/www /home /root
sudo bash skills/revisar-servidor/scripts/chequeo.sh /data      # o en las carpetas que le digas
```

Saca una línea por hallazgo con el formato `NIVEL|area|clave|mensaje`, fácil de filtrar con grep o de pasar a otra herramienta.

## Requisitos

- Probado en Ubuntu 24.04, Debian 12 y Rocky Linux 9. Debería ir en Alma, RHEL y otras derivadas.
- Entiende iptables, nftables, ufw y firewalld.
- Hace falta `bash` y `ss`. Docker, `sshd` y `curl` (para los avisos) son opcionales; lo que falte se salta.
- Alpine (busybox) y Arch no están soportados por ahora.

## Pruebas

```bash
bash tests/run.sh                       # todas: avisos, instalador y 11 escenarios de firewall en 3 distros (necesita Docker)
DISTROS=debian:12 bash tests/run.sh     # solo una distro
```

Cada escenario arranca un contenedor con fallos metidos a propósito (un `.env` legible por todos, una cuenta root falsa, un "minero" en `/tmp`, un cron malicioso, puertos abiertos, intentos de fuerza bruta por SSH) detrás de un firewall distinto: ninguno, iptables, nftables o ufw. Después comprueba que se detecta todo y que no se marca nada inocente. Las reglas de firewall se quedan dentro del contenedor y no tocan tu máquina. GitHub Actions pasa todas las pruebas con cada cambio.

Para entender cómo está hecho o añadir un chequeo nuevo, lee la [guía del proyecto](GUIA.md).

## Más de Carolus

🎙️ **[asistente-voz-local](https://github.com/CarolusDevTeam/asistente-voz-local)**: Un asistente de voz en el navegador con todo corriendo en tu propia máquina.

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
