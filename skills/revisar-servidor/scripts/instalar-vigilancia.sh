#!/usr/bin/env bash
# Deja la vigilancia funcionando cada hora (systemd timer, o cron si no hay systemd).
# Uso (como root):
#   instalar-vigilancia.sh --ntfy https://ntfy.sh/tema-secreto
#   instalar-vigilancia.sh --telegram <TOKEN_DEL_BOT> <CHAT_ID>
#   instalar-vigilancia.sh --carpetas "/opt /srv" ...    (dónde buscar secretos, opcional)
#   instalar-vigilancia.sh --quitar
set -e
DEST=/usr/local/lib/medico-servidores
CONF=/etc/medico-servidores.conf
ORIGEN=$(dirname "$(readlink -f "$0")")
[ "$(id -u)" = 0 ] || { echo "Hay que lanzarlo como root (sudo)." >&2; exit 1; }

quitar() {
  systemctl disable --now medico-servidores.timer 2>/dev/null || true
  rm -f /etc/systemd/system/medico-servidores.{service,timer} /etc/cron.d/medico-servidores
  systemctl daemon-reload 2>/dev/null || true
  rm -rf "$DEST" /var/lib/medico-servidores
  echo "Vigilancia quitada. La configuración ($CONF) se deja por si vuelves; bórrala si quieres."
}

NTFY_URL=""; TELEGRAM_TOKEN=""; TELEGRAM_CHAT=""; CARPETAS=""
while [ $# -gt 0 ]; do
  case $1 in
    --ntfy) NTFY_URL=$2; shift 2 ;;
    --telegram) TELEGRAM_TOKEN=$2; TELEGRAM_CHAT=$3; shift 3 ;;
    --carpetas) CARPETAS=$2; shift 2 ;;
    --quitar) quitar; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; exit 1 ;;
  esac
done
[ -n "$NTFY_URL$TELEGRAM_TOKEN" ] || { echo "Falta el canal: --ntfy URL o --telegram TOKEN CHAT_ID" >&2; exit 1; }
[ -z "$TELEGRAM_TOKEN" ] || [ -n "$TELEGRAM_CHAT" ] || { echo "Con --telegram hacen falta TOKEN y CHAT_ID" >&2; exit 1; }
command -v curl >/dev/null || { echo "Falta curl." >&2; exit 1; }

# Se copian los scripts fuera del plugin: la ruta del plugin cambia con cada actualización
mkdir -p "$DEST"
install -m 755 "$ORIGEN/chequeo.sh" "$ORIGEN/vigilar.sh" "$DEST/"

umask 077   # el fichero lleva el token: solo lo lee root
{
  echo "# Médico de servidores: canal de avisos"
  [ -n "$NTFY_URL" ] && printf 'NTFY_URL=%q\n' "$NTFY_URL"
  [ -n "$TELEGRAM_TOKEN" ] && printf 'TELEGRAM_TOKEN=%q\nTELEGRAM_CHAT=%q\n' "$TELEGRAM_TOKEN" "$TELEGRAM_CHAT"
  [ -n "$CARPETAS" ] && printf 'CARPETAS=%q\n' "$CARPETAS"
} > "$CONF"

rm -rf /var/lib/medico-servidores   # empezar de cero: la primera pasada manda el resumen

if [ -d /run/systemd/system ]; then
  cat > /etc/systemd/system/medico-servidores.service <<EOF
[Unit]
Description=Médico de servidores: vigilancia
After=network-online.target

[Service]
Type=oneshot
ExecStart=$DEST/vigilar.sh
Nice=10
IOSchedulingClass=idle
EOF
  cat > /etc/systemd/system/medico-servidores.timer <<'EOF'
[Unit]
Description=Médico de servidores: vigilancia cada hora

[Timer]
OnBootSec=5min
OnUnitActiveSec=1h
RandomizedDelaySec=2min
Persistent=true

[Install]
WantedBy=timers.target
EOF
  systemctl daemon-reload
  systemctl enable -q medico-servidores.timer
  echo "Primera pasada (manda el resumen al canal)..."
  systemctl start medico-servidores.service   # oneshot: espera a que termine
  systemctl start medico-servidores.timer
  if systemctl is-failed -q medico-servidores.service; then
    echo "La primera pasada falló. Mira: journalctl -u medico-servidores -n 20" >&2; exit 1
  fi
else
  echo "17 * * * * root $DEST/vigilar.sh" > /etc/cron.d/medico-servidores
  echo "Primera pasada (manda el resumen al canal)..."
  "$DEST/vigilar.sh"
fi
echo "Vigilancia instalada: revisa el servidor cada hora y te avisa solo de los cambios."
