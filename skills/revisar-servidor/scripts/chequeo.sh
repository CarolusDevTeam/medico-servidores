#!/usr/bin/env bash
# Médico de servidores: chequeo SOLO LECTURA. No cambia nada del sistema.
# Salida: una línea por hallazgo ->  NIVEL|area|clave|mensaje
#   NIVEL: ALTO, MEDIO, INFO
#   clave: identificador estable del hallazgo (no cambia entre pasadas), lo usa la vigilancia
# Uso: sudo bash chequeo.sh [carpetas donde buscar secretos...]
# Probado en Ubuntu, Debian y RHEL/Rocky/Alma, con iptables, nftables, ufw y firewalld.

export PATH="$PATH:/usr/sbin:/sbin"
DIRS=("$@"); [ ${#DIRS[@]} -eq 0 ] && DIRS=(/opt /srv /var/www /home /root)

out() { echo "$1|$2|$3|$4"; }
tiene() { command -v "$1" >/dev/null 2>&1; }

[ "$(id -u)" -ne 0 ] && out INFO general sin-root "Sin root: el firewall y algunos procesos no se pueden leer. Lánzalo con sudo para un chequeo completo."

# ---------- Lectura del firewall (iptables, nftables, ufw, firewalld) ----------

# Reglas de una cadena de iptables/ip6tables y de todas las cadenas a las que salta (ufw usa muchas)
cadena() {
  local cmd=$1 ch=$2 r sub
  [[ " $VISTO " == *" $cmd:$ch "* ]] && return
  VISTO="$VISTO $cmd:$ch"
  r=$($cmd -S "$ch" 2>/dev/null) || return
  echo "$r"
  for sub in $(grep -oE -- '-[jg] [^ ]+' <<<"$r" | awk '{print $2}' | sort -u); do
    case $sub in ACCEPT|DROP|REJECT|RETURN|LOG|MASQUERADE|DNAT|SNAT|MARK|CONNMARK) ;; *) cadena "$cmd" "$sub" ;; esac
  done
}

# Reglas de nftables nativas (las tablas de iptables-nft se leen con iptables -S).
# Salida: "4 <regla>", "6 <regla>" o "4 DENY"/"6 DENY" si una cadena de entrada lo bloquea todo por defecto.
nft_info() {
  tiene nft || return
  nft list ruleset 2>/dev/null | awk '
    function emit(s,  n, a, i) { n = split(fams, a, " "); for (i = 1; i <= n; i++) print a[i], s }
    /^table / {
      fam = $2; nom = $3
      fams = fam == "inet" ? "4 6" : fam == "ip" ? "4" : fam == "ip6" ? "6" : ""
      if (fam ~ /^(ip|ip6)$/ && nom ~ /^(filter|nat|raw|mangle|security)$/) fams = ""
      next
    }
    fams == "" { next }
    /^\tchain / { hin = 0; nat = 0; next }
    /type nat/ { nat = 1; next }
    /hook input/ { hin = 1; if ($0 ~ /policy drop/) emit("DENY"); next }
    nat { next }
    hin && /^\t\t(drop|reject)( |$)/ { emit("DENY"); next }   # bloqueo final sin condiciones (firewalld)
    { emit($0) }'
}

# Puertos que aparecen en unas reglas, como "inicio:fin" (formato iptables y nftables)
puertos() {
  grep -oE -- '(dports?|ctorigdstport) (\{[^}]*\}|[0-9:,-]+)' <<<"$1" | cut -d' ' -f2- | tr -d '{}' | tr ',' '\n' | tr -d ' ' | tr '-' ':' | grep -E '^[0-9]'
}

