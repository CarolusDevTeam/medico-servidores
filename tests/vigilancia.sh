#!/usr/bin/env bash
# Prueba la lógica de la vigilancia sin servidor real: chequeo y curl simulados.
set -u
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fallos=0
ok()  { echo "  ok   $1"; }
mal() { echo "  FALLO $1"; fallos=$((fallos+1)); }

# curl simulado: guarda lo que se envía; falla si existe $T/curl-falla
mkdir -p "$T/bin"
cat > "$T/bin/curl" <<'C'
#!/usr/bin/env bash
[ -f "$T/curl-falla" ] && exit 22
printf '%s\n' "$@" >> "$T/enviado"
C
chmod +x "$T/bin/curl"
printf '#!/usr/bin/env bash\ncat "%s/hallazgos"\n' "$T" > "$T/chequeo"
echo "NTFY_URL=https://ntfy.example/prueba" > "$T/conf"

pasada() { : > "$T/enviado"; T=$T PATH="$T/bin:$PATH" MEDICO_CONF="$T/conf" MEDICO_ESTADO="$T/estado" MEDICO_CHEQUEO="$T/chequeo" bash "$RAIZ/skills/revisar-servidor/scripts/vigilar.sh"; }
enviado() { grep -q -- "$1" "$T/enviado"; }

cat > "$T/hallazgos" <<'H'
ALTO|docker|docker-bucle:web|El contenedor web se está reiniciando en bucle.
MEDIO|ssh|ssh-password|SSH acepta contraseñas.
INFO|docker|docker-espacio|Hay 40 GB recuperables.
INFO|intrusion|login-ip:203.0.113.5|Entrada por SSH desde 203.0.113.5.
H
echo "vigilancia:"
pasada; enviado "1 problemas graves y 1 medios" && ok "1a pasada: manda resumen" || mal "1a pasada: resumen"

pasada; [ -s "$T/enviado" ] && mal "sin cambios no debe avisar" || ok "sin cambios: no avisa"

# cambia un número dentro del mensaje: misma clave, no es noticia
sed -i 's/40 GB/41 GB/' "$T/hallazgos"
pasada; [ -s "$T/enviado" ] && mal "cambio de cifra no debe avisar" || ok "cambio de cifra con misma clave: no avisa"

# aparece uno nuevo, una IP nueva, y se resuelve el de SSH
cat > "$T/hallazgos" <<'H'
ALTO|docker|docker-bucle:web|El contenedor web se está reiniciando en bucle.
ALTO|intrusion|uid0:toor|La cuenta toor tiene poderes de root.
INFO|intrusion|login-ip:198.51.100.9|Entrada por SSH desde 198.51.100.9.
H
pasada
enviado "toor" && ok "avisa de lo nuevo" || mal "no avisó de lo nuevo"
enviado "198.51.100.9" && ok "avisa de IP de login nueva" || mal "no avisó de IP nueva"
enviado "Resuelto: SSH acepta" && ok "avisa de lo resuelto" || mal "no avisó de lo resuelto"
enviado "203.0.113.5" && mal "una IP que desaparece no es noticia" || ok "IP que desaparece: no avisa"
enviado "reiniciando" && mal "repite lo que ya sabía" || ok "no repite lo ya avisado"

# si el envío falla, el aviso no se pierde
echo "ALTO|disco|disco:/:espacio|/ al 97%." >> "$T/hallazgos"
touch "$T/curl-falla"; pasada; rc=$?
[ $rc -ne 0 ] && ok "envío fallido: sale con error" || mal "envío fallido debería dar error"
rm "$T/curl-falla"; pasada
enviado "97%" && ok "envío fallido: se reintenta en la siguiente pasada" || mal "el aviso fallido se perdió"

[ $fallos = 0 ] && echo "vigilancia: todo bien" || { echo "vigilancia: $fallos fallos"; exit 1; }
