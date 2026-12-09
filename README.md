<p align="center"><img src="assets/banner-en.svg" alt="medico-servidores" width="100%"></p>

<p align="center">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/actions/workflows/pruebas.yml"><img src="https://img.shields.io/github/actions/workflow/status/CarolusDevTeam/medico-servidores/pruebas.yml?style=flat-square&labelColor=1b2340&label=tests" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-d9b26b?style=flat-square&labelColor=1b2340" alt="License: Apache 2.0"></a>
  <img src="https://img.shields.io/badge/tested%20on-Ubuntu%20%7C%20Debian%20%7C%20Rocky-d9b26b?style=flat-square&labelColor=1b2340" alt="Tested on Ubuntu, Debian and Rocky">
  <a href="https://github.com/CarolusDevTeam/medico-servidores/stargazers"><img src="https://img.shields.io/github/stars/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Stars"></a>
  <img src="https://img.shields.io/github/last-commit/CarolusDevTeam/medico-servidores?style=flat-square&labelColor=1b2340&color=d9b26b" alt="Last commit">
</p>

<p align="center"><b>English</b> · <a href="README.es.md">Español</a></p>

<p align="center"><a href="#in-plain-words">In plain words</a> · <a href="#install">Install</a> · <a href="#what-it-finds">What it finds</a> · <a href="#it-can-keep-watch">Keeping watch</a> · <a href="#for-the-technical-folks">For the technical folks</a></p>

<table>
<tr>
<td width="50%" valign="top">

### 🔍 A full check-up
Firewall, Docker, remote access, forgotten passwords, signs of intruders, disk space and updates. It only looks; it changes nothing.

</td>
<td width="50%" valign="top">

### 💬 Explained in plain language
Each problem comes with why it matters and the exact command to fix it.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 🤝 Fixes things with you
Nothing changes without your OK, one change at a time. It knows the classic mistakes that take a server offline.

</td>
<td width="50%" valign="top">

### 🔔 Keeps an eye on it
It can check every hour and send you a message (ntfy or Telegram) only when something changes.

</td>
</tr>
</table>

## In plain words

A **server** is the computer, usually rented in a data centre, where your website, app or database lives. Over time
servers collect problems nobody notices: a door left open to the internet, an old password in a file anyone can read,
a disk about to fill up. They do not hurt until one day they do.

**medico-servidores** ("server doctor") gives that computer a **check-up**, the way a doctor would: it looks at
everything, tells you what is wrong in words you can understand, and suggests how to fix it. It works inside
**Claude Code**, Anthropic's AI assistant for the command line, so you can simply ask *"is my server secure?"*.

It is built for servers that grew in a hurry: a few projects in Docker, a firewall someone set up once, and remote
access nobody has looked at since.

![Raw output of the check on a test server with problems planted on purpose](assets/chequeo.svg)

<sub>The raw check on one of our test servers, where the problems are planted on purpose. Inside Claude Code you get the
same findings grouped, explained, and with the exact command to fix each one.</sub>

## Install

In Claude Code, on the server:

```
/plugin marketplace add CarolusDevTeam/medico-servidores
/plugin install medico-servidores@medico-servidores
```

Then ask in your own words: *"check my server"*, *"is this server secure?"*. Or call it directly with
`/medico-servidores:revisar-servidor`.

## What it finds

The problems that keep showing up on real servers, starting with the ones most people do not know about:

| Problem | In plain words |
|---|---|
| Docker bypasses the firewall | Your firewall says "closed", but a program running in Docker is still reachable from the internet. Docker takes a side door the usual firewall rules do not cover |
| IPv6 left open | The door is shut on the usual internet address (IPv4) but wide open on the newer one (IPv6) |
| Rules that vanish on reboot | Firewall rules added by hand disappear the next time the server restarts |
| Exposed services | Programs listening to the whole internet without you knowing |
| Remote access (SSH) | Logging in with a password instead of a key, logging in as the all-powerful "root" user, or attackers guessing passwords with nothing slowing them down |
| Passwords lying around | Configuration files with passwords that any user can read, or old backup copies with passwords inside |
| Signs of intruders | Extra administrator accounts, programs running from temporary folders, scheduled tasks that download and run code, recently added access keys, logins from new places |
| Docker health | Programs that keep crashing and restarting, logs growing until they fill the disk, gigabytes of old copies |
| Disk and memory | A disk about to fill up, programs killed for running out of memory |
| Maintenance | Services that failed to start, pending security updates, automatic updates switched off, a restart pending, website certificates about to expire, the clock out of sync |