# ¿Aparece el puerto $1 en alguna de las reglas $2?
# ponytail: solo mira si el puerto se menciona, no si esa regla bloquea de verdad.
cubierto() {
  local p=$1 tok a b
  for tok in $(puertos "$2"); do
    a=${tok%%:*}; b=${tok##*:}
    [ "$p" -ge "$a" ] && [ "$p" -le "$b" ] && return 0
  done
  return 1
}

# ¿Bloquea todo por defecto la entrada de la familia $1 (4 o 6)?
bloquea_todo() {
  local reglas=$2
  grep -qE '^-P INPUT DROP' <<<"$reglas" && return 0
  [ "$(grep '^-A INPUT ' <<<"$reglas" | tail -1 | grep -cE '^-A INPUT -j (DROP|REJECT)( --reject-with [^ ]+)?$')" = 1 ] && return 0
  grep -q "^$1 DENY" <<<"$NFT" && return 0
  [ "$FIREWALLD" = 1 ] && return 0
  return 1
}

FIREWALLD=0; systemctl is-active -q firewalld 2>/dev/null && FIREWALLD=1
UFW=0; tiene ufw && ufw status 2>/dev/null | grep -q 'Status: active' && UFW=1
NFT=$(nft_info)
R4=$(VISTO=; cadena iptables INPUT; sed -n 's/^4 //p' <<<"$NFT")
R6=$(VISTO=; cadena ip6tables INPUT; sed -n 's/^6 //p' <<<"$NFT")
DOCKER_USER=$(iptables -S DOCKER-USER 2>/dev/null)
DENY4=0; bloquea_todo 4 "$R4" && DENY4=1
DENY6=0; bloquea_todo 6 "$R6" && DENY6=1

# ---------- 1) Puertos del host abiertos a todo internet ----------
V4ABIERTOS=" "; V6ABIERTOS=()
if tiene ss; then
  while read -r addr proc; do
    port=${addr##*:}
    [ "$port" = 22 ] && continue
    case $addr in
      0.0.0.0:*) fams=4 ;;
      \[::\]:*)  fams=6 ;;
      \*:*)      fams="4 6" ;;   # socket de doble pila: IPv4 e IPv6 a la vez
      *) continue ;;
    esac
    for fam in $fams; do
      if [ "$fam" = 4 ]; then
        [[ $proc == *docker-proxy* ]] && continue   # IPv4 de Docker: lo mira el chequeo 2
        [ $DENY4 = 0 ] && ! cubierto "$port" "$R4" && V4ABIERTOS+=" $port " && \
          out MEDIO puertos "puerto:$port" "Puerto $port ($proc) escucha en todas las IPv4 y ninguna regla del firewall lo filtra."
      else
        [ $DENY6 = 0 ] && ! cubierto "$port" "$R6" && V6ABIERTOS+=("$port $proc")
      fi
    done
  done < <(ss -tlnpH 2>/dev/null | awk '{p=$6; sub(/.*\(\("/,"",p); sub(/".*/,"",p); print $4, (p==""?"?":p)}' | sort -u)
fi

# ---------- 2) Docker publica puertos saltándose el firewall ----------
if tiene docker && docker info >/dev/null 2>&1; then
  extra=""; [ $UFW = 1 ] && extra=" Ojo: ufw tampoco lo protege."
  [ $FIREWALLD = 1 ] && extra=" Ojo: firewalld tampoco lo protege salvo que configures la zona 'docker'."
  while IFS=$'\t' read -r name ports; do
    for port in $(grep -oE '0\.0\.0\.0:[0-9]+' <<<"$ports" | cut -d: -f2 | sort -u); do
      cubierto "$port" "$DOCKER_USER" && continue
      V4ABIERTOS+=" $port "
      out ALTO docker "docker-puerto:$name:$port" "El contenedor $name publica el puerto $port a internet. Docker se salta las reglas normales del firewall: o lo atas a 127.0.0.1 en el compose o lo filtras en la cadena DOCKER-USER.$extra"
    done
  done < <(docker ps --format '{{.Names}}\t{{.Ports}}')
  grep -qs '"ip6tables": *true' /etc/docker/daemon.json || \
    out INFO docker docker-sin-ip6tables "Docker no gestiona ip6tables: por IPv6 los puertos los atiende docker-proxy y pasan por la entrada normal de IPv6, no por DOCKER-USER."
fi

