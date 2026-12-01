#!/usr/bin/env bash
# Vigilancia: pasa el chequeo y avisa SOLO de lo que ha cambiado desde la última vez
# (problemas nuevos y problemas resueltos). Pensado para lanzarse cada hora.
#
# Configuración en /etc/medico-servidores.conf (la escribe instalar-vigilancia.sh):
#   NTFY_URL=https://ntfy.sh/tema-secreto        # y/o:
#   TELEGRAM_TOKEN=123:abc  TELEGRAM_CHAT=456
#   CARPETAS="/opt /srv"                         # dónde buscar secretos (opcional)
# Sin canal configurado, los avisos salen por pantalla (y quedan en el journal).

CONF=${MEDICO_CONF:-/etc/medico-servidores.conf}
ESTADO=${MEDICO_ESTADO:-/var/lib/medico-servidores}
CHEQUEO=${MEDICO_CHEQUEO:-"$(dirname "$(readlink -f "$0")")/chequeo.sh"}
[ -f "$CONF" ] && . "$CONF"
HOST=$(cat /proc/sys/kernel/hostname 2>/dev/null || echo servidor)
mkdir -p "$ESTADO"

# Se vigila lo ALTO y MEDIO, y además cada IP nueva desde la que se entra por SSH
vigilado() { grep -E '^(ALTO|MEDIO)\||^INFO\|intrusion\|login-ip:'; }
claves() { cut -d'|' -f1,3 | sort -u; }   # NIVEL|clave: si un problema empeora, cuenta como nuevo
mensaje_de() { awk -F'|' -v k="$1" '$1"|"$3 == k { sub(/^([^|]*\|){3}/, ""); print; exit }' "$2"; }

enviar() {
  local txt=$1 ok=0
  txt=${txt:0:3500}   # Telegram corta en 4096
  if [ -z "$NTFY_URL$TELEGRAM_TOKEN" ]; then echo "$txt"; return 0; fi
  if [ -n "$NTFY_URL" ]; then
    curl -fsS -m 20 -H "Title: Medico de servidores - $HOST" -H "Tags: stethoscope" -d "$txt" "$NTFY_URL" >/dev/null || ok=1
  fi
  if [ -n "$TELEGRAM_TOKEN" ]; then
    curl -fsS -m 20 "https://api.telegram.org/bot$TELEGRAM_TOKEN/sendMessage" \
      --data-urlencode "chat_id=$TELEGRAM_CHAT" --data-urlencode "text=🩺 $HOST
$txt" >/dev/null || ok=1
  fi
  return $ok
}

ahora="$ESTADO/ahora.txt"; antes="$ESTADO/ultimo.txt"
# shellcheck disable=SC2086
bash "$CHEQUEO" $CARPETAS 2>/dev/null | vigilado > "$ahora"

if [ ! -f "$antes" ]; then
  # Primera pasada: un resumen en vez de una avalancha de avisos (y sirve de prueba del canal)
  a=$(grep -c '^ALTO|' "$ahora"); m=$(grep -c '^MEDIO|' "$ahora")
  enviar "Vigilancia activada. Ahora mismo: $a problemas graves y $m medios. A partir de aquí solo te aviso de los cambios." \
    && mv "$ahora" "$antes"
  exit
fi

txt=""
while IFS= read -r k; do
  case $k in ALTO*) i="🔴" ;; MEDIO*) i="🟠" ;; *) i="👤" ;; esac
  txt+="$i $(mensaje_de "$k" "$ahora")"$'\n'
done < <(comm -13 <(claves < "$antes") <(claves < "$ahora"))
while IFS= read -r k; do
  [[ $k == INFO* ]] && continue   # que una IP deje de aparecer en 30 días no es noticia
  txt+="✅ Resuelto: $(mensaje_de "$k" "$antes")"$'\n'
done < <(comm -23 <(claves < "$antes") <(claves < "$ahora"))

# Si el aviso no sale, no se guarda el estado: se reintenta en la próxima pasada
if [ -z "$txt" ] || enviar "$txt"; then mv "$ahora" "$antes"; else echo "No se pudo enviar el aviso; se reintentará." >&2; exit 1; fi