![Check, confirm, explain, fix with you, keep watch](assets/flujo-en.svg)

**The check only looks; it never changes anything.** When something is doubtful, Claude double-checks with more
read-only commands before reporting it. It changes nothing without asking you first, one change at a time, and it knows
the traps that turn a quick fix into an outage (for example, locking yourself out of the server while closing a door).

## It can keep watch

It can check the server every hour and message you **only when something changes**: a new problem, a problem that went
away, a login from a place it has not seen before. Ask Claude to *"watch my server"*, or set it up yourself:

```bash
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --ntfy https://ntfy.sh/a-secret-topic
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --telegram <BOT_TOKEN> <CHAT_ID>
sudo bash skills/revisar-servidor/scripts/instalar-vigilancia.sh --quitar     # uninstall
```

There is also a gentle reminder when you open Claude Code: if the last check found serious problems, you get a one-line
notice without asking. The check reruns in the background at most every six hours, so start-up is not slowed down.

---

## For the technical folks

From here on, details for whoever installs, maintains or extends it.

### What it checks, technically

| Area | Details |
|---|---|
| Firewall | Ports published by Docker go through FORWARD, not INPUT, so a DROP rule in INPUT does not cover them; rules belong in `DOCKER-USER`. IPv6 checked separately. Rules added by hand with `iptables` without persistence |
| Ports | Services listening on `0.0.0.0` / `::` |
| SSH | `PasswordAuthentication`, `PermitRootLogin`, brute force without fail2ban or CrowdSec |
| Secrets | World-readable `.env` files, `.bak` copies with passwords |
| Intrusion | Extra UID 0 accounts, processes running from `/tmp`, cron jobs that download and run code, recently added `authorized_keys`, logins from new IPs |
| Docker | Containers in restart loops or unhealthy, unbounded logs, stale images |
| Disk and memory | Disks or inodes nearly full, processes killed by the OOM killer |
| Maintenance | Failed systemd units, pending security updates, unattended upgrades off, reboot required, expiring HTTPS certificates, clock out of sync |

It also knows the traps: apps that reach their own services through the public IP (hairpin), and testing a second SSH
session before closing the first.

The watch runs as a systemd timer. The Telegram token is stored in `/etc/medico-servidores.conf`, readable only by root.

### Without Claude

The check is a single Bash script and works on its own:

```bash
sudo bash skills/revisar-servidor/scripts/chequeo.sh            # looks in /opt /srv /var/www /home /root
sudo bash skills/revisar-servidor/scripts/chequeo.sh /data      # or in the folders you name
```

It prints one line per finding as `LEVEL|area|key|message`, easy to filter or feed into something else. The messages are
in Spanish; through Claude you get the report in whatever language you write in.

### Requirements

- Tested on Ubuntu 24.04, Debian 12 and Rocky Linux 9. Alma, RHEL and other derivatives should work.
- Understands iptables, nftables, ufw and firewalld.
- Needs `bash` and `ss`. Docker, `sshd` and `curl` (for the alerts) are optional; whatever is missing is skipped.
- Alpine (busybox) and Arch are not supported yet.

### Tests

```bash
bash tests/run.sh                       # everything: alerts, installer, 11 firewall scenarios on 3 distros (needs Docker)
DISTROS=debian:12 bash tests/run.sh     # a single distro
```

Each scenario starts a container with problems planted on purpose (a world-readable `.env`, a fake root account, a
"miner" in `/tmp`, a malicious cron job, open ports, SSH brute-force attempts) behind a different firewall: none,
iptables, nftables or ufw. It then checks that every problem is found and that nothing harmless is flagged. Firewall
rules stay inside the container and never touch your machine. GitHub Actions runs the whole suite on every push.

To understand how it is built or to add a new check, read the [project guide](GUIA.md) (in Spanish).

### Glossary

| Term | Meaning here |
|---|---|
| **Server** | The computer, usually rented in a data centre, where your website or app lives |
| **Firewall** | The doorman that decides which connections from the internet get in |
| **SSH** | The way administrators log into a server remotely |
| **Docker** | A tool that runs programs in sealed packages called containers |
| **Claude Code** | Anthropic's AI assistant for the command line; this project is a plugin for it |

## More from Carolus

🎙️ **[asistente-voz-local](https://github.com/CarolusDevTeam/asistente-voz-local)**: a voice assistant you talk to from
your browser, with everything running on your own computer.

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