# IPv6: la trampa es cerrar un puerto en IPv4 y que siga abierto por IPv6.
# Si también está abierto por IPv4, ya sale arriba y aquí no se repite.
for x in "${V6ABIERTOS[@]}"; do
  port=${x%% *}; proc=${x#* }
  [[ $V4ABIERTOS == *" $port "* ]] && continue
  out ALTO ipv6 "ipv6:$port" "Puerto $port ($proc) cerrado por IPv4 pero abierto por IPv6. Cerrar solo IPv4 no basta: hace falta la regla también para IPv6 (ip6tables, o una tabla 'inet' en nftables)."
done

# ---------- 3) ¿Sobreviven las reglas a un reinicio? ----------
reglas=$(iptables -S 2>/dev/null | grep -E '^-A (INPUT|DOCKER-USER)' | grep -vc -- '-j RETURN')
# tablas nftables propias (no las de iptables-nft, ni las que fail2ban/firewalld recrean solos)
nft_propias=$(nft list tables 2>/dev/null | grep -vE '^table (ip|ip6) (filter|nat|raw|mangle|security)$|f2b-table|firewalld' | grep -c .)
if [ "${reglas:-0}" -gt 0 ] || [ "${nft_propias:-0}" -gt 0 ]; then
  persiste=""
  [ -s /etc/iptables/rules.v4 ] && persiste="iptables-persistent"
  [ -s /etc/sysconfig/iptables ] && systemctl is-enabled -q iptables 2>/dev/null && persiste="iptables-services"
  [ $UFW = 1 ] && persiste="ufw"
  [ $FIREWALLD = 1 ] && persiste="firewalld"
  systemctl is-enabled -q nftables 2>/dev/null && grep -qsE 'chain|include' /etc/nftables.conf /etc/sysconfig/nftables.conf && persiste="nftables"
  if [ -z "$persiste" ]; then
    total=$(( ${reglas:-0} + ${nft_propias:-0} ))
    # servicios propios que lanzan iptables/nft, directamente o desde el script de su ExecStart
    propias=$(for u in /etc/systemd/system/*.service; do
      [ -f "$u" ] || continue
      sc=$(sed -n 's/^ExecStart=[-@+!]*\([^ ]*\).*/\1/p' "$u")
      grep -qsE 'ip6?tables|nft ' "$u" $sc && basename "$u"
    done | tr '\n' ' ')
    if [ -n "$propias" ]; then
      out MEDIO persistencia persistencia "Hay reglas de firewall y al arrancar solo se reaplican las de: $propias. Lo puesto a mano fuera de ahí se pierde al reiniciar."
    else
      out ALTO persistencia persistencia "Hay reglas de firewall puestas a mano ($total) y nada las guarda: se pierden al reiniciar."
    fi
  fi
fi

# ---------- 4) SSH: configuración ----------
if tiene sshd; then
  mkdir -p /run/sshd 2>/dev/null   # sshd -T lo exige en algunas distros
  cfg=$(sshd -T 2>/dev/null)
  grep -qi '^permitrootlogin yes' <<<"$cfg" && out MEDIO ssh ssh-root "SSH deja entrar como root con contraseña (PermitRootLogin yes). Mejor 'prohibit-password'."
  grep -qi '^passwordauthentication yes' <<<"$cfg" && out MEDIO ssh ssh-password "SSH acepta contraseñas (PasswordAuthentication yes): expuesto a fuerza bruta. Mejor solo claves."
fi

# Log de SSH: journal si lo hay; si no, el fichero clásico de la distro.
# ponytail: con fichero no se filtra por fecha, se cuenta el log actual entero (se rota cada semana).
sshlog() {
  local l
  if tiene journalctl; then
    l=$(journalctl -q --since "$1" _COMM=sshd _COMM=sshd-session -o cat 2>/dev/null)
    [ -n "$l" ] && { echo "$l"; return; }
  fi
  cat /var/log/auth.log /var/log/secure 2>/dev/null
}

# ---------- 5) Secretos tirados por el disco ----------
PODA=(-name node_modules -o -name .git -o -name venv -o -name .venv -o -name '*-env' -o -name site-packages)
while IFS= read -r f; do
  out ALTO secretos "secreto:$f" "$f lo puede leer cualquier usuario del sistema (permisos $(stat -c %a "$f")). chmod 600."
done < <(find "${DIRS[@]}" -maxdepth 5 \( "${PODA[@]}" \) -prune -o -type f \( -name '.env' -o -name '.env.*' -o -name '*.pem' -o -name '*.key' -o -name 'id_rsa' -o -name 'id_ed25519' \) ! -name '*.example' ! -name '*.template' ! -name '*.sample' ! -name '*.dist' -perm -o=r -print 2>/dev/null)
while IFS= read -r f; do
  out MEDIO secretos "bak:$f" "$f es una copia vieja y contiene contraseñas o claves. Si ya no hace falta, bórrala."
done < <(find "${DIRS[@]}" -maxdepth 5 \( "${PODA[@]}" \) -prune -o -type f \( -name '*.bak' -o -name '*.old' -o -name '*.orig' -o -name '*~' -o -name '*.bak.*' \) -size -2M -print 2>/dev/null \
         | xargs -r -d '\n' grep -lIiE '(password|passwd|secret|api_?key|token)[^=:]{0,20}[=:]' 2>/dev/null)

# ---------- 6) Ataques a SSH ----------
fallos=$(sshlog '-24h' | grep -cE 'Failed password|Invalid user')
if [ "${fallos:-0}" -gt 50 ]; then
  if tiene fail2ban-client || tiene crowdsec || tiene sshguard; then
    out INFO ssh ssh-fuerza-bruta "$fallos intentos fallidos recientes de entrar por SSH (hay protección contra fuerza bruta instalada)."
  else
    out MEDIO ssh ssh-fuerza-bruta "$fallos intentos fallidos recientes de entrar por SSH y nada que bloquee al atacante. Instala fail2ban."
  fi
fi

# ---------- 7) Disco ----------
while read -r usado inodos mnt; do
  for v in "$usado:espacio" "$inodos:inodos"; do
    pct=${v%%:*}; pct=${pct%\%}; que=${v#*:}
    [[ $pct =~ ^[0-9]+$ ]] || continue
    if [ "$pct" -ge 95 ]; then out ALTO disco "disco:$mnt:$que" "$mnt al $pct% de $que. Si se llena, las bases de datos y los logs dejan de escribir."
    elif [ "$pct" -ge 85 ]; then out MEDIO disco "disco:$mnt:$que" "$mnt al $pct% de $que."
    fi
  done
done < <(paste <(df -P -x tmpfs -x devtmpfs -x overlay -x squashfs -x efivarfs 2>/dev/null | awk 'NR>1{print $5}') \
               <(df -Pi -x tmpfs -x devtmpfs -x overlay -x squashfs -x efivarfs 2>/dev/null | awk 'NR>1{print $5, $6}') | tr '\t' ' ')

# ---------- 8) Memoria: procesos matados por falta de RAM ----------
# ponytail: dmesg solo guarda lo reciente, pero journalctl -k tarda 8 s+ en servidores con mucho log
oom=$(dmesg 2>/dev/null | grep -c 'Killed process')
[ "${oom:-0}" -gt 0 ] && out MEDIO memoria oom "El sistema ha matado $oom procesos por falta de memoria desde el último arranque. Mira cuáles con: dmesg -T | grep 'Killed process'"

# ---------- 9) Docker: contenedores enfermos, logs sin límite, espacio recuperable ----------
if tiene docker && docker info >/dev/null 2>&1; then
  while IFS=$'\t' read -r name status; do
    case $status in
      Restarting*)    out ALTO docker "docker-bucle:$name" "El contenedor $name se está reiniciando en bucle. Mira por qué: docker logs --tail 50 $name" ;;
      *unhealthy*)    out ALTO docker "docker-unhealthy:$name" "El contenedor $name está marcado como unhealthy. Mira: docker inspect --format '{{json .State.Health}}' $name" ;;
      Exited\ \(0\)*) ;;
      Exited*)        out INFO docker "docker-exited:$name" "El contenedor $name terminó con error ($status). Si ya no se usa: docker rm $name" ;;
    esac
  done < <(docker ps -a --format '{{.Names}}\t{{.Status}}')
  if ! grep -qs 'max-size' /etc/docker/daemon.json; then
    grande=$(find /var/lib/docker/containers -name '*-json.log' -size +500M -printf '%s %p\n' 2>/dev/null | sort -rn | head -1)
    if [ -n "$grande" ]; then
      out ALTO docker docker-logs "Docker no tiene límite de tamaño para los logs y el de $(docker inspect --format '{{.Name}}' "$(basename "$(dirname "${grande#* }")")" 2>/dev/null | tr -d /) ya ocupa $(( ${grande%% *} / 1048576 )) MB. Acabarán llenando el disco. Añade log-opts max-size a /etc/docker/daemon.json."
    else
      out MEDIO docker docker-logs "Docker no tiene límite de tamaño para los logs: con el tiempo llenan el disco. Añade \"log-opts\": {\"max-size\": \"50m\", \"max-file\": \"3\"} a /etc/docker/daemon.json."
    fi
  fi
  # ponytail: solo suma imágenes y caché de build, que se borran sin perder datos; los volúmenes no se tocan
  rec=$(docker system df --format '{{.Type}}\t{{.Reclaimable}}' 2>/dev/null | awk -F'\t' '$1=="Images"||$1=="Build Cache"{v=$2; sub(/ .*/,"",v); n=v+0; if(v~/GB/)s+=n; else if(v~/MB/)s+=n/1024} END{printf "%d", s}')
  [ "${rec:-0}" -ge 10 ] && out INFO docker docker-espacio "Hay ~${rec} GB en imágenes y caché de Docker que no usa ningún contenedor. Se liberan con: docker image prune -a && docker builder prune"
fi

# ---------- 10) Servicios caídos ----------
if tiene systemctl; then
  while read -r unit _; do
    [[ $unit == *.* ]] && out MEDIO servicios "servicio:$unit" "El servicio $unit está caído. Mira por qué: journalctl -u $unit -n 30"
  done < <(systemctl --failed --no-legend --plain 2>/dev/null)
fi

# ---------- 11) Actualizaciones y reinicio pendiente ----------
if tiene apt-get; then
  [ -f /var/run/reboot-required ] && out MEDIO actualizaciones reinicio "El sistema necesita reiniciarse para aplicar actualizaciones (normalmente del kernel). Hasta entonces sigue con la versión vieja."
  seg=$(apt-get -s -o Debug::NoLocking=1 upgrade 2>/dev/null | grep -c '^Inst.*-security')
  [ "${seg:-0}" -gt 0 ] && out MEDIO actualizaciones parches "Hay $seg paquetes con parches de seguridad sin instalar. apt update && apt upgrade"
  grep -qs 'Unattended-Upgrade "1"' /etc/apt/apt.conf.d/20auto-upgrades || \
    out INFO actualizaciones auto-updates "Las actualizaciones de seguridad automáticas no están activadas. apt install unattended-upgrades && dpkg-reconfigure -plow unattended-upgrades"
elif tiene dnf; then
  tiene needs-restarting && ! needs-restarting -r >/dev/null 2>&1 && \
    out MEDIO actualizaciones reinicio "El sistema necesita reiniciarse para aplicar actualizaciones (normalmente del kernel). Hasta entonces sigue con la versión vieja."
  # ponytail: --cacheonly para no salir a internet ni tardar; si la caché es vieja, se queda corto
  seg=$(dnf -q --cacheonly updateinfo list --security 2>/dev/null | grep -c .)
  [ "${seg:-0}" -gt 0 ] && out MEDIO actualizaciones parches "Hay $seg parches de seguridad sin instalar. dnf upgrade --security"
  systemctl is-enabled -q dnf-automatic.timer 2>/dev/null || systemctl is-enabled -q dnf-automatic-install.timer 2>/dev/null || \
    out INFO actualizaciones auto-updates "Las actualizaciones de seguridad automáticas no están activadas. dnf install dnf-automatic && systemctl enable --now dnf-automatic-install.timer"
fi

# ---------- 12) Certificados HTTPS a punto de caducar ----------
while IFS= read -r c; do
  fin=$(openssl x509 -enddate -noout -in "$c" 2>/dev/null | cut -d= -f2) || continue
  [ -z "$fin" ] && continue
  dias=$(( ( $(date -d "$fin" +%s) - $(date +%s) ) / 86400 ))
  dom=$(basename "$c" .crt); [ "$dom" = cert.pem ] && dom=$(basename "$(dirname "$c")")
  if [ "$dias" -lt 0 ]; then out ALTO certificados "cert:$dom" "El certificado de $dom caducó hace $(( -dias )) días: los navegadores dan error."
  elif [ "$dias" -lt 14 ]; then out ALTO certificados "cert:$dom" "El certificado de $dom caduca en $dias días y no se ha renovado solo. Revisa la renovación automática."
  elif [ "$dias" -lt 30 ]; then out INFO certificados "cert:$dom" "El certificado de $dom caduca en $dias días."
  fi
done < <(tiene openssl && { ls /etc/letsencrypt/live/*/cert.pem 2>/dev/null; find /var/lib/caddy /root/.local/share/caddy /data/caddy -path '*certificates*' -name '*.crt' 2>/dev/null; })

# ---------- 13) Hora del sistema (si va mal fallan certificados, tokens y logs) ----------
if tiene timedatectl && [ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null)" = no ]; then
  out MEDIO hora ntp "El reloj no está sincronizado por NTP. timedatectl set-ntp true"
fi

# ---------- 14) ¿Me han colado? Señales típicas de un servidor comprometido ----------
for u in $(awk -F: '$3==0 && $1!="root"{print $1}' /etc/passwd); do
  out ALTO intrusion "uid0:$u" "La cuenta '$u' tiene poderes de root (UID 0). Si no la has creado tú, alguien ha entrado."
done
# Desde dónde se ha entrado con éxito (una línea por IP: la vigilancia avisa de cada IP nueva).
# wtmp (last) es instantáneo; el journal de 30 días tarda 20 s en un servidor muy atacado, así que solo de respaldo.
logins() {
  local l
  l=$(last -i -w -s -30days 2>/dev/null | awk '$3 ~ /^[0-9a-f.:]+$/ && $3 != "0.0.0.0" {print $3, $1}')
  [ -n "$l" ] && { echo "$l"; return; }
  sshlog '-30 days' | grep -oE 'Accepted \S+ for \S+ from \S+' | awk '{print $6, $4}'
}
while read -r veces ip quien; do
  out INFO intrusion "login-ip:$ip" "Entrada por SSH como $quien desde $ip ($veces veces en 30 días). Comprueba que es tuya."
done < <(logins | sort | uniq -c | sort -rn)
# Procesos que corren desde carpetas temporales (típico de mineros y troyanos)
for p in /proc/[0-9]*; do
  exe=$(readlink "$p/exe" 2>/dev/null) || continue
  case $exe in
    /tmp/*|/var/tmp/*|/dev/shm/*)
      out ALTO intrusion "proc-tmp:${exe% (deleted)}" "El proceso ${p#/proc/} ($(tr '\0' ' ' < "$p/cmdline" | cut -c1-80)) se ejecuta desde $exe. Los programas legítimos no viven ahí: puede ser malware." ;;
  esac
done
# Procesos comiéndose la CPU desde hace rato (los mineros de criptomonedas se delatan así)
while read -r pid cpu user cmd; do
  out MEDIO intrusion "cpu:$user:$cmd" "El proceso $pid ($cmd, usuario $user) lleva un rato usando el ${cpu}% de CPU. Si no sabes qué es, investígalo."
done < <(ps -eo pid=,pcpu=,etimes=,user=,comm= 2>/dev/null | awk '$2>=90 && $3>=600 {print $1, int($2), $4, $5}')
# Tareas programadas que descargan y ejecutan algo de internet
while IFS= read -r l; do
  out ALTO intrusion "cron:${l%%:*}" "Tarea programada que descarga y ejecuta código de internet: $l"
done < <(grep -sHE '(curl|wget)[^|#]*\|\s*(ba)?sh' /etc/crontab /etc/cron.d/* /var/spool/cron/crontabs/* /var/spool/cron/* 2>/dev/null | cut -c1-200)
# Claves SSH añadidas recientemente (un atacante suele dejarse una puerta)
for f in /root/.ssh/authorized_keys /home/*/.ssh/authorized_keys; do
  [ -f "$f" ] && [ -n "$(find "$f" -mtime -7 2>/dev/null)" ] && \
    out MEDIO intrusion "authkeys:$f" "$f se ha modificado en los últimos 7 días. Si no has añadido tú una clave, revísala."
done

exit 0
