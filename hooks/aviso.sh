#!/usr/bin/env bash
# Al abrir Claude Code: si el último chequeo encontró problemas graves, avisa.
# El chequeo se rehace en segundo plano como mucho cada 6 h, así el arranque no espera.
[ "$(uname -s)" = Linux ] || exit 0
C=${XDG_CACHE_HOME:-$HOME/.cache}/medico-servidores.txt
mkdir -p "$(dirname "$C")"
if [ ! -f "$C" ] || [ -n "$(find "$C" -mmin +360 2>/dev/null)" ]; then
  setsid bash -c "bash '$(dirname "$0")/../skills/revisar-servidor/scripts/chequeo.sh' > '$C.tmp' 2>/dev/null && mv '$C.tmp' '$C'" </dev/null >/dev/null 2>&1 &
fi
[ -f "$C" ] || exit 0
n=$(grep -c '^ALTO|' "$C")
[ "$n" -gt 0 ] || exit 0
areas=$(grep '^ALTO|' "$C" | cut -d'|' -f2 | sort | uniq -c | sort -rn | awk '{printf "%s%s %d", (NR>1?", ":""), $2, $1}')
msg="Médico de servidores: $n problemas graves en este servidor ($areas). Di 'revisa mi servidor' para verlos."
printf '{"systemMessage": "%s", "hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": "%s Detalle en %s"}}\n' "$msg" "$msg" "$C"
