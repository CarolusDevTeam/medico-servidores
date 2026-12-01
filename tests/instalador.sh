#!/usr/bin/env bash
# Corre DENTRO del contenedor: instala la vigilancia contra un ntfy falso y la quita.
set -u
fallos=0
ok()  { echo "  ok    $1"; }
mal() { echo "  FALLO $1"; fallos=$((fallos+1)); }
I=/plugin/skills/revisar-servidor/scripts/instalar-vigilancia.sh

# ntfy falso: guarda en /tmp/recibido lo que le llega por POST
python3 - <<'P' &
import http.server
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        open('/tmp/recibido', 'ab').write(self.rfile.read(int(self.headers['Content-Length'])))
        self.send_response(200); self.end_headers()
    def log_message(self, *a): pass
http.server.HTTPServer(('127.0.0.1', 9999), H).serve_forever()
P
sleep 1

bash "$I" --ntfy http://127.0.0.1:9999/prueba --carpetas /opt >/dev/null && ok "instala" || mal "la instalación falló"
[ -x /usr/local/lib/medico-servidores/vigilar.sh ] && [ -x /usr/local/lib/medico-servidores/chequeo.sh ] && ok "scripts copiados fuera del plugin" || mal "faltan scripts"
[ "$(stat -c %a /etc/medico-servidores.conf)" = 600 ] && ok "configuración solo legible por root" || mal "permisos de la configuración"
grep -q 'CARPETAS=/opt' /etc/medico-servidores.conf && ok "guarda las carpetas" || mal "no guardó las carpetas"
[ -f /etc/cron.d/medico-servidores ] && ok "programado (cron, este contenedor no tiene systemd)" || mal "no se programó"
grep -q 'Vigilancia activada' /tmp/recibido 2>/dev/null && ok "llega el resumen al canal" || mal "no llegó el resumen"
bash "$I" >/dev/null 2>&1 && mal "sin canal debería negarse" || ok "sin canal se niega"
bash "$I" --quitar >/dev/null
[ ! -e /etc/cron.d/medico-servidores ] && [ ! -e /usr/local/lib/medico-servidores ] && ok "--quitar lo limpia" || mal "--quitar dejó restos"
exit $fallos
