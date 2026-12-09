<p align="center"><img src="assets/banner-en.svg" alt="medico-servidores" width="100%"></p>

<p align="center">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/actions/workflows/pruebas.yml"><img src="https://img.shields.io/github/actions/workflow/status/CarolusDevTeam/medico-servidores/pruebas.yml?style=flat-square&labelColor=1b2340&label=tests" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-d9b26b?style=flat-square&labelColor=1b2340" alt="License: Apache 2.0"></a>
  <img src="https://img.shields.io/badge/tested%20on-Ubuntu%20%7C%20Debian%20%7C%20Rocky-d9b26b?style=flat-square&labelColor=1b2340" alt="Tested on Ubuntu, Debian and Rocky">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/stargazers"><img src="https://img.shields.io/github/stars/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Stars"></a>
  <img src="https://img.shields.io/github/last-commit/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Last commit">
</p>

<p align="center"><b>English</b> · <a href="README.es.md">Español</a></p>

<p align="center"><a href="#install">Install</a> · <a href="#what-it-catches">What it catches</a> · <a href="#watching-the-server">Watching the server</a> · <a href="#without-claude">Without Claude</a> · <a href="#tests">Tests</a></p>

<table>
<tr>
<td width="50%" valign="top">

### 🔍 A full check-up
Firewall, Docker, IPv6, SSH, secrets, signs of intrusion, disk and updates. Read-only.

</td>
<td width="50%" valign="top">

### 💬 In plain language
Each finding explained, with the exact command to fix it.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 🤝 Fixes with you
Nothing changes without asking, one change at a time, and it knows the traps that cause outages.

</td>
<td width="50%" valign="top">

### 🔔 Keeps watching
Hourly check, and an ntfy or Telegram message only when something changes.

</td>
</tr>
</table>

A Claude Code plugin that gives your Linux server a check-up and explains, in plain language, what is wrong and how to fix it. Built for servers that grew in a hurry: a few Docker projects, a firewall someone set up once, SSH nobody has looked at since.

![Raw output of the check on a test server with problems planted on purpose](assets/chequeo.svg)

<sub>The raw check on one of the test containers, where the problems are planted on purpose. Inside Claude Code you get the same findings grouped, explained and with the exact command to fix each one.</sub>

## Install

In Claude Code, on the server:

```
/plugin marketplace add CarolusDevTeam/medico-servidores
/plugin install medico-servidores@medico-servidores
```

Then ask in your own words: *"check my server"*, *"is this server secure?"*. Or call it directly with `/medico-servidores:revisar-servidor`.

## What it catches

The things that keep showing up on real servers, starting with the ones most people do not know about:

| Problem | Why it bites |
|---|---|
| Docker bypasses the firewall | A port published by a container is open to the internet even with a DROP rule in INPUT, because Docker routes it through FORWARD. |
| IPv6 left open | The port is closed for IPv4 and wide open over IPv6. |
| Rules that vanish on reboot | Anything added by hand with `iptables` is gone after the next restart. |
| Exposed ports | Services listening on every interface that you did not know about. |
| SSH | Password logins, root logins, and brute-force attempts with nothing (fail2ban, CrowdSec) slowing them down. |
| Secrets lying around | `.env` files any user can read, `.bak` copies with passwords inside. |
| Signs of intrusion | Extra accounts with UID 0, processes running from `/tmp`, cron jobs that download and run code, recently added SSH keys, logins from new IPs. |
| Docker health | Containers in restart loops or unhealthy, unbounded logs filling the disk, gigabytes of stale images. |
| Disk and memory | Disks or inodes nearly full, processes killed by the OOM killer. |
| Maintenance | Failed systemd units, pending security updates, automatic updates off, reboot required, expiring HTTPS certificates, clock out of sync. |

![Check, confirm, explain, fix with you, watch](assets/flujo-en.svg)

The check is read-only. Claude confirms anything doubtful with its own read-only commands before reporting, and changes nothing without asking you first, one change at a time. It also knows the traps that turn a quick fix into an outage: apps that reach their own services through the public IP, Docker rules that belong in `DOCKER-USER` rather than INPUT, and locking yourself out of SSH before testing a second session.

## Watching the server

It can check the server every hour and message you only when something changes: a new problem, a problem that went away, a login from an IP it has not seen before. Ask Claude to *"watch my server"*, or install it yourself:

```bash
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --ntfy https://ntfy.sh/a-secret-topic
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --telegram <BOT_TOKEN> <CHAT_ID>
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --quitar     # uninstall
```

It runs as a systemd timer. The Telegram token is stored in `/etc/medico-servidores.conf`, readable only by root.

There is also a light reminder when you open Claude Code: if the last check found serious problems, you get a one-line notice without asking. The check reruns in the background at most every six hours, so start-up is not delayed.

## Without Claude

The check is a single Bash script and works on its own:

```bash
sudo bash skills/revisar-servidor/scripts/chequeo.sh            # looks in /opt /srv /var/www /home /root
sudo bash skills/revisar-servidor/scripts/chequeo.sh /data      # or in the folders you name
```

It prints one line per finding as `LEVEL|area|key|message`, easy to grep or feed into something else. The messages are in Spanish; through Claude you get the report in whatever language you write in.

## Requirements

- Tested on Ubuntu 24.04, Debian 12 and Rocky Linux 9. Alma, RHEL and other derivatives should work.
- Understands iptables, nftables, ufw and firewalld.
- Needs `bash` and `ss`. Docker, `sshd` and `curl` (for the alerts) are optional; whatever is missing is skipped.
- Alpine (busybox) and Arch are not supported yet.

## Tests

```bash
bash tests/run.sh                       # everything: alerts, installer, 11 firewall scenarios on 3 distros (needs Docker)
DISTROS=debian:12 bash tests/run.sh     # a single distro
```

Each scenario starts a container with problems planted on purpose (a world-readable `.env`, a fake root account, a "miner" in `/tmp`, a malicious cron job, open ports, SSH brute-force attempts) behind a different firewall: none, iptables, nftables or ufw. It then checks that every problem is found and that nothing harmless is flagged. Firewall rules stay inside the container and never touch your machine. GitHub Actions runs the whole suite on every push.

To understand how it is built or to add a new check, read the [project guide](GUIA.md) (in Spanish).

## More from Carolus

🎙️ **[asistente-voz-local](https://github.com/CarolusDevTeam/asistente-voz-local)**: A voice assistant you talk to from your browser, with everything running on your own machine.

## License

[Apache 2.0](LICENSE) © 2026 Pau Marti

---

<p align="center">
  <a href="https://github.com/CarolusDevTeam"><picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/carolus-logo-blanco.svg">
    <img src="assets/carolus-logo.svg" alt="Carolus AI" width="200">
  </picture></a>
</p>

<p align="center"><sub>Made by <b>Pau Marti</b> · <a href="https://github.com/CarolusDevTeam">Carolus AI</a>. If it is useful to you, a star helps others find it.</sub></p>
